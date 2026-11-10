-- layout/pages/home/drawer_header.lua
-- 账户头像、签名与退出操作

import "android.view.View"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"

local L = Helpers.Layout
local colors = AppTheme.colors

return L.card({
  horizontal = true,
  radius = "28dp",
  layout_marginTop = 0,
  layout_marginBottom = AppSpacing.lg,
  cardBackgroundColor = colors.secondaryContainer,
  inner = { layout_width = "fill", gravity = "center_vertical", minHeight = "80dp" },
},
  {
    ShapeableImageView,
    id = "avatar",
    imageBitmap = Helpers.Static.image("logo"),
    layout_width = "48dp",
    layout_height = "48dp",
    scaleType = "centerCrop",
    shapeAppearanceModel = L.circleShape(),
  },
  {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    layout_marginStart = AppSpacing.lg,
    orientation = "vertical",
    L.text("name", AppTextStyle.titleMedium, "未登录", {
      textColor = colors.onSecondaryContainer, maxLines = 1, ellipsize = "end",
    }),
    L.text("signature", AppTextStyle.bodyMedium, "点击登录", {
      textColor = colors.onSecondaryContainer, maxLines = 2, ellipsize = "end",
    }),
  },
  {
    AppCompatImageView,
    id = "logout",
    layout_width = "48dp",
    layout_height = "48dp",
    padding = AppSpacing.lg,
    contentDescription = "退出登录",
    imageBitmap = Helpers.Static.materialIcon("twotone_logout"),
    colorFilter = colors.onSecondaryContainer,
    visibility = View.GONE,
  }
)
