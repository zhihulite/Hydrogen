-- layout/pages/settings/items/item_card.lua
-- 设置页面通用列表项

import "androidx.appcompat.widget.AppCompatImageView"
import "android.view.View"

local row = Layouts.pages.settings.items.row

return row({
  AppCompatImageView,
  id = "arrow",
  layout_width = "24dp",
  layout_height = "24dp",
  layout_marginStart = AppSpacing.md,
  imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
  colorFilter = AppTheme.colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
  visibility = View.GONE,
})
