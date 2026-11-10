-- layout/pages/local_content/main.lua
-- 离线阅读与保存操作区

import "com.google.android.material.button.MaterialButton"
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
local L = Helpers.Layout
table.insert(page, 4, L.text("reading_title", AppTextStyle.titleLarge, nil, {
  layout_marginStart = "24dp", layout_marginEnd = "24dp", layout_marginTop = AppSpacing.md,
  typeface = Fonts.bold, maxLines = 2, ellipsize = "end",
}))
table.insert(page, 5, L.text("reading_meta", AppTextStyle.bodyMedium, nil, {
  layout_marginStart = "24dp", layout_marginEnd = "24dp", layout_marginTop = AppSpacing.md,
  layout_marginBottom = "16dp", maxLines = 1, ellipsize = "end",
}))
page[#page + 1] = {
  Helpers.MaterialWidgets.Button_Tonal,
  id = "open_btn",
  layout_width = "fill",
  layout_height = "wrap_content",
  layout_marginStart = "16dp",
  layout_marginEnd = "16dp",
  layout_marginTop = AppSpacing.md,
  layout_marginBottom = "16dp",
  minHeight = "52dp",
  text = "查看原回答",
  iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
  icon = Helpers.Static.materialDrawable("twotone_open_in_new", 20, true),
}
return page
