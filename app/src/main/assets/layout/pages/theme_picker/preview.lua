-- layout/pages/theme_picker/preview.lua
-- 主题预览：用当前配色渲染一张迷你样例卡（标题/正文/按钮/强调点）

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout

local colors = AppTheme.colors

return {
  LinearLayoutCompat,
  orientation = "vertical",
  layout_width = "fill",
  layout_height = "wrap",
  paddingStart = AppSpacing.xl,
  paddingEnd = AppSpacing.xl,
  paddingTop = AppSpacing.lg,
  paddingBottom = AppSpacing.lg,
  L.text(nil, AppTextStyle.titleMedium, "实时预览", { layout_marginBottom = AppSpacing.lg }),
  {
    MaterialCardView,
    id = "preview_card",
    layout_width = "fill",
    layout_height = "wrap",
    radius = "24dp",
    cardElevation = 0,
    strokeWidth = 0,
    cardBackgroundColor = colors.surface,
    {
      LinearLayoutCompat,
      orientation = "vertical",
      layout_width = "fill",
      layout_height = "wrap",
      paddingStart = AppSpacing.xl,
      paddingEnd = AppSpacing.xl,
      paddingTop = AppSpacing.xl,
      paddingBottom = AppSpacing.xl,
      {
        LinearLayoutCompat,
        orientation = "horizontal",
        layout_width = "fill",
        layout_height = "wrap",
        gravity = "center_vertical",
        L.text("preview_title", AppTextStyle.titleLarge, "窗外的夜空", { layout_width = 0, layout_weight = 1 }),
        { MaterialCardView, id = "preview_secondary", layout_width = "16dp", layout_height = "16dp", radius = "8dp", cardElevation = 0, strokeWidth = 0 },
        { MaterialCardView, id = "preview_tertiary", layout_width = "16dp", layout_height = "16dp", layout_marginStart = AppSpacing.md, radius = "8dp", cardElevation = 0, strokeWidth = 0 },
      },
      L.text("preview_body", AppTextStyle.bodyMedium, "选择颜色后，预览会同步变化。", { layout_marginTop = AppSpacing.md }),
      {
        MaterialCardView,
        id = "preview_btn",
        layout_width = "wrap",
        layout_height = "wrap",
        layout_marginTop = AppSpacing.lg,
        radius = "24dp",
        cardElevation = 0,
        strokeWidth = 0,
        {
          LinearLayoutCompat,
          layout_width = "wrap",
          layout_height = "wrap",
          paddingStart = dp2px(20),
          paddingEnd = dp2px(20),
          minHeight = "48dp",
          gravity = "center",
          L.text("preview_btn_label", AppTextStyle.labelLarge, "预览按钮"),
        }
      },
    }
  },
  L.text("preview_hex", AppTextStyle.bodySmall, "", { layout_marginTop = AppSpacing.md, textColor = colors.onSurfaceVariant }),
}
