-- components/dialog/at_user_sheet.lua
-- @用户选择面板

local M = {}

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.bottomsheet.BottomSheetDialog"
import "com.google.android.material.appbar.MaterialToolbar"

local AtUserModel = require("models.user.at_user_model")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")
local L = Helpers.Layout

function M.show(opts)
  opts = opts or {}

  -- 创建 Model
  local model = AtUserModel("comment_editor")
  model:setOnUserSelected(function(userId, userName)
    if opts.onSelected then
      opts.onSelected(userId, userName)
    end
  end)

  -- 构建布局
  local views = {}
  local layout = {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      MaterialToolbar,
      id = "toolbar",
      layout_width = "fill",
      layout_height = "64dp",
    },
    L.edit("search_input", AppTextStyle.bodyLarge, "搜索用户", {
      singleLine = true,
      layout_height = "wrap_content",
      layout_marginStart = AppSpacing.xl,
      layout_marginEnd = AppSpacing.xl,
      layout_marginBottom = AppSpacing.md,
    }),
    {
      RecyclerView,
      id = "user_list",
      layout_width = "match_parent",
      layout_height = "400dp",
    },
  }

  local root = loadlayout(layout, views)

  -- 初始化列表
  views.user_list.layoutManager = SafeLinearLayoutManager(activity)
  model:setupSingle(views.user_list, nil)
  model:ensureLoaded() -- 默认加载

  -- 搜索监听（300ms 防抖与过期响应丢弃由 Model 层 setKeyword 处理）
  views.search_input.addTextChangedListener({
    onTextChanged = model:runIfAlive(function(text)
      local keyword = tostring(text):gsub("^%s+", ""):gsub("%s+$", "")
      model:setKeyword(keyword)
    end)
  })

  -- 创建并显示 BottomSheet
  local bottomSheet = BottomSheetDialog(activity)
  bottomSheet.contentView = root
  model:setBottomSheet(bottomSheet)

  Helpers.UI.setupToolbar(views.toolbar, {
    title = "提及用户",
    navCallback = function() bottomSheet.dismiss() end,
  })
  bottomSheet.onDismiss = function()
    model:destroy()
    if opts.onDismiss then opts.onDismiss() end
  end

  bottomSheet.show()
  return bottomSheet
end

return M
