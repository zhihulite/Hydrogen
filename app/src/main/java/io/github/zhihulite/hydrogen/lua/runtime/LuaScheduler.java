package io.github.zhihulite.hydrogen.lua.runtime;

import android.os.Handler;
import android.os.Looper;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.TimeUnit;

/**
 * 进程级调度器：IO 线程池、定时器、主线程投递。
*/
public final class LuaScheduler {

    private final ExecutorService mIoPool;
    private final ScheduledExecutorService mTimerPool;
    private final Handler mMainHandler = new Handler(Looper.getMainLooper());

    private LuaScheduler() {
        mIoPool = Executors.newFixedThreadPool(Math.max(2, Runtime.getRuntime().availableProcessors()),
                daemonFactory("LuaIO"));
        mTimerPool = Executors.newSingleThreadScheduledExecutor(daemonFactory("LuaTimer"));
    }

    private static ThreadFactory daemonFactory(String name) {
        return r -> {
            Thread t = new Thread(r, name);
            t.setDaemon(true);
            return t;
        };
    }

    private static final class Holder {
        static final LuaScheduler INSTANCE = new LuaScheduler();
    }

    public static LuaScheduler getInstance() {
        return Holder.INSTANCE;
    }

    /** 在 IO 线程执行任务，异常只记日志。 */
    public Future<?> runOnIo(Runnable task) {
        return mIoPool.submit(() -> {
            try {
                task.run();
            } catch (Exception e) {
                LuaLog.e("LuaScheduler.IO", e);
            }
        });
    }

    /** 在 IO 线程执行 background，完成后在主线程回调（抛错时回调收到 null）。 */
    public <T> Future<?> runOnIo(Producer<T> background, Consumer<T> callback) {
        return mIoPool.submit(() -> {
            T result;
            try {
                result = background.produce();
            } catch (Exception e) {
                LuaLog.e("LuaScheduler.IO", e);
                result = null;
            }
            T value = result;
            mMainHandler.post(() -> callback.accept(value));
        });
    }

    /** 延迟 delayMs 毫秒后在 timer 线程执行一次。 */
    public ScheduledFuture<?> schedule(Runnable task, long delayMs) {
        return mTimerPool.schedule(wrapSafe(task), delayMs, TimeUnit.MILLISECONDS);
    }

    /** 在主线程执行；已在主线程时直接跑。 */
    public void runOnMain(Runnable task) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            task.run();
        } else {
            mMainHandler.post(task);
        }
    }

    private static Runnable wrapSafe(Runnable task) {
        return () -> {
            try {
                task.run();
            } catch (Exception e) {
                LuaLog.e("LuaScheduler", e);
            }
        };
    }

    @FunctionalInterface
    public interface Producer<T> {
        T produce() throws Exception;
    }

    @FunctionalInterface
    public interface Consumer<T> {
        void accept(T value);
    }
}
