-- layout/pages/settings/items/title.lua
-- 设置页面分组标题

local style = AppCardStyle.setting

return Helpers.Layout.text("title", AppTextStyle.titleMedium, nil, {
  layout_width = "fill",
  layout_height = "wrap",
  paddingStart = style.marginLeft + AppSpacing.sm,
  paddingEnd = style.marginRight + AppSpacing.sm,
  textColor = AppTheme.colors.primary,
  paddingTop = "20dp",
  paddingBottom = AppSpacing.sm,
})
