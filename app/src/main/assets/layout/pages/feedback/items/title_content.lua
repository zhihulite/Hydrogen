-- layout/pages/feedback/items/title_content.lua
-- 帮助页标题和 WebView 排查提示

import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout
local colors = AppTheme.colors

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  orientation = "vertical",
  paddingTop = AppSpacing.xl,
  paddingBottom = AppSpacing.xl,
  L.text(nil, AppTextStyle.headlineSmall, "遇到什么问题了？", {
    layout_marginStart = AppSpacing.content,
    layout_marginEnd = AppSpacing.content,
    typeface = Fonts.bold,
  }),
  L.text(nil, AppTextStyle.bodyLarge, "先看看常见问题，也可以直接反馈。", {
    layout_marginStart = AppSpacing.content,
    layout_marginEnd = AppSpacing.content,
    layout_marginTop = AppSpacing.md,
    layout_marginBottom = AppSpacing.lg,
    textColor = colors.onSurfaceVariant,
  }),
  L.card({
    clickable = false,
    radius = "24dp",
    cardBackgroundColor = colors.secondaryContainer,
    inner = { layout_width = "fill", padding = "20dp" },
  },
    L.text(nil, AppTextStyle.titleLarge, "网页或视频无法加载", { textColor = colors.onSecondaryContainer }),
    L.text(nil, AppTextStyle.bodyLarge, "请先更新系统 WebView。已安装 Chrome 的设备也可以在「设置 → 开发者」中切换 WebView，重启后再试。", {
      layout_marginTop = AppSpacing.md,
      textColor = colors.onSecondaryContainer,
    })
  ),
}
