-- layout/pages/search/main.lua
-- 搜索输入、历史与热榜，输入时切换为建议列表

import "android.view.View"
import "android.content.res.ColorStateList"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.SearchView"
import "androidx.core.widget.NestedScrollView"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.card.MaterialCardView"
import "io.github.zhihulite.hydrogen.FixedChipGroup"

local L = Helpers.Layout
local colors = AppTheme.colors
local style = AppCardStyle.basic
local widgets = Helpers.MaterialWidgets

local function section(id, title, actionId, action, description, ...)
  return {
    LinearLayoutCompat,
    id = id .. "_section",
    layout_width = "fill",
    layout_height = "wrap",
    orientation = "vertical",
    layout_marginTop = AppSpacing.md,
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap",
      gravity = "center_vertical",
      L.text(id .. "_title", AppTextStyle.titleMedium, title, {
        layout_width = 0,
        layout_weight = 1,
        typeface = Fonts.bold,
      }),
      {
        widgets.IconButton_Small,
        id = actionId,
        layout_width = "48dp",
        layout_height = "48dp",
        icon = Helpers.Static.materialDrawable(action, 24, true),
        iconTint = ColorStateList.valueOf(colors.onSurfaceVariant),
        contentDescription = description,
      },
    },
    ...
  }
end

local function list(id)
  return {
    RecyclerView,
    id = id,
    layout_width = "fill",
    layout_height = "wrap",
    nestedScrollingEnabled = false,
  }
end

local function status(id)
  return L.text(id, AppTextStyle.bodyMedium, nil, {
    layout_width = "fill",
    minHeight = "56dp",
    gravity = "center",
    accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE,
    visibility = View.GONE,
  })
end

return {
  LinearLayoutCompat,
  id = "main_container",
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  backgroundColor = colors.background,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    minHeight = "64dp",
    navigationContentDescription = "返回",
  },
  {
    MaterialCardView,
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginStart = style.marginLeft,
    layout_marginEnd = style.marginRight,
    layout_marginBottom = AppSpacing.sm,
    radius = "28dp",
    cardBackgroundColor = colors.surfaceContainerHigh,
    cardElevation = 0,
    strokeWidth = 0,
    {
      SearchView,
      id = "search_view",
      layout_width = "fill",
      layout_height = "56dp",
      queryHint = "搜索知乎内容",
      iconifiedByDefault = false,
    },
  },
  {
    NestedScrollView,
    id = "scroll",
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
    {
      LinearLayoutCompat,
      orientation = "vertical",
      layout_width = "fill",
      layout_height = "wrap",
      paddingStart = style.marginLeft,
      paddingEnd = style.marginRight,
      paddingBottom = AppSpacing.xl,
      {
        LinearLayoutCompat,
        id = "main_content",
        orientation = "vertical",
        layout_width = "fill",
        layout_height = "wrap",
        section("history", "搜索历史", "clear_btn", "twotone_delete", "清空搜索历史", {
          FixedChipGroup,
          id = "chip_group",
          layout_width = "fill",
          layout_height = "wrap",
          chipSpacingHorizontal = AppSpacing.md,
          chipSpacingVertical = 0,
        }),
        section("hot", "热门搜索", "refresh_btn", "twotone_refresh", "刷新热门搜索",
          status("hot_status"), list("hot_grid")),
      },
      {
        LinearLayoutCompat,
        id = "suggest_content",
        orientation = "vertical",
        layout_width = "fill",
        layout_height = "wrap",
        layout_marginTop = AppSpacing.md,
        visibility = View.GONE,
        list("suggest_list"),
        status("suggest_status"),
        {
          widgets.Button_Filled_Medium_Round,
          id = "submit_btn",
          layout_width = "fill",
          layout_height = "wrap",
          layout_marginTop = AppSpacing.xl,
          minHeight = "56dp",
          maxLines = 1,
          ellipsize = "end",
          icon = Helpers.Static.materialDrawable("twotone_search", 24, true),
        },
      },
    },
  },
}
