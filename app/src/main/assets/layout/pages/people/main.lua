-- layout/pages/people/main.lua
-- 居中资料卡随页面折叠，标签栏吸顶

import "com.google.android.material.button.MaterialButton"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"
import "androidx.viewpager.widget.ViewPager"
import "com.google.android.material.tabs.TabLayout"
import "com.google.android.material.appbar.AppBarLayout"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.card.MaterialCardView"
import "android.view.View"
import "androidx.coordinatorlayout.widget.CoordinatorLayout"

local L = Helpers.Layout
local widgets = Helpers.MaterialWidgets
local colors = AppTheme.colors
local style = AppCardStyle.basic

local function statistic(key, label)
  return {
    MaterialCardView,
    id = key .. "_card",
    layout_width = 0,
    layout_weight = 1,
    layout_height = "wrap",
    cardBackgroundColor = colors.surfaceContainerLow,
    radius = "16dp",
    strokeWidth = 0,
    cardElevation = 0,
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap",
      minHeight = "52dp",
      orientation = "vertical",
      gravity = "center",
      L.text(key .. "_count", AppTextStyle.titleMedium, "—", {
        textSize = 18,
        typeface = Fonts.bold,
        gravity = "center",
        maxLines = 1,
        ellipsize = "end",
      }),
      L.text(nil, AppTextStyle.bodySmall, label, { textSize = 13, layout_marginTop = AppSpacing.xs }),
    },
  }
end

local function action(widget, id, text, icon, gap)
  return {
    widget,
    id = id,
    layout_width = 0,
    layout_weight = 1,
    layout_height = "wrap",
    layout_marginStart = gap or 0,
    minHeight = "56dp",
    paddingStart = AppSpacing.md,
    paddingEnd = AppSpacing.md,
    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
    icon = Helpers.Static.materialDrawable(icon, 20, true),
    text = text,
    maxLines = 1,
    textSize = AppTextStyle.labelLarge.size,
    typeface = AppTextStyle.labelLarge.font,
  }
end

local userInfoCard = {
  MaterialCardView,
  id = "user_card",
  layout_width = "fill",
  layout_height = "wrap",
  layout_marginStart = style.marginLeft,
  layout_marginEnd = style.marginRight,
  layout_marginTop = style.marginTop,
  layout_marginBottom = AppSpacing.md,
  layout_scrollFlags = 1,
  cardBackgroundColor = colors.surfaceContainerLow,
  radius = "32dp",
  strokeWidth = 0,
  cardElevation = 0,
  {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "fill",
    layout_height = "wrap",
    gravity = "center_horizontal",
    padding = "20dp",
    {
      ShapeableImageView,
      id = "avatar",
      layout_width = "88dp",
      layout_height = "88dp",
      shapeAppearanceModel = L.circleShape(),
      backgroundColor = colors.surfaceContainerHighest,
      importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
    },
    L.text("user_name", AppTextStyle.headlineSmall, "加载中", {
      layout_width = "fill",
      layout_marginTop = AppSpacing.lg,
      gravity = "center",
      typeface = Fonts.bold,
    }),
    L.text("user_signature", AppTextStyle.bodyMedium, nil, {
      layout_width = "fill",
      layout_marginTop = AppSpacing.sm,
      gravity = "center",
      textSize = 15,
    }),
    {
      widgets.Button_Tonal_Medium_Round,
      id = "profile_retry",
      text = "重新加载资料",
      visibility = View.GONE,
      minHeight = "48dp",
      layout_marginTop = AppSpacing.md,
    },
    {
      LinearLayoutCompat,
      id = "profile_stats",
      layout_width = "fill",
      layout_height = "wrap",
      layout_marginTop = AppSpacing.xl,
      orientation = "horizontal",
      gravity = "center",
      statistic("voteup", "获赞"),
      statistic("fans", "粉丝"),
      statistic("follow", "关注"),
    },
    {
      LinearLayoutCompat,
      id = "action_buttons",
      layout_width = "fill",
      layout_height = "wrap",
      layout_marginTop = AppSpacing.xl,
      orientation = "horizontal",
      gravity = "center",
      visibility = View.GONE,
      action(widgets.Button_Filled_Medium_Round, "follow_btn", "关注", "twotone_add"),
      action(widgets.Button_Tonal_Medium_Round, "message_btn", "私信", "twotone_message", AppSpacing.md),
    },
  },
}

return {
  CoordinatorLayout,
  id = "main_container",
  layout_width = "fill",
  layout_height = "fill",
  backgroundColor = colors.background,
  {
    AppBarLayout,
    id = "appbar",
    layout_width = "fill",
    layout_height = "wrap",
    backgroundColor = colors.surface,
    {
      MaterialToolbar,
      id = "toolbar",
      layout_width = "fill",
      layout_height = "wrap",
      minHeight = "64dp",
      layout_scrollFlags = "scroll",
      navigationContentDescription = "返回",
    },
    userInfoCard,
    {
      TabLayout,
      id = "tab_layout",
      layout_width = "fill",
      layout_height = "wrap",
      tabMode = TabLayout.MODE_SCROLLABLE,
      tabGravity = TabLayout.GRAVITY_FILL,
      layout_scrollFlags = 0,
    },
  },
  {
    ViewPager,
    id = "view_pager",
    layout_width = "fill",
    layout_height = "fill",
    clipToPadding = false,
    layout_behavior = "@string/appbar_scrolling_view_behavior",
  },
}
