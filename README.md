# Hydrogen

> ⚠️ **项目维护延缓**  
>
> 由于[相关原因](https://github.com/zhihulite/Hydrogen/issues/159)，Hydrogen 项目维护已延缓。  
>
> 推荐使用同类优秀项目：[Zhihu++](https://github.com/zly2006/zhihu-plus-plus)

**注意**：请勿在 Gitee 反馈问题或提交 PR，请前往 GitHub 提交。Gitee 仓库仅用于代码同步。

**版本**：版本号在 `app/build.gradle` 中手写（`versionCode` / `versionName`），发布前手动修改。

[![License](https://img.shields.io/github/license/zhihulite/Hydrogen)](LICENSE)
[![Gitee 仓库](https://img.shields.io/badge/Gitee-仓库-C71D23?logo=gitee)](https://gitee.com/huajicloud/Hydrogen)
[![Github 仓库](https://img.shields.io/badge/Github-仓库-0969DA?logo=github)](https://github.com/zhihulite/Hydrogen)

## 目录

- [项目介绍](#项目介绍)
- [更新与反馈说明](#更新与反馈说明)
- [历史版本存档](#历史版本存档)
- [特别致谢](#特别致谢)
- [打包说明](#打包说明)
- [Aide Lua 调试指南](#aide-lua-调试指南)
- [贡献指南](#贡献指南)
  - [架构概览](#架构概览)
  - [目录与分层](#目录与分层)
  - [启动顺序与全局命名空间](#启动顺序与全局命名空间)
  - [核心设计](#核心设计)
  - [生命周期安全机制](#生命周期安全机制)
  - [快速上手](#快速上手)

## 项目介绍

Hydrogen 是一个基于 [LuaJVM](https://github.com/zhihulite/luajvm) 开发的项目。页面与业务逻辑全部用 Lua 编写，运行在自研 luajvm 引擎（Lua 5.5.1 语义 + luajava Java 桥）上；原生层只保留少量自定义 View 与宿主 Activity。

> **Aide Lua 调试提示**：
> 你可以使用 [Aide Lua](https://gitee.com/AideLua/AideLua) 实现免打包快速调试 Lua 代码。
> **但在开始调试前，请务必阅读下方的 [配置指南](#aide-lua-调试指南)**，否则因环境配置缺失将导致运行失败。
> **不建议使用 Aide Lua 进行打包**。请务必通过 Gradle 打包 APK，详见下方 **[打包说明](#打包说明)**。

## 更新与反馈说明

- **更新策略**：默认情况下，仅在必要时才会推送版本更新。
- **反馈要求**：反馈问题时，请务必使用最新版本进行测试。
- **最新构建下载**：你可以从 [GitHub Actions](https://github.com/zhihulite/Hydrogen/actions) 获取最新的自动构建版本。

## 历史版本存档

- **Hydrogen Final 7 (2022 最终版)**：[查看源码存档](https://github.com/zhihulite/Hydrogen/releases/tag/archive-final7-original)

  > 此为 2022 年发布的 Final 7 原始代码存档，已停止维护。仅用于代码回溯与历史参考。

## 特别致谢

- [ZL114514](https://github.com/ZL114514)：目前负责仓库的维护工作
- [People 11](https://GitHub.com/People-11)：使用 Gemini 进行了不少修缮
- [orz12](https://gitee.com/orz12)：早期重新设计了部分布局
- [1582421598](https://github.com/1582421598)：提交 PR 修复 bug
- [NullCola](https://t.me/NullCola)：绘制矢量 Hydrogen 图标

## 打包说明

请在仓库根目录用 Gradle 指定 `app` 模块打包。

应用 ID 为 `io.github.zhihulite.hydrogen`。换包后可以与旧版并存，登录状态、设置和本地记录不会自动迁移。请在卸载旧版前备份需要保留的内容。

- `:app:assembleDebug` 使用 Android 默认调试签名，与 Release 同包名。签名不同时无法覆盖安装。
- `:app:assembleRelease` 默认打包 Lua 字节码。未配置签名时生成未签名 APK，安装或分发前必须签名。

本地私有签名和 GitHub Actions Secrets 配置见[发布流程](docs/release.md#release-签名)。

### Aide Lua 调试指南

> **调试前必读**：如果不按以下步骤操作，Aide Lua 将无法快速调试 Hydrogen。

如果你使用 **Aide Lua** 进行代码调试，请严格遵守以下操作流程：

1. **预安装正式版**：
   首先通过 Gradle 打包并安装已签名的正式版 Hydrogen APK 到设备上（确保授权存储权限）。

2. **修改 Aide Lua 设置**：
   打开 Aide Lua，点击右上角的 **设置** 图标，找到并 **关闭** “比较完整的运行” 选项。
   *(注：开启此选项会导致调试所需时间增加)*

3. **开始调试**：
   完成上述两步后，即可在 Aide Lua 中加载项目进行调试。

## 贡献指南

### 架构概览

Hydrogen 采用分层架构：Lua（Lua 5.5.1）承载页面、状态与业务逻辑，经 luajava 桥调用 Android 原生能力；Java 侧是引擎宿主层（`lua` 包）、宿主 Activity、自定义 View 与少量桥接 API。列表由原生 RecyclerView / ViewPager2 承载，混合内容由 WebView + JS 桥渲染。

#### 技术栈

- 语言：Lua 5.5.1 + Java（仅桥接层与自定义 View）
- UI：Material Components Android 定制版（M3 Expressive），Lua 表描述布局，`loadlayout` 转原生 View
- 网络：HTTP + Cookie + ZSE96 签名
- 混合渲染：原生列表 + WebView（注入 JS 桥）
- OOP：`Extensions.Class` 单继承，支持 mixin、`chainUp` / `final` / `abstract`

### 目录与分层

所有业务代码位于 `app/src/main/assets`。下表为当前各目录的 Lua 文件数与职责：

| 目录 | 文件数 | 职责 |
| --- | --- | --- |
| `core/` | 9 | 启动总装、Scope、Store、路由、主题、常量、文字样式、数据管线、应用信息 |
| `models/` | 27 | 数据层：`BaseModel` + `PageToolModel` / `PageModel` 两条主线，各业务 Model 与 `AnswerPageStore` |
| `pages/` | 43 | Activity / Fragment 页面容器与基类，页面拆分为多个 `*_actions.lua` 混入 |
| `components/` | 19 | 可复用视图组件：分页引擎 `PageTool`、骨架屏、Header/Footer 助手、适配器、弹窗、Span、WebViewHelper |
| `layout/` | 107 | Lua 表布局，按 `Layouts.<目录>.<文件>` 惰性加载 |
| `helpers/` | 13 | UI/布局/图片/主题资源/Material 组件/JS 桥/截图/知乎解析等工具 |
| `services/` | 10 | 网络（ZSE96、请求头、图片上传）、缓存、下载、权限 |
| `extensions/` | 7 | 配置、账号、文件、加密、OOP、标准库扩展 |

原生 Java 层（`app/src/main/java/io/github/zhihulite/hydrogen`）分三块。引擎宿主层 `lua/`：`LuaActivity` 创建 Lua 状态、注册 `print` / `loadlayout` / `loadmenu` / `task` / `json` / `Http`、转发生命周期并在销毁时关闭状态，`LuaApplication` 解包 assets 并承载共享数据，另有 `LuaFragment`、`Welcome` 与 `widget/`、`proxy/`、`runtime/`、`util/`；Lua 只经全局 `activity` 访问宿主。宿主 Activity：`LuaActivity`、`MainActivity`、`WelcomeActivity`。其余是自定义 View（`FixedChipGroup`、`SafeLinearLayoutManager`、`CustomSwipeRefresh`、`CustomViewPager` 等）、历史管理与主题取色（`ThemeColors`）、Glide 模块。引擎本体是 luajvm 的 `luajvm-core-android` 制品，不含宿主层。

> **零调用代码不删除**：Java 侧没有显式调用者的方法或类可能正被 Lua 经 luajava 桥接调用（Lua 属性访问映射为 `getXxx` / `isXxx`），不得按“未被引用”清理。标注 `@SuppressWarnings("unused")` 的即为此类桥接 API。Release 启用 R8（`minifyEnabled true`）但 `proguard-rules.pro` 用 `-dontshrink -dontoptimize -dontobfuscate -keep class **` 保留全部类，只抹除调试元数据——Lua 字符串里的类引用（如 WebView 升级用的 `com.norman.webviewup`、Glide、PhotoView、ZXing）不在 Java 调用图内，一旦 shrink 会被误删。打包只按固定规则排除确定用不到的文件（Release 排除 Lua 源码、保留字节码，Debug 反之）。

### 启动顺序与全局命名空间

`init_app.lua`（入口脚本的幂等环境初始化）→ `core/init.lua`，后者依次完成：

1. `exportAll` 把 `extensions/` `helpers/` `services/` 各 `init.lua` 返回的模块表按 snake_case → PascalCase 挂到 `_G.Extensions` / `_G.Helpers` / `_G.Services`（`ui` 特例为 `Helpers.UI`）。新模块只需在自己的 `init.lua` 加一行注册。
2. 初始化 `Services.Permission`，并用 `Constants.defaults` 初始化 `Extensions.Config`（必须早于读配置的 `AppTheme`）。
3. 注册全局短名：`NetWork`、`HistoryService`、`json`、`Constants`、`AppTheme`、`AppInfo`、`Layouts`、`PageState`、`tip`、`dp2px`、`sp2px`、`px2sp`、`px2dp`、`fromHtml`、`htmlToText`。
4. `require("core.app_text_style")` 建立 `_G.Screen`（实时读 displayMetrics）、`_G.Fonts`、`_G.AppTextStyle`、`_G.AppCardStyle`、`_G.AppSpacing`。
5. 从 `services.api.headers` 取 `DEVICE_ID`，定义 `buildHeaders()` 重建 `_G.Headers`（登录态变化后换凭证）。
6. 注册 `_G.Router` / `_G.Routes`，并由 `pages/init.lua` 把页面注册进路由表。

`main.lua` 在 `init_app` 之后按协议签署状态分发到欢迎页或主页。

### 核心设计

#### Extensions.Class（OOP 基座）

`extensions/class.lua` 提供轻量单继承：

- `Extensions.Class(super, defaultArgs)` 创建类，`MyClass(...)` 等价于 `MyClass:new(...)`。
- `chainUp("method")`：实例访问该方法时按“子类 → 父类”顺序执行各级实现。标记随继承传递，子类无需重复声明。`BasePage:chainUp("onDestroy")`、`BaseModel:chainUp("destroy")` 即靠它实现销毁链自动串联。
- `final(...)` / `final_class()`：子类覆盖时在赋值阶段直接抛错。`BasePage` 锁定了 `build / isAlive / runIfAlive / ui / later / setupEdgeToEdge / addEdgeToEdgeView`。
- `abstract(...)`：实例化时校验整条继承链是否实现，否则报错（`BasePage` 的 `initLayout` 为抽象方法）。
- `mixin(...)`、`static(name, value)`、`add(name, func)` 提供组合扩展。

#### Scope（生命周期容器）

`core/scope.lua` 是所有异步安全的基础。`Scope()` 维护 `cancels` 与 `isDisposed`：

- `runIfAlive(callback)`：返回一个包装函数，销毁后静默丢弃结果。
- `defer(delay, callback)`：经 `Helpers.UI.runDelayed` 延迟执行，登记取消句柄，销毁时跳过。
- `add(cancel)`：登记清理函数；**销毁后再登记会立即执行**，保证晚注册的清理器也能生效。
- `dispose()`：幂等，置 `isDisposed` 并执行全部取消函数。
- `net(callback)`、`isAlive()`：网络回调包装与存活查询。

`BasePage` 与 `BaseModel` 各自持有一个 Scope；页面内统一通过 `self:ui` / `self:later` / `self:runIfAlive` 使用，不直接操作 Scope。

#### Store（状态容器）

`core/store.lua` 是单一状态源，持 `{loading, error, data, items}`：

- `get(key)` / `set(patch)`：逐键比较，仅值变化才写入并派发同名事件。
- `mutateItems(op, newItems, index)`：就地操作 `items`（`reset` / `append` / `remove`），统一派发 `itemsChanged`。
- `observe(key, handler, scope)`：订阅；传入 `scope` 时随其销毁自动退订。
- `destroy()` / `isAlive()`。

`BaseModel` 在构造时创建 Store，`fetch` / `post` / `PageToolModel` / `PageModel` 把加载状态与列表数据写入其中。

#### BasePage / BaseFragment / BaseActivity

`BasePage` 是所有页面根基类，构造出 `views` / `root_view` / `scope` / `edgeToEdgeViews`，提供：

- `ui(callback)` / `later(delay, callback)` / `runIfAlive(callback)`——基于 Scope 的主线程与延迟安全入口。
- `setupEdgeToEdge(options)` / `addEdgeToEdgeView(...)`——EdgeToEdge 适配，销毁时统一移除并 `luajava.clear`。
- `addBackPressedCallback(options)` / `removeAllBackPressedCallbacks()`——返回键回调以页面自身或 Fragment 为 LifecycleOwner。
- `build()`——`xpcall` 包裹 `initLayout` + `initViews`，禁止重复设置 `root_view`。

`BasePage → {BaseFragment, BaseActivity} → 各页面类`。`BaseFragment` 用 `luajava.createProxy(LuaFragment$Creator, ...)` 把 Android 生命周期代理到自身，`onCreateView` 调 `self:build()`；`BaseActivity` 用 `setContentView/start` 驱动 `build`。三者都对 `onDestroy` 做了 `chainUp`，所以子类只要实现自己的 `onDestroy`，父类链会自动执行 `BasePage:onDestroy` 完成 scope 回收、视图清理。

#### Model 体系

`models/base/` 定义三类基类：

- **BaseModel**：纯数据层，统一请求头、响应码校验、JSON 解码与 loading / data / error 写入。`fetch` / `post` / `put` / `delete` 内部用 `runIfAlive` 包装回调；`addListener(event, listener)` 仅登记，不做包装。子类实现 `load(params, callback)`。
- **PageToolModel**：主流列表 Model，持有 `components/views/page_tool.lua` 的 `PageTool` 实例。子类实现 `getInitialUrl` / `parseItem` / `createAdapter`，可选实现 `getInitialUrls` / `getTabConfigs` / `getRequestHeaders`；页面侧调用 `setupSingle(recyclerView, swipeRefresh)` 或 `setupTabs(viewPager, tabLayout, defaultTab)`。
- **PageModel**：轻量静态分页（feed 页使用），不依赖 `PageTool`。

业务 Model 按领域放在 `collection/` `content/` `feed/` `search/` `topic/` `user/`。`models/content/answer_page_store.lua`（`AnswerPageStore`）是回答左右翻页浏览的独立状态仓库，管理每页 id、加载态、数据、卡片高度与 WebViewHelper，与分页体系并列。

#### PageTool（分页引擎）

`components/views/page_tool.lua` 是通用分页控制器：

- **状态机**：每页维护 `{prevUrl, nextUrl, isEnd, canLoad, isFirstLoad, ...}`，优先用响应的 `paging.next/previous`（经 `NetWork.normalizeZhihuUrl`），无分页 URL 时回退初始 URL。
- **上拉加载**：RecyclerView 滚动到底部前 5 项触发下一页；`allowLoadPrev` 支持双向分页（评论用）。
- **下拉刷新**：`Helpers.UI.setupSwipeRefresh` 把刷新手势接到 `refresh(key)`，清数据并重置状态。
- **多 Tab**：`LuaPagerAdapter` 管理页面，`prePageCreator` 可插入不参与加载的前置页；Tab 切换/重选分别触发首载与刷新，带 1050ms 节流。
- **首屏状态**：加载时调 `ListSkeleton:show()`，完成后 `:finish(count, message)` 切换骨架 / 空态 / 错误态。

#### ListSkeleton 与 RecyclerViewHelper（ConcatAdapter 协作）

两者都基于 `ConcatAdapter`，配合保证“带 Header 的页面仍能正确显示首屏状态”：

- `components/views/list_skeleton.lua`：`attach(rv, adapter, retry, ...)` 在内容 adapter **之后一位**动态插入状态 adapter，因此 Header（在内容之前）不会被覆盖；无 ConcatAdapter 时直接替换 `rv.adapter` 并施加整体闪烁动画。
- `components/views/recycler_view_helper.lua`：按 `[headers..., 内容adapter, footers...]` 组装 ConcatAdapter，提供 `addHeader/addFooter/remove/clear`。带 Header 页面先 `setupSingle`（内部已 attach 骨架）再用它包装当前 adapter 加 Header，`ListSkeleton` 仍能识别 ConcatAdapter 并把状态段插在内容之后。

#### 路由、主题、WebView 与布局

- **路由**：`core/router.lua` 区分 Activity / Fragment 跳转，Activity 参数经 `services.cache.storage` 落盘传递（带条数/字节双上限清理），`back(containerId)` 在双栏下精确弹出指定容器栈顶。
- **主题**：`core/app_theme.lua` 管理日间 / 夜间 / OLED，MD3 取色（静态 + Dynamic/Custom），`applyUiModeNow` 直接改当前 Resources 的 uiMode 省一次重建，模式变化时才 `recreate`。`AppTheme.colors` 为懒解析 attr 缓存。
- **WebView 混合**：`components/views/web_view_helper.lua` 封装设置与 JS 桥，`static/js/` 下的注入脚本实现暗色模式、图片查看、滚动恢复、截图等。登录完成由 JS 桥 `sign_in` 事件驱动，回调切回主线程再访问 WebView。
- **布局定义**：Lua 表描述布局，`loadlayout` 转原生 View；`helpers/layout.lua` 把卡片外壳、空态、列表骨架等收敛成构造器（清单见 [docs/layout-scaffold.md](docs/layout-scaffold.md)）。`dp2px` / `AppTheme.colors` / `AppTextStyle` 在 `loadlayout` 时求值，保证主题切换与热更新生效。

### 生命周期安全机制

异步回调（网络、延迟、JS 桥）可能在页面销毁后才到达；统一约定是：**跨异步边界触碰 View / 回调前，必须经存活判定**。

#### 页面侧：BasePage 的三个入口

```lua
self:ui(callback)              -- 主线程执行，销毁后不执行
self:later(delay, callback)    -- 延迟执行，登记到 Scope，销毁时取消
self:runIfAlive(callback)      -- 包装函数，交给外部异步 API（如自定义组件的回调参数）
```

三者都委托给页面的 `Scope`；页面销毁时 `BasePage:onDestroy` 先置 `isDestroyed = true` 再 `scope:dispose()`，统一取消所有登记项。

#### 页面销毁链

`BasePage` / `BaseFragment` / `BaseActivity` 对 `onDestroy` 声明了 `chainUp`，子类实现自己的清理后，父类链自动执行 `BasePage:onDestroy`（scope 回收、EdgeToEdge 视图移除、`luajava.clear`、返回键回调移除）。子类无需手动调用 `super.onDestroy`。

```lua
function SomeFragment:onDestroy()
  if self.model then
    self.model:destroy()   -- 页面必须显式销毁 Model
    self.model = nil
  end
  if self.webViewHelper then
    self.webViewHelper:destroy()
    self.webViewHelper = nil
  end
  -- BasePage:onDestroy 由 chainUp 自动串联，不用手动调用
end
```

#### Model 侧

- `BaseModel` 的 `fetch` / `post` / `put` / `delete` 已用 Scope 包装回调，子类无需再包。
- `addListener(event, listener)` **不做包装**；传给它的函数若要碰页面 View，需自行用 `self:runIfAlive(...)` 包。`destroy()` 会清空全部监听器。
- `destroy()` 置 `isDestroyed`、dispose Scope、销毁 Store、清监听器；`BaseModel:chainUp("destroy")` 保证子类销毁逻辑与父类自动串联。**Model 不会随页面自动销毁，页面必须在 `onDestroy` 中显式调用 `model:destroy()`。**

#### 子模块（WebViewHelper 等）

子模块在内部手写 `isAlive` / `runIfAlive` / `destroy` 三件套：构造时 `isDestroyed = false`，`destroy()` 置位并释放 Java 引用，所有异步回调在调用前判定存活。它们不继承统一生命周期基类——各组件的销毁条件与清理时机不同，统一基类收不了这些差异。页面侧只通过 `BasePage` 的方法观察生命周期，不直接依赖子模块状态。

#### 常用场景速查

| 场景 | 做法 |
| --- | --- |
| 页面内立即执行 | `self:ui(function() ... end)` |
| 页面内延迟执行 | `self:later(500, function() ... end)` |
| 把函数交给异步 API | `self:runIfAlive(function(...) ... end)` |
| Model 网络回调 | `BaseModel` 已包装，无需额外处理 |
| `model:addListener` 回调碰 View | 自行 `self:runIfAlive(...)` 包装 |
| `ListSkeleton` / `PageTool` | 内部已处理首屏状态与销毁 |
| JS 桥回调访问 WebView | 用 `self:ui(...)` 切回主线程 |
| 页面销毁 | `onDestroy` 中显式 `model:destroy()`；父类链自动收尾 |

### 快速上手

1. 入口：`main.lua` → `init_app` → `core/init` → 欢迎页或主页。
2. 路由跳转：`Router.go("answer", { id = "123" })`。
3. 新列表页：继承 `PageToolModel` → 实现 `getInitialUrl`、`parseItem`、`createAdapter` → Fragment 中调用 `setupSingle`。
4. 新详情页：继承 `BaseModel` → 实现 `load` → Fragment 中调用并在 `onDestroy` 中 `destroy()`。
5. 掌握 `Extensions.Class` 的 `chainUp/final/abstract`、`self:ui/self:later/self:runIfAlive`、`PageTool` 与 `ListSkeleton`，即可覆盖大部分页面开发。
