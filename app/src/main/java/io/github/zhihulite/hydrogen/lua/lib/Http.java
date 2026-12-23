package io.github.zhihulite.hydrogen.lua.lib;

import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;
import io.github.zhihulite.hydrogen.lua.runtime.LuaScheduler;

import okhttp3.Interceptor;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;
import okhttp3.ResponseBody;

import org.luajvm.bind.Coercion;
import org.luajvm.bind.JavaCall;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.UnsupportedEncodingException;
import java.net.URLEncoder;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.TimeUnit;

/**
 * 全局 {@code Http}：OkHttp 异步 HTTP，请求在 IO 线程执行，回调在主线程收到 {@link HttpResult}。
 * <p>
 * 客户端自身不设置 Content-Type：Lua 未显式给出时，请求就不带该头。
 * gzip 由 OkHttp 透明处理（自动追加 {@code Accept-Encoding: gzip} 并解压），
 * 需要关掉时由调用方显式传 {@code Accept-Encoding: identity}。
 * <pre>{@code Http.get(url, headers, function(result) print(result.code, result.text) end)}</pre>
 */
public final class Http {

    private static final int DEFAULT_TIMEOUT_MS = 6000;

    private static final byte[] EMPTY = new byte[0];

    /** Lua 追加的拦截器，追加后重建客户端。 */
    private static final List<Interceptor> INTERCEPTORS = new CopyOnWriteArrayList<>();

    private static volatile OkHttpClient client;

    private static volatile int connectTimeoutMs = DEFAULT_TIMEOUT_MS;
    private static volatile int readTimeoutMs = DEFAULT_TIMEOUT_MS;
    private static volatile int writeTimeoutMs = DEFAULT_TIMEOUT_MS;
    private static volatile boolean followRedirects = true;
    private static volatile boolean retryOnConnectionFailure = true;

    private Http() {
    }

    /** 追加一个 OkHttp 拦截器，从下一个请求开始生效。 */
    public static void addInterceptor(Interceptor interceptor) {
        if (interceptor == null) return;
        INTERCEPTORS.add(interceptor);
        invalidate();
    }

    /** 移除全部拦截器。 */
    public static void clearInterceptors() {
        INTERCEPTORS.clear();
        invalidate();
    }

    /** 连接、读取、写入超时，单位毫秒；非正值保持原值。 */
    public static void setTimeouts(int connectMs, int readMs, int writeMs) {
        if (connectMs > 0) connectTimeoutMs = connectMs;
        if (readMs > 0) readTimeoutMs = readMs;
        if (writeMs > 0) writeTimeoutMs = writeMs;
        invalidate();
    }

    public static void setFollowRedirects(boolean follow) {
        followRedirects = follow;
        invalidate();
    }

    public static void setRetryOnConnectionFailure(boolean retry) {
        retryOnConnectionFailure = retry;
        invalidate();
    }

    private static void invalidate() {
        synchronized (Http.class) {
            client = null;
        }
    }

    private static OkHttpClient client() {
        OkHttpClient cached = client;
        if (cached != null) return cached;
        synchronized (Http.class) {
            if (client == null) {
                OkHttpClient.Builder builder = new OkHttpClient.Builder()
                        .connectTimeout(connectTimeoutMs, TimeUnit.MILLISECONDS)
                        .readTimeout(readTimeoutMs, TimeUnit.MILLISECONDS)
                        .writeTimeout(writeTimeoutMs, TimeUnit.MILLISECONDS)
                        .followRedirects(followRedirects)
                        .retryOnConnectionFailure(retryOnConnectionFailure);
                for (Interceptor interceptor : INTERCEPTORS) builder.addInterceptor(interceptor);
                client = builder.build();
            }
            return client;
        }
    }

    public static void get(String url, Map<String, String> headers, LuaValue callback) {
        async("GET", url, headers, null, callback);
    }

    public static void head(String url, Map<String, String> headers, LuaValue callback) {
        async("HEAD", url, headers, null, callback);
    }

    /** body 为字符串时原样发送；为表时编码成表单字节，但不设置 Content-Type。 */
    public static void post(String url, LuaValue body, Map<String, String> headers, LuaValue callback) {
        async("POST", url, headers, luaBody(body), callback);
    }

    public static void put(String url, LuaValue body, Map<String, String> headers, LuaValue callback) {
        async("PUT", url, headers, luaBody(body), callback);
    }

    public static void delete(String url, Map<String, String> headers, LuaValue callback) {
        async("DELETE", url, headers, null, callback);
    }

    private static void async(String method, String url, Map<String, String> headers, Object body,
                              LuaValue callback) {
        LuaScheduler.getInstance().runOnIo(() -> execute(method, url, headers, body), result -> {
            try {
                JavaCall.call(callback, result);
            } catch (Exception e) {
                LuaLog.e("Http", e);
            }
        });
    }

