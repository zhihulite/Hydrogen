-- models/feed/follow_model.lua
-- 关注流/推荐流 - PageToolModel（多 Tab，支持分组展开）

import "android.view.View"

local ListItem = require("layout.pages.home.list_item")
local PageToolModel = require("models.base.page_tool_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")

local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local FollowModel = Extensions.Class(PageToolModel)

local VIEW_NORMAL = 0
local VIEW_GROUP = 1

function FollowModel:ctor()
  self.requestHeadKey = Constants.RequestHeadKeys.APP
  self.needLogin = true
  -- key 与设置页的默认关注分区保持一致。
  self.tabConfigs = {
    { key = "recommend", name = "精选" },
    { key = "timeline", name = "最新" },
    { key = "pin", name = "想法" },
  }
  self.urls = {
    recommend = "https://api.zhihu.com/moments_v3?feed_type=recommend",
    timeline = "https://api.zhihu.com/moments_v3?feed_type=timeline",
    pin = "https://api.zhihu.com/moments_v3?feed_type=pin",
  }
end

-- 实现基类接口 ---------------------------------------------------------

function FollowModel:getTabConfigs()
  return self.tabConfigs
end

function FollowModel:getInitialUrls()
  return self.urls
end

function FollowModel:getRequestHeaders(key)
  if self.requestHeadKey and not Constants.ValidRequestHeadKeys[self.requestHeadKey] then
    print(string.format("requestHeadKey 非法: %q", self.requestHeadKey))
  end
  local headers = {}
  for k, v in pairs(Headers[self.requestHeadKey] or {}) do
    headers[k] = v
  end
  headers["x-moments-ab-param"] = "follow_tab=1"
  return headers
end

-- parseItem
function FollowModel:parseItem(rawItem)
  if not rawItem or not rawItem.type then return nil end

  if rawItem.type == "moments_feed" then
    return self:parseMomentsFeed(rawItem)
   elseif rawItem.type == "feed_item_index_group" then
    return self:parseFeedItemGroup(rawItem)
   elseif rawItem.type == "item_group_card" then
    return self:parseItemGroupCard(rawItem)
   elseif rawItem.type == "moments_recommend_followed_group" then
    return self:parseRecommendGroup(rawItem)
  end
  return nil
end

function FollowModel:parseMomentsFeed(item)
  local source = item.source or {}
  local target = Helpers.ZhihuItem.unwrap(item)
  local actor = source.actor or {}

  local contentType = Helpers.ZhihuItem.normalizeType(target.type)
  local title = ""
  local preview = ""
  local voteupCount = 0
  local commentCount = target.comment_count or 0

  if contentType == "answer" then
    title = Helpers.ZhihuItem.titleOf(target)
    preview = target.excerpt or ""
    voteupCount = Helpers.ZhihuItem.voteupOf(target)
    commentCount = target.comment_count or 0
   elseif contentType == "question" then
    title = target.title or ""
    preview = target.excerpt or ""
   elseif contentType == "article" then
    title = target.title or ""
    preview = target.excerpt or ""
    voteupCount = Helpers.ZhihuItem.voteupOf(target)
    commentCount = target.comment_count or 0
   elseif contentType == "pin" then
    title = "一个想法"
    if target.content and #target.content > 0 then
      preview = target.content[1].content or ""
    end
    if preview == "" and target.content and target.content[2] and target.content[2].type == "image" then
      preview = "[图片]"
    end
    voteupCount = Helpers.ZhihuItem.voteupOf(target)
   elseif contentType == "zvideo" then
    title = target.title or ""
    preview = "[视频]"
   elseif contentType == "drama" then
    title = target.title or ""
    preview = "[直播]"
   else
    return nil
  end

  if preview == "" then
    preview = nil
   elseif preview ~= "[视频]" and preview ~= "[直播]" and preview ~= "[图片]" then
    preview = fromHtml(preview)
  end

  return {
    id = tostring(target.id),
    type = contentType,
    title = title,
    preview = preview,
    voteupCount = voteupCount,
    commentCount = commentCount,
    authorName = target.author and target.author.name or actor.name or "",
    actionText = (actor.name or "") .. (source.action_text or ""),
    timeText = Helpers.UI.formatTime(source.action_time),
    avatarUrl = (target.author and target.author.avatar_url) or actor.avatar_url or "",
  }
