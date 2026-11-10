-- pages/activity/login/login_activity.lua
-- 登录页面

require("init_app")

local BaseActivity = require("pages.base.base_activity")
local WebViewHelper = require("components.views.web_view_helper")

local LoginActivity = Extensions.Class(BaseActivity, {"login"})

function LoginActivity:onCreate(params)
  self.url = (params and params.url) or "https://www.zhihu.com/signin"
  self.loggingIn = false
  self.waitingForSignIn = false
  self.signInData = nil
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
        Helpers.BottomDialog.confirm("即将打开第三方应用，是否继续?", self:runIfAlive(function()
          Helpers.UI.openUrl(url)
        end))
        return true
      end
      if url:find("qq.com") then
        view.stopLoading()
        self.webViewHelper:setQQUA()
        view.loadUrl(url)
        return true
      end
      if url and url:find("^https://www%.zhihu%.com/") and not url:find("/signin") then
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

-- 登录页跳走后隐藏网页并提示“登录中”，登录票据早于跳转到达时在这里补处理
function LoginActivity:waitSignIn()
  if self.loggingIn then return end
  self.waitingForSignIn = true
  self.views.status_title.text = "正在登录中"
  self.views.progress.visibility = View.VISIBLE
  self.views.webview.visibility = View.INVISIBLE

  local data = self.signInData
  if data then
    self.signInData = nil
    self:onSignIn(data)
  end
end

function LoginActivity:onSignIn(data)
  if self.loggingIn then return end
  if not self.waitingForSignIn then
    -- 登录票据比页面跳转先到，等跳转后再处理
    self.signInData = data
    return
  end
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
  self.signInData = nil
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