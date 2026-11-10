-- pages/fragment/home/home_user.lua
-- 首页用户信息、登录态与 ZSE Cookie 处理

import "android.webkit.CookieManager"
import "io.github.zhihulite.hydrogen.lua.widget.LuaWebView"
import "android.view.View"

local UserModel = require("models.user.user_model")
local WebViewHelper = require("components.views.web_view_helper")

local M = {}

function M:loadUserInfo()
  if self.userModel then self.userModel:destroy() end
  self.loginReady = false
  if not Extensions.Account.isLoggedIn() then
    self:updateDrawerUser(nil)
    return
  end
  self.userModel = UserModel(Extensions.Account.getUserId())
  self.userModel:load(nil, self:runIfAlive(function(success, data)
    self:updateDrawerUser(data)
    if success then
      self:onLoginSuccess()
    end
  end))
end

function M:updateDrawerUser(data)
  if not self.drawerHeader then return end
  if data then
    self.drawerHeader.name.text = data.name
    self.drawerHeader.signature.text = data.headline and data.headline ~= "" and data.headline or "暂无签名"
    Helpers.Image.load(self.drawerHeader.avatar, data.avatarUrl)
   else
    self.drawerHeader.name.text = "未登录"
    self.drawerHeader.signature.text = "点击登录"
    -- 未登录头像使用本地 logo 位图（Bitmap 直接交给 Glide，不走网络解析）
    Helpers.Image.load(self.drawerHeader.avatar, Helpers.Static.image("logo"))
  end
  if self.lastLoginState then
    self.drawerHeader.logout.visibility = View.VISIBLE
   else
    self.drawerHeader.logout.visibility = View.GONE
  end
end

function M:checkZseCookie(userId)
  if not userId then return end

  local function hasZseCookie()
    local cookie = NetWork.getCookie("https://www.zhihu.com/")
    if not cookie then return false end
    local value = cookie:match("^%s*__zse_ck%s*=%s*([^;%s]+)")
    or cookie:match(";%s*__zse_ck%s*=%s*([^;%s]+)")
    return value ~= nil and value ~= '""'
  end

  if hasZseCookie() then return end

  local webView = loadlayout({ LuaWebView, layout_width = "fill", layout_height = "wrap" })
  local helper = WebViewHelper.new(webView)
  local dialog, completing, destroyed = nil, false, false

  local function canComplete()
    return not destroyed and dialog and dialog.isShowing()
    and Extensions.Account.getUserId() == userId and hasZseCookie()
  end

  local function tryComplete()
    if destroyed or completing then return true end
    if not hasZseCookie() then return false end
    completing = true
    self:ui(function()
      if not canComplete() then completing = false return end
      CookieManager.instance.flush()
      tip("已获取 __zse_ck")
      dialog.dismiss()
    end)
    return true
  end

  local function onDismiss()
    destroyed = true
    local parent = webView.parent
    if parent then parent.removeView(webView) end
    helper:destroy()
    luajava.clear(webView)
    dialog = nil
  end

  helper:initSettings():setWebViewClient({
    shouldOverrideUrlLoading = self:runIfAlive(function() return tryComplete() end),
    onPageStarted = self:runIfAlive(function() tryComplete() end),
    onPageFinished = self:runIfAlive(function() tryComplete() end),
  }):setWebChromeClient()

  dialog = Helpers.MaterialDialog.show({
    title = "获取 __zse_ck",
    message = "需要获取 __zse_ck，正在加载你的知乎个人主页。请按页面提示完成验证。",
    view = webView,
    cancelable = false,
    noButtons = true,
    onDismiss = onDismiss,
  }).dialog

  webView.loadUrl("https://www.zhihu.com/people/" .. NetWork.urlEncode(userId))
end

function M:onLoginSuccess()
  buildHeaders()
  self.loginReady = true
  local userId = Extensions.Account.getUserId()
  self:checkZseCookie(userId)
  if self.pageModels.collections then
    self.pageModels.collections:setUserId(userId)
  end
  if self.pageModels.follow_content then
    self.pageModels.follow_content:setUserId(userId)
  end
end

return M
