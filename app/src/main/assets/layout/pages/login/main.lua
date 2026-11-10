-- layout/pages/login/main.lua
-- 登录页面主布局

import "androidx.appcompat.widget.LinearLayoutCompat"
import "android.widget.FrameLayout"
import "io.github.zhihulite.hydrogen.lua.widget.LuaWebView"
import "com.google.android.material.appbar.MaterialToolbar"
import "androidx.core.widget.NestedScrollView"
import "android.view.View"

local widgets = Helpers.MaterialWidgets
local L = Helpers.Layout

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  id = "main_container",
  backgroundColor = AppTheme.colors.surface,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    navigationContentDescription = "返回",
    layout_height = "wrap"
  },
  {
    FrameLayout,
    id = "content",
    layout_width = "fill",
    layout_height = "fill",
    {
      LuaWebView,
      id = "webview",
      layout_width = "fill",
      layout_height = "fill",
    },
    {
      LinearLayoutCompat,
      id = "progress",
      layout_width = "fill",
      layout_height = "fill",
      orientation = "vertical",
      backgroundColor = AppTheme.colors.surface,
      clickable = true,
      {
        widgets.LinearProgress_Wavy,
        layout_width = "fill",
        layout_height = "wrap",
        layout_marginStart = AppSpacing.xl,
        layout_marginEnd = AppSpacing.xl,
        indeterminate = true,
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
      },
      {
        NestedScrollView,
        layout_width = "fill",
        layout_height = 0,
        layout_weight = 1,
        fillViewport = true,
        {
          LinearLayoutCompat,
          layout_width = "fill",
          layout_height = "wrap",
          gravity = "center",
          orientation = "vertical",
          padding = AppSpacing.xl,
          {
            widgets.LoadingIndicator_Contained,
            layout_width = "56dp",
            layout_height = "56dp",
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
          },
          L.text("status_title", AppTextStyle.titleLarge, "正在打开知乎登录页", {
            gravity = "center",
            layout_marginTop = "24dp",
          }),
          L.text("status_subtitle", AppTextStyle.bodyMedium, "登录将在知乎官方页面完成", {
            gravity = "center",
            layout_marginTop = AppSpacing.lg,
          }),
        },
      },
      {
        widgets.Button_Tonal_Medium_Round,
        id = "back_btn",
        layout_width = "fill",
        layout_height = "wrap",
        minHeight = "56dp",
        layout_margin = AppSpacing.xl,
        text = "返回",
      },
    },
  },
}
