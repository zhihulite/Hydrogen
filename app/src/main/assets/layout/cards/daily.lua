-- layout/cards/daily.lua
-- 每期日报日期、头图、主故事与更多故事标题

import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout
local colors = AppTheme.colors

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  orientation = "vertical",
  paddingStart = AppSpacing.xl,
  paddingEnd = AppSpacing.xl,
  paddingTop = AppSpacing.xl,
  L.text("date", AppTextStyle.headlineLarge, nil, { textSize = 30 }),
  L.text("weekday", AppTextStyle.bodyMedium, nil, {
    textSize = 15, textColor = colors.onSurfaceVariant, layout_marginTop = AppSpacing.sm,
  }),
  L.card({
    noMargin = true,
    layout_marginTop = AppSpacing.xl,
    radius = "24dp",
    cardBackgroundColor = colors.surface,
    inner = {
      layout_width = "fill", paddingStart = 0, paddingEnd = 0, paddingTop = 0, paddingBottom = AppSpacing.md,
    },
  },
    L.text("title", AppTextStyle.titleLarge, nil, { textSize = 20, layout_marginTop = AppSpacing.lg }),
    L.text("subtitle", AppTextStyle.bodyMedium, nil, {
      textColor = colors.onSurfaceVariant, layout_marginTop = AppSpacing.sm,
    })
  ),
}
