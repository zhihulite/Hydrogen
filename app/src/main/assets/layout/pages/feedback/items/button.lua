-- layout/pages/feedback/items/button.lua
-- 反馈页面底部操作按钮

import "com.google.android.material.button.MaterialButton"
import "androidx.appcompat.widget.LinearLayoutCompat"

return {
  LinearLayoutCompat,
  id = "bottom_bar",
  layout_width = "fill",
  layout_height = "wrap",
  padding = AppSpacing.xl,
  {
    Helpers.MaterialWidgets.Button_Filled_Medium_Round,
    id = "button",
    layout_width = "fill",
    layout_height = "wrap",
    minHeight = "56dp",
    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START,
    icon = Helpers.Static.materialDrawable("twotone_send", 24, true),
    text = "仍要反馈问题",
  },
}
