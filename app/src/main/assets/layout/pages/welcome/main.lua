-- layout/pages/welcome/main.lua
-- 欢迎页的步骤指示、内容容器与主操作

import "android.view.View"
import "android.widget.FrameLayout"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.appbar.MaterialToolbar"

local L = Helpers.Layout
local widgets = Helpers.MaterialWidgets

return {
  LinearLayoutCompat,
  id = "main_container",
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  backgroundColor = AppTheme.colors.background,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    titleCentered = false,
    navigationContentDescription = "上一步",
  },
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginStart = AppSpacing.content,
    layout_marginEnd = AppSpacing.content,
    layout_marginBottom = AppSpacing.lg,
    gravity = "center_horizontal",
    orientation = "vertical",
    {
      widgets.LinearProgress_Wavy,
      id = "stepProgress",
      layout_width = "fill",
      layout_height = "wrap",
      importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
    },
    L.text("stepLabel", AppTextStyle.labelLarge, nil, {
      layout_marginTop = AppSpacing.md,
      textColor = AppTheme.colors.onSurfaceVariant,
      accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE,
    }),
  },
  {
    FrameLayout,
    id = "pageContainer",
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
  },
  {
    FrameLayout,
    id = "bottom_bar",
    layout_width = "fill",
    layout_height = "wrap",
    paddingStart = AppSpacing.content,
    paddingEnd = AppSpacing.content,
    paddingTop = AppSpacing.md,
    paddingBottom = AppSpacing.xl,
    {
      widgets.Button_Filled_Medium_Round,
      id = "nextButton",
      layout_gravity = "center_horizontal",
      layout_width = Screen.isTablet and "400dp" or "fill",
      layout_height = "wrap",
      minHeight = "56dp",
      textSize = AppTextStyle.titleMedium.size,
      typeface = AppTextStyle.titleMedium.font,
    },
  },
}
