-- pages/fragment/topic/topic_fragment.lua
-- 话题详情 Fragment

import "android.view.View"

local BaseFragment = require("pages.base.base_fragment")
local TopicModel = require("models.topic.topic_model")

local TopicFragment = Extensions.Class(BaseFragment, {"topic"})

function TopicFragment:ctor()
  self.topicId = nil
  self.topicModel = nil
  self.currentTabKey = nil
  self.sortMenuVisible = nil
end

function TopicFragment:onCreate(params)
  self.topicId = tostring(params.id)
  self.topicModel = TopicModel(self.topicId)

  self.topicModel:addListener("topicInfoChanged", self:runIfAlive(function(topicInfo)
    self:updateTitle(topicInfo.name or "话题详情")
    self:bindTopic(topicInfo)
  end))

  self.topicModel:addListener("tabSelected", self:runIfAlive(function(key)
    self.currentTabKey = key
    self:updateSortMenuVisibility(key)
  end))
end

function TopicFragment:onDestroy()
  if self.topicModel then
    self.topicModel:destroy()
    self.topicModel = nil
  end
end

function TopicFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.topic.main, self.views)
end

-- 收集所有需要底部导航栏避让的页面并设置 clipToPadding
function TopicFragment:collectAllBottomViews()
  local rvList = self:collectModelBottomViews(self.topicModel)

  -- 收集详情页的 detail_container
  local detail_container = self.topicModel:getDetailViews().detail_container
  if detail_container then
    detail_container.clipToPadding = false
    table.insert(rvList, detail_container)
  end

  return rvList
end

function TopicFragment:initViews()
  local views = self.views
  self:initViewPager()
  self:loadTopic()
  self:updateSortMenuVisibility(nil) -- 默认初始化工具栏

  -- 收集所有需要底部导航栏避让的视图
  local bottomViews = self:collectAllBottomViews()

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = bottomViews
  })
end

function TopicFragment:loadTopic()
  local views = self.topicModel:getDetailViews()
  views.follow_btn.enabled = false
  self.topicModel:loadTopicInfo(self:runIfAlive(function(success)
    if success then return end
    views.follow_btn.text = "加载失败，点击重试"
    views.follow_btn.enabled = true
    views.follow_btn.onClick = function() self:loadTopic() end
  end))
end

function TopicFragment:bindTopic(info)
  local views = self.topicModel:getDetailViews()
  local raw = self.topicModel:getData() or {}
  local following = raw.is_following or (raw.relationship and raw.relationship.is_following) or false
  views.detail_avatar.visibility = info.avatarUrl and info.avatarUrl ~= "" and View.VISIBLE or View.GONE
  views.detail_avatar.onClick = function() Router.go(Routes.image, { data = { info.avatarUrl }, index = 0 }) end
  local button = views.follow_btn
  local function updateFollow()
    button.text = following and "取消关注" or "关注话题"
    button.icon = not following and Helpers.Static.materialDrawable("twotone_add", 20, true) or nil
    button.enabled = true
    views.detail_followers.text = Helpers.UI.formatNumber(info.followersCount)
  end
  updateFollow()
  button.onClick = function()
    if not self.topicModel:requireLogin() then return end
    button.enabled = false
    local url = "https://api.zhihu.com/topics/" .. self.topicId .. "/followers"
    local done = self:runIfAlive(function(success)
      if self.topicModel:getTopicInfo() ~= info then return end
      if success then
        following = not following
        info.followersCount = math.max(0, info.followersCount + (following and 1 or -1))
       else
        tip("操作失败")
      end
      updateFollow()
    end)
    if following then self.topicModel:delete(url, nil, done) else self.topicModel:post(url, "", nil, done) end
  end
  self:loadDiscussions(info, views)
end

