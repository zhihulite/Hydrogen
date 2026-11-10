package io.github.zhihulite.hydrogen.lua.runtime;

import android.util.Log;

import org.luajvm.core.Globals.DebugFrame;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaThread;
import org.luajvm.core.LuaValue;
import org.luajvm.lib.DebugHook;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.Locale;
import java.util.Objects;

/**
 * Lua 侧的 logcat 出口与日志行格式化。
*/
public final class LuaLog {

    public static final String TAG = "LuaJVM";

    // SimpleDateFormat 非线程安全，按线程各持一份
    private static final ThreadLocal<SimpleDateFormat> FORMAT = ThreadLocal.withInitial(
            () -> new SimpleDateFormat("HH:mm:ss.SSS", Locale.getDefault()));

    private LuaLog() {
    }

    public static void i(String msg) {
        Log.i(TAG, msg);
    }

    public static void w(String msg) {
        Log.w(TAG, msg);
    }

    /** 无 throwable 的纯文本错误。 */
    public static void e(String msg) {
        Log.e(TAG, msg);
    }

    public static void e(String msg, Throwable t) {
        Log.e(TAG, msg, t);
    }

    /** 普通日志行（带时间戳前缀）。 */
    public static String formatLine(String msg) {
        return FORMAT.get().format(new Date()) + " " + msg;
    }

    /** 错误日志行（带时间戳前缀），LuaError 追加 traceback。 */
    public static String formatError(String tag, Throwable e) {
        return FORMAT.get().format(new Date()) + " " + errorBody(tag, e);
    }

    /** 错误文本（无时间戳）：{@code tag: 消息}，LuaError 追加 traceback。 */
    public static String errorBody(String tag, Throwable e) {
        String detail = e == null ? "" : Objects.requireNonNullElse(e.getMessage(), e.toString());
        String text = tag + ": " + detail;
        String tb = tracebackOf(e);
        if (!tb.isEmpty()) text = text + "\n" + tb;
        return text;
    }

    /** LuaError 的 Lua 风格 traceback；非 LuaError 或无快照时返回空串。 */
    public static String tracebackOf(Throwable e) {
        if (!(e instanceof LuaError le)) return "";
        le.ensureSnapshot();
        ArrayList<DebugFrame> frames = le.savedStack;
        if (frames == null || frames.isEmpty()) return "";
        LuaThread target = frames.get(0).thread;
        LuaValue tb = DebugHook.tracebackFromSnapshot(target, frames, LuaValue.NIL, 0);
        return tb.isstring() ? tb.toJavaString() : "";
    }
}
