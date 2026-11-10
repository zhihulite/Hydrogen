-- layout/pages/theme_picker/title.lua
-- 自定义取色入口

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.button.MaterialButton"

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "wrap",
  orientation = "vertical",
  padding = AppSpacing.xl,
  Helpers.Layout.text("title", AppTextStyle.titleMedium),
  {
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "wrap",
    layout_marginTop = AppSpacing.lg,
    orientation = "horizontal",
    {
      Helpers.MaterialWidgets.Button_Filled,
      id = "input_btn",
      layout_width = 0,
      layout_weight = 1,
      layout_height = "wrap",
      minHeight = "52dp",
      iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
      icon = Helpers.Static.materialDrawable("twotone_edit", 20, true),
      text = "输入色值",
    },
    {
      Helpers.MaterialWidgets.Button_Tonal,
      id = "image_btn",
      layout_width = 0,
      layout_weight = 1,
      layout_height = "wrap",
      layout_marginStart = AppSpacing.md,
      minHeight = "52dp",
      iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
      icon = Helpers.Static.materialDrawable("twotone_image", 20, true),
      text = "从图片取色",
    },
  },
}
