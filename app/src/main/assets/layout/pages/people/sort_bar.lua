-- layout/pages/people/sort_bar.lua
-- 回答排序栏：suggestion chip 展示当前排序，点击弹菜单切换

import "androidx.appcompat.widget.LinearLayoutCompat"

local colors = AppTheme.colors

return {
  LinearLayoutCompat,
  id = "sort_bar",
  layout_width = "fill",
  layout_height = "wrap_content",
  orientation = "horizontal",
  gravity = "center_vertical",
  paddingStart = "16dp",
  paddingEnd = "16dp",
  paddingTop = "8dp",
  paddingBottom = "8dp",
  backgroundColor = colors.surface,
  {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    layout_height = "wrap",
  },
  {
    Helpers.MaterialWidgets.Chip_Suggestion,
    id = "sort_btn",
    layout_width = "wrap",
    layout_height = "wrap",
    text = "排序",
    textSize = AppTextStyle.labelLarge.size,
    checkable = false,
  },
}