end

function FollowModel:parseFeedItemGroup(item)
  local actors = item.actors or {}
  local target = Helpers.ZhihuItem.unwrap(item)
  local desc = item.desc or ""

  local contentType = Helpers.ZhihuItem.normalizeType(target.type)
  local title = target.title or ""
  local preview = target.digest or ""

  if contentType == "pin" then
    title = target.excerpt_title or "一个想法"
   elseif contentType == "zvideo" then
    preview = "[视频]"
   elseif contentType ~= "answer" and contentType ~= "question" and contentType ~= "article" then
    return nil
  end

  if preview == "" then
    preview = nil
   elseif preview ~= "[视频]" then
    preview = fromHtml(preview)
  end

  return {
    id = tostring(target.id),
    type = contentType,
    title = title,
    preview = preview,
    voteupCount = tonumber(desc:match("(%d+) 赞同")) or 0,
    commentCount = tonumber(desc:match("(%d+) 评论")) or 0,
    authorName = type(target.author) == "table" and target.author.name or type(target.author) == "string" and target.author or "",
    actionText = (actors[1] and actors[1].name or "") .. (item.action_text or ""),
    timeText = Helpers.UI.formatTime(item.action_time),
    avatarUrl = actors[1] and actors[1].avatar_url or "",
  }
end

function FollowModel:parseItemGroupCard(item)
  local actor = item.actor or {}
  local allSubItems = {}
  local unfoldSize = tonumber(item.unfold_show_size) or 3

  for _, subItem in ipairs(item.data or {}) do
    local parsed
    if subItem.type == "people" then
      parsed = self:parsePeopleItem(subItem)
     else
      parsed = self:parseGroupSubItem(subItem)
    end
    if parsed then
      table.insert(allSubItems, parsed)
    end
  end

  if #allSubItems == 0 then return nil end

  local hasMore = #allSubItems > unfoldSize
  local displayItems = hasMore and { table.unpack(allSubItems, 1, unfoldSize) } or allSubItems

  return {
    id = tostring(item.id),
    type = "group",
    isGroup = true,
    groupText = item.group_text or "",
    subItems = allSubItems,
    displayItems = displayItems,
    hasMore = hasMore,
    avatarUrl = actor.avatar_url or "",
    actionText = (actor.name or "") .. (item.action_text or ""),
    timeText = Helpers.UI.formatTime(item.action_time),
  }
end

function FollowModel:parseGroupSubItem(item)
  local contentType = Helpers.ZhihuItem.normalizeType(item.type)
  return {
    id = tostring(item.id),
    type = contentType,
    title = item.title ~= "" and item.title or "无标题",
    preview = item.digest or "",
    desc = item.desc or "",
  }
end

function FollowModel:parsePeopleItem(item)
  local data = item.card_extend_data
  if not data then return nil end

  return {
    id = data.id or data.url_token or "",
    type = "people",
    name = data.name or "",
    headline = data.headline or "",
    avatarUrl = data.avatar_url or "",
    gender = data.gender,
    isFollowed = data.is_followed or false,
    isFollowing = data.is_following or false,
    followerText = data.description or "",
    url = data.url or "",
    urlToken = data.url_token or "",
  }
end

function FollowModel:parseRecommendGroup(item)
  local list = item.list or {}
  if #list == 0 then return nil end
  local parsed = self:parseMomentsFeed(list[1])
  if parsed then
    parsed.groupText = item.group_text or "为你推荐"
  end
  return parsed
end

-- createAdapter
function FollowModel:createAdapter(dataList)
  return SimpleRecyclerAdapter.new({
    items = dataList,
    getItemViewType = function(position, item)
      if item.isGroup then return VIEW_GROUP end
      return VIEW_NORMAL
    end,
    onCreateView = function(viewType)
      if viewType == VIEW_GROUP then
        return SimpleRecyclerAdapter.inflate(Layouts.cards.follow_group)
       else
        return SimpleRecyclerAdapter.inflate(Layouts.cards.follow)
      end
    end,
    onBind = function(views, item, position, holder, adapter)
      if item.isGroup then
        self:bindGroupItem(views, item, position, adapter)
       else
        self:bindNormalItem(views, item)
        views.card.onClick = function()
          Helpers.ZhihuParser.go(item.type, { id = item.id }, { sharedElement = views.card })
        end
      end
    end,
  })
