-- layout/pages/scan/main.lua
-- 扫码预览与识别提示

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.journeyapps.barcodescanner.DecoratedBarcodeView"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.card.MaterialCardView"

return {
  LinearLayoutCompat,
  layout_width = "fill",
  layout_height = "fill",
  orientation = "vertical",
  id = "main_container",
  backgroundColor = AppTheme.colors.surface,
  {
    MaterialToolbar,
    id = "toolbar",
    layout_width = "fill",
    layout_height = "wrap",
    navigationContentDescription = "返回",
  },
  {
    MaterialCardView,
    layout_width = "fill",
    layout_height = 0,
    layout_weight = 1,
    layout_margin = AppSpacing.xl,
    cardElevation = 0,
    strokeWidth = 0,
    radius = "28dp",
    clipToOutline = true,
    cardBackgroundColor = AppTheme.colors.surfaceContainerHighest,
    {
      DecoratedBarcodeView,
      id = "barcode_scanner_view",
      layout_width = "fill",
      layout_height = "fill",
      statusText = "",
    },
  },
  Helpers.Layout.text("hint", AppTextStyle.bodyLarge, "将二维码放入框内，即可自动识别", {
    layout_width = "fill",
    layout_height = "wrap",
    padding = AppSpacing.xl,
    gravity = "center",
    textColor = AppTheme.colors.onSurfaceVariant,
  }),
}
