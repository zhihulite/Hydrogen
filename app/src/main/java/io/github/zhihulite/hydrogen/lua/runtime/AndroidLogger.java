package io.github.zhihulite.hydrogen.lua.runtime;

import android.util.Log;

import org.luajvm.spi.Logger;

/** 引擎日志 SPI 的 logcat 实现。 */
public class AndroidLogger implements Logger {

    private static final String LOGCAT_TAG = "LuaJVM";

    @Override
    public void d(String tag, String msg) {
        Log.d(LOGCAT_TAG, prefixed(tag, msg));
    }

    @Override
    public void i(String tag, String msg) {
        Log.i(LOGCAT_TAG, prefixed(tag, msg));
    }

    @Override
    public void w(String tag, String msg, Throwable t) {
        if (t != null) {
            Log.w(LOGCAT_TAG, prefixed(tag, msg), t);
        } else {
            Log.w(LOGCAT_TAG, prefixed(tag, msg));
        }
    }

    @Override
    public void e(String tag, String msg, Throwable t) {
        if (t != null) {
            Log.e(LOGCAT_TAG, prefixed(tag, msg), t);
        } else {
            Log.e(LOGCAT_TAG, prefixed(tag, msg));
        }
    }

    private static String prefixed(String tag, String msg) {
        return "[" + tag + "] " + msg;
    }
}
