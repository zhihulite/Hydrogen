-- layout/dialogs/comment_sheet.lua
-- 评论底部弹出面板布局

import "com.google.android.material.button.MaterialButton"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.appbar.MaterialToolbar"

return {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "fill",
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "64dp",
    title = "评论",
  },
  {
    LinearLayoutCompat,
    id = "sort_chips",
    orientation = "horizontal",
    layout_width = "fill",
    layout_height = "48dp",
    paddingStart = AppSpacing.lg,
    paddingEnd = AppSpacing.lg,
    {
      Helpers.MaterialWidgets.Chip_Suggestion,
      id = "sort_score",
      layout_width = "wrap",
      layout_height = "wrap",
      text = "默认排序",
      textSize = AppTextStyle.labelLarge.size,
    },
    {
      Helpers.MaterialWidgets.Chip_Suggestion,
      id = "sort_ts",
      layout_width = "wrap",
      layout_height = "wrap",
      text = "最新发布",
      textSize = AppTextStyle.labelLarge.size,
      layout_marginStart = AppSpacing.sm,
    },
  },
  {
    RecyclerView,
    id = "recycler_view",
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
    clipToPadding = false,
    paddingTop = "4dp",
    paddingBottom = "4dp",
  },
  {
    Helpers.MaterialWidgets.Button_Tonal_Medium_Round,
    id = "bottom_card",
    layout_width = "fill",
    layout_height = "56dp",
    layout_margin = AppSpacing.xl,
    text = "写评论",
    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
    icon = Helpers.Static.materialDrawable("twotone_edit", 24, true),
  },
}
