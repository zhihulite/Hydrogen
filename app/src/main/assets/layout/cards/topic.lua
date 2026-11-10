-- layout/cards/topic.lua
-- 话题内容列表项布局

local L = Helpers.Layout

return L.card({ inner = { layout_width = "fill" } },
  L.text("title", AppTextStyle.titleMedium, nil, { typeface = Fonts.bold }),
  L.text("preview", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.md, maxLines = 3, ellipsize = "end" }),
  L.text("bottom_text", AppTextStyle.bodySmall, nil, { layout_marginTop = AppSpacing.md }),
  L.feedStats({ id = "stats_layout" }, "voteup")
)
