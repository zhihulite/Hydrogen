-- layout/pages/feedback/main.lua
-- 常见问题与固定反馈入口

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.appbar.MaterialToolbar"

return {
  LinearLayoutCompat,
  id = "main_container",
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  backgroundColor = AppTheme.colors.surface,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    navigationContentDescription = "返回",
  },
  {
    RecyclerView,
    id = "recycler_view",
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
    clipToPadding = false,
  },
  Layouts.pages.feedback.items.button,
}
