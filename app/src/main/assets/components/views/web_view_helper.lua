-- components/views/web_view_helper.lua
-- webview 助手

import "android.webkit.WebSettings"
import "android.webkit.CookieManager"
import "android.webkit.URLUtil"
import "android.webkit.WebResourceResponse"
import "android.webkit.WebView"
import "android.net.Uri"
import "android.view.View"
import "androidx.appcompat.widget.AppCompatEditText"
import "androidx.activity.result.ActivityResultCallback"
import "androidx.activity.result.contract.ActivityResultContracts"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.PopupMenu"
import "com.google.android.material.textview.MaterialTextView"
import "java.io.File"
import "java.io.FileInputStream"
import "io.github.zhihulite.hydrogen.lua.widget.LuaWebView"

import "android.webkit.WebChromeClient"
import "android.webkit.DownloadListener"

local M = {}
local String = luajava.bindClass("java.lang.String")
local LuaWebView = luajava.bindClass("io.github.zhihulite.hydrogen.lua.widget.LuaWebView")
local LuaWebViewBridge = require("helpers.luawebview_bridge")
local mergedModulesJS = LuaWebViewBridge.getMergedModulesJS()

local function downloadFile(url, userAgent, contentDisposition, mimeType, contentLength)

  local fileName
  if contentDisposition and contentDisposition:match('filename="(.-)"') then
    fileName = NetWork.urlDecode(contentDisposition:match('filename="(.-)"'))
   else
    fileName = URLUtil.guessFileName(url, nil, nil)
  end

  local size = string.format("%.2f", (contentLength or 0) / 1024 / 1024) .. "MB"

  Helpers.MaterialDialog.show({
    title = "下载文件",
    message = "文件类型：" .. (mimeType or "未知") .. "\n文件大小：" .. size .. "\n请手动复制链接下载",
    positiveText = "复制",
    onPositive = function()
      Helpers.UI.copyText(url)
      tip("复制下载链接成功")
    end,
    negativeText = "取消",
  })
end

-- 辅助函数：自动判断 MIME 类型
local function getMimeType(acceptTypes)
  if not acceptTypes or #acceptTypes == 0 then
    return "*/*"
  end

  local mime = acceptTypes[0]
  -- 未写 accept 的 <input type="file">，getAcceptTypes() 返回长度 1、元素为空串的数组
  if not mime or mime == "" then
    return "*/*"
  end

  if mime:find("image") or mime == "*/*" then
    return "image/*"
   elseif mime:find("video") then
    return "video/*"
   elseif mime:find("audio") then
    return "audio/*"
   elseif mime:find("pdf") then
    return "application/pdf"
  end

  return mime
end

function M.new(webView)
  if not luajava.instanceof(webView, LuaWebView) then
    error("仅支持 LuaWebView 使用")
  end

  local self = {
    webView = webView,
    settings = {},
    bridge = nil,
    isDestroyed = false,
    fileUploadEnabled = false,
    fileUploadOwner = nil,
    fileUploadLauncher = nil,
    filePathCallback = nil,
    webVideoView = nil,
    webVideoRoot = nil,
    savedScrollY = nil,
  }
  setmetatable(self, { __index = M })
  self.bridge = LuaWebViewBridge.addBridge(self.webView, self.settings)

  return self
end

-- 开启文件上传功能，传入 Activity 或 Fragment
function M:enableFileUpload(owner)
  if not self:isAlive() then return self end

  if not owner then
    error("enableFileUpload: 无法获取 Activity/Fragment")
    return self
  end

  self.fileUploadEnabled = true
  self.fileUploadOwner = owner

  -- 注册 Launcher（browser_fragment 在 onCreate 期调用，处于注册窗口内）
  self.fileUploadLauncher = self.fileUploadOwner.registerForActivityResult(
  ActivityResultContracts.OpenDocument(),
  luajava.createProxy(ActivityResultCallback, {
    onActivityResult = function(uri)
      local callback = self.filePathCallback
      self.filePathCallback = nil
      if not callback then return end
      -- 用户取消选择时 uri 为空，必须回传 nil 结束本次选择，否则 WebView 的
      -- <input type="file"> 会一直卡在等待状态
      if not uri then
        callback.onReceiveValue(nil)
        return
      end
      local uriArray = luajava.newArray(Uri, 1)
      uriArray[0] = uri
      callback.onReceiveValue(uriArray)
    end
  })
  )

  return self
end

-- 关闭文件上传功能
function M:disableFileUpload()
  self.fileUploadEnabled = false
  if self.filePathCallback then
    self.filePathCallback.onReceiveValue(nil)
    self.filePathCallback = nil
  end
  self.fileUploadOwner = nil
  self.fileUploadLauncher = nil
  return self
end

function M:isAlive()
  return not self.isDestroyed and self.webView ~= nil
