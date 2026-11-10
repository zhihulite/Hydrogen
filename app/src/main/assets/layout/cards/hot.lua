-- layout/cards/hot.lua
-- 热榜排名、标题、可选热度和缩略图

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"
import "com.google.android.material.shape.ShapeAppearanceModel"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout
local shape = ShapeAppearanceModel.builder().setAllCornerSizes(dp2px(16)).build()

return L.card({
  horizontal = true,
  layout_marginTop = "3dp",
  inner = { layout_width = "fill", minHeight = "80dp", gravity = "center_vertical" },
},
  {
    MaterialCardView,
    id = "rank_badge",
    layout_width = "40dp",
    layout_height = "40dp",
    radius = "20dp",
    strokeWidth = 0,
    cardElevation = 0,
    L.text("rank", AppTextStyle.titleMedium, nil, { layout_gravity = "center" }),
  },
  {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    orientation = "vertical",
    layout_marginStart = AppSpacing.lg,
    L.text("title", AppTextStyle.titleMedium),
    L.text("heat", AppTextStyle.bodyMedium, nil, {
      layout_marginTop = AppSpacing.sm, textColor = AppTheme.colors.onSurfaceVariant,
    }),
  },
  {
    ShapeableImageView,
    id = "image",
    layout_width = "80dp",
    layout_height = "60dp",
    layout_marginStart = AppSpacing.lg,
    scaleType = "centerCrop",
    shapeAppearanceModel = shape,
  }
)
