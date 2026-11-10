-- models/feed/think_model.lua
-- 想法流 - PageToolModel

import "android.view.View"

local PageToolModel = require("models.base.page_tool_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")

local ThinkModel = Extensions.Class(PageToolModel)

function ThinkModel:ctor()
  self.requestHeadKey = Constants.RequestHeadKeys.DEFAULT_HEAD
  self.needLogin = false
end

function ThinkModel:getInitialUrl()
  return "https://api.zhihu.com/prague/feed"
end

function ThinkModel:parseItem(rawItem)
  local target = Helpers.ZhihuItem.unwrap(rawItem)
  if not target.id then return nil end

  local statistics = target.reaction and target.reaction.statistics or {}

  local author = Helpers.ZhihuItem.authorOf(target.author) or {}
  local images = {}
  for _, image in ipairs(target.images or {}) do
    local url = type(image) == "table" and image.url or image
    if type(url) == "string" and url ~= "" then images[#images + 1] = url end
  end
  local hasImages = #images > 0
  local text = target.excerpt or ""
  for _, block in ipairs(type(target.content) == "table" and target.content or {}) do
    if block.type == "text" and text == "" then text = block.content or "" end
    if block.type == "image" and block.url and not hasImages then
      images[#images + 1] = block.url
    end
  end
  local title = htmlToText(text)
  local imageUrl = images[1] or (target.video and target.video.thumbnail)
  if title == "" and not imageUrl then title = "一个想法" end

  return {
    id = tostring(target.id),
    type = "pin",
    title = title,
    author = author,
    time = Helpers.UI.formatTime(tonumber(target.created or target.created_time)),
    imageUrl = imageUrl,
    images = images,
    voteupCount = Helpers.ZhihuItem.voteupOf(target),
    commentCount = statistics.comment_count or target.comment_count or 0,
  }
end

function ThinkModel:createAdapter(dataList)
  return SimpleRecyclerAdapter.new({
    items = dataList,
    onCreateView = function()
      return SimpleRecyclerAdapter.inflate(Layouts.cards.think)
    end,
    onBind = function(views, item, position, holder)
      local author = item.author
      local hasProfile = author.id and author.id ~= "" and author.id ~= "0"
      views.author.text = author.name and author.name ~= "" and author.name or "匿名用户"
      views.time.text = (item.time and item.time .. " · " or "") .. "发布了想法"
      views.chevron.visibility = hasProfile and View.VISIBLE or View.GONE
      views.avatar.visibility = author.avatarUrl and author.avatarUrl ~= "" and View.VISIBLE or View.GONE
      if views.avatar.visibility == View.VISIBLE then Helpers.Image.load(views.avatar, author.avatarUrl) end
      views.author_row.onClick = function()
        if hasProfile then Router.go(Routes.people, { id = author.id }) end
      end
      views.author_row.clickable = not not hasProfile
      views.title.text = item.title
      views.title.visibility = item.title ~= "" and View.VISIBLE or View.GONE
      views.meta.text = item.voteupCount .. " 赞同 · " .. item.commentCount .. " 评论"
      views.image.visibility = item.imageUrl and View.VISIBLE or View.GONE
      if item.imageUrl then
        Helpers.Image.load(views.image, item.imageUrl)
        views.image.contentDescription = #item.images > 0 and "查看想法配图" or "视频封面"
        views.image.onClick = function() Router.go(Routes.image, { data = item.images, index = 0 }) end
        views.image.clickable = #item.images > 0
      end
      views.card.onClick = function()
        Router.go(Routes.content, { id = item.id, type = "pin" }, { sharedElement = views.card })
      end
    end,
  })
end

return ThinkModel
