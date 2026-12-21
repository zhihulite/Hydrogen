-- services/api/network.lua
-- 通用请求模块

local M = {}

local CookieManager = luajava.bindClass("android.webkit.CookieManager")

-- 全局控制变量
local canLoad = true
local tipDialog = nil

-- 辅助函数
local function showTip(msg)
  tip(msg)
end

-- 触发安全验证后 canLoad 置 false，请求全部暂停到重启应用为止；
-- 并发请求会各自撞上这道闩，用秒级时间戳把提示压成每 5 秒一条
local blockedTipAt = 0
local function isBlocked()
  if canLoad ~= false then return false end
  local now = os.time()
  if now - blockedTipAt >= 5 then
    blockedTipAt = now
    showTip("请求已暂停，完成安全验证后请重启应用")
  end
  return true
end

-- 响应处理
local function handleResponse(result, url, reqHeaders, callback, method, data)
  local code = result.code
  local content = result.text

  if not url or not url:find("zhihu%.com") then
    if callback then callback(code, content) end
    return
  end

  if code == 403 then
    local ok, decoded = pcall(json.decode, content)
    if ok and type(decoded) == "table" and decoded.error then
      if decoded.error.message and decoded.error.redirect then
        if not tipDialog or not tipDialog.isShowing() then
          canLoad = false
          tipDialog = Helpers.MaterialDialog.show({
            title = "提示",
            message = decoded.error.message,
            -- 请求已全部暂停，需经「立即跳转」完成验证并重启应用才能恢复
            cancelable = false,
            positiveText = "立即跳转",
            onPositive = function()
              Router.go(Routes.browser, { url = decoded.error.redirect })
              showTip("已跳转，成功后请自行退出")
            end,
          }).dialog
        end
       elseif decoded.error.message then
        showTip(decoded.error.message)
      end
    end
   elseif code == 401 then
    if Extensions.Account.getUserId() then
      if not tipDialog or not tipDialog.isShowing() then
        tipDialog = Helpers.MaterialDialog.show({
          title = "提示",
          message = "登录状态已失效，已自动帮你清除失效的登录状态。你可以点击下方我知道了来跳转登录",
          cancelable = false,
          positiveText = "我知道了",
          onPositive = function()
            Extensions.Account.logout()
            Router.go(Routes.login)
          end,
        }).dialog
      end
    end
   elseif code == 400 then
    local ok, decoded = pcall(json.decode, content)
    if ok and type(decoded) == "table" and decoded.error and decoded.error.message then
      showTip("知乎提示：" .. decoded.error.message)
    end
  end

  if callback then
    callback(code, content)
  end
end

-- 统一请求方法
function M.request(url, method, data, headers, callback)
  method = string.lower(method or "get")
  if method == "get" then
    M.get(url, headers, callback)
   elseif method == "head" then
    M.head(url, headers, callback)
   elseif method == "post" then
    M.post(url, data, headers, callback)
   elseif method == "put" then
    M.put(url, data, headers, callback)
   elseif method == "delete" then
    M.delete(url, headers, callback)
  end
end

-- ZSE96 加密（如果存在）
local zse96Encrypt = nil
pcall(function()
  zse96Encrypt = require("services.api.zse96").encrypt
end)


--- 知乎分页 URL 规范化：仅按初始请求根域处理，非知乎 URL 原样返回。
--- @param url string 请求地址
--- @param initialUrl string|nil 初始请求地址；以 www.zhihu.com 开头时才做 www 统一
--- @return string
function M.normalizeZhihuUrl(url, initialUrl)
  if type(url) ~= "string" then return url end
  local isZhihu = url:find("zhihu%.com", 1, false)
    or initialUrl and initialUrl:find("zhihu%.com", 1, false)
  if not isZhihu then return url end

  url = url:gsub("^http://", "https://", 1)
  if url:find("^//") then url = "https:" .. url end
  if not url:find("^https://") then
    url = "https://" .. url:gsub("^%/?", "")
  end

  if initialUrl and initialUrl:find("^https://www%.zhihu%.com") then
    url = url:gsub("^https://api%.zhihu%.com", "https://www.zhihu.com/api/v4")
    url = url:gsub("api%.zhihu%.com", "www.zhihu.com/api/v4")
  end
  return url
end

--- 归位可选参数：headers 省略时它的位置上是 callback，据类型归一两个可选参数
--- @param headers table|function|nil
--- @param callback function|nil
--- @param fallbackKey string|nil headers 缺省时取用的 Headers 身份 key
--- @return table|nil headers, function|nil callback
local function resolveArgs(headers, callback, fallbackKey)
  if type(headers) == "function" then
    return fallbackKey and _G.Headers[fallbackKey], headers
  end
  if headers then
    return headers, callback
  end
  return fallbackKey and _G.Headers[fallbackKey], callback
