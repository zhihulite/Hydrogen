-- layout/pages/question/header.lua
-- 话题、问题正文和回答列表标题

import "android.widget.HorizontalScrollView"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"
import "android.view.View"

local L = Helpers.Layout
return {
  LinearLayoutCompat,
  id = "question_header",
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "wrap_content",
  paddingStart = "16dp",
  paddingEnd = "16dp",
  {
    HorizontalScrollView,
    id = "topics_scroll",
    layout_width = "fill",
    layout_height = "wrap_content",
    visibility = View.GONE,
    {
      LinearLayoutCompat,
      id = "topics_container",
      orientation = "horizontal",
      layout_width = "wrap_content",
      layout_height = "wrap_content",
    },
  },
  L.text("question_title", AppTextStyle.titleLarge, nil, {
    layout_width = "fill",
    typeface = Fonts.bold,
    layout_margin = AppSpacing.md,
  }),
  L.text("excerpt", AppTextStyle.bodyLarge, nil, {
    layout_width = "fill",
    textSize = 17,
    maxLines = 4,
    ellipsize = "end",
    layout_margin = AppSpacing.md,
    visibility = View.GONE,
  }),
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap_content",
    gravity = "center_vertical",
    layout_margin = AppSpacing.md,
    {
      ShapeableImageView,
      id = "author_avatar",
      layout_width = "32dp",
      layout_height = "32dp",
      shapeAppearanceModel = L.circleShape(),
      visibility = View.GONE,
    },
    L.text("author_name", AppTextStyle.bodyMedium, nil, {
      layout_width = 0, layout_weight = 1, layout_marginStart = AppSpacing.md,
      maxLines = 1, ellipsize = "end", visibility = View.GONE,
    }),
    L.text("follower_count", AppTextStyle.bodyMedium, nil),
  },
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap_content",
    orientation = "horizontal",
    layout_marginTop = AppSpacing.md,
    {
      Helpers.MaterialWidgets.Button_Filled,
      id = "follow_btn",
      layout_width = 0,
      layout_weight = 1,
      layout_height = "wrap_content",
      minHeight = "52dp",
      text = "关注问题",
      enabled = false,
    },
    {
      Helpers.MaterialWidgets.Button_Tonal,
      id = "detail_btn",
      layout_width = "wrap",
      layout_height = "wrap_content",
      minHeight = "52dp",
      layout_marginStart = AppSpacing.sm,
      text = "查看详情",
      visibility = View.GONE,
    },
  },
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap_content",
    gravity = "center_vertical",
    layout_marginTop = "16dp",
    L.text("answer_count", AppTextStyle.titleMedium, "回答", {
      layout_width = 0, layout_weight = 1, layout_marginStart = AppSpacing.sm, typeface = Fonts.bold,
    }),
    {
      Helpers.MaterialWidgets.IconButton,
      id = "sort_btn",
      layout_width = "48dp",
      layout_height = "48dp",
      icon = Helpers.Static.materialDrawable("twotone_sort", 24, true),
      contentDescription = "回答排序",
    },
  },
}
