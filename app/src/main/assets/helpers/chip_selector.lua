-- helpers/chip_selector.lua
-- suggestion chip 行：始终恰好一项选中，重复点击当前项仍回调以便刷新

local M = {}

--- 绑定一组 Chip_Suggestion 为单向可选中
---@param chips table Chip 数组
---@param activeIndex number 初始选中项（1 基）
---@param onSelect fun(index: number, repeated: boolean)
---@return fun(index: number) 同步选中态
function M.bind(chips, activeIndex, onSelect)
  local current = activeIndex or 1

  local function sync(index)
    current = index
    for i, chip in ipairs(chips) do
      chip.checked = i == index
    end
  end

  for i, chip in ipairs(chips) do
    chip.onClick = function()
      -- 点击会翻转自身的 checked，这里按单选重新落定
      local repeated = i == current
      sync(i)
      onSelect(i, repeated)
    end
  end
  sync(current)
  return sync
end

return M
