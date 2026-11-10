-- layout/pages/settings/main.lua
-- 设置页面主布局

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.card.MaterialCardView"
import "androidx.appcompat.widget.AppCompatImageView"
import "android.content.res.ColorStateList"
import "android.view.View"

local L = Helpers.Layout
local colors = AppTheme.colors
local style = AppCardStyle.setting

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  id = "main_container",
  backgroundColor = colors.background,
  focusableInTouchMode = true,
  clipToPadding = false,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    navigationContentDescription = "返回",
  },
  {
    MaterialCardView,
    id = "search_container",
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginStart = style.marginLeft,
    layout_marginEnd = style.marginRight,
    layout_marginBottom = AppSpacing.sm,
    radius = "28dp",
    strokeWidth = 0,
    cardElevation = 0,
    cardBackgroundColor = colors.surfaceContainerHigh,
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap",
      orientation = "horizontal",
      gravity = "center_vertical",
      paddingStart = style.innerPaddingLeft,
      paddingEnd = AppSpacing.sm,
      minHeight = "56dp",
      {
        AppCompatImageView,
        layout_width = "24dp",
        layout_height = "24dp",
        layout_marginEnd = AppSpacing.md,
        imageBitmap = Helpers.Static.materialIcon("twotone_search"),
        colorFilter = colors.onSurfaceVariant,
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
      },
      L.edit("search_input", AppTextStyle.bodyLarge, "搜索设置项", {
        layout_width = 0,
        layout_weight = 1,
        layout_height = "wrap",
        minHeight = "48dp",
        backgroundColor = 0,
        hintTextColor = colors.onSurfaceVariant,
        singleLine = true,
      }),
      {
        Helpers.MaterialWidgets.IconButton_Small,
        id = "search_clear_btn",
        visibility = View.GONE,
        layout_width = "48dp",
        layout_height = "48dp",
        icon = Helpers.Static.materialDrawable("twotone_close", 24, true),
        iconTint = ColorStateList.valueOf(colors.primary),
        contentDescription = "清空搜索内容",
      },
    },
  },
  {
    RecyclerView,
    id = "recycler_view",
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
    clipToPadding = false,
  },
  L.emptyState({
    id = "empty_view",
    icon = Helpers.Static.materialIcon("twotone_search"),
    iconTint = colors.onSurfaceVariant,
    title = "未找到设置项",
    subtitle = "换个关键词试试",
  }),
}
