-- layout/pages/people_more/collections.lua
-- 更多内容的收藏夹、专栏和视频合集分页

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.tabs.TabLayout"

return {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "fill",
  id = "main_container",
  backgroundColor = AppTheme.colors.background,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    minHeight = "64dp",
    navigationContentDescription = "返回",
  },
  Helpers.Layout.pagerPage({ tabMode = TabLayout.MODE_FIXED, tabHeight = "48dp" }),
}
