-- helpers/material_dialog.lua
-- MaterialAlertDialogBuilder 封装：统一按钮、列表、自定义视图、背景模糊与状态（loading/success/error）

import "android.view.View"
import "android.os.Build"
import "android.animation.ValueAnimator"
import "android.graphics.Shader"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.textview.MaterialTextView"
import "com.google.android.material.dialog.MaterialAlertDialogBuilder"

local M = {}

local BLUR_RADIUS = 15
local BLUR_DURATION = 200

-- RenderEffect 自 Android 12 起提供，低版本上不存在该类
local RenderEffect = Build.VERSION.SDK_INT >= 31 and luajava.bindClass("android.graphics.RenderEffect") or nil

-- 已加模糊的窗口，每项 { view = decorView, count = 弹出中的对话框数, animator }
local blurStates = {}

local function findBlurState(decorView)
  for i, state in ipairs(blurStates) do
    if state.view == decorView then return state, i end
  end
end

--- 窗口内容高斯模糊渐入，该窗口已在模糊中时只累计计数
---@param decorView View|nil 要模糊的窗口 decorView，缺省为当前 activity
function M.blurIn(decorView)
  if not RenderEffect then return end
  decorView = decorView or activity.getWindow().getDecorView()
  -- 宿主 activity 已销毁的对话框不会再回调 dismiss，其窗口已不存在，记录直接丢弃
  for i = #blurStates, 1, -1 do
    if not blurStates[i].view.isAttachedToWindow then table.remove(blurStates, i) end
  end
  local state = findBlurState(decorView)
  if state then
    state.count = state.count + 1
    return
  end
  local radii = luajava.newArray(float, 2)
  radii[0] = 0
  radii[1] = BLUR_RADIUS
  local animator = ValueAnimator.ofFloat(radii)
  animator.setDuration(BLUR_DURATION)
  animator.addUpdateListener(luajava.createProxy(ValueAnimator.AnimatorUpdateListener, {
    onAnimationUpdate = function(animation)
      local radius = animation.animatedFraction * BLUR_RADIUS
      decorView.setRenderEffect(RenderEffect.createBlurEffect(radius, radius, Shader.TileMode.CLAMP))
    end,
  }))
  animator.start()
  blurStates[#blurStates + 1] = { view = decorView, count = 1, animator = animator }
end

--- 与 blurIn 成对调用，该窗口最后一个对话框关闭时移除模糊
---@param decorView View|nil 同 blurIn
function M.blurOut(decorView)
  local state, index = findBlurState(decorView or activity.getWindow().getDecorView())
  if not state then return end
  state.count = state.count - 1
  if state.count > 0 then return end
  table.remove(blurStates, index)
  state.animator.cancel()
  state.view.setRenderEffect(nil)
end

-- 按钮：回调收到 dialog，返回 false 时对话框保持打开
local function addButtons(builder, opts, ref)
  if opts.noButtons then return end
  local function listener(callback)
    return { onClick = function()
      local keepOpen = callback and callback(ref.dialog) == false
      if not keepOpen and ref.dialog then ref.dialog.dismiss() end
    end }
  end
  if opts.negativeText then builder.setNegativeButton(opts.negativeText, listener(opts.onNegative)) end
  if opts.neutralText then builder.setNeutralButton(opts.neutralText, listener(opts.onNeutral)) end
  -- 配了取消或中性按钮而未提及确定时不补确定按钮
  if opts.positiveText or opts.onPositive or not (opts.negativeText or opts.neutralText) then
    builder.setPositiveButton(opts.positiveText or "确定", listener(opts.onPositive))
  end
end

-- 图标 + 标题 + 消息组合的自定义视图
local function iconView(opts)
  local views = {}
  return loadlayout({
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    paddingStart = "24dp", paddingEnd = "24dp",
    paddingTop = "12dp", paddingBottom = "8dp",
    {
      LinearLayoutCompat,
      orientation = "horizontal",
      layout_width = "match_parent", layout_height = "wrap_content",
      gravity = "center_vertical",
      {
        Helpers.MaterialWidgets.IconButton_Tonal,
        id = "icon_view",
        layout_width = "40dp", layout_height = "40dp",
        clickable = false,
        icon = Helpers.Static.materialDrawable(opts.icon, 24, true),
      },
      {
        MaterialTextView,
        id = "title_view",
        layout_width = 0, layout_weight = 1, layout_height = "wrap_content",
        layout_marginStart = "12dp",
        text = opts.title or "",
        textSize = AppTextStyle.titleMedium.size,
        textColor = AppTextStyle.titleMedium.color,
        typeface = AppTextStyle.titleMedium.font,
      },
    },
    {
      MaterialTextView,
      id = "message_view",
      layout_width = "match_parent", layout_height = "wrap_content",
      layout_marginTop = "12dp",
      text = opts.message or "",
      textSize = AppTextStyle.bodyMedium.size,
      textColor = AppTextStyle.bodyMedium.color,
      typeface = AppTextStyle.bodyMedium.font,
    },
  }, views)
end

--- 显示 Material 对话框，弹出期间窗口内容加高斯模糊
---@param opts table title/message/icon/view/items/choice/choiceSelected/noButtons/cancelable/selectableMessage
--- 及 positiveText/negativeText/neutralText、对应 on* 回调、onChoice(index, dialog)、onDismiss、onCancel
--- 按钮 on* 回调收到 dialog，返回 false 可阻止自动关闭
---@return table { dialog, dismiss }
function M.show(opts)
  opts = opts or {}
  local builder = MaterialAlertDialogBuilder(activity)
  local ref = {}

  if opts.icon then
    builder.setView(iconView(opts))
   else
    if opts.title then builder.setTitle(opts.title) end
    if opts.message then builder.setMessage(opts.message) end
    if opts.view then builder.setView(opts.view) end
  end

  local items = opts.items
  if items then
    local labels = {}
    for i, item in ipairs(items) do
      labels[i] = type(item) == "table" and (item.title or item.name) or tostring(item)
    end
    builder.setItems(labels, { onClick = function(_, which)
      if opts.onItemClick then opts.onItemClick(which + 1, items[which + 1]) end
    end })
  end

  if opts.choice then
    builder.setSingleChoiceItems(opts.choice, opts.choiceSelected or 0, { onClick = function(dialog, which)
      if opts.onChoice then opts.onChoice(which + 1, dialog) end
    end })
  end

  addButtons(builder, opts, ref)
  if opts.cancelable == false then builder.setCancelable(false) end
  -- dismiss 回调可能晚于 activity 切换，记下对话框宿主窗口
  local decorView = activity.getWindow().getDecorView()
  builder.setOnDismissListener({ onDismiss = function()
    M.blurOut(decorView)
    if opts.onDismiss then opts.onDismiss() end
  end })
  if opts.onCancel then
    builder.setOnCancelListener({ onCancel = function() opts.onCancel() end })
  end

  M.blurIn(decorView)
  local ok, dialog = pcall(function() return builder.show() end)
  if not ok then
    M.blurOut(decorView)
    error(dialog)
  end
  ref.dialog = dialog

  if opts.selectableMessage then
    local messageId = activity.resources.getIdentifier("message", "id", "android")
    dialog.window.findViewById(messageId).textIsSelectable = true
  end
  return {
    dialog = dialog,
    dismiss = function() dialog.dismiss() end,
  }
end

--- 提示
function M.alert(message, onPositive, title)
  return M.show({ title = title, message = message, onPositive = onPositive })
end

--- 确认
function M.confirm(message, onYes, onNo, title)
  return M.show({
    title = title, message = message,
    positiveText = "确定", onPositive = onYes,
    negativeText = "取消", onNegative = onNo,
  })
end

--- 删除确认
function M.delete(message, onYes)
  return M.confirm(message, onYes, nil, "删除")
end

--- 进度对话框：返回 handle，可更新消息或切换到结果状态
---@param title string|nil
---@param message string|nil
---@return table handle { setMessage, success, error, dismiss, dialog }
function M.progress(title, message)
  local colors = AppTheme.colors
  local views = {}
  local layout = {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "match_parent", layout_height = "wrap_content",
    paddingStart = "24dp", paddingEnd = "24dp",
    paddingTop = "20dp", paddingBottom = "20dp",
    gravity = "center_vertical",
    {
      Helpers.MaterialWidgets.CircularProgress_Medium,
      id = "progress",
      layout_width = "wrap_content", layout_height = "wrap_content",
      layout_gravity = "center_horizontal",
      indeterminate = true,
    },
    {
      MaterialTextView,
      id = "status_icon",
      layout_width = "40dp", layout_height = "40dp",
      layout_gravity = "center_horizontal",
      visibility = View.GONE,
      gravity = "center",
      textSize = "28sp",
    },
    {
      MaterialTextView,
      id = "message",
      layout_width = "match_parent", layout_height = "wrap_content",
      layout_marginTop = "16dp",
      gravity = "center",
      text = message or "处理中…",
      textSize = AppTextStyle.bodyMedium.size,
      textColor = AppTextStyle.bodyMedium.color,
    },
  }
  local dialog = M.show({
    title = title,
    view = loadlayout(layout, views),
    cancelable = false,
    noButtons = true,
  }).dialog

  local handle = { dialog = dialog }
  function handle:setMessage(text)
    views.message.text = text or ""
  end
  function handle:finish(text, ok)
    views.progress.visibility = View.GONE
    views.status_icon.visibility = View.VISIBLE
    views.status_icon.text = ok == false and "✕" or "✓"
    views.status_icon.textColor = ok == false and colors.error or colors.primary
    views.message.text = text or ""
  end
  function handle:success(text) self:finish(text, true) end
  function handle:error(text) self:finish(text, false) end
  function handle:dismiss() dialog.dismiss() end
  return handle
end

--- 单选对话框
---@param items table 列表
---@param selectedIndex number 当前选中项
---@param callback function 选中回调
---@param title string|nil
function M.selectSingle(items, selectedIndex, callback, title)
  local labels = {}
  for i, item in ipairs(items) do
    labels[i] = (i == selectedIndex and "✓ " or "　") ..
      (type(item) == "table" and (item.title or item.name) or tostring(item))
  end
  return M.show({
    title = title, items = labels,
    onItemClick = function(index) callback(index) end,
  })
end

return M
