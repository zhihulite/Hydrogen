-- layout/cards/daily_item.lua
-- 日报故事卡片

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({
  horizontal = true,
  layout_marginTop = "3dp",
  radius = "16dp",
  inner = {
    layout_width = "fill", minimumHeight = "72dp", gravity = "center_vertical",
    paddingTop = AppSpacing.lg, paddingBottom = AppSpacing.lg,
    paddingStart = AppSpacing.xl, paddingEnd = AppSpacing.lg,
  },
},
  {
    MaterialCardView,
    layout_width = "40dp",
    layout_height = "40dp",
    radius = "20dp",
    cardElevation = 0,
    strokeWidth = 0,
    cardBackgroundColor = colors.primaryContainer,
    {
      AppCompatImageView,
      layout_width = "24dp",
      layout_height = "24dp",
      layout_gravity = "center",
      imageBitmap = Helpers.Static.materialIcon("article"),
      colorFilter = colors.onPrimaryContainer,
    },
  },
  {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    layout_marginStart = AppSpacing.lg,
    layout_marginEnd = AppSpacing.md,
    orientation = "vertical",
    L.text("title", AppTextStyle.bodyLarge, nil, { maxLines = 2, ellipsize = "end" }),
    L.text("subtitle", AppTextStyle.bodyMedium, nil, { maxLines = 1, ellipsize = "end" }),
  },
  {
    AppCompatImageView,
    layout_width = "24dp",
    layout_height = "24dp",
    imageBitmap = Helpers.Static.materialIcon("chevron_right"),
    colorFilter = colors.onSurfaceVariant,
  }
)
