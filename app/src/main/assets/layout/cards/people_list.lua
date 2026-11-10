-- layout/cards/people_list.lua
-- 用户头像、签名与关系操作

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout

return L.card({
  horizontal = true,
  layout_marginTop = "3dp",
  radius = "12dp",
  inner = {
    layout_width = "fill",
    minHeight = "72dp",
    gravity = "center_vertical",
    paddingTop = AppSpacing.md,
    paddingBottom = AppSpacing.md,
    paddingStart = AppSpacing.xl,
    paddingEnd = AppSpacing.xl,
  },
}, {
  ShapeableImageView,
  id = "avatar",
  layout_width = "40dp",
  layout_height = "40dp",
  shapeAppearanceModel = L.circleShape(),
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
}, {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = 0,
  layout_weight = 1,
  layout_marginStart = AppSpacing.lg,
  layout_marginEnd = AppSpacing.md,
  L.text("title", AppTextStyle.bodyLarge, nil, { maxLines = 1, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.xs, maxLines = 1, ellipsize = "end" }),
}, {
  Helpers.MaterialWidgets.Button_Tonal_Small_Round,
  id = "action_btn",
  layout_width = "wrap",
  layout_height = "wrap",
  minHeight = "48dp",
  textSize = AppTextStyle.labelLarge.size,
  typeface = AppTextStyle.labelLarge.font,
  paddingStart = AppSpacing.lg,
  paddingEnd = AppSpacing.lg,
}, {
  AppCompatImageView,
  layout_width = "24dp",
  layout_height = "24dp",
  layout_marginStart = AppSpacing.sm,
  imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
  colorFilter = AppTheme.colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
})
