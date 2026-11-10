package io.github.zhihulite.hydrogen.lua.lib;

import io.github.zhihulite.hydrogen.lua.LuaActivity;
import io.github.zhihulite.hydrogen.lua.runtime.LuaScheduler;

import org.luajvm.bind.Coercion;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.vm.LuaCall;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledFuture;

/**
 * 全局函数 {@code task(func[, args..., callback])}：在 IO 线程执行 func，结果回到主线程交给 callback；
 * {@code task(ms, callback)} 延迟 ms 毫秒后在主线程调 callback。
*/
public class task extends LuaFunction {
    private final LuaActivity mActivity;
    private volatile boolean closed;
    private final Set<Future<?>> mFutures = Collections.newSetFromMap(new ConcurrentHashMap<>());

    public task(LuaActivity activity) {
        mActivity = activity;
        activity.regGc(this::gc);
    }

    @Override
    public Varargs call(Varargs args) {
        if (closed) return LuaValue.NIL;
        LuaValue func = args.arg1();
        int n = args.narg();
        LuaValue callback = n > 1 ? args.arg(n) : LuaValue.NIL;
        // 跳过 ms 与回调位
        int argCount = n - (callback.isfunction() ? 2 : 1);
        LuaValue[] as = new LuaValue[Math.max(argCount, 0)];
        for (int i = 0; i < as.length; i++) {
            as[i] = args.arg(i + 2);
        }
        // 清掉已结束的任务
        for (Future<?> f : new ArrayList<>(mFutures)) {
            if (f.isDone()) mFutures.remove(f);
        }
        Future<?> future;
        if (func.isnumber()) {
            long delayMs = func.tolong();
            future = LuaScheduler.getInstance().schedule(() ->
                    deliverResult(LuaValue.varargsOf(as), callback), delayMs);
        } else {
            future = LuaScheduler.getInstance().runOnIo(() -> {
                if (closed) return;
                Varargs result;
                try {
                    result = LuaCall.invoke(func, Varargs.of(as));
                } catch (Exception e) {
                    if (closed) return;
                    mActivity.sendError("task", e);
                    result = LuaValue.varargsOf(LuaValue.NIL, LuaValue.valueOf(e.toString()));
                }
                deliverResult(result, callback);
            });
        }
        mFutures.add(future);
        if (closed && mFutures.remove(future)) future.cancel(!(future instanceof ScheduledFuture));
        return Coercion.toLua(future);
    }

    private void deliverResult(Varargs result, LuaValue callback) {
        if (closed || !callback.isfunction()) return;
        LuaScheduler.getInstance().runOnMain(() -> {
            if (closed) return;
            try {
                LuaCall.invoke(callback, result);
            } catch (Exception e) {
                mActivity.sendError("task", e);
            }
        });
    }

    private void gc() {
        closed = true;
        for (Future<?> future : mFutures) {
            // 定时任务不做中断取消
            boolean mayInterrupt = !(future instanceof ScheduledFuture);
            future.cancel(mayInterrupt);
        }
        mFutures.clear();
    }
}
