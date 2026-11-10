-- layout/pages/theme_picker/chips.lua
-- 主题选择器选项组（标签 + 一行多选项的 chip 流）

import "androidx.appcompat.widget.LinearLayoutCompat"
import "io.github.zhihulite.hydrogen.FixedChipGroup"

local L = Helpers.Layout

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  orientation = "vertical",
  paddingStart = AppSpacing.xl,
  paddingEnd = AppSpacing.xl,
  paddingTop = AppSpacing.md,
  paddingBottom = AppSpacing.xs,
  L.text("label", AppTextStyle.titleMedium, nil, { layout_marginBottom = AppSpacing.md }),
  {
    FixedChipGroup,
    id = "chip_group",
    layout_width = "fill",
    layout_height = "wrap",
    chipSpacingHorizontal = AppSpacing.sm,
    chipSpacingVertical = AppSpacing.sm,
  }
}