function TopicFragment:loadDiscussions(info, views)
  local url = "https://www.zhihu.com/api/v5.1/topics/" .. self.topicId .. "/feeds/top_question/v2"
  NetWork.get(url, Headers[Constants.RequestHeadKeys.DEFAULT_HEAD], self:runIfAlive(function(code, body)
    if self.topicModel:getTopicInfo() ~= info or code ~= 200 then return end
    local ok, result = pcall(json.decode, body)
    if not ok or type(result) ~= "table" or type(result.data) ~= "table" then return end
    views.hot_list.removeAllViews()
    for _, entry in ipairs(result.data) do
      local item = Helpers.ZhihuItem.unwrap(entry)
      if item and item.type == "question" and item.id and item.title then
        local ids = {}
        local row = loadlayout(Layouts.cards.topic, ids)
        ids.title.text = htmlToText(item.title)
        ids.preview.visibility = View.GONE
        ids.stats_layout.visibility = View.GONE
        ids.bottom_text.text = Helpers.UI.formatNumber(item.answer_count) .. " 个回答"
        ids.card.onClick = function() Router.go(Routes.question, { id = tostring(item.id) }) end
        views.hot_list.addView(row)
        if views.hot_list.childCount == 2 then break end
      end
    end
    views.hot_title.visibility = views.hot_list.childCount > 0 and View.VISIBLE or View.GONE
  end))
end

function TopicFragment:updateSortMenuVisibility(tabKey)
  local toolbar = self.views.toolbar
  if not toolbar then return end

  -- 排序项只区分「列表 Tab 有 / 详情 Tab 无」两种状态，状态不变时跳过整体重建
  local needSort = tabKey ~= nil and tabKey ~= "detail"
  if self.sortMenuVisible == needSort then return end
  self.sortMenuVisible = needSort

  local menuItems = {
    { id = "share", title = "分享", click = function() self:shareTopic() end },
    { id = "copy", title = "复制链接", click = function() self:copyTopicLink() end },
    { id = "refresh", title = "刷新", icon = Helpers.Static.materialDrawable("twotone_refresh", 24), click = function() self:refreshCurrentTab() end },
  }

  if needSort then
    table.insert(menuItems, 1, {
      id = "sort", title = "排序",
      icon = Helpers.Static.materialDrawable("twotone_sort", 24),
      asAction = "always",
      click = function() self:showSortDialog() end
    })
  end

  Helpers.UI.setupToolbar(toolbar, {
    menu = menuItems
  })
end

function TopicFragment:refreshCurrentTab()
  local key = self.currentTabKey or self.topicModel:getCurrentKey()
  if key and not self.topicModel:isPrePageByKey(key) then
    self.topicModel:refresh(key)
   else
    self:loadTopic()
  end
end

function TopicFragment:showSortDialog()
  local options = {}
  local currentSort = self.topicModel:getCurrentSort(self.currentTabKey)

  if self.currentTabKey == "essence" then
    options = { "按精华排序", "按时间排序", "按热度排序" }
   elseif self.currentTabKey == "pin" then
    options = { "按时间排序", "按热度排序" }
   elseif self.currentTabKey == "zvideo" then
    options = { "按最新排序", "按热度排序" }
   elseif self.currentTabKey == "question" then
    options = { "按最新排序", "按热度排序" }
   else
    return
  end

  local selected = 0
  for i, opt in ipairs(options) do
    local sortKey = self:getSortKeyFromName(opt)
    if sortKey == currentSort then
      selected = i - 1
      break
    end
  end

  Helpers.MaterialDialog.show({
    title = "排序方式",
    choice = options,
    choiceSelected = selected,
    onChoice = self:runIfAlive(function(index, dialog)
      local sortKey = self:getSortKeyFromName(options[index])
      self.topicModel:setSort(self.currentTabKey, sortKey)
      dialog.dismiss()
    end),
    negativeText = "取消",
  })
end

function TopicFragment:getSortKeyFromName(name)
  local map = {
    ["按精华排序"] = "essence",
    ["按时间排序"] = "new",
    ["按热度排序"] = "hot",
    ["按最新排序"] = "new",
  }
  return map[name] or "new"
end

function TopicFragment:updateTitle(title)
  local toolbar = self.views.toolbar
  if toolbar then toolbar.title = title end
end

function TopicFragment:initViewPager()
  local viewPager = self.views.view_pager
  local tabLayout = self.views.tab_layout
  if not viewPager or not tabLayout then return end

  self.topicModel:setupTabs(viewPager, tabLayout)
  self.topicModel:ensureLoaded()
end

function TopicFragment:shareTopic()
  local topicInfo = self.topicModel:getTopicInfo()
  local topicName = topicInfo and topicInfo.name or "话题"
  local url = "https://www.zhihu.com/topic/" .. self.topicId
  Helpers.UI.shareText(topicName .. "： " .. url)
end

function TopicFragment:copyTopicLink()
  local url = "https://www.zhihu.com/topic/" .. self.topicId
  Helpers.UI.copyText(url)
  tip("链接已复制")
end

return TopicFragment
