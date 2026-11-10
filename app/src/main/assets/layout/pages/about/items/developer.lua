-- layout/pages/about/items/developer.lua
-- 关于页面开发者列表项布局

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"
import "android.view.View"

local L = Helpers.Layout

local colors = AppTheme.colors

return L.card({
  style = "setting",
  radius = "16dp",
  horizontal = true,
  inner = { layout_width = "fill", gravity = "center_vertical", minHeight = "72dp" },
}, {
  ShapeableImageView,
  id = "avatar",
  layout_width = "44dp",
  layout_height = "44dp",
  shapeAppearanceModel = L.circleShape(),
}, {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = 0,
  layout_weight = 1,
  layout_marginStart = AppSpacing.lg,
  L.text("title", AppTextStyle.titleMedium),
  L.text("summary", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.xs }),
}, {
  AppCompatImageView,
  id = "external_icon",
  layout_width = "24dp",
  layout_height = "24dp",
  layout_marginStart = AppSpacing.md,
  imageBitmap = Helpers.Static.materialIcon("twotone_open_in_new"),
  colorFilter = colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
})