end

function M:runIfAlive(callback)
  if not callback then
    error("WebViewHeleper:runIfAlive 必须为 function 类型")
  end

  return function(...)
    if self:isAlive() then
      return callback(...)
    end
  end
end

-- 设置配置（已在 new 自动初始化 JS 桥接）
function M:setSettings(settings)
  if not self:isAlive() then return self end
  if type(settings) == "table" then
    table.clear(self.settings)
    for key, value in pairs(settings) do
      self.settings[key] = value
    end
  end
  return self
end

function M:setMessageListener(listener)
  if not self:isAlive() then return self end
  if type(listener) ~= "function" then
    error("setMessageListener 需要传入一个函数")
  end

  if self.bridge and self.bridge.setMessageListener then
    self.bridge.setMessageListener(self:runIfAlive(listener))
  end

  return self
end

function M:setPageType(pageType)
  if not self:isAlive() then return self end
  self.settings.pageType = pageType
  return self
end

function M:initFindListener()
  if not self:isAlive() then return self end

  self.webView.setFindListener(luajava.createProxy(WebView.FindListener, {
    onFindResultReceived = self:runIfAlive(function(activeMatchOrdinal, numberOfMatches, isDoneCounting)
      if numberOfMatches == 0 then
        tip("未查找到该关键词")
        return
      end

      local status = isDoneCounting and "成功" or "失败"
      local current = activeMatchOrdinal + 1
      local remaining = numberOfMatches - current
      tip(string.format("查找%s 当前第%d个 还剩%d个", status, current, remaining))
    end)
  }))
end

local fontScale = activity.resources.configuration.fontScale
-- fontScale 是 Java float，×100 后带浮点尾数，四舍五入取整才能喂给 setTextZoom(int)
local textZoom = math.floor(fontScale * 100 + 0.5)
function M:initSettings()
  if not self:isAlive() then return self end
  local settings = self.webView.settings
  settings.appCacheEnabled = true
  settings.cacheMode = WebSettings.LOAD_DEFAULT
  settings.domStorageEnabled = true
  settings.databaseEnabled = true
  settings.javaScriptEnabled = true
  settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
  -- 安卓15及以下兼容：WebView 字体大小适配
  -- 问题：低版本 createPackageContext 挂载资源时 fontScale 被重置为 1.0，导致系统字体设置不生效
  -- 方案：手动读取当前 Context 的 fontScale，换算为 textZoom 强制设置到 WebView
  -- 安卓15+ 已通过 register_resource_paths 修复，此方案兼容所有版本无副作用
  settings.textZoom = textZoom

  self.webView.backgroundColor = 0
  -- 开启debug模式
  self.webView.webContentsDebuggingEnabled = true
  -- 初始化查找监听
  self:initFindListener()
  return self
end

function M:initNoImageMode()
  if not self:isAlive() then return self end
  local noImage = Extensions.Config.getBool(Constants.SharedDataKeys.NO_IMAGE)
  self.webView.settings.blockNetworkImage = noImage
  return self
end

function M:initDownloadListener()
  if not self:isAlive() then return self end
  self.webView.setDownloadListener(luajava.createProxy(DownloadListener, {
    onDownloadStart = self:runIfAlive(function(url, userAgent, contentDisposition, mimeType, contentLength)
      downloadFile(url, userAgent, contentDisposition, mimeType, contentLength)
    end)
  }))
  return self
end

function M:setUA(ua)
  if not self:isAlive() then return self end
  self.webView.settings.userAgentString = ua
  return self
end

function M:setPCUA()
  if not self:isAlive() then return self end
  local ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
  self.webView.settings.userAgentString = ua
  return self
end

function M:setZhiHuUA()
  if not self:isAlive() then return self end
  local currentUA = self.webView.settings.userAgentString
  local ua = "ZhihuHybrid com.zhihu.android/Futureve/9.13.0 " .. currentUA
  self.webView.settings.userAgentString = ua
  return self
end


function M:setQQUA()
  if not self:isAlive() then return self end
  local ua = "Mozilla/5.0 (Linux; Android 14; Pixel 8 Pro) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/120.0.0.0 Mobile MQQBrowser/6.2 TBS/123456 Safari/537.36 V1_AND_SQ_8.9.90_xxx QQ/8.9.90 NetType/WIFI WebP/0.3.0 Pixel/1440"
  self.webView.settings.userAgentString = ua
  return self
end

