-- layout/cards/follow_group.lua
-- 关注分组的来源、子列表和展开操作

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"
import "androidx.recyclerview.widget.RecyclerView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({ clickable = false, inner = { layout_width = "fill" } },
  {
    LinearLayoutCompat,
    layout_width = "fill",
    orientation = "horizontal",
    gravity = "center_vertical",
    {
      ShapeableImageView,
      id = "avatar",
      layout_width = "40dp",
      layout_height = "40dp",
      layout_marginEnd = AppSpacing.lg,
      scaleType = "centerCrop",
      shapeAppearanceModel = L.circleShape(),
    },
    L.text("action_text", AppTextStyle.bodyMedium, nil, {
      layout_width = 0, layout_weight = 1, maxLines = 2, ellipsize = "end",
    }),
  },
  {
    RecyclerView,
    id = "sub_list",
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginTop = AppSpacing.md,
    nestedScrollingEnabled = false,
  },
  {
    LinearLayoutCompat,
    id = "expand_btn_layout",
    orientation = "horizontal",
    layout_width = "fill",
    minHeight = "48dp",
    gravity = "center",
    L.text("expand_text", AppTextStyle.labelLarge, nil, { textColor = colors.primary }),
    {
      AppCompatImageView,
      id = "expand_icon",
      layout_width = "20dp",
      layout_height = "20dp",
      layout_marginStart = AppSpacing.sm,
      colorFilter = colors.primary,
    },
  }
)
