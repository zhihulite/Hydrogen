-- layout/pages/search_result/main.lua
-- 结果页搜索入口与单选筛选条

import "android.content.res.ColorStateList"
import "android.view.View"
import "android.widget.HorizontalScrollView"
import "androidx.appcompat.widget.AppCompatImageView"
import "io.github.zhihulite.hydrogen.FixedChipGroup"

local L = Helpers.Layout
local colors = AppTheme.colors
local style = AppCardStyle.basic
local page = L.listPage({
  toolbar = "toolbar",
  refreshId = "swipe_refresh",
  recyclerId = "recycler_view",
})

table.insert(page, 3, L.card({
  id = "query_bar",
  horizontal = true,
  cardBackgroundColor = colors.surfaceContainerHigh,
  radius = "28dp",
  layout_marginTop = 0,
  focusable = true,
  inner = {
    layout_width = "fill",
    minHeight = "56dp",
    gravity = "center_vertical",
    paddingStart = AppSpacing.md,
    paddingEnd = AppSpacing.md,
    paddingTop = 0,
    paddingBottom = 0,
  },
}, {
  AppCompatImageView,
  layout_width = "24dp",
  layout_height = "24dp",
  layout_marginStart = AppSpacing.md,
  imageBitmap = Helpers.Static.materialIcon("twotone_search"),
  colorFilter = colors.onSurfaceVariant,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
}, L.text("query", AppTextStyle.bodyLarge, nil, {
  layout_width = 0,
  layout_weight = 1,
  layout_marginStart = AppSpacing.xl,
  maxLines = 1,
  ellipsize = "end",
}), {
  Helpers.MaterialWidgets.IconButton_Small,
  id = "clear_btn",
  layout_width = "48dp",
  layout_height = "48dp",
  icon = Helpers.Static.materialDrawable("twotone_close", 24, true),
  iconTint = ColorStateList.valueOf(colors.onSurfaceVariant),
  contentDescription = "清空搜索内容",
}))

table.insert(page, 4, {
  HorizontalScrollView,
  id = "filter_scroll",
  layout_width = "fill",
  layout_height = "wrap",
  layout_marginTop = AppSpacing.md,
  fillViewport = true,
  horizontalScrollBarEnabled = false,
  {
    FixedChipGroup,
    id = "filters",
    layout_width = "wrap",
    layout_height = "wrap",
    paddingStart = style.marginLeft,
    paddingEnd = style.marginRight,
    singleLine = true,
    singleSelection = true,
    selectionRequired = true,
    chipSpacingHorizontal = AppSpacing.md,
  },
})

return page
