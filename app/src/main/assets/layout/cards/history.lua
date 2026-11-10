-- layout/cards/history.lua
-- 历史记录卡片

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"
import "android.view.View"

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
      imageBitmap = Helpers.Static.materialIcon("twotone_history"),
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
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_marginTop = AppSpacing.sm,
      L.text("type_text", AppTextStyle.bodyMedium),
      L.text("preview", AppTextStyle.bodyMedium, nil, {
        layout_width = 0, layout_weight = 1, maxLines = 1, ellipsize = "end", visibility = View.GONE,
      }),
    },
  },
  {
    AppCompatImageView,
    layout_width = "24dp",
    layout_height = "24dp",
    imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
    colorFilter = colors.onSurfaceVariant,
  }
)
