-- layout/pages/home/page_home.lua
-- 固定主栏目与独立滑动的内容页

import "com.google.android.material.tabs.TabLayout"
import "android.view.View"

local page = Helpers.Layout.pagerPage({ tabMode = TabLayout.MODE_FIXED, tabHeight = "48dp" })
local tabs = page[2]
tabs.backgroundColor = AppTheme.colors.surface
tabs.tabIndicatorFullWidth = false
table.insert(page, 3, {
  View,
  layout_width = "fill",
  layout_height = "1dp",
  backgroundColor = AppTheme.colors.outlineVariant,
})
return page
