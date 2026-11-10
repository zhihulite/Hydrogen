-- layout/cards/daily_date.lua
-- 日报日期分隔标题

import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  orientation = "vertical",
  paddingStart = AppSpacing.content,
  paddingEnd = AppSpacing.content,
  paddingTop = AppSpacing.xl,
  paddingBottom = AppSpacing.sm,
  L.text("date", AppTextStyle.titleMedium, nil, {
    textColor = AppTheme.colors.primary,
    typeface = Fonts.bold,
  }),
}
