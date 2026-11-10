-- pages/fragment/people/people_fragment.lua
-- 用户页面 Fragment

import "com.google.android.material.tabs.TabLayout"
import "android.view.View"
import "androidx.appcompat.widget.PopupMenu"

local BaseFragment = require("pages.base.base_fragment")
local PeopleModel = require("models.user.people_model")
local RecyclerViewHelper = require("components.views.recycler_view_helper")

local PeopleFragment = Extensions.Class(BaseFragment, { "people" })

function PeopleFragment:ctor()
  self.userId = nil
  self.peopleModel = nil
  self.currentUserData = nil
  self.isFollowing = false
  self.blockMenuItem = nil
  self.sortHeaderHelper = nil
  self.sortViews = nil
end

function PeopleFragment:onCreate(params)
  self.userId = params.id
  self.peopleModel = PeopleModel(self.userId)

  self.peopleModel:addListener("userInfoChanged", self:runIfAlive(function(data)
    self.isFollowing = data and data.isFollowing or false
    self:updateUserInfo(data)
    self:setupActionButtons(data)
    if self.blockMenuItem then
      self.blockMenuItem.title = data and data.isBlocking and "取消拉黑" or "拉黑"
    end
  end))
end

function PeopleFragment:onDestroy()
  if self.peopleModel then
    self.peopleModel:destroy()
    self.peopleModel = nil
  end
  self.blockMenuItem = nil
  self.sortHeaderHelper = nil
  self.sortViews = nil
end

function PeopleFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.people.main, self.views)
end

-- 收集所有需要底部导航栏避让的页面并设置 clipToPadding
function PeopleFragment:collectAllBottomViews()
  return self:collectModelBottomViews(self.peopleModel)
end

function PeopleFragment:initViews()
  local views = self.views

  -- 收集所有需要底部避让的视图
  local bottomViews = self:collectAllBottomViews()

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = bottomViews
  })

  -- 设置 toolbar，并捕获拉黑菜单项用于同步标题
  local menuIdMap = Helpers.UI.setupToolbar(views.toolbar, {
    title = "个人主页",
    menu = {
      { id = "more", title = "更多内容", click = function()
        Router.go(Routes.people_more, { id = self.userId, title = "更多内容" })
      end },
      { id = "reload", title = "刷新资料", click = function() self:loadUserInfo() end },
      { id = "share", title = "分享", click = function() self:shareUser() end },
      { id = "copy", title = "复制链接", click = function() self:copyUserLink() end },
      { id = "search_content", title = "搜索内容", click = function() self:showSearchContentDialog() end },
      { id = "report", title = "举报", click = function() self:reportUser() end },
      { id = "block", title = "拉黑", click = function(menuItem) self:blockUser(menuItem) end },
    }
  })
  self.blockMenuItem = menuIdMap and menuIdMap.block

  views.profile_retry.onClick = self:runIfAlive(function() self:loadUserInfo() end)
  self:loadUserInfo()
  self:loadTabsAndInitPager()
end

function PeopleFragment:loadUserInfo()
  local views = self.views
  views.profile_retry.visibility = View.GONE
  if not self.currentUserData then
    views.user_name.text = "加载中"
    views.user_signature.text = ""
    views.avatar.visibility = View.VISIBLE
  end
  self.peopleModel:loadUserInfo(self:runIfAlive(function(success, _, reason)
    if not success then
      if self.currentUserData then
        tip("资料刷新失败")
        return
      end
      views.avatar.visibility = View.GONE
      views.profile_stats.visibility = View.GONE
      views.user_name.text = "资料加载失败"
      views.user_signature.text = reason or "请稍后重试"
      views.profile_retry.visibility = View.VISIBLE
    end
  end))
end

function PeopleFragment:updateUserInfo(data)
  local views = self.views
  if not data then return end
  self.currentUserData = data
  views.profile_stats.visibility = View.VISIBLE
  views.avatar.visibility = View.VISIBLE
  views.profile_retry.visibility = View.GONE

  if views.user_name then views.user_name.text = data.name or "" end
  if views.user_signature then
    local sig = data.headline or ""
    views.user_signature.text = sig ~= "" and sig or "暂无签名"
  end
  if views.avatar then Helpers.Image.load(views.avatar, data.avatarUrl) end
  views.voteup_count.text = Helpers.UI.formatNumber(data.voteupCount)
  views.fans_count.text = Helpers.UI.formatNumber(data.followerCount)
  views.follow_count.text = Helpers.UI.formatNumber(data.followingCount)
end

function PeopleFragment:setupActionButtons(data)
  local views = self.views
  local isSelf = Extensions.Account.getUserId() == data.id
  views.action_buttons.visibility = isSelf and View.GONE or View.VISIBLE
  views.follow_btn.text = self.isFollowing and "已关注" or "关注"
  if self.isFollowing then
    views.follow_btn.icon = nil
   else
    views.follow_btn.icon = Helpers.Static.materialDrawable("twotone_add", 20, true)
  end
  views.follow_btn.onClick = function() self:onFollowClick() end
  views.message_btn.onClick = function() self:onMessageClick() end
  views.fans_card.onClick = function() self:onFansClick() end
  views.follow_card.onClick = function() self:onFollowListClick() end
end

function PeopleFragment:loadTabsAndInitPager()
  self.peopleModel:loadTabs(self:runIfAlive(function()
    local viewPager = self.views.view_pager
    local tabLayout = self.views.tab_layout
    if not viewPager or not tabLayout then return end

    self.peopleModel:setupTabs(viewPager, tabLayout)
    self:addSortBarToAnswerTab()
    self.peopleModel:ensureLoaded()

    -- 重新收集所有 RecyclerView（因为 tabs 加载完成后才会创建）
    local bottomViews = self:collectAllBottomViews()
    -- 重新设置 EdgeToEdge bottom
    if bottomViews and #bottomViews > 0 then
      self:setupEdgeToEdge({
        bottom = bottomViews
      })
    end
  end))
