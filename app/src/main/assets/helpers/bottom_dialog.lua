-- helpers/bottom_dialog.lua
-- 底部弹窗

local M = {}

import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.core.widget.NestedScrollView"
import "com.google.android.material.textview.MaterialTextView"
import "com.google.android.material.bottomsheet.BottomSheetDialog"
import "com.google.android.material.bottomsheet.BottomSheetBehavior"
import "android.view.View"
import "com.google.android.material.bottomsheet.BottomSheetDragHandleView"
import "com.google.android.material.divider.MaterialDivider"

local ViewGroupLayoutParams = luajava.bindClass("android.view.ViewGroup$LayoutParams")
local AndroidRId = luajava.bindClass("android.R$id")

--- 把底部弹窗撑满全屏
--- BottomSheetDialog 的 sheet 容器默认按内容高度包裹，STATE_EXPANDED 只展开到该高度；
--- 这里把容器 LayoutParams 改为 MATCH_PARENT，并保持展开态
---@param dialog BottomSheetDialog 已 show() 的弹窗
function M.expandFullScreen(dialog)
  -- Dialog 的内容根视图，其父级即 design_bottom_sheet
  local content = dialog.findViewById(AndroidRId.content)
  if not content then return end
  local sheet = content.parent
  if not sheet then return end
  local params = sheet.layoutParams
  params.height = ViewGroupLayoutParams.MATCH_PARENT
  sheet.layoutParams = params
  local behavior = dialog.behavior
  if behavior then
    behavior.skipCollapsed = true
    behavior.state = BottomSheetBehavior.STATE_EXPANDED
  end
end

