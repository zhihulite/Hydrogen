-- layout/pages/answer/main.lua
-- 回答阅读页、浮动操作栏与滚动按钮

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.coordinatorlayout.widget.CoordinatorLayout"
import "com.google.android.material.appbar.AppBarLayout"
import "com.google.android.material.appbar.MaterialToolbar"
import "androidx.viewpager2.widget.ViewPager2"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.card.MaterialCardView"
import "android.content.res.ColorStateList"
import "android.view.View"

local colors = AppTheme.colors

local function scrollButton(direction, label)
  return {
    Helpers.MaterialWidgets.IconButton_Small,
    id = "scroll_" .. direction,
    layout_width = "48dp",
    layout_height = "48dp",
    icon = Helpers.Static.materialDrawable("twotone_keyboard_arrow_" .. direction, 24, true),
    iconTint = ColorStateList.valueOf(colors.primary),
    contentDescription = label,
  }
end

local floatScrollButtons = {
  MaterialCardView,
  id = "float_scroll_container",
  layout_width = "wrap_content",
  layout_height = "wrap_content",
  layout_gravity = "end|bottom",
  layout_marginEnd = AppSpacing.xl,
  layout_marginBottom = "100dp",
  radius = "24dp",
  strokeWidth = 0,
  cardElevation = "2dp",
  cardBackgroundColor = colors.surfaceContainerHigh,
  visibility = View.GONE,
  {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "wrap_content",
    layout_height = "wrap_content",
    gravity = "center",
    scrollButton("up", "向上滚动"),
    scrollButton("down", "向下滚动"),
  },
}

return {
  CoordinatorLayout,
  layout_width = "fill",
  layout_height = "fill",
  id = "main_container",
  backgroundColor = colors.surface,
  {
    LinearLayoutCompat,
    id = "answer_content",
    orientation = "vertical",
    layout_width = "fill",
    layout_height = "fill",
    {
      AppBarLayout,
    id = "appbar",
    layout_scrollFlags = 0,
    layout_width = "fill",
    layout_height = "wrap_content",
    backgroundColor = colors.surface,
    {
      MaterialToolbar,
      id = "toolbar",
      layout_width = "fill",
      layout_height = "64dp",

        navigationContentDescription = "返回",
      },
    },
    {
      ViewPager2,
      id = "view_pager",
      layout_width = "fill",
      layout_height = 0,
      layout_weight = 1,
    },
  },
  Layouts.pages.answer.action_bar,
  floatScrollButtons,
}
