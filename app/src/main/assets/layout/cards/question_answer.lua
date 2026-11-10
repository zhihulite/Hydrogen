-- layout/cards/question_answer.lua
-- 问题回答列表项布局

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout

local circleShapeModel = L.circleShape()
return L.card({ inner = { layout_width = "fill" } },
{
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap_content",
  gravity = "center_vertical",
  {
    ShapeableImageView,
    id = "avatar",
    layout_width = "36dp",
    layout_height = "36dp",
    shapeAppearanceModel = circleShapeModel,
  },
  L.text("title", AppTextStyle.titleMedium, nil, { layout_width = 0, layout_weight = 1, layout_height = "wrap_content", layout_marginStart = "10dp" })
},
L.text("preview", AppTextStyle.bodyLarge, nil, { layout_width = "fill", layout_height = "wrap_content", layout_marginTop = AppSpacing.md, maxLines = 4, ellipsize = "end" }),
L.feedStats()
)
