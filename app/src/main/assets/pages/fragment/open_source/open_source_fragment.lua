-- pages/fragment/open_source/open_source_fragment.lua
-- 开源许可页面 Fragment

import "android.view.View"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local OpenSourceFragment = Extensions.Class(BaseFragment)

local licenses = {
  { name = "AndroidX AppCompat", license = "Apache 2.0", message = "向下兼容的 UI 与主题框架", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX Core", license = "Apache 2.0", message = "基础工具与向后兼容 API", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX Transition", license = "Apache 2.0", message = "页面过渡动画框架", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX Fragment", license = "Apache 2.0", message = "Fragment 库", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX ViewPager2", license = "Apache 2.0", message = "滑动页面库", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX SwipeRefresh", license = "Apache 2.0", message = "下拉刷新库", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX Activity", license = "Apache 2.0", message = "Activity 结果注册与生命周期扩展", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX SplashScreen", license = "Apache 2.0", message = "启动画面库", url = "https://developer.android.com/jetpack/androidx" },
  { name = "AndroidX WebKit", license = "Apache 2.0", message = "WebView 兼容特性支持", url = "https://developer.android.com/jetpack/androidx" },
  { name = "Material Design Components", license = "Apache 2.0", message = "Material Design 组件库", url = "https://github.com/material-components/material-components-android" },
  { name = "Glide", license = "Apache 2.0", message = "图片加载库", url = "https://github.com/bumptech/glide" },
  { name = "PhotoView", license = "Apache 2.0", message = "图片缩放库", url = "https://github.com/Baseflow/PhotoView" },
  { name = "WebViewUpgrade", license = "Apache 2.0", message = "WebView 内核更新库", url = "https://github.com/JonaNorman/WebViewUpgrade" },
  { name = "ZXing Embedded", license = "Apache 2.0", message = "二维码扫描库", url = "https://github.com/journeyapps/zxing-android-embedded" },
  { name = "ZXing Core", license = "Apache 2.0", message = "二维码核心库", url = "https://github.com/zxing/zxing" },
  { name = "LuaJVM", license = "MIT", message = "Lua 5.5.1 纯 Java 移植引擎，应用运行时", url = "https://github.com/zhihulite/luajvm" },
}

function OpenSourceFragment:ctor()
  self.adapter = nil
  self.items = { { header = true } }
  for _, license in ipairs(licenses) do table.insert(self.items, license) end
end

function OpenSourceFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.open_source.main, self.views)
end

function OpenSourceFragment:initViews()
  local views = self.views
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.recycler_view },
  })

  Helpers.UI.setupToolbar(views.toolbar,{ title = "开源许可" })

  self:initListView()
end

function OpenSourceFragment:initListView()
  local views = self.views
  if not views.recycler_view then return end
  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item) return item.header and 1 or 0 end,
    onCreateView = function(viewType)
      if viewType == 1 then
        return SimpleRecyclerAdapter.inflate(Helpers.Layout.text(nil, AppTextStyle.headlineSmall, "感谢这些开源项目", {
          layout_width = "fill",
          padding = AppSpacing.content,
          typeface = Fonts.bold,
        }))
      end
      return SimpleRecyclerAdapter.inflate(Layouts.pages.open_source.item)
    end,
    onBind = function(views, item)
      if item.header then return end
      views.title.text = item.name
      views.summary.text = item.license .. " · " .. item.message
      views.summary.visibility = View.VISIBLE
      views.leading_icon.imageBitmap = Helpers.Static.materialIcon("twotone_list_alt")
      views.arrow.visibility = View.VISIBLE
      views.card.onClick = function() Helpers.UI.openUrl(item.url) end
    end,
  })

  views.recycler_view.adapter = self.adapter
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
end

function OpenSourceFragment:onDestroy()
  if self.adapter then
    self.adapter = nil
  end
end

return OpenSourceFragment
