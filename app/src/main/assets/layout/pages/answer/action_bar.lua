-- layout/pages/answer/action_bar.lua
-- 阅读页四等分悬浮栏

import "com.google.android.material.floatingtoolbar.FloatingToolbarLayout"
import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"

local colors = AppTheme.colors
local function action(key, icon, label)
  return {
    LinearLayoutCompat,
    id = key .. "_btn",
    layout_width = 0,
    layout_weight = 1,
    layout_height = "fill",
    orientation = "vertical",
    gravity = "center",
    focusable = true,
    contentDescription = label,
    {
      AppCompatImageView,
      id = key .. "_icon",
      layout_width = "24dp",
      layout_height = "24dp",
      imageBitmap = Helpers.Static.materialIcon(icon),
      colorFilter = colors.onSurfaceVariant,
    },
    Helpers.Layout.text(key .. "_count", AppTextStyle.labelMedium, nil, {
      layout_width = "fill",
      gravity = "center",
      textAlignment = View.TEXT_ALIGNMENT_CENTER,
      textColor = colors.onSurfaceVariant,
      maxLines = 1,
      ellipsize = "end",
    }),
  }
end

return {
  FloatingToolbarLayout,
  id = "floating_toolbar",
  layout_width = "wrap_content",
  layout_height = "64dp",
  layout_gravity = "bottom|center_horizontal",
  layout_marginBottom = "16dp",
  layout_behavior = "@string/hide_bottom_view_on_scroll_behavior",
  padding = "8dp",
  {
    LinearLayoutCompat,
    id = "floating_toolbar_content",
    layout_width = "208dp",
    layout_height = "48dp",
    layout_gravity = "center",
    gravity = "center",
    orientation = "horizontal",
    action("vote", "outline_thumb_up", "赞同"),
    action("thank", "outline_favorite_border", "感谢"),
    action("collect", "outline_bookmark_border", "收藏"),
    action("comment", "twotone_message", "评论"),
  },
}
