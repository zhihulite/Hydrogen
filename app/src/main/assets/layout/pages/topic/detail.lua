-- layout/pages/topic/detail.lua
-- 话题封面、统计、介绍与热门讨论

import "androidx.core.widget.NestedScrollView"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"
import "com.google.android.material.shape.ShapeAppearanceModel"
import "android.view.View"

local L = Helpers.Layout
local function metric(id, label)
  return {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    layout_height = "wrap_content",
    orientation = "vertical",
    L.text(id, AppTextStyle.titleMedium, nil),
    L.text(nil, AppTextStyle.bodyMedium, label),
  }
end

return {
  NestedScrollView,
  layout_width = "fill",
  layout_height = "fill",
  id = "detail_container",
  fillViewport = true,
  {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "fill",
    layout_height = "wrap_content",
    padding = "16dp",
    {
      ShapeableImageView,
      id = "detail_avatar",
      layout_width = "fill",
      layout_height = "178dp",
      scaleType = "centerCrop",
      shapeAppearanceModel = ShapeAppearanceModel.builder().setAllCornerSizes(dp2px(24)).build(),
      contentDescription = "查看话题图片",
    },
    L.text("detail_name", AppTextStyle.headlineMedium, nil, {
      typeface = Fonts.bold, layout_marginTop = "20dp", layout_marginStart = AppSpacing.md,
    }),
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap_content",
      layout_margin = AppSpacing.md,
      metric("detail_followers", "关注者"),
      metric("detail_questions", "问题"),
      metric("detail_best_answers", "精华"),
    },
    L.text("detail_intro", AppTextStyle.bodyLarge, nil, {
      layout_width = "fill", textSize = 17, layout_margin = AppSpacing.md,
    }),
    {
      Helpers.MaterialWidgets.Button_Filled,
      id = "follow_btn",
      layout_width = "fill",
      layout_height = "wrap_content",
      minHeight = "52dp",
      layout_marginTop = "16dp",
      text = "关注话题",
      enabled = false,
    },
    L.text("hot_title", AppTextStyle.titleMedium, "热门讨论", {
      layout_marginTop = "24dp", layout_marginBottom = AppSpacing.md,
      layout_marginStart = AppSpacing.sm, typeface = Fonts.bold, visibility = View.GONE,
    }),
    {
      LinearLayoutCompat,
      id = "hot_list",
      orientation = "vertical",
      layout_width = "fill",
      layout_height = "wrap_content",
    },
  },
}
