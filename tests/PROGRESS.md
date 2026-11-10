# 架构重构进度（历史存档）

以下为重构阶段记录，当前版本信息以 `app/build.gradle` 为准。

## 基座（P0）

| 模块 | 文件 | 状态 | 测试 |
| --- | --- | --- | --- |
| Store | core/store.lua | 完成 | 05_store.lua |
| Scope | core/scope.lua | 完成 | 02_scope_pipeline.lua |
| Pipeline | core/pipeline.lua | 完成 | 02_scope_pipeline.lua |
| AnswerPageStore | models/content/answer_page_store.lua | 完成 | 07_answer_store.lua |

测试基座：tools/test-runner/LuajvmTestRunner.java + app:runLuaTests（luajvm 5.5）

## 生命周期加固

- BasePage 接入 Scope，提供 self:ui / self:later 统一异步入口
- 页面类手写保护全部迁移（无 runOnUiThread(self:runIfAlive) / runDelayed(..., self:runIfAlive) 残留）
- JS bridge 增加 destroy() 与存活守卫，web_view_helper 销毁时调用
- 加固点：collection_edit_sheet 裸 json.decode、comment_editor_sheet 延迟回调、browser 日报回调

## 数据流图（目标）

```
View(Fragment) → Model(意图+编排) → services/api + BaseModel(数据层门面)
                      ↓
                   Store(状态) → 共享列表适配器与状态视图 → View
                     横切: Scope(dispose 统一回收)
```

## 阶段进度

- P0 基座：完成（保留 Store/Scope/Pipeline；删掉零消费者的 Paginator/ListDiffer/Binder/ListFeature）
- P1 Recommend 样板 + UI：完成
  - feed 解析归位 core/pipeline.lua（06 测试），URL 留在 Model；不设半吊子 Repository
- P2 全页面接入（无兼容层）：完成
  - BaseModel 接入 Scope + Store，28 个 Model 自动获得
  - PageToolModel / PageModel 把共享列表与加载状态写入 Store
  - Recommend 双轨兼容层已删除
  - answer 页状态抽成 AnswerPageStore
- 生命周期加固：完成（BasePage 接 Scope，self:ui/self:later，bridge destroy）
- P3 大 Fragment：完成（mixin 方式，方法仍挂同一类，self 语义不变）
  - settings 对话框外置 settings_actions.lua（607 → 555）
  - home 拆出 home_user / home_toolbar / home_drawer / home_actions（742 → 453）
  - answer 拆出 answer_actions / answer_webview_actions / answer_ui_actions（757 → 439）

## 与方案的偏差

- 不设半吊子 Repository：项目已有 services/api + BaseModel 作为数据层门面，URL/解析留在各自 Model 或 core/pipeline；文档示例中的 Repository 层未单独建

- 测试基座自建 JavaExec（方案假设的 runLuaFile 在本项目不存在）

## 界面设计图（逐页审阅）

[离线审阅页](../docs/design/index.html) 和 [M3E Canvas 画布](../docs/design/Hydrogen.json) 共 48 屏，覆盖 `pages/init.lua` 注册的 26 个路由。审阅页内嵌图标和示例插图，可切换深浅色、骨架预览、分组和单屏缩放。画布保留可编辑组件，配图位置用容器和说明标记。

| 编号 | 分组 | 页面 |
| --- | --- | --- |
| 01–06 | 核心体验 | 推荐、搜索、回答、个人主页、问题、设置 |
| 07–12 | 发现与导航 | 热榜、关注动态、抽屉、日报、我的关注 |
| 13–18 | 搜索与阅读 | 搜索建议、搜索结果、话题、文章、内置浏览器、图片 |
| 19–24 | 保存与记录 | 我的收藏、收藏夹、本地列表、离线阅读、历史、更多内容 |
| 25–30 | 个人与偏好 | 用户列表、主题、页面布局、浏览与回答、屏蔽词、栏目顺序 |
| 31–36 | 首次使用 | 欢迎、协议、隐私、权限、引导完成、登录 |
| 37–42 | 工具与帮助 | 启动维护提示、扫码、更多、关于、许可、反馈 |
| 43–48 | 加载与操作 | 首次加载、搜索无结果、加载失败、评论、写评论、选择收藏夹 |

Browser Use 已逐组检查审阅页截图。48 张 412 × 892 dp 画板未检测到越界，106 个独立图标与触摸区域的中心偏差均小于 0.01 dp。回答工具栏、个人头像和昵称的横向中心均为 206 dp。M3E Canvas 已读取回答页结构。以上结果仅覆盖设计稿，Android 端仍待落地和设备验收。

## 列表骨架屏

- `layout/cards/skeleton.lua` 与 `helpers/layout.lua` 定义标题、摘要和计量占位。
- `components/views/list_skeleton.lua` 复用列表适配器，在多列布局显示对应列数的骨架，首屏结束后切换为内容或空/错误状态。
- `models/base/page_model.lua` 和 `components/views/page_tool.lua` 管理首屏加载、空态、错误重试和销毁清理；筛选切换会丢弃旧请求回包。

## 页面落地与设备回归

- 26 个正式页面已按 48 屏设计稿落地为 Lua 原生 View 布局；首页固定顶栏、搜索历史与双列热搜、回答与文章的居中四操作栏、个人主页中轴、设置与主题、收藏与历史、引导和工具页均已接入。
- 首页抽屉恢复 Git 上一提交的官方 `NavigationView` 样式，宽度改为 `math.min(dp2px(352), Helpers.UI.screenWidth() - dp2px(56))`，并保留全屏边缘响应；日报改为日期分隔标题加统一故事列表项，不显示封面和“更多故事”。浏览器页去掉底部按钮，“在浏览器打开”只保留在工具栏菜单。
- 阅读页新增标题、作者、正文和配图骨架；回答与文章失败时显示具体原因和重试入口，未授权回答额外显示登录入口。
- 页面布局设置复用真实推荐卡预览，字号、页边距、卡片间距和内边距可在原视图实时调整。
- 127.0.0.1:5557 模拟器已安装调试包并回归：首页推荐、搜索、抽屉、日报、设置、布局预览、主题、本地、历史、回答、个人主页及返回行为。
- 回答与未登录个人主页的数据请求依赖账号；未登录时验证了错误态和登录入口，未验证登录后的正文与真实资料。
- LuaJVM 1.0.3 已发布并锁定完整提交号；59 个设备用例、核心测试套件和 8 个 Hydrogen Lua 测试通过。239 个 Lua 源文件与调试 APK 逐字节一致，预编译产物已清理。
