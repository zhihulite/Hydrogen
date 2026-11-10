-- pages/fragment/home/home_drawer.lua
-- 账户入口、分组菜单与抽屉页面切换

import "android.view.Gravity"
import "android.view.View"
import "androidx.drawerlayout.widget.DrawerLayout"
import "java.lang.Runnable"

local HomeConfig = require("pages.fragment.home.home_config")
local HomeActions = require("pages.fragment.home.home_actions")
local M = {}

function M:initDrawer()
  self:setupDrawerHeader()
  self:setupDrawerMenu()
  local drawer = self.views.drawer
  local ok, err = pcall(HomeActions.setupDrawerEdge, drawer)
  if not ok then print("抽屉边缘手势设置失败", err) end
  self.drawerBack = self:addBackPressedCallback({
    enabled = false,
    handleOnBackPressed = function()
      if drawer.isDrawerOpen(Gravity.START) then
        drawer.closeDrawer(Gravity.START)
       else
        self:switchToPage("主页")
      end
    end,
  })
  drawer.addDrawerListener(luajava.createProxy(DrawerLayout.DrawerListener, {
    onDrawerOpened = self:runIfAlive(function() self.drawerBack.enabled = true end),
    onDrawerClosed = self:runIfAlive(function() self.drawerBack.enabled = self.currentPage ~= "主页" end),
  }))
end

function M:setupDrawerHeader()
  local nav = self.views.nav_view
  local headerViews = {}
  local header = loadlayout(Layouts.pages.home.drawer_header, headerViews)
  headerViews.card.onClick = function()
    self.views.drawer.closeDrawer(Gravity.START)
    if Extensions.Account.isLoggedIn() then
      Router.go(Routes.people, { id = Extensions.Account.getUserId() })
     else
      Router.go(Routes.login)
    end
  end
  headerViews.logout.onClick = function()
    Helpers.BottomDialog.confirm("确定要退出登录吗？", self:runIfAlive(function()
      local headers = { cookie = NetWork.getCookie("https://www.zhihu.com/") }
      NetWork.get("https://www.zhihu.com/logout", headers, self:runIfAlive(function()
        Extensions.Account.logout()
        tip("已退出登录")
        activity.recreate()
      end), true)
    end))
  end
  nav.addHeaderView(header)
  self.drawerHeader = headerViews
end

function M:setupDrawerMenu()
  local nav = self.views.nav_view
  local menu = nav.menu
  menu.clear()
  local pages = HomeConfig.drawerPages
  local menuItems = {}
  for _, page in ipairs(pages) do
    menuItems[#menuItems + 1] = {
      id = page.name,
      title = page.name,
      icon = Helpers.Static.materialDrawable(page.icon, 24, true),
      checkable = not page.isSpecial,
      group = page.group or 1,
    }
  end
  local idMap = loadmenu(menu, menuItems)
  self.drawerMenuItems = idMap
  self:updateDrawerSelection(self.currentPage or "主页")
  nav.setNavigationItemSelectedListener({
    onNavigationItemSelected = function(menuItem)
      local pageName = menuItem.title
      local info = HomeConfig.findDrawerPage(pageName)
      if info and info.needLogin and not info.isSpecial and not Extensions.Account.isLoggedIn() then
        tip("请登录后使用")
        return false
      end
      self:switchToPage(pageName)
      self.views.drawer.closeDrawer(Gravity.START)
      return not info or not info.isSpecial
    end
  })
end

function M:updateDrawerSelection(pageName)
  if not self.drawerMenuItems then return end
  for name, item in pairs(self.drawerMenuItems) do
    item.checked = name == pageName
  end
end

function M:switchToPage(pageName)
  local info = HomeConfig.findDrawerPage(pageName)
  if not info or self.currentPage == pageName then return end
  if info.isSpecial then
    HomeActions.handleSpecialPage(pageName, HomeActions.showMoreOptionsDialog)
    return
  end
  local page = self:ensurePageInitialized(pageName)
  if self.currentPage then self.pageViews[self.currentPage].visibility = View.GONE end
  page.visibility = View.VISIBLE
  self.currentPage = pageName
  self:updateDrawerSelection(pageName)
  self.drawerBack.enabled = pageName ~= "主页"
  self.views.toolbar.title = info.title or pageName
  self:updateToolbarMenu(pageName)
  if info.type ~= "home" then self.pageModels[info.modelKey]:ensureLoaded() end
end

return M
