-- layout/pages/local_list/header.lua
-- 离线内容统计与列表标题

import "androidx.appcompat.widget.LinearLayoutCompat"

local L = Helpers.Layout
local colors = AppTheme.colors

return {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "wrap",
  L.card({
    clickable = false,
    cardBackgroundColor = colors.secondaryContainer,
    inner = { layout_width = "fill", minimumHeight = "108dp", gravity = "center_vertical" },
  },
    L.text(nil, AppTextStyle.titleMedium, "保存在这台设备上", { textColor = colors.onSecondaryContainer }),
    L.text("summary", AppTextStyle.bodyMedium, nil, { textColor = colors.onSecondaryContainer, layout_marginTop = AppSpacing.sm })
  ),
  L.text("section_title", AppTextStyle.titleMedium, "最近保存", {
    layout_marginStart = AppSpacing.content, layout_marginTop = AppSpacing.xl,
  }),
}
