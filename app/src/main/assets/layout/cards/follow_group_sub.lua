-- layout/cards/follow_group_sub.lua
-- 关注分组的内容子项

local L = Helpers.Layout

return L.card({
  style = "child",
  paddingStyle = "basic",
  noMargin = true,
  layout_marginTop = "3dp",
  inner = { layout_width = "fill", minHeight = "72dp", gravity = "center_vertical" },
},
  L.text("title", AppTextStyle.titleMedium, nil, { maxLines = 2, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, {
    layout_marginTop = AppSpacing.sm, maxLines = 2, ellipsize = "end",
  }),
  L.text("desc", AppTextStyle.bodySmall, nil, {
    layout_marginTop = AppSpacing.sm, maxLines = 1, ellipsize = "end",
  })
)
