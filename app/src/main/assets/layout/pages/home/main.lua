-- layout/pages/home/main.lua
-- 首页固定顶栏、内容容器和可滚动的侧栏

import "androidx.drawerlayout.widget.DrawerLayout"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.appbar.MaterialToolbar"
import "android.widget.FrameLayout"
import "com.google.android.material.navigation.NavigationView"

local colors = AppTheme.colors

return {
  DrawerLayout,
  id = "drawer",
  layout_width = "fill",
  layout_height = "fill",
  {
    LinearLayoutCompat,
    id = "main_container",
    layout_width = "fill",
    layout_height = "fill",
    orientation = "vertical",
    backgroundColor = colors.surface,
    {
      MaterialToolbar,
      id = "toolbar",
      layout_width = "fill",
      layout_height = "64dp",
      backgroundColor = colors.surface,
      navigationContentDescription = "打开导航抽屉",
    },
    {
      FrameLayout,
      id = "page_container",
      layout_width = "fill",
      layout_height = 0,
      layout_weight = 1,
    },
  },
  {
    NavigationView,
    id = "nav_view",
    layout_width = math.min(dp2px(352), Helpers.UI.screenWidth() - dp2px(56)),
    layout_height = "fill",
    layout_gravity = "start",

  },
}
