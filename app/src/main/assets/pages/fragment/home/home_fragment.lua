-- pages/fragment/home/home_fragment.lua
-- 首页栏目切换、内容懒加载与抽屉页面生命周期

import "android.view.View"
import "android.view.GestureDetector"
import "androidx.recyclerview.widget.RecyclerView"
import "androidx.core.view.ViewCompat"
import "androidx.viewpager.widget.ViewPager"
import "com.google.android.material.tabs.TabLayout"
import "android.content.res.ColorStateList"

local LuaPagerAdapter = luajava.bindClass("io.github.zhihulite.hydrogen.lua.widget.LuaPagerAdapter")
local FrameLayout = luajava.bindClass("android.widget.FrameLayout")
local BaseFragment = require("pages.base.base_fragment")
local DailyModel = require("models.feed.daily_model")
local CollectionTabModel = require("models.collection.collection_tab_model")
local FollowContentModel = require("models.feed.follow_content_model")
local HomeConfig = require("pages.fragment.home.home_config")
local HomeUser = require("pages.fragment.home.home_user")
local HomeToolbar = require("pages.fragment.home.home_toolbar")
local HomeDrawer = require("pages.fragment.home.home_drawer")

local HomeFragment = Extensions.Class(BaseFragment, { "home" })
HomeFragment:mixin(HomeUser, HomeToolbar, HomeDrawer)

function HomeFragment:ctor()
  self.pageModels = { home = {} }
  self.pageViews = {}
  self.homeTabStates = {}
  self.displayTabs = {}
  self.loginReady = false
end

