package io.github.zhihulite.hydrogen.lua.proxy;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.bind.Coercion;
import org.luajvm.core.Globals;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.vm.LuaCall;

import java.lang.reflect.Array;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;

/**
 * {@code luajava.createProxy} 的纯接口代理（JDK Proxy）：接口方法直接分发给 Lua handler。
 * handler 可为 Lua 函数（所有方法分发到它）或 Lua 表（按方法名分发）。
*/
public final class LuaInterfaceProxy {

    private LuaInterfaceProxy() {
    }

    public static Object create(Class<?>[] ifaces, LuaValue handler, LuaActivity activity) {
        for (Class<?> iface : ifaces) {
            if (!iface.isInterface()) {
                throw LuaErrors.errorObject("not an interface: " + iface.getName());
            }
        }
        if (ifaces.length == 0) throw LuaErrors.errorObject("no interfaces");
        InvocationHandler h = new Handler(handler, activity);
        // 代理类的 ClassLoader 须能加载全部接口
        for (Class<?> iface : ifaces) {
            ClassLoader loader = iface.getClassLoader();
            if (canLoadAll(loader, ifaces))
                return Proxy.newProxyInstance(loader, ifaces, h);
        }
        ClassLoader host = activity != null
                ? activity.getClassLoader() : LuaInterfaceProxy.class.getClassLoader();
        if (canLoadAll(host, ifaces))
            return Proxy.newProxyInstance(host, ifaces, h);
        throw LuaErrors.errorObject("no class loader can resolve all proxy interfaces");
    }

    private static boolean canLoadAll(ClassLoader loader, Class<?>[] ifaces) {
        if (loader == null) return false;
        for (Class<?> iface : ifaces) {
            try {
                if (Class.forName(iface.getName(), false, loader) != iface) return false;
            } catch (ClassNotFoundException e) {
                return false;
            }
        }
        return true;
    }

    private record Handler(LuaValue luaObject, LuaActivity activity) implements InvocationHandler {

        /** 是否为 Object 的 equals/hashCode/toString。 */
        private static boolean isObjectMethod(Method method) {
            if (method.getDeclaringClass() != Object.class) return false;
            return switch (method.getName()) {
                case "equals", "hashCode", "toString" -> true;
                default -> false;
            };
        }

        /** Object 方法的默认实现。 */
        private static Object invokeObjectMethodDefault(Object proxy, Method method, Object[] args) {
            return switch (method.getName()) {
                case "equals" -> proxy == args[0];
                case "hashCode" -> System.identityHashCode(proxy);
                case "toString" -> proxy.getClass().getName() + "@"
                        + Integer.toHexString(System.identityHashCode(proxy));
                default -> throw LuaErrors.errorObject("unexpected Object method: " + method.getName());
            };
        }

        @Override
        public Object invoke(Object proxy, Method method, Object[] args) {
            String name = method.getName();

            // Object 方法：Lua 没定义就走默认实现
            if (isObjectMethod(method)) {
                if (luaObject.isfunction() || luaObject.get(name).isnil()) {
                    return invokeObjectMethodDefault(proxy, method, args);
                }
            }

            LuaValue func = luaObject.isfunction() ? luaObject : luaObject.get(name);
            if (func.isnil()) {
                return Coercion.toJava(LuaValue.NIL, method.getReturnType());
            }

            boolean isVarArgs = method.isVarArgs();
            Globals owner = LuaValue.ownerOf(func);
            if (owner == null) owner = LuaValue.ownerOf(luaObject);
            int fixedCount = args != null ? args.length : 0;
            LuaValue[] luaArgs;

            if (isVarArgs && fixedCount > 0) {
                Object varArg = args[fixedCount - 1];
                fixedCount--;
                int varArgCount = varArg != null ? Array.getLength(varArg) : 0;
                luaArgs = new LuaValue[fixedCount + varArgCount];
                for (int i = 0; i < fixedCount; i++) {
                    luaArgs[i] = Coercion.toLua(owner, args[i]);
                }
                for (int i = 0; i < varArgCount; i++) {
                    luaArgs[i + fixedCount] = Coercion.toLua(owner, Array.get(varArg, i));
                }
            } else {
                luaArgs = new LuaValue[fixedCount];
                for (int i = 0; i < fixedCount; i++) {
                    luaArgs[i] = Coercion.toLua(owner, args[i]);
                }
            }

            try {
                LuaValue result = LuaCall.invoke(func, Varargs.of(luaArgs)).arg1();
                Class<?> type = method.getReturnType();
                if (type == void.class) return null;
                Object converted = Coercion.toJava(result, type);
                return converted != null ? converted : zeroValueFor(type);
            } catch (Exception e) {
                // 异常回传宿主，返回类型零值
                Exception err = e instanceof LuaError le ? le
                        : LuaErrors.errorObject("LuaInterfaceProxy." + name + ": " + e, e);
                if (activity != null) activity.sendError("LuaInterfaceProxy." + name, err);
                return zeroValueFor(method.getReturnType());
            }
        }

        /** 基元返回类型的零值。 */
        private static Object zeroValueFor(Class<?> t) {
            if (!t.isPrimitive() || t == void.class) return null;
            return Coercion.toJava(LuaValue.NIL, t);
        }
    }
}
