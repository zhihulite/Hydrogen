-- layout/cards/local_list.lua
-- 本地内容列表项卡片

local L = Helpers.Layout

return L.card({
  inner = { layout_width = "fill", minimumHeight = "120dp", gravity = "center_vertical" },
},
  L.text("title", AppTextStyle.titleMedium, nil, { maxLines = 3, ellipsize = "end" }),
  L.text("time", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.md, maxLines = 2, ellipsize = "end" })
)
