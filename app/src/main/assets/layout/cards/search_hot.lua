-- layout/cards/search_hot.lua
-- 热门搜索双列排行单元

local L = Helpers.Layout

return L.card({
  noMargin = true,
  horizontal = true,
  radius = "12dp",
  layout_marginStart = AppSpacing.xs,
  layout_marginEnd = AppSpacing.xs,
  layout_marginTop = AppSpacing.sm,
  focusable = true,
  inner = {
    layout_width = "fill",
    gravity = "center_vertical",
    minHeight = "64dp",
    paddingStart = AppSpacing.lg,
    paddingEnd = AppSpacing.lg,
    paddingTop = AppSpacing.md,
    paddingBottom = AppSpacing.md,
  },
}, L.text("rank", AppTextStyle.titleMedium, nil, {
  minWidth = "24dp",
  typeface = Fonts.bold,
}), L.text("text", AppTextStyle.bodyLarge, nil, {
  layout_width = 0,
  layout_weight = 1,
  maxLines = 2,
  ellipsize = "end",
}))
