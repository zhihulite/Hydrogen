-- core/scope.lua
-- 组合式生命周期基座：收集取消句柄，dispose 时统一失效

local Scope = Extensions.Class()

function Scope:ctor()
  self.cancels = {}
  self.isDisposed = false
end

--- 登记取消句柄；已 dispose 时立即执行
--- @param cancel function|nil 取消回调
function Scope:add(cancel)
  if type(cancel) ~= "function" then return end
  if self.isDisposed then
    cancel()
    return
  end
  self.cancels[#self.cancels + 1] = cancel
end

--- 包装回调，dispose 后不再执行
--- @param callback function 业务回调
--- @return function
function Scope:runIfAlive(callback)
  if type(callback) ~= "function" then error("Scope:runIfAlive 需要 function") end
  return function(...)
    if not self.isDisposed then return callback(...) end
  end
end

--- 包装网络/异步回调，额外登记取消句柄
--- @param callback function 业务回调
--- @return function
function Scope:net(callback)
  local cancelled = false
  self:add(function() cancelled = true end)
  local alive = self:runIfAlive(callback)
  return function(...)
    if not cancelled then return alive(...) end
  end
end

--- 延迟执行；dispose 时取消
--- @param delay number 毫秒
--- @param callback function
function Scope:defer(delay, callback)
  local cancelled = false
  self:add(function() cancelled = true end)
  Helpers.UI.runDelayed(delay, function()
    if not cancelled then return callback() end
  end)
end

--- 统一回收
function Scope:dispose()
  if self.isDisposed then return end
  self.isDisposed = true
  for _, cancel in ipairs(self.cancels) do cancel() end
  self.cancels = {}
end

--- 是否已释放
--- @return boolean
function Scope:isAlive()
  return not self.isDisposed
end

return Scope
