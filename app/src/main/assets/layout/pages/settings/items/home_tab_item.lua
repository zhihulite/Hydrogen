-- layout/pages/settings/items/home_tab_item.lua
-- 栏目拖动和启动页选择

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.radiobutton.MaterialRadioButton"
import "android.view.View"

local L = Helpers.Layout

return L.card({
  id = "itemRoot",
  style = "setting",
  horizontal = true,
  radius = "16dp",
  cardBackgroundColor = AppTheme.colors.surfaceContainerHigh,
  inner = { layout_width = "fill", gravity = "center_vertical", minHeight = "60dp" },
}, {
  AppCompatImageView,
  layout_width = "24dp",
  layout_height = "24dp",
  layout_marginEnd = AppSpacing.lg,
  imageBitmap = Helpers.Static.materialIcon("twotone_menu"),
  colorFilter = AppTheme.colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
}, {
  LinearLayoutCompat,
  layout_width = 0,
  layout_weight = 1,
  orientation = "vertical",
  L.text("title", AppTextStyle.titleMedium),
  L.text("subtitle", AppTextStyle.bodyMedium, "启动时打开"),
}, {
  MaterialRadioButton,
  id = "radio",
  focusable = false,
  clickable = false,
})
