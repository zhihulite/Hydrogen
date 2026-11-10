-- layout/pages/settings/dialogs/home_tab_order.lua
-- 主页栏目排序弹窗

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.recyclerview.widget.RecyclerView"

return {
  LinearLayoutCompat,
  orientation = "vertical",
  Helpers.Layout.card({
    id = "instructions",
    clickable = false,
    cardBackgroundColor = AppTheme.colors.secondaryContainer,
    inner = { layout_width = "fill", padding = AppSpacing.xl },
  },
    Helpers.Layout.text(nil, AppTextStyle.titleMedium, "主页显示哪些栏目？", {
      textColor = AppTheme.colors.onSecondaryContainer,
    }),
    Helpers.Layout.text(nil, AppTextStyle.bodyMedium, "长按拖动栏目调整顺序或启用状态，点选已启用的栏目作为启动页。", {
      textColor = AppTheme.colors.onSecondaryContainer,
      layout_marginTop = AppSpacing.sm,
    })
  ),
  {
    RecyclerView,
    id = "recycler",
    layout_width = "fill",
    layout_height = "wrap_content",
  }
}
