-- layout/pages/settings/items/slider_card.lua
-- 设置页面滑块项

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.slider.Slider"

local L = Helpers.Layout
local row = Layouts.pages.settings.items.row

return row({
  LinearLayoutCompat,
  orientation = "horizontal",
  layout_width = "fill",
  layout_height = "wrap",
  layout_marginTop = AppSpacing.sm,
  gravity = "center_vertical",
  {
    Slider,
    id = "slider",
    layout_width = 0,
    layout_weight = 1,
  },
  L.text("value", AppTextStyle.labelLarge, nil, {
    layout_marginStart = AppSpacing.lg,
    minWidth = "48dp",
    gravity = "end",
  }),
}, true)
