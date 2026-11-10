import org.luajvm.LuaStandard;
import org.luajvm.core.Globals;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;

/**
 * 用 luajvm（Lua 5.5.1 纯 Java 移植）执行纯逻辑断言脚本。
 * 用法: java -cp <luajvm-core.jar>:<classes> LuajvmTestRunner <script.lua>...
 * 断言失败（Lua assert 抛错）会以非零退出码结束。
 */
public final class LuajvmTestRunner {
    public static void main(String[] args) throws Exception {
        if (args.length == 0) {
            System.err.println("用法: LuajvmTestRunner <script.lua>...");
            System.exit(2);
        }
        int failed = 0;
        for (String path : args) {
            Globals globals = LuaStandard.standardGlobals();
            try {
                // 让测试脚本能 require assets 下的纯逻辑模块
                String assets = System.getProperty("hydrogen.assets", "app/src/main/assets").replace("\\", "/");
                globals.execute("package.path = [[" + assets + "/?.lua;]] .. package.path");
                globals.execute("Extensions = { Class = require('extensions.class') }");
                Varargs loaded = globals.loadfile(path);
                LuaValue chunk = loaded.arg1();
                if (chunk.isnil()) {
                    failed++;
                    String detail = loaded.narg() >= 2 ? loaded.arg(2).toString() : "语法错误";
                    System.err.println("FAIL " + path + " (语法): " + detail);
                    continue;
                }
                chunk.checkfunction().call(LuaValue.NONE);
                System.out.println("PASS " + path);
            } catch (LuaError le) {
                failed++;
                le.ensureSnapshot();
                System.err.println("FAIL " + path + " (运行): " + le.getMessage());
                if (le.hasSourceInfo && le.savedStack != null) {
                    for (Globals.DebugFrame frame : le.savedStack) {
                        System.err.println("    at " + frame);
                    }
                }
            } catch (Throwable t) {
                failed++;
                System.err.println("FAIL " + path + ": " + t);
                t.printStackTrace(System.err);
            } finally {
                globals.close();
            }
        }
        if (failed > 0) {
            System.err.println(failed + " 个测试脚本失败");
            System.exit(1);
        }
    }
}
