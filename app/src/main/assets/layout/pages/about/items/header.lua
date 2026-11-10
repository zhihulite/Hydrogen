-- layout/pages/about/items/header.lua
-- 关于页面头部（应用图标、名称与更新检查）

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  gravity = "center",
  orientation = "vertical",
  padding = "24dp",
  {
    ShapeableImageView,
    id = "icon",
    layout_width = "88dp",
    layout_height = "88dp",
    imageDrawable = activity.packageManager.getApplicationIcon(activity.packageName),
    layout_marginBottom = AppSpacing.xl,
  },
  L.text("name", AppTextStyle.headlineMedium, AppInfo.name, { typeface = Fonts.bold }),
  {
    Helpers.MaterialWidgets.Button_Text,
    id = "version",
    layout_width = "wrap",
    layout_height = "wrap",
    minHeight = "48dp",
    text = string.format("%s · 检查更新", AppInfo.versionName),
  },
}
