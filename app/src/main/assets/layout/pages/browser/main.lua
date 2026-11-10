-- layout/pages/browser/main.lua
-- 浏览器操作区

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
      child.layout_marginStart = "16dp"
      child.layout_marginEnd = "16dp"
     elseif child.id == "swipe_refresh" then
      child.layout_height = 0
      child.layout_weight = 1
    end
  end
end
return page