function M:setWebViewClient(callbacks)
  if not self:isAlive() then return self end
  callbacks = callbacks or {}

  local defaultCallbacks = {
    onPageStarted = function(view, url, favicon)
      if mergedModulesJS and mergedModulesJS ~= "" then
        self:evaluateJavascript(mergedModulesJS)
      end
    end,
    shouldInterceptRequest = function(view, url)
      return self:onInterceptRequest(view, url)
    end,
    onReceivedSslError = function(view, handler, error)
      -- 证书校验失败即中断加载，防止中间人用自签证书截获登录 Cookie
      handler.cancel()
    end,
    onRenderProcessGone = function(webView, renderProcessGoneDetail)
      -- WebView 渲染进程崩溃回调
      -- 返回 true 表示已处理，系统不会终止当前 Activity
      -- 返回 false 则系统会弹出"应用已停止"对话框并退出
      return true
    end,
  }

  local merged = {}

  -- 默认回调必须执行，用户回调可选（用户返回值优先）
  for k, defaultFunc in pairs(defaultCallbacks) do
    merged[k] = self:runIfAlive(function(...)
      local defaultResult = defaultFunc(...)
      if callbacks[k] then
        local userResult = callbacks[k](...)
        return userResult or defaultResult
      end
      return defaultResult
    end)
  end

  -- 用户独有的回调（默认回调中不存在的），直接安全包装
  for k, userFunc in pairs(callbacks) do
    if not defaultCallbacks[k] then
      merged[k] = self:runIfAlive(userFunc)
    end
  end

  self.webView.setWebViewClient(luajava.createProxy(
  LuaWebView.Creator, merged))
  return self
end

function M:onInterceptRequest(view, url)
  if not self:isAlive() then return nil end
  local customFontPath = Extensions.Config.getString(Constants.SharedDataKeys.CUSTOM_WEB_FONT)
  if url and url:find("customappfont") and customFontPath then
    if customFontPath=="appfont" then
      customFontPath=Helpers.Static.fontPath("product");
    end
    local fontFile = File(customFontPath)
    if fontFile.exists() and fontFile.canRead() then
      local fis = FileInputStream(fontFile)
      return WebResourceResponse("application/x-font-ttf", "utf-8", fis)
     else
      Extensions.Config.delete(Constants.SharedDataKeys.CUSTOM_WEB_FONT)
      tip("自定义字体文件不可读，已清空")
    end
  end
  return nil
end

import "android.graphics.Bitmap"
local blankIcon = Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888)
function M:setWebChromeClient(callbacks)
  if not self:isAlive() then return self end
  callbacks = callbacks or {}

  local protectedCallbacks = {
    onShowCustomView = true,
    onHideCustomView = true,
    onJsAlert = true,
    onJsConfirm = true,
    onJsPrompt = true,
    getDefaultVideoPoster = true,
  }

  -- 如果开启了文件上传，也要保护这些回调
  if self.fileUploadEnabled then
    protectedCallbacks.onShowFileChooser = true
  end

  for k in pairs(callbacks) do
    if protectedCallbacks[k] then
      error("禁止覆盖 WebChromeClient 的默认回调: " .. k)
    end
  end

  local rootView = activity.window.decorView

  local defaultCallbacks = {
    onShowCustomView = function(view, callback)
      _G.webViewfullscreenMode = true
      -- 全屏视图挂在 decorView 上，存到 self 才能在 destroy 时摘除
      self.webVideoView = view
      self.webVideoRoot = rootView
      self.savedScrollY = self:getScrollY()
      self.webView.visibility = View.GONE
      rootView.addView(view)
    end,
    onHideCustomView = function()
      _G.webViewfullscreenMode = false
      self.webView.visibility = View.VISIBLE
      if self.webVideoView then
        rootView.removeView(self.webVideoView)
        self.webVideoView = nil
        self.webVideoRoot = nil
      end
      Helpers.UI.runDelayed(200, self:runIfAlive(function()
        self.webView.scrollTo(0, self.savedScrollY or 0)
      end))
    end,
    onJsAlert = function(view, url, message, result)
      Helpers.MaterialDialog.show({
        title = url,
        message = message,
        cancelable = false,
        onPositive = function() result.confirm() end,
      })
      return true
    end,
    onJsConfirm = function(view, url, message, result)
      Helpers.MaterialDialog.show({
        title = url,
        message = message,
        cancelable = false,
        onPositive = function() result.confirm() end,
        negativeText = "取消",
        onNegative = function() result.cancel() end,
      })
      return true
    end,
    onJsPrompt = function(view, url, message, defaultValue, result)
      local editText = AppCompatEditText(activity)
      editText.text = defaultValue
      Helpers.MaterialDialog.show({
        title = url,
        message = message,
        view = editText,
        cancelable = false,
        onPositive = function()
          result.confirm(editText.text)
        end,
        negativeText = "取消",
        onNegative = function() result.cancel() end,
      })
      return true
    end,
    getDefaultVideoPoster = function()
      return blankIcon
    end,
  }

  -- 如果开启了文件上传，添加上传回调
  if self.fileUploadEnabled then
    defaultCallbacks.onShowFileChooser = function(webView, filePathCallback, fileChooserParams)
      self.filePathCallback = filePathCallback
      local acceptTypes = fileChooserParams.getAcceptTypes()
      local mimeType = getMimeType(acceptTypes)
      if self.fileUploadLauncher then
        local mimeArray = luajava.newArray(String, 1)
        mimeArray[0] = mimeType
        self.fileUploadLauncher.launch(mimeArray)
      end
      return true
    end
  end

  local merged = {}

  -- 先放入默认回调，统一经存活检查包装
  for key, defaultFunc in pairs(defaultCallbacks) do
    merged[key] = self:runIfAlive(defaultFunc)
  end

  -- 用户回调只允许覆盖非保护的回调
  for key, userFunc in pairs(callbacks) do
    if not protectedCallbacks[key] then
      merged[key] = self:runIfAlive(userFunc)
    end
  end

  self.webView.setWebChromeClient(luajava.createProxy(
  LuaWebView.ChromeCreator, merged))
  return self
