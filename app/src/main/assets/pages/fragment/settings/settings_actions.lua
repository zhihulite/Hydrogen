-- pages/fragment/settings/settings_actions.lua
-- 设置项对话框：配置读写对话框集中在这里


local M = {}

local View = luajava.bindClass("android.view.View")
local Pipeline = require("core.pipeline")
local TextWatcher = luajava.bindClass("android.text.TextWatcher")

-- 词条和列表过滤使用同一分词规则，删除只修改待保存的文本。
local function bindWords(views)
  views.edit.addTextChangedListener(luajava.createProxy(TextWatcher, {
    beforeTextChanged = function() end,
    onTextChanged = function() end,
    afterTextChanged = function(text)
      views.words.removeAllViews()
      local words = Pipeline.splitWords(tostring(text)) or {}
      for i, word in ipairs(words) do
        local chip = Helpers.MaterialWidgets.Chip_Input(activity)
        chip.text = word
        chip.checkable = false
        chip.closeIconVisible = true
        chip.closeIconContentDescription = "移除" .. word
        chip.ensureMinTouchTargetSize = true
        chip.setOnCloseIconClickListener(luajava.createProxy(View.OnClickListener, {
          onClick = function()
            table.remove(words, i)
            views.edit.text = table.concat(words, " ")
            views.edit.setSelection(views.edit.length())
          end,
        }))
        views.words.addView(chip)
      end
    end,
  }))
end

--- 单输入框设置对话框
--- @param opts.title string 标题
--- @param opts.layout table 布局模板
--- @param opts.current string 当前值
--- @param opts.key string 配置键
--- @param opts.emptyTip string 空值提示
function M.showInputDialog(opts)
  local views = {}
  local views = {}
  local view = loadlayout(opts.layout, views)
  Helpers.MaterialDialog.show({
    title = opts.title,
    view = view,
    positiveText = views.words and "保存" or "确定",
    negativeText = "取消",
    onPositive = function()
      local value = tostring(views.edit.text)
      if opts.emptyTip and not value:find("%S") then
        tip(opts.emptyTip)
        return false
      end
      Extensions.Config.set(opts.key, value)
      tip("设置成功")
    end,
  })
  if views.words then bindWords(views) end
  views.edit.text = opts.current or ""
end

--- 单选设置对话框
--- @param opts.title string 标题
--- @param opts.items table {{key,name}}
--- @param opts.current string 当前 key
--- @param opts.key string 配置键
--- @param opts.tip string 成功提示
function M.showSingleChoice(opts)
  local selected = 0
  for i, item in ipairs(opts.items) do
    if item.key == opts.current then selected = i - 1; break end
  end
  local names = {}
  for _, item in ipairs(opts.items) do names[#names + 1] = item.name end
  Helpers.MaterialDialog.show({
    title = opts.title,
    choice = names,
    choiceSelected = selected,
    onChoice = function(index) selected = index - 1 end,
    onPositive = function()
      Extensions.Config.set(opts.key, opts.items[selected + 1].key)
      tip(opts.tip)
    end,
    negativeText = "取消",
  })
end

--- 清理缓存确认
function M.clearCache()
  Helpers.MaterialDialog.show({
    title = "清理缓存",
    message = "确定清理所有缓存吗？",
    onPositive = function() Helpers.UI.clearAppCache() end,
    negativeText = "取消",
  })
end

return M
