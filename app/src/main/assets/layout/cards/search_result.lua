-- layout/cards/search_result.lua
-- 搜索结果的标题、摘要和来源统计

local L = Helpers.Layout

return L.card({ inner = { layout_width = "fill" } },
  L.text("title", AppTextStyle.titleMedium, nil, { maxLines = 2, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.sm, maxLines = 3, ellipsize = "end" }),
  L.text("metadata", AppTextStyle.bodySmall, nil, {
    layout_marginTop = AppSpacing.lg,
    textSize = 13,
    maxLines = 1,
    ellipsize = "end",
  })
)
