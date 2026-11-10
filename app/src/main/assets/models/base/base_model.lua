-- models/base/base_model.lua
-- 纯数据层基类，提供网络请求、数据缓存、事件监听能力

local Scope = require("core.scope")
local Store = require("core.store")

local BaseModel = Extensions.Class()
-- 标记链式方法（标记会被子类自动继承，子类无需重复调用）
BaseModel:chainUp("destroy")

function BaseModel:ctor()
  self.data = nil -- 解析后的数据
  self.isLoading = false -- 是否正在加载
  self.isLoaded = false -- 是否已加载过
  self.error = nil -- 错误信息
  self.listeners = {} -- 事件监听器
  self.needLogin = false -- 是否需要登录
  self.requestHeadKey = Constants.RequestHeadKeys.DEFAULT_HEAD -- 请求头 key (对应 _G.Headers)
  self.urlProcessor = nil -- URL/Headers 预处理函数 function(url, headers) return newUrl, newHeaders end
  self.isDestroyed = false -- 销毁标志，销毁后回调不再执行
  self.scope = Scope()
  self.store = Store({ loading = false, error = nil, data = nil })
end

--- 检测 Model 是否未被销毁
--- @return boolean
function BaseModel:isAlive()
  return self.scope:isAlive()
end

--- 安全执行回调（如果 Model 已销毁则不执行）
--- @param callback function 需要安全执行的回调函数
--- @return function 包装后的函数
function BaseModel:runIfAlive(callback)
  if type(callback) ~= "function" then
    error("BaseModel:runIfAlive 必须为 function 类型")
  end
  return self.scope:runIfAlive(callback)
end

--- 未登录守卫：未登录时提示并让回调收到失败结果
--- @param callback function|nil 业务回调 function(success)
--- @return boolean 已登录返回 true，未登录返回 false
function BaseModel:requireLogin(callback)
  if Extensions.Account.isLoggedIn() then
    return true
  end
  tip("请登录后使用")
  if callback then callback(false) end
  return false
end

--- 子类必须实现：自定义加载逻辑（一般不直接调用，由 fetch 或子类实现）
--- @param params table 加载参数（自定义，如 offset, refresh 等）
--- @param callback function 回调函数 function(success, data, code)
function BaseModel:load(params, callback)
  error("子类必须实现 load(params, callback) 方法")
end

--- 获取请求 URL（子类可重写，供 fetch 使用）
--- @param params table 请求参数
--- @return string|nil URL
function BaseModel:getUrl(params)
  return nil
end

--- 获取请求头（子类可重写）
--- @param params table 请求参数
--- @return table headers
function BaseModel:getHeaders(params)
  if not params then
    local key = self.requestHeadKey
    return key and Headers[key] or nil
  end

  if params.headers then
    return params.headers
  end

  local requestHeadKey = params.requestHeadKey or self.requestHeadKey
  if requestHeadKey and not Constants.ValidRequestHeadKeys[requestHeadKey] then
    print(string.format("requestHeadKey 非法: %q", requestHeadKey))
  end
  return Headers[requestHeadKey] or nil
end

--- 解析响应数据（子类可重写）
--- @param response table 解码后的 JSON 响应
--- @param params table 请求参数
--- @return any 解析后的数据
function BaseModel:parseResponse(response, params)
  return response
end

--- 加载成功回调（子类可重写）
--- @param data any 解析后的数据
function BaseModel:onLoadSuccess(data) end

--- 加载失败回调（子类可重写）
--- @param error string 错误信息
function BaseModel:onLoadError(error) end

--- 统一检查响应码
--- @param code number 响应码
--- @return boolean success 是否成功
--- @return string|nil errorMsg 错误信息
function BaseModel:checkResponseCode(code)
  -- 网络请求失败
  if code < 0 then
    return false, string.format("网络请求失败 (%d)", code)
  end

  -- HTTP 错误状态码
  if code == 400 then
    return false, "请求参数错误"
   elseif code == 401 then
    return false, "未授权，请重新登录"
   elseif code == 403 then
    return false, "权限不足"
   elseif code == 404 then
    return false, "请求的资源不存在"
   elseif code >= 500 then
    return false, "服务器错误"
  end

  -- 其他状态码（200、201、204等）放行
  return true, nil
end

--- 请求前置：存活与登录校验、置加载态、生成请求头并预处理 URL
--- @param url string 请求地址
--- @param params table 请求参数（传递给 getHeaders）
--- @param callback function 回调函数 function(success, data, code)
--- @return string|nil url 预处理后的地址，请求被拦下时为 nil
--- @return table|nil headers 预处理后的请求头
function BaseModel:prepareRequest(url, params, callback)
  if not self:isAlive() then return nil end
  if self.needLogin and not Extensions.Account.isLoggedIn() then
    self:setError("请登录后使用")
    if callback then callback(false, nil, -1) end
    return nil
  end

  self.isLoading = true
  self.store:set({ loading = true })
  self:notifyListeners("loading", true)

  local headers = self:getHeaders(params)
  if self.urlProcessor then
    url, headers = self.urlProcessor(url, headers)
  end
  return url, headers
end