function HomeFragment:onCreate(params)
  local order = Extensions.Config.getString(Constants.SharedDataKeys.HOME_TAB_ORDER, "")
  local items, seen = {}, {}
  for name in order:gmatch("[^,]+") do items[#items + 1] = name end
  -- 末项是默认打开的栏目，前面的条目决定启用范围和显示顺序。
  self.startItem = table.remove(items)
  for _, name in ipairs(items) do
    for _, tab in ipairs(HomeConfig.homeTabs) do
      if tab.name == name and not seen[name] then
        self.displayTabs[#self.displayTabs + 1] = tab
        seen[name] = true
      end
    end
  end
  if #self.displayTabs == 0 then self.displayTabs = HomeConfig.homeTabs end
end

function HomeFragment:onResume()
  local currentUserId = Extensions.Account.getUserId()
  if self.lastLoginState ~= currentUserId then
    self.lastLoginState = currentUserId
    self:loadUserInfo()
  end
  if not self.selectedTab and Extensions.Account.isLoggedIn() then
    self:onHomePageSelected(self.homePageViews.view_pager.currentItem)
  end
end

function HomeFragment:onDestroy()
  if self.userModel then self.userModel:destroy() end
  for _, model in pairs(self.pageModels.home) do model:destroy() end
  for key, model in pairs(self.pageModels) do
    if key ~= "home" then model:destroy() end
  end
  self.pageModels = {}
  self.pageViews = {}
  self.homeTabStates = {}
  self.homePageViews = nil
  self.drawerHeader = nil
  self.drawerRows = nil
end

function HomeFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.home.main, self.views)
end

function HomeFragment:_getCurrentModel()
  local page = HomeConfig.findDrawerPage(self.currentPage)
  if not page then return nil end
  if page.type == "home" then
    local tab = self.displayTabs[self.homePageViews.view_pager.currentItem + 1]
    return tab and self.pageModels.home[tab.name]
  end
  return self.pageModels[page.modelKey]
end

function HomeFragment:initViews()
  self:initDrawer()
  self:switchToPage("主页")
  local views = self.views
  self:setupEdgeToEdge({
    top = { views.main_container, views.nav_view },
    bottom = { views.nav_view },
  })

  local detector = GestureDetector(activity, { onDown = function() return true end })
  detector.onDoubleTap = function()
    local model = self:_getCurrentModel()
    local rv = model and model:getCurrentRecyclerView()
    if rv then rv.smoothScrollToPosition(0) end
    return true
  end
  views.toolbar.onTouch = function(v, event) return detector.onTouchEvent(event) end
end

function HomeFragment:registerModelBottomViews(model)
  for _, rv in ipairs(self:collectModelBottomViews(model)) do
    self:addEdgeToEdgeView(rv, "bottom")
  end
  ViewCompat.requestApplyInsets(activity.window.decorView)
end

function HomeFragment:ensurePageInitialized(pageName)
  if self.pageViews[pageName] then return self.pageViews[pageName] end
  local info = HomeConfig.findDrawerPage(pageName)
  if not info or info.isSpecial then return nil end
  local views = {}
  local page = loadlayout(HomeConfig.LAYOUT_MAP[info.type], views)
  self.pageViews[pageName] = page
  self.views.page_container.addView(page)
  if info.type == "home" then
    self.homePageViews = views
    self:initHomePage(views)
   else
    self:initPageWithModel(info.type, views)
    self:registerModelBottomViews(self.pageModels[info.modelKey])
  end
  return page
end

function HomeFragment:initHomePage(views)
  local pager, tabs = views.view_pager, views.tab_layout
  local adapter = LuaPagerAdapter()
  local loggedIn = Extensions.Account.isLoggedIn()
  local startIndex
  for i, tab in ipairs(self.displayTabs) do
    local placeholder = FrameLayout(activity)
    adapter.add(placeholder, tab.name)
    self.homeTabStates[i] = { tab = tab, placeholder = placeholder }
    if not tab.needLogin or loggedIn then
      if not startIndex or tab.name == self.startItem then startIndex = i - 1 end
    end
  end
  pager.adapter = adapter
  pager.setCurrentItem(startIndex or 0, false)
  tabs.setTabTextColors(AppTheme.colors.onSurfaceVariant, AppTheme.colors.primary)
  tabs.setSelectedTabIndicatorColor(AppTheme.colors.primary)
  tabs.setSelectedTabIndicatorHeight(dp2px(3))
  tabs.setupWithViewPager(pager)
  pager.addOnPageChangeListener(luajava.createProxy(ViewPager.OnPageChangeListener, {
    onPageSelected = self:runIfAlive(function(position) self:onHomePageSelected(position) end),
  }))
  self:onHomePageSelected(pager.currentItem)
end

-- TabLayout 使用原生 tab 文本，选中态由 indicator 和文字颜色表达。
local function styleFilters(tabs)
  local colors = AppTheme.colors
  tabs.backgroundColor = colors.surface
  tabs.tabTextColors = ColorStateList.valueOf(colors.onSurfaceVariant)
  tabs.setSelectedTabIndicatorColor(colors.primary)
  tabs.setSelectedTabIndicatorHeight(dp2px(3))
  tabs.tabIndicatorFullWidth = false
end

--- 关注页的 chip 与隐藏 TabLayout 双向联动：chip 负责显示与点击，TabLayout 驱动 ViewPager
---@param views table 关注页 views
function HomeFragment:bindFilterChips(views)
  local tabs = views.sub_tab_layout
  local chips = {}
  for i = 1, 3 do
    local chip = views["filter_chip_" .. i]
    if not chip then return end
    chips[i] = chip
    chip.onClick = function()
      -- 点击会翻转自身的 checked，这里按单选重新落定
      for j, other in ipairs(chips) do other.checked = j == i end
      local tab = tabs.getTabAt(i - 1)
      if tab then tab.select() end
    end
  end

  local function syncChecked(position)
    for i, chip in ipairs(chips) do
      chip.checked = i == position + 1
    end
  end

  local listener = luajava.createProxy(TabLayout.OnTabSelectedListener, {
    onTabSelected = function(tab) syncChecked(tab.position) end,
    onTabUnselected = function() end,
    onTabReselected = function() end,
  })
  tabs.addOnTabSelectedListener(listener)
  syncChecked(tabs.getSelectedTabPosition())
end

-- 多页模型初始化 Store 时，未指定的列表键指向当前选中的分区。
function HomeFragment:initializeHomeTab(state)
  local tab = state.tab
  local views = {}
  local page = loadlayout(Layouts.pages.home.tabs[tab.layout], views)
  state.placeholder.removeAllViews()
  state.placeholder.addView(page)
  self.homePageViews[tab.name] = views
  local model = tab.modelClass:new()
  self.pageModels.home[tab.name] = model
  state.model = model
  if views.recycler_view then
    model:setupSingle(views.recycler_view, views.swipe_refresh)
   else
    local defaultKey = nil
    model:setupTabs(views.sub_view_pager, views.sub_tab_layout, defaultKey)
    styleFilters(views.sub_tab_layout)
    self:bindFilterChips(views)
  end
  self:registerModelBottomViews(model)
  return model
end

function HomeFragment:onHomePageSelected(position)
  local state = self.homeTabStates[position + 1]
  if not state then return end
  if state.tab.needLogin and not Extensions.Account.isLoggedIn() then
    if self.selectedTab then
      tip("请登录后使用")
      self.homePageViews.view_pager.setCurrentItem(self.selectedTab, false)
     else
      local prompt = loadlayout(Helpers.Layout.text(nil, AppTextStyle.titleMedium, "点击登录后查看关注动态", {
        layout_width = "fill", layout_height = "fill", gravity = "center",
      }))
      prompt.onClick = function() Router.go(Routes.login) end
      state.placeholder.addView(prompt)
    end
    return
  end
  self.selectedTab = position
  local model = state.model or self:initializeHomeTab(state)
  model:ensureLoaded()
end

function HomeFragment:initPageWithModel(pageType, views)
  local userId = Extensions.Account.getUserId()
  if pageType == "collections" then
    local model = CollectionTabModel(userId)
    self.pageModels.collections = model
    model:setupTabs(views.view_pager, views.tab_layout)
   elseif pageType == "daily" then
    local model = DailyModel()
    self.pageModels.daily = model
    model:setupSingle(views.recycler_view, views.swipe_refresh)
   elseif pageType == "follow_content" then
    local model = FollowContentModel(userId)
    self.pageModels.follow_content = model
    model:setupTabs(views.view_pager, views.tab_layout, "questions")
  end
end

return HomeFragment
