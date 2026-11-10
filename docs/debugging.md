# 调试指南

三条独立的回路：调试 Lua、调试 JS、调试 luajvm 引擎。业务逻辑在 `app/src/main/assets`
（Lua + JS），引擎不在本仓库、以 Maven 制品引入，所以引擎改动的验证方式与业务代码不同。

免打包快速调试 Lua 见 README 的 [Aide Lua 调试指南](../README.md#aide-lua-调试指南)。

## 调试 Lua

### 免重装改脚本

Lua 不从 APK 里直接执行：首启时 `LuaApplication` 把 `assets/` 整体解包到 `filesDir`，入口是
`<filesDir>/main.lua`。之后只要 `main.lua` 还在、APK 没被重装（`lastUpdateTime` 未变），
就不再解包，所以覆盖 `filesDir` 下的 `.lua` 即时生效：

```powershell
adb push .\ui.lua /sdcard/ui.lua
adb shell run-as io.github.zhihulite.hydrogen cp /sdcard/ui.lua files/helpers/ui.lua
adb shell am force-stop io.github.zhihulite.hydrogen
```

`run-as` 只在 debuggable 构建上可用。重装 APK 会先清空整个目录再解包，推进去的改动全部消失。

### 语法检查与装机

改完先过一遍编译，比装到设备上再崩快得多（AGENTS.md 硬性规则 5）：

```powershell
.\gradlew.bat :app:precompileLuaAssets   # 编译全部 Lua，语法错误直接报出来
.\gradlew.bat :app:cleanLuaAssets        # 删掉就地生成的 .luac，构建产物不得提交
.\gradlew.bat :app:installDebug
```

Debug 使用 Android 默认调试签名，与 Release 同包名，没有 `applicationIdSuffix`。
两者不能并存。签名不同时无法覆盖安装，切换前请先备份数据，再卸载已安装的版本。

### 日志

`print` 无条件写 logcat（也进日志页），tag 是 `LuaJVM`，不看任何开关：

```powershell
adb logcat -s LuaJVM LuaApplication CrashHandler
```

`init_app.lua` 给 `print` 打了补丁：先调宿主注册的 `print`（即上面这条 logcat），再看设置页的
「调试模式」（`SharedDataKeys.DEBUG_MODE`）——开着才额外弹模态对话框（标题 Print）。
所以关掉调试模式只是不弹窗，logcat 照旧。判据是在每次调用时惰性读的，因为 `init_app` 跑在
`core/init` 与 Extensions 之前，那时配置模块还不存在。

### 报错怎么显形

宿主捕获到脚本错误后走 `LuaActivity.sendError(title, e)`：写日志页、写 logcat 的
`Log.e("LuaJVM", …)`（`LuaError` 带 `stack traceback:`），并调脚本的全局 `onError(title, message)`。
`init_app.lua` 里的 `onError` 把错误追加到
`/sdcard/Android/data/io.github.zhihulite.hydrogen/files/crash/<包名>.txt` 并弹对话框，
标题即出错位置（如 `Lua init error`、回调名）。除此之外：

- 入口脚本加载期出错且还没设置内容视图：整屏显示日志页，错误连栈直接显示在屏幕上。
- 未捕获的 Java 异常：崩溃日志落
  `/sdcard/Android/data/io.github.zhihulite.hydrogen/files/crash/crash-<时间戳>.log`，之后才弹系统崩溃框。

### 在设备上直接跑代码

设置里打开「允许加载代码」，页面工具栏菜单会多出「执行代码」，输入的内容经 `load` 直接执行，
相当于设备端 REPL。

## 调试 JS

### 注入的是合并产物

`helpers/luawebview_bridge.lua` 的 `getMergedModulesJS` 按固定清单从 `static/js` 逐个取出模块
源码，拼成一整段注入页面，清单顺序即依赖顺序（`loader` 必须排最后，它按页面类型 `runIf` 各
模块的 `init`）。想看真正注入的那份，把同文件里的 `local debug = false` 改 `true`，合并结果会
写成 `megred.js` 落到 cacheDir，路径打在日志里。

### chrome://inspect（首选）

`components/views/web_view_helper.lua` 无条件开了 `webContentsDebuggingEnabled = true`，不看构建
类型。USB 连上设备，桌面 Chrome 打开 `chrome://inspect`，Console / Network / Elements 全都有。

### eruda（手边没有电脑时）

设置页「启用内部WebView eruda调试」（配置键 `eruda`）映射成注入侧的 `debug` 配置项，
`loader.js` 在页面 idle 时加载 `static/js/libs/eruda.js` 并 `eruda.init()`，页面上出现悬浮按钮。
问答页与本地内容页在自己的设置表里硬写了 `debug = false`，这两页开不出来。

### 免重装换单个模块

模块从 `<filesDir>/static/js/<名字>.js` 读，覆盖该文件即换实现。两层缓存都是进程级
（`moduleCache` 按路径缓存、`mergedModulesJS` 在 require 时只算一次），换完必须
`am force-stop` 杀掉进程重进。

### 从页面回喊宿主

```js
HydrogenCore.api.toast('...')   // Lua 侧 tip(...)，弹 toast
HydrogenCore.api.log('...')     // Lua 侧 print，会弹模态对话框，只适合低频断点
```

高频输出别走这条通道，用 chrome://inspect 的 console。

## 调试 luajvm 引擎

### 引擎依赖

引擎源码位于同级的 `../luajvm`，制品坐标见 `gradle/libs.versions.toml`，解析仓库见 `settings.gradle`。
核对解析结果与版本的命令见 [发布流程](release.md)。
