package io.github.zhihulite.hydrogen.lua.proxy;

import android.content.Context;

import com.android.dx.stock.ProxyBuilder;
import io.github.zhihulite.hydrogen.lua.LuaActivity;
import io.github.zhihulite.hydrogen.lua.util.LuaUtil;

import org.luajvm.bind.Coercion;
import org.luajvm.bind.JavaCall;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaTable;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;

import java.io.File;
import java.io.IOException;
import java.lang.reflect.Constructor;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.IdentityHashMap;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 基于 ProxyBuilder 的类方法重写。
*/
public class LuaClassProxy {

    private final Class<?> type;

    public LuaClassProxy(Class<?> type) {
        this.type = type;
    }

    static boolean canOverride(Method method) {
        int mod = method.getModifiers();
        if (Modifier.isFinal(mod) || Modifier.isStatic(mod) || Modifier.isPrivate(mod))
            return false;
        return !(method.getName().equals("finalize") && method.getParameterTypes().length == 0);
    }

    private static Object callSuper(Object obj, Method method, Set<String> proxyNames, Object... args) throws Throwable {
        if (canOverride(method) && isProxy(obj.getClass()))
            return ProxyBuilder.callSuper(obj, method, args);
        if (proxyNames != null && proxyNames.contains(method.getName())) {
            try {
                return ProxyBuilder.callSuper(obj, method, args);
            } catch (NoSuchMethodException ignored) {
            }
        }
        return method.invoke(obj, args);
    }

    private static boolean isProxy(Class<?> c) {
        return ProxyBuilder.isProxyClass(c);
    }

    /**
     * 在同名重载里按 Lua->Java 转换分数选最优；firstArgIndex 为第一个形参对应的实参下标（1 基）。
     */
    private static Method match(List<Method> candidates, int argCount, Varargs args, int firstArgIndex) {
        Method best = null;
        Method firstArity = null;
        int bestScore = Coercion.SCORE_UNCOERCIBLE;
        for (Method method : candidates) {
            var pts = method.getParameterTypes();
            if (pts.length != argCount) continue;
            if (firstArity == null) firstArity = method;
            int score = Coercion.scoreParams(pts, args, firstArgIndex);
            if (score < bestScore) {
                best = method;
                bestScore = score;
                if (score == 0) break;
            }
        }
        return best != null ? best : firstArity;
    }

    private static Varargs invoke(Object target, Method method, Set<String> proxyNames, Varargs a, int off, int n) {
        Object[] ja = new Object[n];
        var pts = method.getParameterTypes();
        for (int i = 0; i < n; i++)
            ja[i] = Coercion.toJava(a.arg(i + off), i < pts.length ? pts[i] : Object.class);
        try {
            return Coercion.toLua(LuaClassProxy.callSuper(target, method, proxyNames, ja));
        } catch (VirtualMachineError e) {
            // 虚拟机错误原样上抛
            throw e;
        } catch (Throwable e) {
            throw LuaErrors.errorObject(String.valueOf(e), e);
        }
    }

    public Object create(LuaActivity activity, Varargs args) {
        File dexCache = new File(activity.getCodeCacheDir(), "lua_proxy");
        dexCache.mkdirs();
        LuaValue handlers = args.arg1();
        int n = args.narg() - 1;
        Set<String> names = keys(handlers);
        // 校验方法名可覆写
        validateHandlerNames(names);
        try {
            ProxyBuilder<?> b = ProxyBuilder.forClass(type)
                    .dexCache(dexCache)
                    .handler(new LuaHandler(handlers, activity));
            if (n > 0) {
                Constructor<?> ctor = matchConstructor(args, n);
                if (ctor == null) throw LuaErrors.errorObject("no suitable constructor for: " + type.getName());
                Class<?>[] parameterTypes = ctor.getParameterTypes();
                Object[] ctorArgs = new Object[n];
                for (int i = 0; i < n; i++) {
                    ctorArgs[i] = Coercion.toJava(args.arg(i + 2), parameterTypes[i]);
                }
                b.constructorArgTypes(parameterTypes).constructorArgValues(ctorArgs);
            } else {
                if (hasConstructor(Context.class)) {
                    b.constructorArgTypes(Context.class).constructorArgValues(activity);
                } else if (!hasConstructor()) {
                    throw LuaErrors.errorObject("no suitable constructor for: " + type.getName());
                }
            }
            return b.build();
        } catch (IOException e) {
            throw LuaErrors.errorObject(e);
        } finally {
            try {
                LuaUtil.rmDir(dexCache);
            } catch (Exception ignored) {
            }
        }
    }

