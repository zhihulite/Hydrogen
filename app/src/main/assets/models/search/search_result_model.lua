-- models/search/search_result_model.lua
-- 搜索结果分类、范围与内容路由

import "android.view.View"

local PageToolModel = require("models.base.page_tool_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SearchResultModel = Extensions.Class(PageToolModel)

local TYPES = {
  answer = "回答", question = "问题", article = "文章", collection = "收藏夹",
  pin = "想法", zvideo = "视频", roundtable = "圆桌", special = "专题",
  drama = "剧集", topic = "话题", people = "用户", column = "专栏",
}

function SearchResultModel:ctor(keyword, searchType, extraId)
  self.keyword = keyword
  self.searchType = searchType or "general"
  self.extraId = extraId
  self.filter = "general"
  self.emptyTitle = "没有找到相关内容"
  self.emptySubtitle = "换一个关键词，或减少搜索条件。"
  self.requestHeadKey = Constants.RequestHeadKeys.DEFAULT_HEAD
  self.needLogin = false
end

function SearchResultModel:getInitialUrl()
  local url = "https://www.zhihu.com/api/v4/search_v3?q=" .. NetWork.urlEncode(self.keyword)
  if self.searchType == "people" and self.extraId then
    return url .. "&correction=1&t=general&restricted_scene=member&restricted_field=member_hash_id&restricted_value="
      .. NetWork.urlEncode(tostring(self.extraId))
   elseif self.searchType == "collection" then
    return url .. "&t=favlist"
   elseif self.filter == "answer" or self.filter == "article" then
    return url .. "&t=general&vertical=" .. self.filter
  end
  return url .. "&t=" .. self.filter
end

function SearchResultModel:parseItem(rawItem)
  local target = Helpers.ZhihuItem.unwrap(rawItem)
  local kind = Helpers.ZhihuItem.normalizeType(target.type)
  if kind == "member" then kind = "people" end
  if not TYPES[kind] or not target.id then return nil end
  if self.filter ~= "general" and kind ~= self.filter then return nil end

  local title = Helpers.ZhihuItem.titleOf(target)
  if title == "" then title = target.excerpt_title or target.title or TYPES[kind] end
  local preview = Helpers.ZhihuItem.excerptOf(target)
  local author = target.author or target.creator or {}
  local metadata = { author.name and author.name ~= "" and author.name or TYPES[kind] }
  if kind == "topic" or kind == "people" then
    metadata = { TYPES[kind] }
    if target.follower_count then
      table.insert(metadata, Helpers.UI.formatNumber(target.follower_count) .. " 人关注")
    end
    preview = kind == "people" and target.headline or nil
   else
    if target.voteup_count or target.vote_count or target.like_count or target.reaction_count then
      table.insert(metadata, Helpers.UI.formatNumber(Helpers.ZhihuItem.voteupOf(target)) .. " 赞同")
    end
    if target.comment_count then
      table.insert(metadata, Helpers.UI.formatNumber(target.comment_count) .. " 评论")
    end
    if target.item_count then
      table.insert(metadata, Helpers.UI.formatNumber(target.item_count) .. " 条内容")
    end
  end
  return {
    id = tostring(target.id),
    type = kind,
    title = title,
    preview = preview,
    metadata = table.concat(metadata, "  ·  "),
  }
end

function SearchResultModel:createAdapter(dataList)
  return SimpleRecyclerAdapter.new({
    items = dataList,
    getItemViewType = function(position, item)
      return (item.type == "topic" or item.type == "people") and 1 or 0
    end,
    onCreateView = function(viewType)
      return SimpleRecyclerAdapter.inflate(viewType == 1 and Layouts.cards.people_more or Layouts.cards.search_result)
    end,
    onBind = function(views, item)
      views.title.text = htmlToText(item.title)
      views.preview.text = item.preview or ""
      views.preview.visibility = item.preview and item.preview ~= "" and View.VISIBLE or View.GONE
      if views.icon then
        views.icon.imageBitmap = Helpers.Static.materialIcon(item.type == "topic" and "twotone_bubble_chart" or "twotone_group")
        views.bottom_text.text = item.metadata
       else
        views.metadata.text = htmlToText(item.metadata)
      end
      views.card.onClick = function()
        Helpers.ZhihuParser.go(item.type, { id = item.id }, { sharedElement = views.card })
      end
    end,
  })
end

return SearchResultModel
