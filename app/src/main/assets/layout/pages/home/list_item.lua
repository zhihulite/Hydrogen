-- layout/pages/home/list_item.lua
-- 抽屉、日报和我的关注共用的分组列表行

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"
import "com.google.android.material.shape.ShapeAppearanceModel"

local L = Helpers.Layout
local colors = AppTheme.colors
local M = {}
local shapes = {}

--- 设置分组首尾大圆角与组内小圆角
--- @param card MaterialCardView 列表卡片
--- @param first boolean 分组首行
--- @param last boolean 分组末行
function M.shape(card, first, last)
  local top, bottom = first and 28 or 8, last and 28 or 8
  local key = top * 100 + bottom
  if not shapes[key] then
    local builder = ShapeAppearanceModel.builder()
    builder.setTopLeftCornerSize(dp2px(top))
    builder.setTopRightCornerSize(dp2px(top))
    builder.setBottomLeftCornerSize(dp2px(bottom))
    builder.setBottomRightCornerSize(dp2px(bottom))
    shapes[key] = builder.build()
  end
  card.shapeAppearanceModel = shapes[key]
end

M.layout = L.card({
  horizontal = true,
  layout_marginTop = "3dp",
  inner = {
    layout_width = "fill", gravity = "center_vertical", minHeight = "72dp",
    paddingTop = AppSpacing.md, paddingBottom = AppSpacing.md,
  },
},
  {
    MaterialCardView,
    layout_width = "40dp",
    layout_height = "40dp",
    radius = "20dp",
    strokeWidth = 0,
    cardElevation = 0,
    cardBackgroundColor = colors.primaryContainer,
    {
      AppCompatImageView,
      id = "icon",
      layout_width = "24dp",
      layout_height = "24dp",
      layout_gravity = "center",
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
    L.text("title", AppTextStyle.bodyLarge, nil, { maxLines = 3, ellipsize = "end" }),
    L.text("subtitle", AppTextStyle.bodyMedium, nil, {
      textColor = colors.onSurfaceVariant, maxLines = 2, ellipsize = "end", visibility = View.GONE,
    }),
  },
  {
    AppCompatImageView,
    layout_width = "24dp",
    layout_height = "24dp",
    imageBitmap = Helpers.Static.materialIcon("twotone_chevron_right"),
    colorFilter = colors.onSurfaceVariant,
  }
)

return M
