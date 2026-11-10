-- layout/pages/image/main.lua
-- 图片浏览器主布局（CoordinatorLayout，点击切换底栏，全屏沉浸）

import "android.animation.LayoutTransition"
import "android.view.View"
import "androidx.coordinatorlayout.widget.CoordinatorLayout"
import "androidx.viewpager2.widget.ViewPager2"
import "androidx.appcompat.widget.LinearLayoutCompat"

local Color = luajava.bindClass("android.graphics.Color")
local BLACK = Color.parseColor("#000000")
local SCRIM = Color.parseColor("#80000000")
local WHITE = Color.parseColor("#FFFFFFFF")

local L = Helpers.Layout

return {
  CoordinatorLayout,
  layout_width = "fill",
  layout_height = "fill",
  -- 图片查看器固定黑底，不随日/夜主题反转
  backgroundColor = BLACK,
  id = "main_container",
  layoutTransition = LayoutTransition(),
  {
    ViewPager2,
    id = "view_pager",
    layout_width = "fill",
    layout_height = "fill",
  },
  {
    Helpers.MaterialWidgets.IconButton_Tonal,
    id = "close_btn",
    layout_width = "48dp",
    layout_height = "48dp",
    layout_gravity = "top|start",
    layout_marginStart = "16dp",
    layout_marginTop = "16dp",
    icon = Helpers.Static.materialDrawable("twotone_close", 24, true),
    contentDescription = "关闭图片",
  },
  {
    LinearLayoutCompat,
    id = "bottom_bar",
    orientation = "horizontal",
    gravity = "center",
    layout_width = "wrap_content",
    layout_height = "48dp",
    layout_gravity = "bottom|center_horizontal",
    layout_marginBottom = "16dp",
    backgroundColor = SCRIM,
    paddingStart = "12dp",
    paddingEnd = "12dp",
    L.text("now_count", AppTextStyle.titleMedium, nil, { textColor = WHITE }),
    L.text(nil, AppTextStyle.bodyLarge, "  /  ", { textColor = WHITE }),
    L.text("all_count", AppTextStyle.bodyLarge, nil, { textColor = WHITE }),
  },
  {
    Helpers.MaterialWidgets.IconButton_Tonal,
    id = "download_btn",
    layout_width = "48dp",
    layout_height = "48dp",
    layout_gravity = "bottom|end",
    layout_marginEnd = "16dp",
    layout_marginBottom = "16dp",
    icon = Helpers.Static.materialDrawable("twotone_download", 24, true),
    contentDescription = "下载图片，长按分享",
  },
}
