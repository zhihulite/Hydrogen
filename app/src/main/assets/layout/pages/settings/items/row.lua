-- layout/pages/settings/items/row.lua
-- 设置分组内的标题、摘要和操作控件

import "androidx.appcompat.widget.LinearLayoutCompat"
import "android.view.View"
import "androidx.appcompat.widget.AppCompatImageView"

local L = Helpers.Layout

--- @param control table 操作控件布局
--- @param below boolean|nil 控件是否独占下方一行
--- @return table
return function(control, below)
  local labels = {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = 0,
    layout_height = "wrap",
    layout_weight = 1,
    L.text("title", AppTextStyle.titleMedium),
    L.text("summary", AppTextStyle.bodyMedium, nil, {
      layout_marginTop = AppSpacing.sm,
      visibility = View.GONE,
    }),
  }
  local line = {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap",
    orientation = "horizontal",
    gravity = "center_vertical",
    {
      AppCompatImageView,
      id = "leading_icon",
      layout_width = "24dp",
      layout_height = "24dp",
      layout_marginEnd = AppSpacing.xl,
      colorFilter = AppTheme.colors.onSurfaceVariant,
      importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
    },
    labels,
  }
  if not below then line[#line + 1] = control end
  local options = {
    style = "setting",
    radius = "16dp",
    clickable = not below,
    inner = {
      layout_width = "fill",
      layout_height = "wrap",
      gravity = "center_vertical",
      minHeight = "72dp",
      paddingTop = AppSpacing.lg,
      paddingBottom = below and AppSpacing.sm or AppSpacing.lg,
    },
  }
  if below then return L.card(options, line, control) end
  return L.card(options, line)
end