end

function M:evaluateJavascript(script, callback)
  if not self:isAlive() then return end
  self.webView.evaluateJavascript(script, {
    onReceiveValue = self:runIfAlive(function(value)
      if callback then callback(value) end
    end)
  })
end

function M:findAllAsync(text)
  if not self:isAlive() then return end
  self.webView.findAllAsync(text)
end

function M:clearMatches()
  if not self:isAlive() then return end
  self.webView.clearMatches()
end

function M:findNext(forward)
  if not self:isAlive() then return end
  self.webView.findNext(forward)
end

function M:showSearchDialog()
  if not self:isAlive() then return end

  local dialogViews = {}
  Helpers.MaterialDialog.show({
    title = "搜索",
    view = loadlayout({
      LinearLayoutCompat, orientation = "vertical", padding = "16dp",
      { MaterialTextView, text = "输入搜索内容", textIsSelectable = true, layout_marginBottom = "8dp" },
      { AppCompatEditText, id = "search_input", layout_width = "match_parent", hint = "请输入搜索内容", singleLine = true }
    }, dialogViews),
    positiveText = "新搜索",
    -- 新搜索与查找都不关闭对话框
    onPositive = function()
      local text = dialogViews.search_input and dialogViews.search_input.text or ""
      if text == "" then
        tip("请输入搜索内容")
        return false
      end
      self:clearMatches()
      self:findAllAsync(text)
      return false
    end,
    negativeText = "查找",
    onNegative = function(dialog)
      local popup = PopupMenu(activity, dialog.getButton(dialog.BUTTON_NEGATIVE))
      local menu = popup.Menu
      menu.add("上一个").onMenuItemClick = function() self:findNext(false); return true end
      menu.add("下一个").onMenuItemClick = function() self:findNext(true); return true end
      menu.add("取消").onMenuItemClick = function() self:clearMatches(); tip("取消成功"); return true end
      popup.show()
      return false
    end,
    neutralText = "关闭",
  })
end

function M:getUrl()
  if not self:isAlive() then return nil end
  return self.webView.url
end

function M:reload()
  if not self:isAlive() then return end
  self.webView.reload()
end

function M:goForward()
  if not self:isAlive() then return end
  if self.webView.canGoForward() then
    self.webView.goForward()
  end
end

function M:goBack()
  if not self:isAlive() then return end
  if self.webView.canGoBack() then
    self.webView.goBack()
  end
end

function M:stopLoading()
  if not self:isAlive() then return end
  self.webView.stopLoading()
end

function M:canGoForward()
  if not self:isAlive() then return false end
  return self.webView.canGoForward()
end

function M:canGoBack()
  if not self:isAlive() then return false end
  return self.webView.canGoBack()
end

function M:scrollTo(x, y)
  if not self:isAlive() then return end
  self.webView.scrollTo(x, y)
end

function M:getScrollY()
  if not self:isAlive() then return 0 end
  return self.webView.scrollY
end

function M:saveWebArchive(path)
  if not self:isAlive() then return end
  self.webView.saveWebArchive(path)
end

function M:clearCache()
  if not self:isAlive() then return end
  self.webView.clearCache(true)
  self.webView.clearFormData()
  self.webView.clearHistory()
end

function M:destroy()
  -- 全屏播放中销毁：把挂到 decorView 上的视频视图摘掉
  if self.webVideoView then
    if self.webVideoRoot then
      self.webVideoRoot.removeView(self.webVideoView)
    end
    self.webVideoView = nil
    self.webVideoRoot = nil
    _G.webViewfullscreenMode = false
  end

  self.isDestroyed = true
  if self.bridge and self.bridge.destroy then self.bridge:destroy() end
  self.bridge = nil
  if self.webView then
    self.webView.stopLoading()
    self.webView.destroy()
    self.webView = nil
  end
  -- 清理文件上传回调
  self:disableFileUpload()
end

return M