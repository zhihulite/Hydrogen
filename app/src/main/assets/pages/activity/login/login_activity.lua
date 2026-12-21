-- pages/activity/login/login_activity.lua
-- 登录页面

require("init_app")

local BaseActivity = require("pages.base.base_activity")
local WebViewHelper = require("components.views.web_view_helper")

local LoginActivity = Extensions.Class(BaseActivity, {"login"})

-- 只有 www.zhihu.com 根路径到一级路径的页面算登录跳转
local function isWaitUrl(url)
  if not url then return false end
  local path = url:match("^https://www%.zhihu%.com/([^?#]*)")
  if not path then return url:match("^https://www%.zhihu%.com[?#]") ~= nil end
  if path:find("signin", 1, true) then return false end
  return path == "" or path:find("^[%w_%-]+/?$") ~= nil
end

function LoginActivity:onCreate(params)
  self.url = (params and params.url) or "https://www.zhihu.com/signin"
  self.loggingIn = false
  self.waitingForSignIn = false
end

function LoginActivity:initLayout()
  self.root_view = loadlayout(Layouts.pages.login.main, self.views)
end

function LoginActivity:initViews()
  local views = self.views
  local toolbar = views.toolbar
  Helpers.UI.setupToolbar(toolbar, {
    title = "登录",
    menu = {
      { id = "pc_mode", title = "PC 模式", click = function() self:switchMode(true) end },
      { id = "mobile_mode", title = "移动模式", click = function() self:switchMode(false) end },
      { id = "refresh", title = "刷新", click = function() if self.webViewHelper then self:openSignInPage() end end },
      { id = "clear_cookie", title = "清除 Cookie", click = function() self:clearCookie() end },
    }
  })

  self:setupEdgeToEdge({
    top = { views.main_container },
  })

  self.webViewHelper = WebViewHelper.new(views.webview)
  :initSettings()
  :initDownloadListener()

  :setSettings({ pageType = "signin", login_interceptor = true })
  :setWebViewClient({
    shouldOverrideUrlLoading = function(view, url)
      if url and not url:find("^https?://") then
        view.stopLoading()
        return true
      end
      if url:find("qq.com") then
        view.stopLoading()
        self.webViewHelper:setQQUA()
        view.loadUrl(url)
        return true
      end
      if isWaitUrl(url) then
        self:waitSignIn()
        return false
      end
      return false
    end,
    onPageFinished = function(view, url)
      self:showLoading(false)
    end,
  })
  :setWebChromeClient({
    onProgressChanged = function(view, newProgress)
      self:showLoading(newProgress < 100)
    end,
  })
  :setMessageListener(function(action, data)
    if action == "login_success" then
      self:ui(function() self:onSignIn(data) end)
    end
  end)

  views.back_btn.onClick = self:runIfAlive(function() self:finish() end)
  self:switchMode(false)
end

function LoginActivity:switchMode(isPC)
  if isPC then
    self.webViewHelper:setPCUA()
   else
    self.webViewHelper:setUA()
  end
  self:openSignInPage()
end

-- 登录页跳走后隐藏网页并提示“登录中”
function LoginActivity:waitSignIn()
  if self.loggingIn then return end
  self.waitingForSignIn = true
  self.views.status_title.text = "正在登录中"
  self.views.progress.visibility = View.VISIBLE
  self.views.webview.visibility = View.INVISIBLE
end

function LoginActivity:onSignIn(data)
  if self.loggingIn then return end
  -- 默认登录页自身也注入 sign_in 监听，拿到票据即视为成功
  self.loggingIn = true

  Extensions.Account.saveSignInData(data)
  local cookie = NetWork.getCookie("https://www.zhihu.com/")
  if not cookie or not (cookie:find("z_c0") or cookie:find("q_c1")) then
    tip("登录状态校验失败，请重试")
    self:openSignInPage()
    return
  end

  NetWork.get("https://www.zhihu.com/api/v4/me", { cookie = cookie }, self:runIfAlive(function(code, content)
    local result = nil
    if code == 200 and content then
      local ok, decoded = pcall(json.decode, content)
      if ok then result = decoded end
    end
    if result and result.id then
      Extensions.Account.saveUserId(result.id)
      CookieManager.instance.flush()
      tip("登录成功")
      self:later(500, function() self:finish() end)
     else
      tip("登录状态校验失败，请重试")
      self:openSignInPage()
    end
  end))
end

-- 重置登录状态并重新加载登录页，网页在登录页加载完成前保持隐藏
function LoginActivity:openSignInPage()
  self.loggingIn = false
  self.waitingForSignIn = false
  self.views.status_title.text = "正在打开知乎登录页"
  self:showLoading(true)
  self.webViewHelper.webView.loadUrl(self.url)
end

function LoginActivity:showLoading(loading)
  -- 登录页跳走后由 waitSignIn 接管显示，拿到登录结果前不露出网页
  if self.loggingIn or self.waitingForSignIn then return end
  self.views.progress.visibility = loading and View.VISIBLE or View.GONE
  self.views.webview.visibility = loading and View.INVISIBLE or View.VISIBLE
end

function LoginActivity:clearCookie()
  Helpers.BottomDialog.confirm("确定清除 Cookie 吗？", self:runIfAlive(function()
    NetWork.clearCookies()
    if self.webViewHelper then self:openSignInPage() end
    tip("已清除 Cookie")
  end))
end

function LoginActivity:onDestroy()
  if self.webViewHelper then
    self.webViewHelper:destroy()
    self.webViewHelper = nil
  end
  self.views = nil
end

return LoginActivity
