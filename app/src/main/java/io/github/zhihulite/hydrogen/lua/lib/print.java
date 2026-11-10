package io.github.zhihulite.hydrogen.lua.lib;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.core.Globals;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.vm.LuaCall;

/** 全局函数 {@code print(...)}：各实参按 Lua 语义转成文本后交给宿主输出。 */
public class print extends LuaFunction {
    private final LuaActivity mActivity;
    private final Globals mGlobals;

    public print(LuaActivity activity) {
        mActivity = activity;
        mGlobals = activity.getLuaState();
    }

    @Override
    public Varargs call(Varargs args) {
        LuaValue tostring = mGlobals.baselib.tostringFn();
        StringBuilder buf = new StringBuilder();
        for (int i = 1, n = args.narg(); i <= n; i++) {
            // 分隔符为 4 个空格
            if (i > 1) buf.append("    ");
            buf.append(LuaCall.invoke(tostring, args.arg(i)).arg1().toJavaString());
        }
        mActivity.sendMsg(buf.toString());
        return LuaValue.NONE;
    }
}
