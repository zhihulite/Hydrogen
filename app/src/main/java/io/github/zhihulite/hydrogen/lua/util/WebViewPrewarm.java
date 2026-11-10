package io.github.zhihulite.hydrogen.lua.util;

import android.app.Activity;
import android.content.Context;
import android.util.Log;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewOutcomeReceiver;
import androidx.webkit.WebViewStartUpConfig;
import androidx.webkit.WebViewStartUpResult;
import androidx.webkit.WebViewStartupException;

import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

/** 首帧之后异步预启动 WebView 的 Chromium provider，进程内只做一次。 */
public final class WebViewPrewarm {

    private static final String TAG = "LuajvmWebViewPrewarm";

    private static final AtomicBoolean PREWARM_STARTED = new AtomicBoolean(false);

    private WebViewPrewarm() {
    }

    /** 挂到 activity 的首帧之后触发一次预启动。可重复调用，实际工作只做一次。 */
    public static void scheduleAfterFirstFrame(Activity activity) {
        if (activity == null || PREWARM_STARTED.get()) return;
        View decor = activity.getWindow() != null ? activity.getWindow().getDecorView() : null;
        if (decor == null) return;
        Context appCtx = activity.getApplicationContext();
        // post 到下一帧
        decor.post(() -> prewarmNow(appCtx));
    }

    /** 立即预启动，不阻塞调用线程；失败只记日志。 */
    public static void prewarmNow(Context context) {
        if (context == null) return;
        if (!PREWARM_STARTED.compareAndSet(false, true)) return;
        try {
            start(context.getApplicationContext());
        } catch (Throwable t) {
            Log.i(TAG, "prewarm skipped: " + t);
        }
    }

    private static void start(@NonNull Context appCtx) {
        ExecutorService executor = Executors.newSingleThreadExecutor(r -> {
            var t = new Thread(r, "luajvm-webview-prewarm");
            t.setDaemon(true);
            return t;
        });
        long startNanos = System.nanoTime();
        try {
            WebViewStartUpConfig config = new WebViewStartUpConfig.Builder(executor).build();
            WebViewCompat.startUpWebView(appCtx, config, new WebViewOutcomeReceiver<>() {
                @Override
                public void onResult(@NonNull WebViewStartUpResult result) {
                    Log.i(TAG, String.format(Locale.ROOT, "provider ready in %.1fms",
                            (System.nanoTime() - startNanos) / 1e6));
                    executor.shutdown();
                }

                @Override
                public void onError(@NonNull WebViewStartupException error) {
                    Log.i(TAG, "provider start failed: " + error.getMessage());
                    executor.shutdown();
                }
            });
        } catch (RuntimeException e) {
            Log.i(TAG, "startUpWebView threw: " + e);
            executor.shutdown();
        }
    }
}
