-- layout/cards/people_more.lua
-- 带类别图标和详情入口的内容列表行

import "android.view.View"
import "androidx.appcompat.widget.AppCompatImageView"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({
  horizontal = true,
  radius = "12dp",
  layout_marginTop = "3dp",
  inner = {
    layout_width = "fill",
    minHeight = "72dp",
    gravity = "center_vertical",
    paddingTop = AppSpacing.lg,
    paddingBottom = AppSpacing.lg,
    paddingStart = AppSpacing.xl,
    paddingEnd = AppSpacing.xl,
  },
}, {
  MaterialCardView,
  layout_width = "40dp",
  layout_height = "40dp",
  radius = "20dp",
  cardElevation = 0,
  strokeWidth = 0,
  cardBackgroundColor = colors.primaryContainer,
  {
    AppCompatImageView,
    id = "icon",
    layout_width = "24dp",
    layout_height = "24dp",
    layout_gravity = "center",
    colorFilter = colors.onPrimaryContainer,
    importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
  },
}, {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = 0,
  layout_weight = 1,
  layout_marginStart = AppSpacing.lg,
  layout_marginEnd = AppSpacing.md,
  L.text("title", AppTextStyle.bodyLarge, nil, { maxLines = 2, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.xs, maxLines = 2, ellipsize = "end" }),
  L.text("bottom_text", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.xs, maxLines = 1, ellipsize = "end" }),
}, {
  AppCompatImageView,
  layout_width = "24dp",
  layout_height = "24dp",
  imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
  colorFilter = colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
})
