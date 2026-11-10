-- layout/pages/people_list/main.lua
-- 用户列表与可横向滚动的关系筛选条

import "android.widget.HorizontalScrollView"
import "io.github.zhihulite.hydrogen.FixedChipGroup"

local page = Helpers.Layout.listPage({
  toolbar = "toolbar",
  refreshId = "swipe_refresh",
  recyclerId = "recycler_view",
})

table.insert(page, 3, {
  HorizontalScrollView,
  id = "filter_scroll",
  layout_width = "fill",
  layout_height = "wrap",
  layout_marginBottom = AppSpacing.md,
  horizontalScrollBarEnabled = false,
  {
    FixedChipGroup,
    id = "filters",
    layout_width = "wrap",
    layout_height = "wrap",
    paddingStart = AppCardStyle.basic.marginLeft,
    paddingEnd = AppCardStyle.basic.marginRight,
    singleLine = true,
    singleSelection = true,
    selectionRequired = true,
    chipSpacingHorizontal = AppSpacing.md,
  },
})

return page