    private boolean hasConstructor(Class<?>... paramTypes) {
        try {
            type.getConstructor(paramTypes);
            return true;
        } catch (NoSuchMethodException e) {
            return false;
        }
    }

    /** 按转换分数选择构造器。 */
    private Constructor<?> matchConstructor(Varargs args, int n) {
        Constructor<?> best = null;
        int bestScore = Coercion.SCORE_UNCOERCIBLE;
        Constructor<?>[] constructors = type.getConstructors();
        if (constructors.length == 0) constructors = type.getDeclaredConstructors();
        for (Constructor<?> ctor : constructors) {
            Class<?>[] parameterTypes = ctor.getParameterTypes();
            if (ctor.isVarArgs() || parameterTypes.length != n) continue;
            int score = Coercion.scoreParams(parameterTypes, args, 2);
            if (score < bestScore) {
                best = ctor;
                bestScore = score;
                if (score == 0) break;
            }
        }
        return best;
    }

    private void validateHandlerNames(Set<String> names) {
        for (Class<?> c = type; c != null && c != Object.class; c = c.getSuperclass())
            validate(c.getDeclaredMethods(), names);
        for (Class<?> i : allInterfaces()) validate(i.getDeclaredMethods(), names);
    }

    private void validate(Method[] methods, Set<String> names) {
        for (Method method : methods)
            if (names.contains(method.getName()) && !canOverride(method))
                throw LuaErrors.errorObject("cannot override: " + method);
    }

    private static Set<String> keys(LuaValue t) {
        Set<String> s = new HashSet<>();
        if (!t.istable()) return s;
        LuaValue k = LuaValue.NIL;
        while (true) {
            Varargs n = t.next(k);
            if (n.isnil(1)) break;
            s.add(n.arg1().toJavaString());
            k = n.arg1();
        }
        return s;
    }

    private Set<Class<?>> allInterfaces() {
        Set<Class<?>> s = new HashSet<>();
        for (Class<?> c = type; c != null && c != Object.class; c = c.getSuperclass())
            for (Class<?> i : c.getInterfaces()) addAll(s, i);
        return s;
    }

    private void addAll(Set<Class<?>> s, Class<?> i) {
        if (!s.add(i)) return;
        for (Class<?> p : i.getInterfaces()) addAll(s, p);
    }

    public static class LuaHandler implements InvocationHandler {
        private final LuaValue handler;
        private final Map<Object, LuaValue> superTableCache = new IdentityHashMap<>();
        private final Set<String> proxyNames;
        private final LuaActivity mActivity;

        public LuaHandler(LuaValue handler, LuaActivity activity) {
            this.handler = handler;
            this.proxyNames = keys(handler);
            this.mActivity = activity;
        }

        /**
         * Lua 未给实现时的返回值：基元类型给精确装箱的零值，引用类型给 null。
         */
        private static Object zeroValueFor(Class<?> t) {
            if (!t.isPrimitive() || t == void.class) return null;
            return Coercion.toJava(LuaValue.NIL, t);
        }

        @Override
        public Object invoke(Object target, Method method, Object[] args) throws Throwable {
            String name = method.getName();
            Class<?> ret = method.getReturnType();
            LuaValue fn = handler.isfunction() ? handler : handler.get(name);
            // handler 缺失时经代理的父类桥调用原方法，抽象方法返回零值。
            if (fn.isnil()) {
                if (Modifier.isAbstract(method.getModifiers())) return zeroValueFor(ret);
                try {
                    return ProxyBuilder.callSuper(target, method, args);
                } catch (AbstractMethodError | NoSuchMethodException e) {
                    return zeroValueFor(ret);
                }
            }
            // super 表固定占第 0 个参数
            Object[] callArgs = new Object[(args != null ? args.length : 0) + 1];
            callArgs[0] = superTable(target);
            if (args != null) System.arraycopy(args, 0, callArgs, 1, args.length);
            try {
                if (ret == void.class) {
                    JavaCall.callLua(fn, callArgs);
                    return null;
                }

                LuaValue r = JavaCall.callLua(fn, callArgs);
                // 无结果时为 nil
                if (r.isnil()) return zeroValueFor(ret);
                if (ret.isPrimitive()) {
                    // 基元返回值须转成精确装箱类型
                    Object boxed = Coercion.toJava(r, ret);
                    if (boxed == null)
                        throw LuaErrors.errorObject("override " + name + " 返回值无法转为 "
                                + ret.getName() + "（实为 " + r.typeName() + "）");
                    return boxed;
                }
                if (r.getClass() != ret) {
                    if (ret.isInstance(r)) return r;
                    return Coercion.toJava(r, ret);
                }
                return r;
            } catch (Exception e) {
                // 异常回传宿主，返回类型零值
                mActivity.sendError("LuaClassProxy." + name, e);
                return zeroValueFor(ret);
            }
        }

