package io.github.zhihulite.hydrogen.lua;

import io.github.zhihulite.hydrogen.lua.proxy.LuaClassProxy;
import io.github.zhihulite.hydrogen.lua.proxy.LuaInterfaceProxy;

import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.spi.LuaJavaContext;

/**
 * luajvm 的 LuaJavaContext SPI 实现，让 {@code luajava.createProxy} / {@code luajava.override}
 * 在 Android 上可用。由 {@link LuaActivity} 初始化 Lua 状态时经
 * {@code JavaLib.setLuaContext} 装到引擎上，每个 Activity 一份。
 *
 * <ul>
 *   <li>{@link #createProxy}：纯接口代理（JDK Proxy）</li>
 *   <li>{@link #override}：抽象类/类方法重写（dexmaker 生成 dex 代理类）</li>
 * </ul>
*/
public class AndroidLuaJavaContext implements LuaJavaContext {

    private final LuaActivity mActivity;

    public AndroidLuaJavaContext(LuaActivity activity) {
        mActivity = activity;
    }

    @Override
    public ClassLoader getClassLoader() {
        return mActivity.getClassLoader();
    }

    @Override
    public Object getApplication() {
        return mActivity.getApplication();
    }

    /**
     * 对应 Lua: {@code luajava.createProxy(Iface1, Iface2, ..., methodsTable)}。
     */
    @Override
    public Object createProxy(Class<?>[] ifaces, LuaValue handler) {
        return LuaInterfaceProxy.create(ifaces, handler, mActivity);
    }

    /**
     * 对应 Lua: {@code luajava.override(AbstractClass, methodsTable, ctorArgs...)}。
     *
     * @param clazz 要重写的类（通常为抽象类或具体类）
     * @param args  首项为方法表，其余项为目标类构造参数
     */
    @Override
    public Object override(Class<?> clazz, Varargs args) {
        return new LuaClassProxy(clazz).create(mActivity, args);
    }
}
