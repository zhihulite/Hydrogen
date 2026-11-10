-- layout/cards/follow.lua
-- 关注动态的标题、摘要、作者统计与来源

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({ inner = { layout_width = "fill" } },
  L.text("title", AppTextStyle.titleMedium, nil, { maxLines = 2, ellipsize = "end" }),
  L.text("preview", AppTextStyle.bodyMedium, nil, {
    layout_marginTop = AppSpacing.sm, maxLines = 3, ellipsize = "end", textColor = colors.onSurfaceVariant,
  }),
  L.text("meta", AppTextStyle.bodySmall, nil, {
    layout_marginTop = AppSpacing.lg, textSize = 13, textColor = colors.onSurfaceVariant,
  }),
  L.text("action_text", AppTextStyle.bodySmall, nil, {
    layout_marginTop = AppSpacing.sm, maxLines = 1, ellipsize = "end", textColor = colors.onSurfaceVariant,
  })
)
