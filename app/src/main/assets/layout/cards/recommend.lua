-- layout/cards/recommend.lua
-- 首页推荐卡片

import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({
  inner = { id = "card_content", layout_width = "fill" },
},
  L.text("title", AppTextStyle.titleMedium, nil, {
    maxLines = 2, ellipsize = "end", textColor = colors.onSurface,
    textSize = 18, typeface = Fonts.bold,
  }),
  L.text("preview", AppTextStyle.bodyMedium, nil, {
    maxLines = 3, ellipsize = "end", layout_marginTop = AppSpacing.sm,
    textColor = colors.onSurfaceVariant,
  }),
  L.metricRow({
    {
      ShapeableImageView,
      id = "avatar",
      layout_width = "26dp",
      layout_height = "26dp",
      layout_marginEnd = AppSpacing.md,
      shapeAppearanceModel = L.circleShape(),
      scaleType = "centerCrop",
    },
    L.text("author", AppTextStyle.bodySmall, nil, {
      layout_width = 0, layout_weight = 1, layout_marginEnd = AppSpacing.md,
      textSize = 13, maxLines = 1, ellipsize = "end",
    }),
    L.metric("like", "outline_thumb_up"),
    L.metric("comment", "twotone_message", { marginLeft = AppSpacing.lg }),
  })
)
