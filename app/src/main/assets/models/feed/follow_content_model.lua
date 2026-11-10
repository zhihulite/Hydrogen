-- models/feed/follow_content_model.lua
-- 关注内容（问题/收藏夹/话题/专栏/用户等）- PageToolModel，多 Tab

import "android.view.View"

local ListItem = require("layout.pages.home.list_item")
local PageToolModel = require("models.base.page_tool_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")

local FollowContentModel = Extensions.Class(PageToolModel)

function FollowContentModel:ctor(userId)
  self.requestHeadKey = Constants.RequestHeadKeys.APP
  self.needLogin = true
  self.userId = userId or Extensions.Account.getUserId()
  self.tabConfigs = {
    { name = "问题", key = "questions" },
    { name = "收藏夹", key = "collections" },
    { name = "话题", key = "topics" },
    { name = "专栏", key = "columns" },
    { name = "专题", key = "specials" },
    { name = "圆桌", key = "roundtables" },
  }
end

function FollowContentModel:setUserId(userId)
  self.userId = userId
end

function FollowContentModel:getTabConfigs()
  return self.tabConfigs
end

function FollowContentModel:getInitialUrls()
  if not self.userId then return {} end
  local urls = {}
  for _, tab in ipairs(self.tabConfigs) do
    urls[tab.key] = self:getUrlForTab(tab.key)
  end
  return urls
end

function FollowContentModel:getUrlForTab(key)
  if not self.userId then return "" end
  if key == "specials" then
    return "https://api.zhihu.com/people/" .. self.userId .. "/following_news_specials?limit=20"
  end
  return "https://api.zhihu.com/people/" .. self.userId .. "/following_" .. key .. "?limit=20"
end

function FollowContentModel:parseItem(rawItem, key)
  if key == "questions" then
    return self:parseQuestion(rawItem)
   elseif key == "collections" then
    return self:parseCollection(rawItem)
   elseif key == "topics" then
    return self:parseTopic(rawItem)
   elseif key == "columns" then
    return self:parseColumn(rawItem)
   elseif key == "specials" then
    return self:parseSpecial(rawItem)
   elseif key == "roundtables" then
    return self:parseRoundtable(rawItem)
  end
  return nil
end

function FollowContentModel:parseQuestion(item)
  return {
    id = tostring(item.id),
    type = "question",
    title = item.title,
    bottomText = string.format("%d个回答 · %d个关注", item.answer_count or 0, item.follower_count or 0),
  }
end

function FollowContentModel:parseCollection(item)
  return {
    id = tostring(item.id),
    type = "collection",
    title = item.title,
    preview = "由 " .. (item.creator and item.creator.name or "") .. " 创建",
    bottomText = string.format("%d人关注", item.follower_count or 0),
    avatarUrl = item.creator and item.creator.avatar_url,
  }
end

function FollowContentModel:parseTopic(item)
  return {
    id = tostring(item.id),
    type = "topic",
    title = item.name,
    preview = item.excerpt or "无介绍",
  }
end

function FollowContentModel:parseColumn(item)
  return {
    id = tostring(item.id),
    type = "column",
    title = item.title,
    preview = item.description or "无介绍",
    bottomText = string.format("%d篇内容 · %d个赞同", item.items_count or 0, item.voteup_count or 0),
  }
end

function FollowContentModel:parseSpecial(item)
  local id = item.url and item.url:match("special/(.+)") or ""
  return {
    id = tostring(id),
    type = "special",
    title = item.title,
    preview = item.subtitle and item.subtitle.content or "无介绍",
    bottomText = item.footline and item.footline.content or "",
  }
end

function FollowContentModel:parseRoundtable(item)
  local id = item.url and item.url:match("roundtable/(.+)") or ""
  return {
    id = tostring(id),
    type = "roundtable",
    title = item.title,
    preview = item.subtitle and item.subtitle.content or "无介绍",
    bottomText = item.footline and item.footline.content or "",
  }
end

local ICONS = {
  question = "twotone_message",
  collection = "outline_bookmark_border",
  topic = "twotone_bubble_chart",
  column = "twotone_book",
  special = "twotone_list_alt",
  roundtable = "twotone_group",
}

function FollowContentModel:createAdapter(dataList)
  return SimpleRecyclerAdapter.new({
    items = dataList,
    onCreateView = function() return SimpleRecyclerAdapter.inflate(ListItem.layout) end,
    onBind = function(views, item, position)
      ListItem.shape(views.card, position == 0, position + 1 == #dataList)
      views.icon.imageBitmap = Helpers.Static.materialIcon(ICONS[item.type])
      views.title.text = htmlToText(item.title or "")
      local description = htmlToText(item.preview or "")
      if item.bottomText and item.bottomText ~= "" then
        description = description == "" and item.bottomText or description .. " · " .. item.bottomText
      end
      views.subtitle.text = description
      views.subtitle.visibility = description ~= "" and View.VISIBLE or View.GONE
      views.card.onClick = function()
        Helpers.ZhihuParser.go(item.type, { id = item.id }, { sharedElement = views.card })
      end
    end,
  })
end

return FollowContentModel
