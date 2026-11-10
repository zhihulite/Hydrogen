-- layout/cards/collection_tab.lua
-- 收藏 Tab 卡片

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
      imageBitmap = Helpers.Static.materialIcon("twotone_bookmark"),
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
    {
      LinearLayoutCompat,
      layout_width = "fill",
      gravity = "center_vertical",
      L.text("title", AppTextStyle.titleMedium, nil, {
        layout_width = 0, layout_weight = 1, maxLines = 2, ellipsize = "end",
      }),
      {
        AppCompatImageView,
        id = "lock_icon",
        layout_width = "16dp",
        layout_height = "16dp",
        contentDescription = "仅自己可见",
        imageBitmap = Helpers.Static.materialIcon("twotone_lock"),
        colorFilter = colors.onSurfaceVariant,
        visibility = View.GONE,
      },
    },
    L.text("preview", AppTextStyle.bodyMedium, nil, { layout_marginTop = AppSpacing.sm, maxLines = 2, ellipsize = "end" }),
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_marginTop = AppSpacing.sm,
      L.text("item_count", AppTextStyle.bodySmall),
      L.text("follower_count", AppTextStyle.bodySmall, nil, { layout_marginStart = AppSpacing.md }),
      L.text("creator_name", AppTextStyle.bodySmall, nil, {
        layout_marginStart = AppSpacing.md, layout_width = 0, layout_weight = 1, maxLines = 1, ellipsize = "end",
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
