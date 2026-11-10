-- layout/pages/answer/page_item.lua
-- answer viewpager2 单页布局

import "io.github.zhihulite.hydrogen.lua.widget.LuaScrollWebView"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "android.view.View"
import "android.widget.FrameLayout"

local L = Helpers.Layout

local colors = AppTheme.colors

return {
  FrameLayout,
  id = "root",
  layout_width = "fill",
  layout_height = "fill",
  backgroundColor = colors.surface,
  {
    LuaScrollWebView,
    id = "webview",
    layout_width = "fill",
    layout_height = "fill",
    visibility = View.GONE,
  },
  Layouts.pages.answer.reading_header,
  Layouts.common.reading_skeleton,
  {
    Helpers.MaterialWidgets.LinearProgress_Wavy,
    id = "progress",
    layout_width = "fill",
    layout_height = "wrap_content",
    visibility = View.GONE,
  },
  {
    LinearLayoutCompat,
    id = "error_view",
    layout_width = "fill",
    layout_height = "fill",
    gravity = "center",
    orientation = "vertical",
    visibility = View.GONE,
    backgroundColor = colors.surface,
    padding = AppSpacing.content,
    L.text("error_title", AppTextStyle.titleMedium, "加载失败", { gravity = "center" }),
    L.text("error_subtitle", AppTextStyle.bodyMedium, nil, {
      gravity = "center",
      layout_marginTop = AppSpacing.sm,
    }),
    {
      Helpers.MaterialWidgets.Button_Filled_Medium_Round,
      id = "login_btn",
      layout_marginTop = AppSpacing.xl,
      minHeight = "48dp",
      visibility = View.GONE,
      text = "去登录",
    },
    {
      Helpers.MaterialWidgets.Button_Tonal_Medium_Round,
      id = "retry_btn",
      layout_marginTop = AppSpacing.xl,
      minHeight = "48dp",
      text = "重新加载",
    },
  },
}
