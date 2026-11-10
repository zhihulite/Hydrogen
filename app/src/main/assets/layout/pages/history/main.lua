-- layout/pages/history/main.lua
-- 历史记录页面主布局

local L = Helpers.Layout

local page = L.listPage({
  toolbar = "toolbar",
  tabsId = "tab_layout",
  refreshId = "swipe_refresh",
  recyclerId = "recycler_view",
  empty = L.emptyState({
    icon = Helpers.Static.materialIcon("twotone_history"),
    iconTint = AppTheme.colors.onSurfaceVariant,
    title = "暂无历史记录",
    subtitle = "浏览过的内容会显示在这里",
  }),
})

table.insert(page, #page - 1, L.text("section_title", AppTextStyle.titleMedium, "最近浏览", {
  layout_marginStart = AppSpacing.content,
  layout_marginTop = AppSpacing.md,
  layout_marginBottom = AppSpacing.md,
}))
return page
