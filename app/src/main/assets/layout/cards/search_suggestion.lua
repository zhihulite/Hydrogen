-- layout/cards/search_suggestion.lua
-- 联想建议行，整行执行搜索

import "android.view.View"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({
  horizontal = true,
  noMargin = true,
  radius = "8dp",
  layout_marginTop = "3dp",
  focusable = true,
  inner = {
    layout_width = "fill",
    gravity = "center_vertical",
    minHeight = "72dp",
    paddingStart = AppSpacing.xl,
    paddingEnd = AppSpacing.xl,
    paddingTop = AppSpacing.md,
    paddingBottom = AppSpacing.md,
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
    layout_width = "24dp",
    layout_height = "24dp",
    layout_gravity = "center",
    imageBitmap = Helpers.Static.materialIcon("twotone_search"),
    colorFilter = colors.onPrimaryContainer,
    importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
  },
}, L.text("text", AppTextStyle.bodyLarge, nil, {
  layout_width = 0,
  layout_weight = 1,
  layout_marginStart = AppSpacing.lg,
  layout_marginEnd = AppSpacing.md,
  maxLines = 2,
  ellipsize = "end",
}), {
  AppCompatImageView,
  layout_width = "24dp",
  layout_height = "24dp",
  imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
  colorFilter = colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
})