end

function FollowModel:bindNormalItem(views, item)
  local action = item.actionText or ""
  if action == item.authorName then action = "" end
  if item.groupText then action = item.groupText .. (action ~= "" and " · " .. action or "") end
  if item.timeText then action = action == "" and item.timeText or action .. " · " .. item.timeText end
  views.action_text.text = action
  views.action_text.visibility = action ~= "" and View.VISIBLE or View.GONE
  views.title.text = htmlToText(item.title)
  views.preview.text = item.preview or ""
  views.preview.visibility = item.preview and View.VISIBLE or View.GONE
  local prefix = item.authorName ~= "" and item.authorName .. " · " or ""
  views.meta.text = prefix .. item.voteupCount .. " 赞同 · " .. item.commentCount .. " 评论"
end

function FollowModel:bindGroupItem(views, item, position, adapter)
  local hasAvatar = item.avatarUrl and item.avatarUrl ~= ""
  views.avatar.visibility = hasAvatar and View.VISIBLE or View.GONE
  if hasAvatar then Helpers.Image.load(views.avatar, item.avatarUrl) end
  views.action_text.text = item.actionText .. (item.timeText and " · " .. item.timeText or "")
  self:setupSubList(views, item._expanded and item.subItems or item.displayItems)
  views.expand_btn_layout.visibility = item.hasMore and View.VISIBLE or View.GONE
  if not item.hasMore then return end
  views.expand_text.text = item._expanded and "收起" or (item.groupText ~= "" and item.groupText or "展开")
  views.expand_icon.imageBitmap = Helpers.Static.materialIcon(item._expanded and "twotone_expand_less" or "twotone_expand_more")
  views.expand_btn_layout.onClick = function()
    item._expanded = not item._expanded
    adapter.notifyItemChanged(position)
  end
end

-- 每个分组复用一份数据缓冲，按子项类型创建对应的视图。
function FollowModel:setupSubList(views, items)
  local recyclerView = views.sub_list
  if not views._subAdapter then
    recyclerView.layoutManager = SafeLinearLayoutManager(activity)
    views._subBuf = {}
    views._subAdapter = SimpleRecyclerAdapter.new({
      items = views._subBuf,
      getItemViewType = function(position, item) return item.type == "people" and 1 or 0 end,
      onCreateView = function(viewType)
        local layout = viewType == 1 and Layouts.cards.follow_group_people_sub or Layouts.cards.follow_group_sub
        return SimpleRecyclerAdapter.inflate(layout)
      end,
      onBind = function(v, subItem, position)
        ListItem.shape(v.card, position == 0, position + 1 == #views._subBuf)
        if subItem.type == "people" then
          self:bindPeopleSubItem(v, subItem)
         else
          v.title.text = htmlToText(subItem.title)
          v.preview.text = htmlToText(subItem.preview)
          v.preview.visibility = subItem.preview ~= "" and View.VISIBLE or View.GONE
          v.desc.text = subItem.desc
          v.desc.visibility = subItem.desc ~= "" and View.VISIBLE or View.GONE
        end
        v.card.onClick = function()
          Helpers.ZhihuParser.go(subItem.type, { id = subItem.id }, { sharedElement = v.card })
        end
      end,
    })
    recyclerView.adapter = views._subAdapter
  end
  local buf = views._subBuf
  for i in pairs(buf) do buf[i] = nil end
  for i, item in ipairs(items) do buf[i] = item end
  views._subAdapter.notifyDataSetChanged()
end

function FollowModel:bindPeopleSubItem(views, item)
  views.people_avatar.visibility = item.avatarUrl ~= "" and View.VISIBLE or View.GONE
  if item.avatarUrl ~= "" then Helpers.Image.load(views.people_avatar, item.avatarUrl) end
  views.people_name.text = item.name or ""
  views.people_headline.text = item.headline or ""
  views.people_followers.text = item.followerText or ""
end

return FollowModel