--- 构建列表项的辅助函数
---@param container LinearLayoutCompat
---@param items table
---@param onItemClick function|nil
---@param onItemLongClick function|nil
---@param autoDismiss boolean
---@param dialog BottomSheetDialog
local function buildListItems(container, items, onItemClick, onItemLongClick, autoDismiss, dialog)
  if not container then return end
  container.removeAllViews()
  local colors = AppTheme.colors
  for i, item in ipairs(items) do
    local isTable = type(item) == "table"
    local title = isTable and (item.title or item.name) or item
    local subtitle = isTable and item.subtitle or nil
    local iconName = isTable and item.icon or nil
    local selected = isTable and item.selected or false

    -- 构建单个项布局：可选图标 + 标题/副标题 + 选中标记
    local row = {
      LinearLayoutCompat,
      orientation = "horizontal",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      paddingStart = "24dp",
      paddingEnd = "24dp",
      paddingTop = "10dp",
      paddingBottom = "10dp",
      gravity = "center_vertical",
    }
    if iconName then
      row[#row + 1] = {
        Helpers.MaterialWidgets.IconButton_Tonal,
        layout_width = "36dp", layout_height = "36dp",
        clickable = false,
        icon = Helpers.Static.materialDrawable(iconName, 20, true),
      }
    end
    local textColumn = {
      LinearLayoutCompat,
      orientation = "vertical",
      layout_width = 0, layout_weight = 1, layout_height = "wrap_content",
      layout_marginStart = iconName and "12dp" or 0,
      {
        MaterialTextView,
        id = "text",
        layout_width = "match_parent", layout_height = "wrap_content",
        text = title,
        textSize = AppTextStyle.bodyMedium.size,
        textColor = selected and colors.primary or AppTextStyle.bodyMedium.color,
        typeface = selected and AppTextStyle.titleSmall.font or AppTextStyle.bodyMedium.font,
      },
    }
    if subtitle then
      textColumn[#textColumn + 1] = {
        MaterialTextView,
        layout_width = "match_parent", layout_height = "wrap_content",
        layout_marginTop = "2dp",
        text = subtitle,
        textSize = AppTextStyle.bodySmall.size,
        textColor = colors.onSurfaceVariant,
      }
    end
    row[#row + 1] = textColumn
    row[#row + 1] = {
      MaterialTextView,
      layout_width = "wrap_content", layout_height = "wrap_content",
      layout_marginStart = "12dp",
      text = "✓",
      textSize = AppTextStyle.bodyMedium.size,
      textColor = colors.primary,
      visibility = selected and View.VISIBLE or View.GONE,
    }

    local itemLayout = {
      LinearLayoutCompat,
      orientation = "vertical",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      row,
    }
    -- 如果不是最后一项，添加分割线（左右留白）
    if i < #items then
      table.insert(itemLayout, {
        MaterialDivider,
        layout_width = "match_parent",
        layout_height = "wrap_content",
        layout_marginStart = "24dp",
        layout_marginEnd = "24dp",
      })
    end

    local views = {}
    local itemView = loadlayout(itemLayout, views)

    -- 绑定点击事件
    itemView.onClick = function()
      if onItemClick then onItemClick(i, item) end
      if autoDismiss ~= false then dialog.dismiss() end
    end
    -- 绑定长按事件
    itemView.onLongClick = function()
      if onItemLongClick then
        return onItemLongClick(i, item, itemView)
      end
      return false
    end

    container.addView(itemView)
  end
end

--- 显示底部对话框
---@param opts table
---@return table { dialog, updateItems, dismiss }
function M.show(opts)
  opts = opts or {}
  local colors = AppTheme.colors

  local btns = {}
  if opts.neutralText then table.insert(btns, { text = opts.neutralText, type = "outline", cb = opts.onNeutral }) end
  if opts.negativeText then table.insert(btns, { text = opts.negativeText, type = "outline", cb = opts.onNegative }) end
  if opts.positiveText then table.insert(btns, { text = opts.positiveText, type = "filled", cb = opts.onPositive }) end

  local contentView
  if opts.contentView then
    contentView = opts.contentView
   else
    contentView = {
      MaterialTextView,
      layout_width = "match_parent",
      layout_height = "wrap_content",
      layout_marginStart = "24dp",
      layout_marginEnd = "24dp",
      layout_marginBottom = "16dp",
      text = opts.content or "",
      textSize = AppTextStyle.bodyMedium.size,
      typeface = AppTextStyle.bodyMedium.font,
      textColor = AppTextStyle.bodyMedium.color,
    }
  end

  -- 可选项逐个追加，保证序列连续，table.unpack 能取到全部子视图
  local scrollContentItems = {
    { BottomSheetDragHandleView, layout_width = "match_parent", layout_height = "wrap_content" },
  }
  if opts.icon then
    table.insert(scrollContentItems, {
      LinearLayoutCompat, orientation = "horizontal",
      layout_width = "match_parent", layout_height = "wrap_content",
      gravity = opts.centered and "center_horizontal" or "start",
      {
        Helpers.MaterialWidgets.IconButton_Tonal,
        layout_width = "40dp", layout_height = "40dp",
        layout_marginStart = "24dp", layout_marginTop = "8dp",
        clickable = false,
        icon = Helpers.Static.materialDrawable(opts.icon, 24, true),
      },
    })
  end
  if opts.title then
    table.insert(scrollContentItems, {
      MaterialTextView, layout_width = "match_parent", layout_height = "wrap_content",
      layout_marginStart = "24dp", layout_marginEnd = "24dp",
      layout_marginTop = "8dp", layout_marginBottom = "12dp",
      text = opts.title, textSize = AppTextStyle.titleLarge.size,
      textColor = colors.onSurface,
      typeface = AppTextStyle.titleLarge.font,
      gravity = opts.centered and "center_horizontal" or "start",
    })
  end
  table.insert(scrollContentItems, {
    LinearLayoutCompat, orientation = "vertical",
    layout_width = "match_parent", layout_height = "wrap_content",
    contentView,
  })
  if opts.listItems then
    table.insert(scrollContentItems, {
      LinearLayoutCompat, id = "list_container", orientation = "vertical",
      layout_width = "match_parent", layout_height = "wrap_content",
      layout_marginTop = "0dp",
    })
  end

  local layoutItems = {
    {
      NestedScrollView, layout_width = "match_parent", layout_height = 0, layout_weight = 1,
      { LinearLayoutCompat, orientation = "vertical", layout_width = "match_parent", layout_height = "wrap_content", table.unpack(scrollContentItems) }
    },
  }
  if #btns > 0 then
    table.insert(layoutItems, {
      LinearLayoutCompat, id = "button_container", orientation = "horizontal",
      layout_width = "match_parent", layout_height = "wrap_content",
      layout_margin = "16dp", gravity = "end",
    })
  end

  local layout = { LinearLayoutCompat, orientation = "vertical", layout_width = "match_parent", layout_height = "wrap_content", table.unpack(layoutItems) }
  local views = {}
  local root = loadlayout(layout, views)

  -- 按钮回调里要用到 dialog，先声明供闭包捕获，show 之后才会被点击触发
  local dialog

  if #btns > 0 and views.button_container then
    for i, btn in ipairs(btns) do
      local btnView = btn.type == "outline" and Helpers.MaterialWidgets.Button_Outlined(activity)
      or btn.type == "filled" and Helpers.MaterialWidgets.Button_Filled(activity)
      or Helpers.MaterialWidgets.Button_Text(activity)
      btnView.text = btn.text
      btnView.setPadding(dp2px(20), dp2px(10), dp2px(20), dp2px(10))
      local params = LinearLayoutCompat.LayoutParams(LinearLayoutCompat.LayoutParams.WRAP_CONTENT, LinearLayoutCompat.LayoutParams.WRAP_CONTENT)
      if i > 1 then params.leftMargin = dp2px(8) end
      btnView.layoutParams = params
      btnView.onClick = function()
        local autoDismiss = true
        if btn.cb then
          local ret = btn.cb(dialog)
          if ret == false then autoDismiss = false end
        end
        if opts.autoDismiss ~= false and autoDismiss then dialog.dismiss() end
      end
      views.button_container.addView(btnView)
    end
  end

  local sheet = BottomSheetDialog(activity)
  sheet.contentView = root
  local decorView = activity.getWindow().getDecorView()
  if opts.onDismiss then
    sheet.onDismiss = function()
      Helpers.Blur.blurOut(decorView)
      opts.onDismiss()
    end
   else
    sheet.onDismiss = function() Helpers.Blur.blurOut(decorView) end
  end
  Helpers.Blur.blurIn(decorView)
  dialog = sheet.show()
  sheet.cancelable = opts.cancelable ~= false

  local behavior = sheet.behavior
  if behavior then
    behavior.skipCollapsed = true
    behavior.state = BottomSheetBehavior.STATE_EXPANDED
  end

  if opts.listItems and views.list_container then
    buildListItems(views.list_container, opts.listItems, opts.onItemClick, opts.onItemLongClick, opts.autoDismiss, dialog)
  end

  local wrapper = {
    dialog = dialog,
    updateItems = function(newItems)
      if views.list_container then
        buildListItems(views.list_container, newItems, opts.onItemClick, opts.onItemLongClick, opts.autoDismiss, dialog)
      end
    end,
    dismiss = function() dialog.dismiss() end
  }
  return wrapper
end

---@param msg string
---@param cb function
function M.alert(msg, cb)
  return M.show({ content = msg, positiveText = "确定", onPositive = cb })
end

---@param msg string
---@param onYes function
---@param onNo function
function M.confirm(msg, onYes, onNo)
  return M.show({ title = "确认", content = msg, positiveText = "确定", negativeText = "取消", onPositive = onYes, onNegative = onNo })
end

---@param msg string
---@param onYes function
function M.delete(msg, onYes)
  local colors = AppTheme.colors
  return M.show({ title = "删除", content = msg or "确定删除吗？", positiveText = "删除", negativeText = "取消", buttonColor = colors.error, onPositive = onYes })
end

--- 列表选择对话框
---@param items table 列表项
---@param callback function
---@param title string|nil
---@param onItemLongClick function|nil
function M.select(items, callback, title, onItemLongClick)
  return M.show({
    title = title,
    listItems = items,
    onItemClick = callback,
    onItemLongClick = onItemLongClick,
    negativeText = "取消",
  })
end

--- 单选列表对话框
---@param items table
---@param selectedIndex number
---@param callback function
---@param title string|nil
---@param onItemLongClick function|nil
function M.selectSingle(items, selectedIndex, callback, title, onItemLongClick)
  local enhancedItems = {}
  local wrapper = nil
  for i, item in ipairs(items) do
    local titleText = type(item) == "table" and item.title or item
    enhancedItems[i] = { title = titleText, selected = (i == selectedIndex) }
  end
  local onItemClick = function(index, item)
    for i, it in ipairs(enhancedItems) do it.selected = (i == index) end
    wrapper.updateItems(enhancedItems)
    if callback then callback(index, item) end
  end
  wrapper = M.show({
    title = title,
    listItems = enhancedItems,
    onItemClick = onItemClick,
    onItemLongClick = onItemLongClick,
    negativeText = "取消",
  })
  return wrapper
end

return M