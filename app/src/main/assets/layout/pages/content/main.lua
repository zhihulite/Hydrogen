-- layout/pages/content/main.lua
-- 专栏阅读与通用内容 WebView

import "androidx.coordinatorlayout.widget.CoordinatorLayout"
import "android.view.View"

local page = table.clone(Layouts.common.webview_page)
page.backgroundColor = AppTheme.colors.surface
for _, child in ipairs(page) do
  if type(child) == "table" then
    if child.id == "toolbar" then
      child.layout_height = "64dp"
      child.navigationContentDescription = "返回"
     elseif child.id == "progress_bar" then
      child[1] = Helpers.MaterialWidgets.LinearProgress_Wavy
      child.layout_height = "wrap_content"
    end
  end
end
local header = table.clone(Layouts.pages.answer.reading_header)
header.visibility = View.GONE
local actions = table.clone(Layouts.pages.answer.action_bar)
actions.visibility = View.GONE
local reader = {
  CoordinatorLayout,
  layout_width = "fill",
  layout_height = 0,
  layout_weight = 1,
  table.remove(page),
  header,
  Layouts.common.reading_skeleton,
  actions,
  {
    Helpers.MaterialWidgets.Button_Tonal,
    id = "retry_btn",
    layout_gravity = "center",
    layout_width = "wrap_content",
    layout_height = "wrap_content",
    text = "加载失败，点击重试",
    visibility = View.GONE,
  },
}
page[#page + 1] = reader
return page