    /**
     * 请求体取值，须在调用线程完成：Lua 表编码成表单字节，字符串取原始字节。
     * {@code File} 保留对象本身，读取推迟到 IO 线程。
     */
    private static Object luaBody(LuaValue body) {
        if (body == null || body.isnil()) return EMPTY;
        if (body.type() == LuaValue.TSTRING) return Coercion.toJava(body, byte[].class);
        if (body.istable()) {
            StringBuilder sb = new StringBuilder();
            LuaValue key = LuaValue.NIL;
            while (true) {
                Varargs pair = body.next(key);
                key = pair.arg1();
                if (key.isnil()) break;
                if (sb.length() > 0) sb.append('&');
                sb.append(urlEncode(key.toJavaString())).append('=')
                        .append(urlEncode(pair.arg(2).toJavaString()));
            }
            return sb.toString().getBytes(StandardCharsets.UTF_8);
        }
        Object value = Coercion.toJava(body, Object.class);
        if (value instanceof byte[] bytes) return bytes;
        if (value instanceof File file) return file;
        return EMPTY;
    }

    /** 一次请求的结果。请求本身失败（网络不通、超时）时 {@code code} 为 -1、{@code text} 为错误文本。 */
    public static final class HttpResult {
        public final int code;
        /** 文本类响应的正文；二进制响应为 null。 */
        public final String text;
        /** 响应的原始字节。 */
        public final byte[] bytes;
        public final Map<String, List<String>> headers;
        /** 响应头的 Content-Type（已去掉 charset 部分），没有则为 null。 */
        public final String contentType;

        HttpResult(int code, String text, byte[] bytes, Map<String, List<String>> headers, String contentType) {
            this.code = code;
            this.text = text;
            this.bytes = bytes;
            this.headers = headers;
            this.contentType = contentType;
        }
    }

    private static HttpResult execute(String method, String url, Map<String, String> headers, Object body) {
        try {
            Request.Builder request = new Request.Builder().url(url);
            if (headers != null && !headers.isEmpty()) {
                // 大小写不敏感去重，重复键后者覆盖
                Map<String, String> merged = new TreeMap<>(String.CASE_INSENSITIVE_ORDER);
                for (Map.Entry<String, String> entry : headers.entrySet()) {
                    if (entry.getKey() != null && entry.getValue() != null) {
                        merged.put(entry.getKey(), entry.getValue());
                    }
                }
                for (Map.Entry<String, String> entry : merged.entrySet()) {
                    request.header(entry.getKey(), entry.getValue());
                }
            }
            request.method(method, requiresBody(method) ? bodyOf(body) : null);
            try (Response response = client().newCall(request.build()).execute()) {
                return toResult(response);
            }
        } catch (Exception e) {
            String msg = e.getMessage() != null ? e.getMessage() : e.toString();
            return new HttpResult(-1, msg, null, Collections.emptyMap(), null);
        }
    }

    private static boolean requiresBody(String method) {
        return "POST".equals(method) || "PUT".equals(method) || "PATCH".equals(method);
    }

    /** mediaType 传 null：请求不带 Content-Type。 */
    @SuppressWarnings("deprecation")
    private static RequestBody bodyOf(Object body) throws IOException {
        return RequestBody.create(null, formatBody(body));
    }

    private static byte[] formatBody(Object body) throws IOException {
        if (body instanceof byte[] bytes) return bytes;
        if (body instanceof File file) {
            try (InputStream in = new FileInputStream(file)) {
                return readAll(in);
            }
        }
        return EMPTY;
    }

    private static HttpResult toResult(Response response) throws IOException {
        Map<String, List<String>> headerMap = new LinkedHashMap<>();
        for (String name : response.headers().names()) {
            headerMap.put(name, response.headers().values(name));
        }
        ResponseBody body = response.body();
        byte[] raw = body != null ? body.bytes() : EMPTY;
        String contentType = null;
        Charset charset = StandardCharsets.UTF_8;
        if (body != null && body.contentType() != null) {
            String value = body.contentType().toString();
            int index = value.indexOf(';');
            contentType = (index == -1 ? value : value.substring(0, index)).trim();
            if (body.contentType().charset() != null) charset = body.contentType().charset();
        }
        boolean text = isText(contentType);
        return new HttpResult(response.code(),
                text ? new String(raw, charset) : null,
                raw, headerMap, contentType);
    }

    private static byte[] readAll(InputStream is) throws IOException {
        ByteArrayOutputStream baos = new ByteArrayOutputStream();
        byte[] buf = new byte[4096];
        int n;
        while ((n = is.read(buf)) != -1) baos.write(buf, 0, n);
        return baos.toByteArray();
    }

    private static boolean isText(String contentType) {
        if (contentType == null) return true;
        String ct = contentType.toLowerCase(Locale.ROOT);
        return ct.startsWith("text/")
                || ct.contains("json")
                || ct.contains("xml")
                || ct.contains("javascript")
                || ct.contains("x-www-form-urlencoded");
    }

    private static String urlEncode(String s) {
        try {
            return URLEncoder.encode(s, StandardCharsets.UTF_8.name());
        } catch (UnsupportedEncodingException e) {
            return s;
        }
    }
}
