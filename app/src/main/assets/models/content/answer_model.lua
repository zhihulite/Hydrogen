-- models/content/answer_model.lua
-- 回答详情 - BaseModel（纯数据层，不涉及 UI）

local BaseModel = require("models.base.base_model")

local AnswerModel = Extensions.Class(BaseModel)

function AnswerModel:ctor(answerId)
  self.answerId = tostring(answerId)
  self.actionPending = {}
  self.pageInfo = {}
  self.usedIds = {}
  self.isLeft = false
  self.isRight = false
  self._historyRecorded = false -- 防止重复记录
end

-- 加载问题信息
function AnswerModel:loadQuestionInfo(callback)
  local include = '?include=question.answer_count,question.visit_count,question.comment_count'
  local url = "https://www.zhihu.com/api/v4/answers/" .. self.answerId .. include
  self:fetch(url, nil, function(success, response)
    if success and response and response.question then
      callback(response.question)
     else
      callback(nil)
    end
  end)
end

-- BaseModel 要求实现
function AnswerModel:load(params, callback)
  self:loadAnswer(self.answerId, callback)
end

-- 加载回答详情
function AnswerModel:loadAnswer(answerId, callback, silent)
  local include = '?include=author,content,voteup_count,comment_count,favlists_count,thanks_count,is_author,is_thanked,voting,is_favorited,pagination_info,excerpt,attachment'
  local url = "https://www.zhihu.com/api/v4/answers/" .. tostring(answerId) .. include

  self:fetch(url, nil, function(success, response, code)
    if not success or type(response) ~= "table" or not response.id then
      local reason = not success and self.error or "未能获取回答内容"
      if success and not silent then self:setError(reason) end
      if callback then callback(false, nil, reason, code) end
      return
    end

    local data = {
      id = tostring(response.id),
      content = response.content,
      excerpt = response.excerpt,
      voteupCount = Helpers.ZhihuItem.voteupOf(response),
      commentCount = response.comment_count or 0,
      thanksCount = response.thanks_count or 0,
      favlistsCount = response.favlists_count or 0,
      isAuthor = response.relationship and response.relationship.is_author or false,
      isLiked = response.relationship and response.relationship.voting == 1,
      isThanked = response.relationship and response.relationship.is_thanked or false,
      isFavorited = response.relationship and response.relationship.is_favorited or false,
      author = Helpers.ZhihuItem.authorOf(response.author),
      question = response.question and {
        id = tostring(response.question.id),
        title = response.question.title,
        answerCount = response.question.answer_count,
      } or nil,
      attachmentUrl = (function()
        local playlist = response.attachment and response.attachment.video and
        response.attachment.video.video_info and
        response.attachment.video.video_info.playlist
        local stream = playlist and (playlist.sd or playlist.ld or playlist.hd or playlist.fhd)
        return stream and stream.url or nil
      end)(),
    }

    -- 记录历史记录（仅在首次加载成功后）
    if not self._historyRecorded then
      self:_recordHistory(data)
      self._historyRecorded = true
    end

    if response.pagination_info then
      self.pageInfo[tostring(answerId)] = {
        prevIds = response.pagination_info.prev_answer_ids or {},
        nextIds = response.pagination_info.next_answer_ids or {},
      }
      self:updateLR()
    end

    if callback then callback(true, data) end
  end)
end

-- 添加到历史记录
function AnswerModel:_recordHistory(data)
  -- 标题：问题标题
  local title = (data.question and data.question.title ~= "") and data.question.title or "回答"

  -- 预览：作者名: 预览内容
  local authorName = data.author and data.author.name or "未知用户"
  local previewContent = data.excerpt or ""
  if previewContent == "" then
    previewContent = "回答内容"
  end

  local preview = authorName .. ": " .. previewContent

  HistoryService.add(data.id, title, preview, "answer")
end

-- 更新左右边界状态
function AnswerModel:updateLR()
  local info = self.pageInfo[tostring(self.answerId)]
  if info then
    self.isLeft = #(info.prevIds or {}) == 0
    self.isRight = #(info.nextIds or {}) == 0
  end
end

-- 获取上一个/下一个回答 ID（跳过已使用的）
function AnswerModel:getAdjacentId(isPrev, fromId)
  local baseId = tostring(fromId or self.answerId)
  local info = self.pageInfo[baseId]
  if info then
    local ids = isPrev and info.prevIds or info.nextIds
    if ids and #ids > 0 then
      for _, id in ipairs(ids) do
        local sid = tostring(id)
        if not self.usedIds[sid] then
          return sid
        end
      end
    end
  end
  return nil
end

function AnswerModel:getPrevAnswerId(fromId)
  return self:getAdjacentId(true, fromId)
end

function AnswerModel:getNextAnswerId(fromId)
  return self:getAdjacentId(false, fromId)
end

function AnswerModel:markUsed(answerId)
  self.usedIds[tostring(answerId)] = true
end

function AnswerModel:setCurrentId(answerId)
  self.answerId = tostring(answerId)
  self:updateLR()
end

function AnswerModel:isAtLeft()
  return self.isLeft
end

function AnswerModel:isAtRight()
  return self.isRight
end

-- 点赞/取消点赞
function AnswerModel:like(answerId, isCurrentlyLiked, callback)
  if not self:requireLogin(callback) then return end
  local key = tostring(answerId) .. ":vote"
  if self.actionPending[key] then return end
  self.actionPending[key] = true

  local isUp = not isCurrentlyLiked
  local typeStr = isUp and "up" or "neutral"
  local resource = self.contentType == "article" and "articles" or "answers"
  local url = "https://api.zhihu.com/" .. resource .. "/" .. tostring(answerId) .. "/voters"

  self:post(url, '{"type":"' .. typeStr .. '"}', { requestHeadKey = Constants.RequestHeadKeys.POST } , function(success)
    self.actionPending[key] = nil
    if callback then callback(success, isUp) end
  end)
end

-- 感谢/取消感谢
function AnswerModel:thank(answerId, isCurrentlyThanked, callback)
  if not self:requireLogin(callback) then return end
  local key = tostring(answerId) .. ":thank"
  if self.actionPending[key] then return end
  self.actionPending[key] = true

  local isThank = not isCurrentlyThanked
  local url = "https://www.zhihu.com/api/v4/zreaction"
  local resource = self.contentType == "article" and "articles" or "answers"

  if isThank then
    local data = json.encode({
      content_type = resource, content_id = tostring(answerId),
      action_type = "emojis", action_value = "red_heart",
    })
    self:post(url, data, { requestHeadKey = Constants.RequestHeadKeys.POST } , function(success)
      self.actionPending[key] = nil
      if callback then callback(success, isThank) end
    end)
   else
    local deleteUrl = url .. "?content_type=" .. resource .. "&content_id=" .. tostring(answerId).. "&action_type=emojis&action_value="
    self:delete(deleteUrl, { requestHeadKey = Constants.RequestHeadKeys.POST } , function(success)
      self.actionPending[key] = nil
      if callback then callback(success, isThank) end
    end)
  end
end

function AnswerModel:destroy()
  self.actionPending = nil
  self.pageInfo = nil
  self.usedIds = nil
end

return AnswerModel
