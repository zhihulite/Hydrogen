-- layout/common/reading_skeleton.lua
-- 阅读页的标题、作者、正文与配图占位

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout
local spacing = AppSpacing
local layout = {
  LinearLayoutCompat,
  id = "reading_skeleton",
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  backgroundColor = AppTheme.colors.surface,
  importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
  paddingStart = spacing.content,
  paddingEnd = spacing.content,
  paddingTop = spacing.xl,
  L.skeletonBar(84, "24dp"),
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginTop = spacing.xl,
    orientation = "horizontal",
    gravity = "center_vertical",
    padding = spacing.xl,
    L.skeletonBar("40dp", "40dp", { radius = "20dp" }),
    {
      LinearLayoutCompat,
      layout_width = 0,
      layout_height = "wrap",
      layout_weight = 1,
      layout_marginStart = spacing.lg,
      orientation = "vertical",
      L.skeletonBar(32, "16dp"),
      L.skeletonBar(66, "12dp", { layout_marginTop = spacing.md }),
    },
  },
}
for _, width in ipairs({ 94, 100, 73, 0, 88, 100, 96, 62 }) do
  if width == 0 then
    layout[#layout + 1] = L.skeletonBar("fill", "174dp", { radius = "24dp", layout_marginTop = spacing.xl })
   else
    layout[#layout + 1] = L.skeletonBar(width, "14dp", { layout_marginTop = spacing.xl })
  end
end
return layout