end

function PeopleFragment:addSortBarToAnswerTab()
  local answerKey = self.peopleModel:getAnswerKey()
  if not answerKey then return end

  -- 获取回答 Tab 的 RecyclerView
  local rv, sr = self.peopleModel.pageTool:getPageView(answerKey)
  if not rv then return end

  -- 获取当前 adapter
  local originalAdapter = rv.adapter
  if not originalAdapter then return end

  -- 检查是否已经添加过 Header
  if self.sortHeaderHelper then return end

  -- 创建排序栏视图
  self.sortViews = {}
  local sortBar = loadlayout(Layouts.pages.people.sort_bar, self.sortViews)

  -- 设置当前排序名称
  self.sortViews.sort_btn.text = self.peopleModel:getCurrentSortName()

  -- 点击排序按钮显示选项菜单
  self.sortViews.sort_btn.onClick = function()
    self:showSortMenu()
  end

  -- 使用 RecyclerViewHelper 包装添加 Header
  self.sortHeaderHelper = RecyclerViewHelper.new(originalAdapter)
  self.sortHeaderHelper:addHeader(sortBar)
  rv.adapter = self.sortHeaderHelper:getAdapter()
end

function PeopleFragment:showSortMenu()
  local popup = PopupMenu(activity, self.sortViews.sort_btn)
  local options = self.peopleModel:getSortOptions()
  local currentIndex = self.peopleModel:getCurrentSortIndex()

  for i, option in ipairs(options) do
    popup.menu.add(0, i, i, option.name)
  end

  popup.onMenuItemClick = function(menuItem)
    local itemId = menuItem.itemId
    if itemId ~= currentIndex then
      self.sortViews.sort_btn.text = options[itemId].name
      self.peopleModel:setSort(itemId, function(success)
        if success then
          tip("已切换到: " .. options[itemId].name)
        end
      end)
    end
    return true
  end
  popup.show()
end

function PeopleFragment:onFollowClick()
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用")
    Router.go(Routes.login)
    return
  end

  local btn = self.views.follow_btn
  btn.enabled = false
  local action = self.isFollowing and "unfollow" or "follow"
  self.peopleModel[action](self.peopleModel, self:runIfAlive(function(success)
    btn.enabled = true
    if not success then
      tip("操作失败，请重试")
      return
    end
    self.isFollowing = self.currentUserData.isFollowing
    self.views.fans_count.text = Helpers.UI.formatNumber(self.currentUserData.followerCount)
    self:setupActionButtons(self.currentUserData)
    tip(self.isFollowing and "关注成功" or "已取消关注")
  end))
end

function PeopleFragment:onMessageClick()
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用")
    Router.go(Routes.login)
    return
  end
  Router.go(Routes.browser, { url = "https://www.zhihu.com/messages/" .. self.userId })
end

function PeopleFragment:onFansClick()
  Router.go(Routes.people_list, {
    id = self.currentUserData.id,
    type = "followers",
    title = (self.currentUserData and self.currentUserData.name or "用户") .. " 的粉丝"
  })
end

function PeopleFragment:onFollowListClick()
  Router.go(Routes.people_list, {
    id = self.currentUserData.id,
    type = "followees",
    title = (self.currentUserData and self.currentUserData.name or "用户") .. " 的关注"
  })
end

function PeopleFragment:shareUser()
  local name = self.currentUserData and self.currentUserData.name or "用户"
  Helpers.UI.shareText(name .. "： https://www.zhihu.com/people/" .. self.userId)
end

function PeopleFragment:copyUserLink()
  Helpers.UI.copyText("https://www.zhihu.com/people/" .. self.userId)
end

function PeopleFragment:showSearchContentDialog()
  local views = {}
  Helpers.MaterialDialog.show({
    title = "搜索用户创作内容",
    view = loadlayout(Layouts.common.search_input, views),
    positiveText = "搜索",
    onPositive = function()
      local keyword = tostring(views.edit.text):match("^%s*(.-)%s*$")
      if keyword ~= "" then
        Router.go(Routes.search_result, {
          keyword = keyword,
          scope = "people",
          extraId = self.currentUserData and self.currentUserData.id or self.userId
        })
      end
    end,
    negativeText = "取消",
  })
end

function PeopleFragment:reportUser()
  Router.go(Routes.report, { id = self.userId, type="member" })
end

function PeopleFragment:blockUser(menuItem)
  if not self.currentUserData then return end

  local isBlocking = self.currentUserData.isBlocking
  local title = isBlocking and "取消拉黑" or "拉黑用户"
  local message = isBlocking and "确定要取消拉黑该用户吗？" or "确定要拉黑该用户吗？"

  Helpers.MaterialDialog.show({
    title = title,
    message = message,
    onPositive = function()
      local callback = self:runIfAlive(function(success)
        if success then
          if isBlocking then
            tip("已取消拉黑")
            self.currentUserData.isBlocking = false
            menuItem.title = "拉黑"
         else
            tip("已拉黑")
            self.currentUserData.isBlocking = true
            menuItem.title = "取消拉黑"
          end
        end
      end)

      if isBlocking then
        self.peopleModel:unblock(callback)
     else
        self.peopleModel:block(callback)
      end
    end,
    negativeText = "取消",
  })
end

return PeopleFragment