--- 包装 POST/PUT/DELETE 的网络回调：复位加载态、检查响应码、尽量解码 JSON
--- @param callback function 回调 function(success, data, code)
--- @return function 包装后的网络回调 function(code, content)
function BaseModel:wrapMutationCallback(callback)
  return self:runIfAlive(function(code, content)
    self.isLoading = false
    self.store:set({ loading = false })
    self:notifyListeners("loading", false)

    local success, errorMsg = self:checkResponseCode(code)
    if not success then
      errorMsg = errorMsg or "请求失败"
      self:setError(errorMsg)
      self:onLoadError(errorMsg)
      if callback then callback(false, nil, code) end
      return
    end

    -- 尝试解析 JSON，失败时原样返回响应体
    local ok, response = pcall(json.decode, content)
    if ok then
      if callback then callback(true, response, code) end
     else
      if callback then callback(true, content, code) end
    end
  end)
end

--- 通用 GET 请求（使用 getUrl/getHeaders/urlProcessor）
--- @param url string 请求地址（若提供则优先，否则使用 getUrl(params)）
--- @param params table 请求参数（会传递给 getHeaders 和 parseResponse）
--- @param callback function 回调函数 function(success, data, code)
function BaseModel:fetch(url, params, callback)
  if not self:isAlive() then return end

  url = url or self:getUrl(params)
  if not url then
    self:setError("缺少请求地址")
    if callback then callback(false, nil, -1) end
    return
  end

  local headers
  url, headers = self:prepareRequest(url, params, callback)
  if not url then return end

  local completed = false
  local wrappedCallback = self:runIfAlive(function(code, content)
    if completed then return end
    completed = true
    self.isLoading = false
    self.store:set({ loading = false })
    self:notifyListeners("loading", false)

    local success, errorMsg = self:checkResponseCode(code)
    if not success then
      errorMsg = errorMsg or "请求失败"
      self:setError(errorMsg)
      self:onLoadError(errorMsg)
      if callback then callback(false, nil, code) end
      return
    end

    local ok, response = pcall(json.decode, content)
    if ok then ok, response = pcall(self.parseResponse, self, response, params) end
    if not ok then
      print("[BaseModel] " .. tostring(response))
      self:setError("数据解析失败")
      self:onLoadError("数据解析失败")
      if callback then callback(false, nil, code) end
      return
    end

    self.data = response
    self.isLoaded = true
    self.error = nil
    self.store:set({ data = self.data, error = nil })

    self:onLoadSuccess(self.data)
    self:notifyListeners("dataChanged", self.data)

    if callback then callback(true, self.data, code) end
  end)

  if NetWork.get(url, headers, wrappedCallback) == false then wrappedCallback(-1) end
end

--- 通用 POST 请求
--- @param url string 请求地址
--- @param postData string|table POST 数据
--- @param params table 额外参数（传递给 getHeaders）
--- @param callback function 回调 function(success, data, code)
function BaseModel:post(url, postData, params, callback)
  local headers
  url, headers = self:prepareRequest(url, params, callback)
  if not url then return end

  NetWork.post(url, postData, headers, self:wrapMutationCallback(callback))
end

--- 通用 PUT 请求
--- @param url string 请求地址
--- @param putData string|table PUT 数据
--- @param params table 额外参数
--- @param callback function 回调 function(success, data, code)
function BaseModel:put(url, putData, params, callback)
  local headers
  url, headers = self:prepareRequest(url, params, callback)
  if not url then return end

  NetWork.put(url, putData, headers, self:wrapMutationCallback(callback))
end

--- 通用 DELETE 请求
--- @param url string 请求地址
--- @param params table 额外参数
--- @param callback function 回调 function(success, data, code)
function BaseModel:delete(url, params, callback)
  local headers
  url, headers = self:prepareRequest(url, params, callback)
  if not url then return end

  NetWork.delete(url, headers, self:wrapMutationCallback(callback))
end

--- 设置错误并通知监听器
--- @param error string 错误信息
function BaseModel:setError(error)
  self.error = error
  self.store:set({ error = error })
  self:notifyListeners("error", error)
end

--- 清除错误信息
function BaseModel:clearError()
  self.error = nil
end

--- 重置数据状态（不清除监听器）
function BaseModel:reset()
  self.data = nil
  self.isLoaded = false
  self.error = nil
end

--- 获取当前数据
function BaseModel:getData()
  return self.data
end

--- 判断是否有数据
function BaseModel:hasData()
  return self.data ~= nil
end

--- 添加事件监听
--- @param event string 事件名 (loading, dataChanged, error)
--- @param listener function|table 监听器（函数或包含事件方法的表）
function BaseModel:addListener(event, listener)
  if not self.listeners[event] then
    self.listeners[event] = {}
  end
  table.insert(self.listeners[event], listener)
end

--- 移除事件监听
--- @param event string 事件名
--- @param listener function|table 监听器
function BaseModel:removeListener(event, listener)
  if self.listeners[event] then
    for i, l in ipairs(self.listeners[event]) do
      if l == listener then
        table.remove(self.listeners[event], i)
        break
      end
    end
  end
end

--- 通知所有监听器
--- @param event string 事件名
--- @param ... any 参数
function BaseModel:notifyListeners(event, ...)
  -- 已销毁则不再通知
  if self.isDestroyed then return end

  if self.listeners[event] then
    for _, listener in ipairs(self.listeners[event]) do
      if type(listener) == "function" then
        listener(...)
       elseif listener[event] then
        listener[event](listener, ...)
      end
    end
  end
end

--- 清除所有监听器
function BaseModel:clearListeners()
  self.listeners = {}
end

--- 销毁实例
function BaseModel:destroy()
  self.isDestroyed = true
  if self.scope then self.scope:dispose() end
  if self.store then self.store:destroy() end
  self:clearListeners()
  self.data = nil
  self.error = nil
end

return BaseModel