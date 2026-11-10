-- pages/fragment/answer/answer_actions.lua
-- 回答页底部操作栏与互动动作

local M = {}

function M:setupBottomBar()
  local views = self.views
  self:updateBottomBar(nil)
  views.vote_btn.onClick = function() self:onVote() end
  views.thank_btn.onClick = function() self:onThank() end
  views.comment_btn.onClick = function() self:onComment() end
  -- 收藏按钮：点击弹出选择对话框，长按自动切换默认收藏夹
  views.collect_btn.onClick = function() self:onCollect(false) end
  views.collect_btn.onLongClick = function() self:onCollect(true) return true end
end

function M:updateBottomBar(data)
  local views = self.views
  local function bind(key, label, count, selected, icon)
    local button = views[key .. "_btn"]
    button.enabled = count ~= nil
    button.selected = selected or false
    button.contentDescription = (selected and "取消" or "") .. label .. (count and "，" .. count or "")
    views[key .. "_count"].text = count and Helpers.UI.formatNumber(count) or ""
    local image = views[key .. "_icon"]
    if icon then image.imageBitmap = Helpers.Static.materialIcon(icon) end
    image.colorFilter = selected and AppTheme.colors.primary or AppTheme.colors.onSurfaceVariant
  end
  data = data or {}
  bind("vote", "赞同", data.voteupCount, data.isLiked, data.isLiked and "thumb_up" or "outline_thumb_up")
  bind("thank", "感谢", data.thanksCount, data.isThanked, data.isThanked and "favorite" or "outline_favorite_border")
  bind("collect", "收藏", data.favlistsCount, data.isFavorited, data.isFavorited and "bookmark" or "outline_bookmark_border")
  bind("comment", "评论", data.commentCount)
end

function M:getCurrentData()
  if self.contentType == "article" then return self.model:getData() end
  local page = self.pageStore:get(self.currentAnswerId)
  return page and page.data
end

function M:onVote()
  local data = self:getCurrentData()
  if not data then return end

  local page = self.pageStore and self.pageStore:get(self.currentAnswerId)
  self.model:like(self.contentId or self.currentAnswerId, data.isLiked, self:runIfAlive(function(success, isUp)
    if success then
      data.isLiked = isUp
      data.voteupCount = math.max(0, data.voteupCount + (isUp and 1 or -1))
      if page then self:updatePageCard(page.ids, data) end
      if data ~= self:getCurrentData() then return end
      self:updateBottomBar(data)
      tip(isUp and "已赞同" or "已取消赞同")
     elseif isUp ~= nil and data == self:getCurrentData() then
      tip("赞同操作失败，请重试")
    end
  end))
end

function M:onThank()
  local data = self:getCurrentData()
  if not data then return end

  self.model:thank(self.contentId or self.currentAnswerId, data.isThanked, self:runIfAlive(function(success, isThank)
    if success then
      data.isThanked = isThank
      data.thanksCount = math.max(0, data.thanksCount + (isThank and 1 or -1))
      if data ~= self:getCurrentData() then return end
      self:updateBottomBar(data)
      tip(isThank and "感谢成功" or "取消感谢")
     elseif isThank ~= nil and data == self:getCurrentData() then
      tip("感谢操作失败，请重试")
    end
  end))
end

function M:onComment()
  if self.currentAnswerId or self.contentId then
    local CommentSheet = require("components.dialog.comment_sheet")
    CommentSheet.show({ contentId = self.contentId or self.currentAnswerId, contentType = self.contentType or "answer" })
  end
end

function M:onCollect(autoToggle)
  local data = self:getCurrentData()
  if not data then
    tip("无法获取内容信息")
    return
  end

  local CollectionMoveSheet = require("components.dialog.collection_move_sheet")
  CollectionMoveSheet.show({
    contentId = self.contentId or self.currentAnswerId,
    contentType = self.contentType or "answer",
    autoToggle = autoToggle or false,
    onSuccess = self:runIfAlive(function(stillInAnyCollection, addCount)
      if stillInAnyCollection ~= data.isFavorited then
        data.favlistsCount = math.max(0, data.favlistsCount + (stillInAnyCollection and 1 or -1))
        data.isFavorited = stillInAnyCollection
      end
      if data ~= self:getCurrentData() then return end
      self:updateBottomBar(data)

      local msg = addCount > 0
      and (autoToggle and "已收藏到默认收藏夹" or "已添加到收藏夹")
      or (autoToggle and "已从默认收藏夹取消收藏" or "已从收藏夹移除")
      tip(msg)
    end),
    onError = self:runIfAlive(function(err)
      tip(err or "操作失败")
    end)
  })
end

return M
