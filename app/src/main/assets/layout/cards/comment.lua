-- layout/cards/comment.lua
-- 评论列表项布局（卡片内嵌子评论 RecyclerView）

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.imageview.ShapeableImageView"
import "androidx.recyclerview.widget.RecyclerView"
import "android.view.View"

local colors = AppTheme.colors

local L = Helpers.Layout

local circleShapeModel = L.circleShape()
return L.card({
  radius = "16dp",
  layout_marginTop = "3dp",
  inner = {
    layout_width = "fill", layout_height = "wrap_content",
    paddingStart = 0, paddingEnd = 0, paddingTop = 0, paddingBottom = 0,
  },
},
  {
    LinearLayoutCompat,
    id = "parent_comment",
    layout_width = "fill",
    layout_height = "wrap_content",
    paddingStart = AppSpacing.xl,
    paddingEnd = AppSpacing.xl,
    paddingTop = AppSpacing.xl,
    paddingBottom = AppSpacing.sm,
    {
      LinearLayoutCompat,
      orientation = "horizontal",
      layout_width = "fill",
      layout_height = "wrap_content",
      {
        ShapeableImageView,
        id = "avatar",
        layout_width = "40dp",
        layout_height = "40dp",
        shapeAppearanceModel = circleShapeModel,
      },
      {
        LinearLayoutCompat,
        orientation = "vertical",
        id = "content_container",
        layout_width = 0,
        layout_weight = 1,
        layout_height = "wrap_content",
        layout_marginStart = AppSpacing.lg,
        L.text("author_name", AppTextStyle.titleMedium, nil, { layout_width = "wrap_content", layout_height = "wrap_content", maxLines = 1, ellipsize = "end" }),
        L.text("comment_content", AppTextStyle.bodyMedium, nil, { textColor = AppTheme.colors.onSurface, layout_width = "fill", layout_height = "wrap_content", layout_marginTop = AppSpacing.sm, textIsSelectable = true }),
        {
          AppCompatImageView,
          id = "comment_image",
          layout_width = "wrap_content",
          layout_height = "wrap_content",
          layout_marginTop = AppSpacing.md,
          adjustViewBounds = true,
          scaleType = "centerCrop",
          visibility = View.GONE,
        },
        {
          LinearLayoutCompat,
          layout_width = "fill",
          layout_height = "wrap_content",
          layout_marginTop = "6dp",
          orientation = "horizontal",
          gravity = "center_vertical",
          L.text("comment_bottom", AppTextStyle.bodySmall, nil, { layout_width = 0, layout_weight = 1, maxLines = 2, ellipsize = "end" }),
          L.metric("like", "outline_favorite_border", { iconSize = "18dp", gap = AppSpacing.sm, padding = AppSpacing.lg }),
          {
            LinearLayoutCompat,
            id = "reply_layout",
            layout_width = "wrap_content",
            layout_height = "wrap_content",
            layout_marginStart = AppSpacing.sm,
            gravity = "center_vertical",
            {
              AppCompatImageView,
              id = "reply_icon",
              layout_width = "16dp",
              layout_height = "16dp",
              imageBitmap = Helpers.Static.materialIcon("twotone_message"),
              colorFilter = colors.onSurfaceVariant,
            },
            L.text("comment_count", AppTextStyle.bodySmall, "0", { layout_marginStart = "3dp" })
          }
        }
      }
    },
  },
  {
    RecyclerView,
    id = "child_recycler",
    layout_width = "fill",
    layout_height = "wrap_content",
    paddingStart = "56dp",
    paddingEnd = "16dp",
    nestedScrollingEnabled = false,
    visibility = View.GONE,
  },
  -- 字号取 titleSmall、色与字重取 labelSmall（主题色强调的可点行）
  L.text("more_replies", AppTextStyle.labelSmall, "", {
    layout_width = "fill",
    layout_height = "wrap_content",
    textSize = AppTextStyle.titleSmall.size,
    paddingStart = "56dp",
    paddingEnd = "16dp",
    gravity = "center_vertical",
    minimumHeight = "48dp",
    paddingTop = AppSpacing.md,
    paddingBottom = "12dp",
    visibility = View.GONE,
  })
)
