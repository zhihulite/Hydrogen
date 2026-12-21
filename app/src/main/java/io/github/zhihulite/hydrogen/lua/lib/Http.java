package io.github.zhihulite.hydrogen.lua.lib;

import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;
import io.github.zhihulite.hydrogen.lua.runtime.LuaScheduler;

import org.luajvm.bind.Coercion;
import org.luajvm.bind.JavaCall;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.UnsupportedEncodingException;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 全局 {@code Http}：异步 HTTP，请求在 IO 线程执行，回调在主线程收到 {@link HttpResult}。
 * <pre>{@code Http.get(url, headers, function(result) print(result.code, result.text) end)}</pre>
 */
public final class Http {

    private static final int TIMEOUT_MS = 6000;

    private Http() {
    }

    public static void get(String url, Map<String, String> headers, LuaValue callback) {
        async("GET", url, headers, null, callback);
    }

    public static void head(String url, Map<String, String> headers, LuaValue callback) {
        async("HEAD", url, headers, null, callback);
    }

    /** body 为字符串时原样发送；为表时按 application/x-www-form-urlencoded 编码。 */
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
     * 请求体取值，须在调用线程完成：Lua 表转成表单，字符串取原始字节。
     */
    private static Object luaBody(LuaValue body) {
        if (body == null || body.isnil()) return null;
        if (body.type() == LuaValue.TSTRING) return Coercion.toJava(body, byte[].class);
        if (body.istable()) {
            Map<String, String> form = new LinkedHashMap<>();
            LuaValue key = LuaValue.NIL;
            while (true) {
                Varargs pair = body.next(key);
                key = pair.arg1();
                if (key.isnil()) return form;
                form.put(key.toJavaString(), pair.arg(2).toJavaString());
            }
        }
        return Coercion.toJava(body, Object.class);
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
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            conn.setDoInput(true);
            if (headers != null) {
                for (Map.Entry<String, String> e : headers.entrySet()) {
                    conn.setRequestProperty(e.getKey(), e.getValue());
                }
            }
            conn.setRequestMethod(method);
            byte[] post = body != null ? formatBody(body) : null;
            if (post != null && post.length > 0) {
                conn.setDoOutput(true);
                if (!hasContentType(headers)) {
                    conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");
                }
                conn.setRequestProperty("Content-Length", String.valueOf(post.length));
            }
            conn.connect();
            if (post != null && post.length > 0) try (OutputStream os = conn.getOutputStream()) {
                os.write(post);
            }
            return readResponse(conn);
        } catch (Exception e) {
            String msg = e.getMessage() != null ? e.getMessage() : e.toString();
            return new HttpResult(-1, msg, null, Collections.emptyMap(), null);
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static HttpResult readResponse(HttpURLConnection c) throws IOException {
        int code = c.getResponseCode();
        Map<String, List<String>> headers = c.getHeaderFields();
        byte[] raw;
        try (InputStream stream = code >= 400 ? c.getErrorStream() : c.getInputStream()) {
            raw = stream == null ? new byte[0] : readAll(stream);
        }
        List<String> types = headerValues(headers, "Content-Type");
        String contentType = null;
        if (types != null && !types.isEmpty()) {
            String s = types.get(0);
            int i = s.indexOf(';');
            contentType = (i == -1 ? s : s.substring(0, i)).trim();
        }
        boolean text = isText(contentType);
        return new HttpResult(code,
                text ? new String(raw, detectCharset(types)) : null,
                raw,
                headers, contentType);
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

    private static final Pattern PARAMETER = Pattern.compile(
            ";\\s*([^;=\\s]+)\\s*=\\s*(?:\"([^\"]*)\"|([^;\\s]+))");

    private static Charset detectCharset(List<String> contentTypes) {
        if (contentTypes != null) {
            for (String s : contentTypes) {
                Matcher parameter = PARAMETER.matcher(s);
                while (parameter.find()) {
                    if (!"charset".equalsIgnoreCase(parameter.group(1))) continue;
                    String quoted = parameter.group(2);
                    try {
                        return Charset.forName(quoted != null ? quoted : parameter.group(3));
                    } catch (IllegalArgumentException ignored) {
                    }
                }
            }
        }
        return StandardCharsets.UTF_8;
    }

    // 大小写无关取响应头
    private static List<String> headerValues(Map<String, List<String>> h, String name) {
        for (Map.Entry<String, List<String>> e : h.entrySet()) {
            if (name.equalsIgnoreCase(e.getKey())) return e.getValue();
        }
        return null;
    }

    /** Lua 表体按表单编码；显式 Content-Type 优先于该默认值。 */
    private static boolean hasContentType(Map<String, String> headers) {
        if (headers == null) return false;
        for (String key : headers.keySet()) {
            if (key != null && key.equalsIgnoreCase("Content-Type")) return true;
        }
        return false;
    }

    private static byte[] formatBody(Object b) throws IOException {
        if (b instanceof String s) return s.getBytes(StandardCharsets.UTF_8);
        if (b instanceof byte[] bytes) return bytes;
        if (b instanceof File file) {
            try (InputStream in = new FileInputStream(file)) {
                return readAll(in);
            }
        }
        if (b instanceof Map<?, ?> m) return formatMap(m).getBytes(StandardCharsets.UTF_8);
        return null;
    }

    // application/x-www-form-urlencoded 编码
    private static String formatMap(Map<?, ?> m) {
        if (m.isEmpty()) return "";
        StringBuilder sb = new StringBuilder();
        for (Map.Entry<?, ?> e : m.entrySet()) {
            sb.append(urlEncode(String.valueOf(e.getKey()))).append("=")
                    .append(urlEncode(String.valueOf(e.getValue()))).append("&");
        }
        sb.setLength(sb.length() - 1);
        return sb.toString();
    }

    private static String urlEncode(String s) {
        try {
            return URLEncoder.encode(s, StandardCharsets.UTF_8.name());
        } catch (UnsupportedEncodingException e) {
            return s;
        }
    }
}
