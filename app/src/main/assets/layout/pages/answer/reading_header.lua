-- layout/pages/answer/reading_header.lua
-- 与网页正文联动的阅读标题和作者卡

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"
import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout
local colors = AppTheme.colors

local circleShapeModel = L.circleShape()
return {
  LinearLayoutCompat,
  id = "user_card_wrapper",
  layout_width = "fill",
  layout_height = "wrap_content",
  orientation = "vertical",
  backgroundColor = colors.surface,
  paddingBottom = "12dp",
  {
    MaterialCardView,
    id = "user_card",
    layout_width = "fill",
    layout_height = "wrap_content",
    layout_marginStart = "16dp",
    layout_marginEnd = "16dp",
    radius = "24dp",
    strokeWidth = 0,
    cardElevation = 0,
    cardBackgroundColor = colors.surfaceContainerLow,
    focusable = true,
    {
      LinearLayoutCompat,
      id = "userinfo",
      layout_width = "fill",
      layout_height = "wrap_content",
      orientation = "horizontal",
      gravity = "center_vertical",
      padding = "16dp",
      {
        ShapeableImageView,
        id = "user_avatar",
        layout_width = "40dp",
        layout_height = "40dp",
        shapeAppearanceModel = circleShapeModel,
      },
      {
        LinearLayoutCompat,
        layout_width = 0,
        layout_weight = 1,
        layout_height = "wrap_content",
        orientation = "vertical",
        layout_marginStart = AppSpacing.lg,
        L.text("user_name", AppTextStyle.titleMedium, nil, { layout_width = "wrap", maxLines = 1, ellipsize = "end" }),
        L.text("user_headline", AppTextStyle.bodyMedium, nil, { layout_width = "wrap", maxLines = 1, ellipsize = "end", layout_marginTop = AppSpacing.xs }),
      },
      {
        AppCompatImageView,
        id = "author_arrow",
        layout_width = "24dp",
        layout_height = "24dp",
        layout_marginStart = AppSpacing.md,
        imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
        colorFilter = colors.onSurfaceVariant,
      },
    },
  },
}
