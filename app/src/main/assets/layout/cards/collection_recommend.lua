-- layout/cards/collection_recommend.lua
-- 收藏推荐卡片

import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout

local ink = AppTheme.colors.onSecondaryContainer

return L.card({
  cardBackgroundColor = AppTheme.colors.secondaryContainer,
  inner = { layout_width = "fill", minimumHeight = "106dp", gravity = "center_vertical" },
},
  L.text("title", AppTextStyle.titleMedium, nil, { textColor = ink }),
  L.text("preview", AppTextStyle.bodyMedium, nil, {
    textColor = ink, maxLines = 2, ellipsize = "end", layout_marginTop = AppSpacing.sm,
  }),
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_marginTop = AppSpacing.lg,
    L.text("creator", AppTextStyle.bodySmall, nil, {
      layout_width = 0, layout_weight = 1, maxLines = 1, ellipsize = "end", textColor = ink,
    }),
    L.text("stats", AppTextStyle.bodySmall, nil, { textColor = ink }),
  }
)
