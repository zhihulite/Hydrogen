-- layout/pages/collections/header.lua
-- 收藏夹信息与内容分区标题

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.imageview.ShapeableImageView"
import "android.view.View"

local L = Helpers.Layout
local ink = AppTheme.colors.onSecondaryContainer

return {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "wrap",
  L.card({
    id = "collection_header",
    clickable = false,
    cardBackgroundColor = AppTheme.colors.secondaryContainer,
    inner = { layout_width = "fill", minimumHeight = "126dp", gravity = "center_vertical" },
  },
    L.text("header_title", AppTextStyle.titleLarge, "加载中…", { textColor = ink }),
    L.text("header_description", AppTextStyle.bodyMedium, nil, {
      textColor = ink, layout_marginTop = AppSpacing.md, maxLines = 5, ellipsize = "end", visibility = View.GONE,
    }),
    {
      LinearLayoutCompat,
      layout_width = "fill",
      gravity = "center_vertical",
      layout_marginTop = AppSpacing.lg,
      {
        LinearLayoutCompat,
        id = "creator_layout",
        gravity = "center_vertical",
        layout_width = 0,
        layout_weight = 1,
        layout_marginEnd = AppSpacing.md,
        visibility = View.GONE,
        {
          ShapeableImageView,
          id = "creator_avatar",
          layout_width = "28dp",
          layout_height = "28dp",
          shapeAppearanceModel = L.circleShape(),
        },
        L.text("creator_name", AppTextStyle.bodyMedium, nil, {
          textColor = ink, layout_marginStart = AppSpacing.md, maxLines = 2, ellipsize = "end",
        }),
      },
      L.text("header_stats", AppTextStyle.bodyMedium, nil, { textColor = ink }),
    },
    {
      LinearLayoutCompat,
      id = "follow_btn_container",
      layout_width = "fill",
      layout_marginTop = AppSpacing.lg,
      visibility = View.GONE,
      {
        Helpers.MaterialWidgets.Button_Filled_Small_Round,
        id = "follow_btn",
        layout_width = "fill",
        layout_height = "48dp",
        text = "关注",
      },
    }
  ),
  L.text(nil, AppTextStyle.titleMedium, "收藏的内容", {
    layout_marginStart = AppSpacing.content, layout_marginTop = AppSpacing.xl,
  }),
}
