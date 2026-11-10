-- layout/pages/settings/dialogs/block_words.lua
-- 屏蔽词编辑与当前词条预览

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.core.widget.NestedScrollView"
import "com.google.android.material.textfield.TextInputLayout"
import "io.github.zhihulite.hydrogen.FixedChipGroup"

local L = Helpers.Layout

return {
  NestedScrollView,
  layout_width = "fill",
  layout_height = "wrap",
  {
    LinearLayoutCompat,
    layout_width = "fill",
    orientation = "vertical",
    padding = AppSpacing.content,
    L.text(nil, AppTextStyle.titleMedium, "过滤不想看到的内容"),
    L.text(nil, AppTextStyle.bodyMedium, "在列表里隐藏包含以下词语的内容。多个词之间用空格或换行分隔。", {
      layout_marginTop = AppSpacing.md,
      layout_marginBottom = AppSpacing.xl,
    }),
    {
      TextInputLayout,
      layout_width = "fill",
      layout_height = "wrap",
      boxBackgroundMode = TextInputLayout.BOX_BACKGROUND_OUTLINE,
      hint = "添加屏蔽词",
      L.edit("edit", AppTextStyle.bodyLarge, nil, { minLines = 2, maxLines = 5, gravity = "top" }),
    },
    {
      FixedChipGroup,
      id = "words",
      layout_width = "fill",
      layout_height = "wrap",
      layout_marginTop = AppSpacing.md,
      chipSpacingHorizontal = AppSpacing.md,
    },
  },
}
