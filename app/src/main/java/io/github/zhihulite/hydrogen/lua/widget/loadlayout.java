package io.github.zhihulite.hydrogen.lua.widget;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.core.Globals;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaThread;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;

/** 全局函数 {@code loadlayout(layout[, views[, env]])}：把布局表解析成 View。 */
public class loadlayout extends LuaFunction {
    private final LuaActivity mActivity;

    public loadlayout(LuaActivity activity) {
        mActivity = activity;
    }

    // 栈直调 1-3 参形态
    @Override
    public int callOnStack(LuaThread L, int func, int narg) {
        if (narg < 1 || narg > 3) return -1;
        var loader = new LuaLayout(mActivity);
        Globals g = mActivity.getLuaState();
        LuaValue result = switch (narg) {
            case 1 -> loader.load(L.stack[func + 1], g);
            case 2 -> loader.load(L.stack[func + 1], L.stack[func + 2].checktable());
            default -> loader.load(L.stack[func + 1], L.stack[func + 2].checktable(), L.stack[func + 3]);
        };
        L.stack[L.top] = result;
        L.top++;
        return 1;
    }

    @Override
    public Varargs call(Varargs args) {
        int n = args.narg();
        if (n < 1 || n > 3) {
            throw LuaErrors.errorObject("loadlayout: invalid arguments, expected 1-3, got " + n);
        }

        var loader = new LuaLayout(mActivity);
        return switch (n) {
            case 1 -> loader.load(args.arg1(), mActivity.getLuaState());
            case 2 -> loader.load(args.arg1(), args.arg(2).checktable());
            case 3 -> loader.load(args.arg1(), args.arg(2).checktable(), args.arg(3));
            default -> LuaValue.NIL;
        };
    }
}