end

--- 只给带实体内容的请求补 POST 身份；空 body 的写操作不带 content-type
---@param data string|table|nil
---@return table|nil headers
local function mutationHeaders(data, headers, fallbackKey)
  if headers then return headers end
  if data ~= nil and data ~= "" then
    return _G.Headers[fallbackKey]
  end
  return nil
end

--- 给 zhihu.com 的请求补 zse96 签名（skipZse96 为真时跳过）：
--- 命中的请求其 URL 与 headers 会被签名结果整体替换，调用方传入的 headers 不生效；
--- 未登录时 zse96.encrypt 会 error，捕获后提示登录并按 401 回调收尾
--- @return string url, table|nil headers, boolean ok 为 false 时调用方应立即返回
local function signIfNeeded(url, headers, callback, skipZse96)
  if skipZse96 or not zse96Encrypt or not url:find("https://www.zhihu.com") then
    return url, headers, true
  end
  local okZ, newUrl, newHeaders = pcall(zse96Encrypt, url)
  if not okZ then
    showTip("请先登录")
    if callback then callback(401, nil) end
    return url, headers, false
  end
  return newUrl, newHeaders, true
end

-- GET请求
function M.get(url, headers, callback, skipZse96)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback, Constants.RequestHeadKeys.DEFAULT_HEAD)

  local okSign
  url, headers, okSign = signIfNeeded(url, headers, callback, skipZse96)
  if not okSign then return false end

  Http.get(url, headers, function(result)
    handleResponse(result, url, headers, callback, "get")
  end)
end

-- GET请求（返回原始字节）
function M.getRaw(url, headers, callback, skipZse96)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback, Constants.RequestHeadKeys.DEFAULT_HEAD)

  local okSign
  url, headers, okSign = signIfNeeded(url, headers, callback, skipZse96)
  if not okSign then return false end

  -- 第三个回参是引擎抽好的 Content-Type（已去掉 charset 部分）
  Http.get(url, headers, function(result)
    callback(result.code, result.bytes, result.contentType)
  end)
end

function M.head(url, headers, callback)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback)

  -- 第三个回参是引擎抽好的 Content-Type（已去掉 charset 部分），
  -- result.headers 里取到的是 Java List 包装，Lua 侧不能直接当字符串用
  Http.head(url, headers, function(result)
    if callback then
      callback(result.code, result.headers, result.contentType)
    end
end)end

function M.post(url, data, headers, callback)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback)
  headers = mutationHeaders(data, headers, Constants.RequestHeadKeys.POST)

  Http.post(url, data, headers, function(result)
    handleResponse(result, url, headers, callback, "post", data)
  end)
end

function M.put(url, data, headers, callback)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback)
  headers = mutationHeaders(data, headers, Constants.RequestHeadKeys.POST)

  Http.put(url, data, headers, function(result)
    handleResponse(result, url, headers, callback, "put", data)
  end)
end

function M.delete(url, headers, callback)
  url = M.normalizeZhihuUrl(url, url)
  if isBlocked() then return false end
  headers, callback = resolveArgs(headers, callback, Constants.RequestHeadKeys.DEFAULT_HEAD)

  Http.delete(url, headers, function(result)
    handleResponse(result, url, headers, callback, "delete")
  end)
end

-- 获取Cookie
function M.getCookie(url)
  local cm = CookieManager.instance
  return cm.getCookie(url)
end

-- 设置Cookie
function M.setCookie(url, cookie)
  local cm = CookieManager.instance
  cm.setCookie(url, cookie)
  cm.flush()
end

-- 清空指定名字的单个 cookie
function M.clearCookie(url, name)
  local host = url:match("^https?://([^/]+)"):match("^([^:]+)")
  local parts = {}
  for p in host:gmatch("[^.]+") do table.insert(parts, p) end
  local domain = #parts >= 2 and ("." .. parts[#parts - 1] .. "." .. parts[#parts]) or host
  local cm = CookieManager.instance
  cm.setCookie(url, name .. "=; Path=/; Max-Age=0; Domain=" .. domain)
  cm.flush()
end

-- 清除所有Cookie
function M.clearCookies()
  local cm = CookieManager.instance
  cm.removeAllCookies(nil)
  cm.flush()
end

-- URL编码
function M.urlEncode(str)
  if not str then return "" end
  return string.gsub(str, "([^%w%-%.%_%~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end)
end

-- URL解码
function M.urlDecode(str)
  if not str then return "" end
  return string.gsub(str, "%%(%x%x)", function(h)
    return string.char(tonumber(h, 16))
  end)
end

-- 设置全局加载状态
function M.setCanLoad(load)
  canLoad = load
end

-- 获取全局加载状态
function M.getCanLoad()
  return canLoad
end

return M
