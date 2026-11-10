-- helpers/page_state.lua
-- 页面状态控制器：统一管理 loading/empty/error/content 四种状态

import "android.view.View"

local M = {}

local DEFAULT_IDS = {
  content = "swipe_refresh",
  empty = "empty_view",
  title = "empty_title",
  subtitle = "empty_subtitle",
  loading = "loading_view",
  error = "error_view",
}

--- 创建页面状态控制器
--- @param views table 页面 views 表
--- @param ids table|nil 覆盖默认 id 映射
--- @param onRetry function|nil 错误状态点击重试回调
--- @return table 控制器
function M.new(views, ids, onRetry)
  local ctrl = {
    views = views,
    ids = {},
    onRetry = onRetry,
    state = "content",
  }
  for k, v in pairs(DEFAULT_IDS) do
    ctrl.ids[k] = ids and ids[k] or v
  end
  return setmetatable(ctrl, { __index = M })
end

local function setVisibility(view, visible)
  if view then view.visibility = visible and View.VISIBLE or View.GONE end
end

--- 显示内容状态（隐藏空/加载/错误视图）
function M:showContent()
  self.state = "content"
  local v = self.views
  setVisibility(v[self.ids.content], true)
  setVisibility(v[self.ids.empty], false)
  setVisibility(v[self.ids.loading], false)
  setVisibility(v[self.ids.error], false)
end

--- 显示加载状态
--- @param message string|nil 加载提示（可选）
function M:showLoading(message)
  self.state = "loading"
  local v = self.views
  setVisibility(v[self.ids.content], false)
  setVisibility(v[self.ids.empty], false)
  setVisibility(v[self.ids.loading], true)
  setVisibility(v[self.ids.error], false)
  if message and v[self.ids.loading .. "_title"] then
    v[self.ids.loading .. "_title"].text = message
  end
end

--- 显示空状态
--- @param title string|nil 标题
--- @param subtitle string|nil 副标题
function M:showEmpty(title, subtitle)
  self.state = "empty"
  local v = self.views
  setVisibility(v[self.ids.content], false)
  setVisibility(v[self.ids.loading], false)
  setVisibility(v[self.ids.error], false)
  setVisibility(v[self.ids.empty], true)
  if title and v[self.ids.title] then v[self.ids.title].text = title end
  if subtitle and v[self.ids.subtitle] then v[self.ids.subtitle].text = subtitle end
end

--- 显示错误状态
--- @param message string|nil 错误信息
--- @param onRetry function|nil 重试回调（覆盖创建时的回调）
function M:showError(message, onRetry)
  self.state = "error"
  local v = self.views
  setVisibility(v[self.ids.content], false)
  setVisibility(v[self.ids.loading], false)
  setVisibility(v[self.ids.empty], false)
  setVisibility(v[self.ids.error], true)
  if message then
    if v[self.ids.error .. "_title"] then v[self.ids.error .. "_title"].text = "加载失败" end
    if v[self.ids.error .. "_subtitle"] then v[self.ids.error .. "_subtitle"].text = message .. "，点击重试" end
  end
  if onRetry then self.onRetry = onRetry end
  local errorView = v[self.ids.error]
  if errorView and errorView.clickable and self.onRetry and not errorView._stateRetryBound then
    errorView.onClick = function()
      self:showLoading()
      self.onRetry()
    end
    errorView._stateRetryBound = true
  end
end

--- 当前状态
--- @return string "loading"|"empty"|"error"|"content"
function M:getState()
  return self.state
end

return M
