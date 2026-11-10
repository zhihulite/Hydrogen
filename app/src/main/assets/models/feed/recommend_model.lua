-- models/feed/recommend_model.lua
-- 推荐流 - PageToolModel

local PageToolModel = require("models.base.page_tool_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local Storage = require("services.cache.storage")
local Pipeline = require("core.pipeline")

local DEFAULT_URL = "https://api.zhihu.com/topstory/recommend"

import "android.view.View"
import "androidx.appcompat.widget.PopupMenu"
import "androidx.recyclerview.widget.GridLayoutManager"
import "com.google.android.material.tabs.TabLayout"

local RecommendModel = Extensions.Class(PageToolModel)

function RecommendModel:ctor()
  self.requestHeadKey = Constants.RequestHeadKeys.DEFAULT_HEAD
  self.needLogin = false
  self.pageSize = 10
  self.currentSectionUrl = self:getDefaultUrl()
  self.cacheLoaded = false
  self.cache = {}
  self.cacheSet = {}
  self.cacheDirty = false
  self.cacheFlushScheduled = false
end

function RecommendModel:getDefaultUrl()
  return DEFAULT_URL
end

function RecommendModel:getInitialUrl()
  return self.currentSectionUrl or DEFAULT_URL
end

local ITEM_WIDTH_DP = 300

local function computeSpanCount(width)
  if width <= 0 then width = activity.resources.displayMetrics.widthPixels end
  return math.max(math.floor(px2dp(width) / ITEM_WIDTH_DP), 1)
end

function RecommendModel:setupSingle(recyclerView, swipeRefresh)
  local layoutManager = GridLayoutManager(activity, computeSpanCount(recyclerView.width))
  recyclerView.layoutManager = layoutManager
  recyclerView.addOnLayoutChangeListener(luajava.createProxy(View.OnLayoutChangeListener, {
    onLayoutChange = function(v, left, top, right, bottom, oldLeft, oldTop, oldRight)
      local width = right - left
      if width <= 0 or width == oldRight - oldLeft then return end
      local spanCount = computeSpanCount(width)
      if spanCount ~= layoutManager.spanCount then
        layoutManager.spanCount = spanCount
        recyclerView.post(self:runIfAlive(function() layoutManager.requestLayout() end))
      end
    end,
  }))
  return PageToolModel.setupSingle(self, recyclerView, swipeRefresh)
end

function RecommendModel:initCache(limit)
  if self.cacheLoaded then return end
  limit = limit or Extensions.Config.getNumber(Constants.SharedDataKeys.FEED_CACHE, 0)
  local saved = Storage.get("recommend_history", {})
  if type(saved) == "table" then
    for i = math.max(1, #saved - limit + 1), #saved do
      local key = saved[i]
      if type(key) == "string" and not self.cacheSet[key] then
        self.cache[#self.cache + 1] = key
        self.cacheSet[key] = true
      end
    end
  end
  self.cacheLoaded = true
end

function RecommendModel:saveCache()
  Storage.set("recommend_history", self.cache)
end

-- 合并落盘：Storage.set 是同步文件写，解析一页会连续追加多条去重键，
-- 集中到下一次主线程消息里只写一次
function RecommendModel:scheduleSaveCache()
  self.cacheDirty = true
  if self.cacheFlushScheduled then return end
  self.cacheFlushScheduled = true
  self.scope:defer(0, function()
    self.cacheFlushScheduled = false
    if self.cacheDirty then
      self.cacheDirty = false
      self:saveCache()
    end
  end)
end

function RecommendModel:isDuplicate(key)
  return self.cacheSet[key] == true
end

-- 追加去重键，超出上限时从头裁剪到上限
-- @param key 去重键
-- @param limit 缓存上限，缺省时读配置
function RecommendModel:addToCache(key, limit)
  limit = limit or Extensions.Config.getNumber(Constants.SharedDataKeys.FEED_CACHE)
  while #self.cache > 0 and #self.cache >= limit do
    local old = table.remove(self.cache, 1)
    self.cacheSet[old] = nil
  end
  table.insert(self.cache, key)
  self.cacheSet[key] = true
  self:scheduleSaveCache()
end

function RecommendModel:destroy()
  if self.cacheDirty then self:saveCache() end
  PageToolModel.destroy(self)
end

function RecommendModel:reportRead(readData, isRead)
  if not readData or not Extensions.Account.isLoggedIn() then return end
  local state = isRead and '"r"' or '"t"'
  local postData = string.format('targets=%s',
  NetWork.urlEncode('[[' .. state .. ',' .. readData .. ']]'))
  NetWork.post("https://api.zhihu.com/lastread/touch/v2", postData, function() end)
end

-- 从当前列表移除条目
-- getItems() 返回的表就是适配器持有的那张表，改表后按下标通知适配器
-- @param item 条目数据
function RecommendModel:removeItem(item)
  local items = self:getItems()
  for i, it in ipairs(items) do
    if it == item then
      table.remove(items, i)
      local rv = self:getCurrentRecyclerView()
      if rv and rv.adapter then
        rv.adapter.notifyItemRemoved(i - 1)
      end
      break
    end
  end
end

-- 显示不感兴趣菜单
-- @param item 当前条目数据
-- @param anchor 锚点View（菜单将显示在其旁边）
function RecommendModel:showDislikeMenu(item, anchor)
  local url = string.format(
  "https://api.zhihu.com/negative-feedback/panel?scene_code=RECOMMEND&content_type=%s&content_token=%s",
  item.type, item.id
  )

  self:fetch(url, {}, function(success, data)
    if not success or not data then
      tip("获取选项失败")
      return
    end

    local menuItems = {}
    local panelItems = data.data and data.data.items or {}
    for _, v in ipairs(panelItems) do
      local raw_button = v.raw_button
      if raw_button and raw_button.action and raw_button.text then
        local panel_text = raw_button.text.panel_text
        table.insert(menuItems, {
          title = panel_text,
          action = function()
            if raw_button.action.backend_url then
              -- 发送反馈请求
              self:post(raw_button.action.backend_url, "", nil , function(success, data)
                if success then
                  tip(raw_button.text.toast_text or "操作成功")
                  self:removeItem(item)
                  self:notifyListeners("itemDisliked", item)
                end
              end)
             elseif raw_button.action.intent_url then
              Router.go(Routes.browser, { url = "https://www.zhihu.com/report?id=" .. raw_button.action.intent_url .. "&source=android" })
            end
          end
        })
      end
    end

    if #menuItems == 0 then
      tip("没有可用的选项")
      return
    end

    -- 创建并显示 PopupMenu
    local popup = PopupMenu(activity, anchor)
    local menu = popup.menu

    for i, menuItem in ipairs(menuItems) do
      menu.add(0, i, 0, menuItem.title)
    end

    popup.onMenuItemClick = function(menuItem)
      local callback = menuItems[menuItem.itemId]
      if callback and callback.action then
        callback.action()
      end
      return true
    end

    popup.show()
  end)
end

function RecommendModel:parseItem(rawItem)
  if not rawItem or rawItem.type ~= "feed" then return nil end
  local target = Helpers.ZhihuItem.unwrap(rawItem)
  if not target.id or not target.type then return nil end
  local feedCacheLimit = math.floor(Extensions.Config.getNumber(Constants.SharedDataKeys.FEED_CACHE, 0))
  if feedCacheLimit > 1 then self:initCache(feedCacheLimit) end
  local ctx = {
    unwrap = function() return target end,
    authorOf = Helpers.ZhihuItem.authorOf,
    titleOf = Helpers.ZhihuItem.titleOf,
    voteupOf = Helpers.ZhihuItem.voteupOf,
    fromHtml = function() return fromHtml(target.excerpt or target.excerpt_title) end,
    duplicate = feedCacheLimit > 1 and function(key) return self:isDuplicate(key) end or nil,
    addKey = feedCacheLimit > 1 and function(key) self:addToCache(key, feedCacheLimit) end or nil,
    onDuplicate = function(raw)
      if Extensions.Config.getBool(Constants.SharedDataKeys.FEED_CACHE_TIP) then
        tip("找到重复内容")
      end
      self:reportRead(raw.brief, true)
    end,
  }
  return Pipeline.parseFeedItem(rawItem, ctx)
end

function RecommendModel:createAdapter(dataList)
  return SimpleRecyclerAdapter.new({
    items = dataList,
    onCreateView = function()
      return SimpleRecyclerAdapter.inflate(Layouts.cards.recommend)
    end,
    onBind = function(views, item, position, holder)
      views.title.text = htmlToText(item.title)
      views.preview.text = item.preview or ""
      views.preview.visibility = item.preview and item.preview ~= "" and View.VISIBLE or View.GONE
      local author = item.author or {}
      views.author.text = author.name or ""
      local hasAvatar = author.avatarUrl and author.avatarUrl ~= ""
      views.avatar.visibility = hasAvatar and View.VISIBLE or View.GONE
      if hasAvatar then Helpers.Image.load(views.avatar, author.avatarUrl) end
      views.like_count.text = tostring(item.voteupCount)
      views.comment_count.text = tostring(item.commentCount)
      views.like_layout.contentDescription = item.voteupCount .. " 赞同"
      views.comment_layout.contentDescription = item.commentCount .. " 评论"

      -- 长按卡片显示不感兴趣菜单
      views.card.onLongClick = function()
        self:showDislikeMenu(item, views.card)
        return true
      end

      views.card.onClick = function()
        if item.readInfo and not item.readInfo.isRead then
          item.readInfo.isRead = true
          self:reportRead(item.readInfo.data, true)
        end
        Helpers.ZhihuParser.go(item.type, { id = item.id }, { sharedElement = views.card })
      end
    end,
  })
end

return RecommendModel
