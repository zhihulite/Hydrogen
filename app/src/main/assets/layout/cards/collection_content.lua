-- layout/cards/collection_content.lua
-- 收藏夹内容列表项布局

local L = Helpers.Layout

return L.card({
  inner = { layout_width = "fill", minimumHeight = "144dp", gravity = "center_vertical" },
},
  L.text("title", AppTextStyle.titleMedium, nil, { layout_width = "fill", layout_height = "wrap_content", maxLines = 2, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, { layout_width = "fill", layout_height = "wrap_content", layout_marginTop = AppSpacing.md, maxLines = 3, ellipsize = "end" }),
  L.feedStats({ marginTop = AppSpacing.xl })
)
