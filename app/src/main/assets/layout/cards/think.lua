-- layout/cards/think.lua
-- 想法作者、正文、配图和互动统计

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"
import "com.google.android.material.shape.ShapeAppearanceModel"

local L = Helpers.Layout
local colors = AppTheme.colors
local shape = ShapeAppearanceModel.builder().setAllCornerSizes(dp2px(24)).build()

return L.card({
  cardBackgroundColor = colors.surface,
  inner = { layout_width = "fill", paddingStart = 0, paddingEnd = 0, paddingTop = 0 },
},
  {
    LinearLayoutCompat,
    id = "author_row",
    layout_width = "fill",
    layout_height = "wrap",
    minHeight = "72dp",
    gravity = "center_vertical",
    orientation = "horizontal",
    {
      ShapeableImageView,
      id = "avatar",
      layout_width = "40dp",
      layout_height = "40dp",
      shapeAppearanceModel = L.circleShape(),
      scaleType = "centerCrop",
    },
    {
      LinearLayoutCompat,
      layout_width = 0,
      layout_weight = 1,
      layout_marginStart = AppSpacing.lg,
      orientation = "vertical",
      L.text("author", AppTextStyle.titleMedium, nil, { maxLines = 1, ellipsize = "end" }),
      L.text("time", AppTextStyle.bodyMedium, nil, { textColor = colors.onSurfaceVariant }),
    },
    {
      AppCompatImageView,
      id = "chevron",
      layout_width = "24dp",
      layout_height = "24dp",
      imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
      colorFilter = colors.onSurfaceVariant,
    },
  },
  L.text("title", AppTextStyle.bodyLarge, nil, {
    layout_width = "fill", textSize = 17, maxLines = 10, ellipsize = "end",
  }),
  {
    ShapeableImageView,
    id = "image",
    layout_width = "fill",
    layout_height = "258dp",
    layout_marginTop = AppSpacing.lg,
    scaleType = "centerCrop",
    shapeAppearanceModel = shape,
    visibility = View.GONE,
  },
  L.text("meta", AppTextStyle.bodyMedium, nil, {
    layout_marginTop = AppSpacing.lg, textColor = colors.onSurfaceVariant,
  })
)