        private synchronized LuaValue superTable(Object target) {
            LuaValue cached = superTableCache.get(target);
            if (cached != null) return cached;
            Class<?> base = target.getClass();
            if (isProxy(base)) base = base.getSuperclass();
            LuaValue table = buildSuper(target, base);
            superTableCache.put(target, table);
            return table;
        }

        private static void addSuperMethods(Map<String, List<Method>> groups, Method[] methods) {
            for (Method method : methods) {
                int modifiers = method.getModifiers();
                if (Modifier.isStatic(modifiers) || Modifier.isPrivate(modifiers) || method.isBridge())
                    continue;
                List<Method> overloads = groups.computeIfAbsent(method.getName(), ignored -> new ArrayList<>());
                boolean overridden = false;
                for (Method existing : overloads) {
                    if (Arrays.equals(existing.getParameterTypes(), method.getParameterTypes())) {
                        overridden = true;
                        break;
                    }
                }
                if (!overridden) overloads.add(method);
            }
        }

        private LuaValue buildSuper(Object target, Class<?> sc) {
            Map<String, List<Method>> methodsByName = new HashMap<>();
            for (Class<?> parent = sc; parent != null; parent = parent.getSuperclass()) {
                addSuperMethods(methodsByName, parent.getDeclaredMethods());
            }
            addSuperMethods(methodsByName, sc.getMethods());
            LuaValue t = new LuaTable();
            LuaValue mt = new LuaTable();
            mt.set("__index", new Index(target, methodsByName, proxyNames));
            mt.set("__call", new Dispatch(target, methodsByName, proxyNames));
            t.setmetatable(mt);
            return t;
        }
    }

    private static final class Index extends LuaFunction {
        private final Object target;
        private final Map<String, List<Method>> methodsByName;
        private final Set<String> proxyNames;

        Index(Object target, Map<String, List<Method>> methodsByName, Set<String> proxyNames) {
            this.target = target;
            this.methodsByName = methodsByName;
            this.proxyNames = proxyNames;
        }

        @Override
        public Varargs call(Varargs a) {
            List<Method> candidates = methodsByName.get(a.arg(2).toJavaString());
            return candidates != null && !candidates.isEmpty() ? new SuperMethodFn(target, candidates, proxyNames) : LuaValue.NIL;
        }
    }

    private static final class Dispatch extends LuaFunction {
        private final Object target;
        private final Map<String, List<Method>> methodsByName;
        private final Set<String> proxyNames;

        Dispatch(Object target, Map<String, List<Method>> methodsByName, Set<String> proxyNames) {
            this.target = target;
            this.methodsByName = methodsByName;
            this.proxyNames = proxyNames;
        }

        @Override
        public Varargs call(Varargs a) {
            int n = a.narg();
            if (n < 2) throw LuaErrors.errorObject("super() needs method name");
            List<Method> candidates = methodsByName.get(a.checkJavaString(2));
            if (candidates == null) throw LuaErrors.errorObject("no super method");
            Method method = match(candidates, n - 2, a, 3);
            if (method == null) throw LuaErrors.errorObject("no overload");
            return LuaClassProxy.invoke(target, method, proxyNames, a, 3, n - 2);
        }
    }

    private static final class SuperMethodFn extends LuaFunction {
        private final Object target;
        private final List<Method> candidates;
        private final Set<String> proxyNames;

        SuperMethodFn(Object target, List<Method> candidates, Set<String> proxyNames) {
            this.target = target;
            this.candidates = candidates;
            this.proxyNames = proxyNames;
        }

        @Override
        public Varargs call(Varargs a) {
            if (candidates.size() == 1)
                return LuaClassProxy.invoke(target, candidates.get(0), proxyNames, a, 1, a.narg());
            Method method = match(candidates, a.narg(), a, 1);
            return method != null ? LuaClassProxy.invoke(target, method, proxyNames, a, 1, a.narg()) : LuaValue.NIL;
        }
    }
}
