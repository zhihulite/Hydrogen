-- layout/pages/settings/items/switch_card.lua
-- 设置页面开关项

import "com.google.android.material.materialswitch.MaterialSwitch"

local row = Layouts.pages.settings.items.row

return row({
  MaterialSwitch,
  id = "switch_btn",
  layout_marginStart = AppSpacing.lg,
  focusable = false,
  clickable = false,
})
