-- layout/pages/home/tabs/followed.lua
-- 关注动态的筛选栏与内容分页：TabLayout 仅驱动 ViewPager，视觉由平分宽度的 chip 承担

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.tabs.TabLayout"

-- pagerPage 结构：{ class, tab, pager }
local page = Helpers.Layout.pagerPage({
  tabId = "sub_tab_layout",
  pagerId = "sub_view_pager",
  tabMode = TabLayout.MODE_FIXED,
  tabGravity = TabLayout.GRAVITY_FILL,
  tabHeight = "48dp",
})

-- tab 在 index 2，保留以驱动 PageTool 联动，但不显示
page[2].visibility = View.GONE

-- 视觉筛选栏：三个 chip 平分整行，插到 class 之后、tab 之前
local chips = {
  LinearLayoutCompat,
  id = "filter_chips",
  orientation = "horizontal",
  layout_width = "fill",
  layout_height = "48dp",
  paddingStart = AppSpacing.md,
  paddingEnd = AppSpacing.md,
}
local names = { "精选", "最新", "想法" }
for i, name in ipairs(names) do
  chips[#chips + 1] = {
    Helpers.MaterialWidgets.Chip_Suggestion,
    id = "filter_chip_" .. i,
    layout_width = 0,
    layout_weight = 1,
    layout_height = "wrap",
    text = name,
    textSize = AppTextStyle.labelLarge.size,
    layout_marginEnd = i < #names and AppSpacing.sm or 0,
  }
end
table.insert(page, 2, chips)

return page
