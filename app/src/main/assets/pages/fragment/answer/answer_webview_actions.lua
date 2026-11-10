-- pages/fragment/answer/answer_webview_actions.lua
-- 回答页 WebView 滚动联动与作者卡绑定

import "android.view.View"

local M = {}

function M:onWebViewScroll(pageIds, scrollX, scrollY, oldScrollX, oldScrollY)
  if pageIds ~= self.currentPageIds then return end
  scrollY = scrollY or 0
  oldScrollY = oldScrollY or scrollY

  local answerId = self.currentAnswerId
  local cardHeight = answerId and self.pageStore:getCardHeight(answerId) or 0

  if cardHeight == 0 and pageIds.user_card_wrapper then
    cardHeight = pageIds.user_card_wrapper.height
    if answerId then self.pageStore:setCardHeight(answerId, cardHeight) end
  end

  local translation = math.min(scrollY, cardHeight)
  if pageIds and pageIds.user_card_wrapper then
    pageIds.user_card_wrapper.translationY = -translation
  end
end

function M:updateWebViewPadding(pageIds, answerId)
  if not pageIds or not pageIds.webview or not pageIds.user_card_wrapper then return end

  local cardHeight = answerId and self.pageStore:getCardHeight(answerId) or 0
  if cardHeight == 0 then
    cardHeight = pageIds.user_card_wrapper.height
  end

  if cardHeight > 0 then
    local dp = cardHeight / activity.resources.displayMetrics.density
    pageIds.webview.evaluateJavascript("if(document.body){document.body.style.paddingTop='" .. dp ..
    "px';document.body.style.paddingBottom='calc(96px + env(safe-area-inset-bottom,0px))'}", nil)
  end
end

function M:handleVideoAttachment(pageIds, data)
  if not data then return end

  local attachmentUrl = data.attachmentUrl
  if not attachmentUrl then return end

  local js = string.format(
  "if(window.VideoAnswer){window.VideoAnswer.setVideoUrl(%s);window.VideoAnswer.init();}",
  json.encode(attachmentUrl)
  )
  pageIds.webview.evaluateJavascript(js, nil)
end

function M:updatePageCard(pageIds, data)
  if not pageIds or not data then return end

  if pageIds.user_card then
    local author = data.author
    local canOpen = author and author.id and author.id ~= ""
    pageIds.author_arrow.visibility = canOpen and View.VISIBLE or View.GONE
    pageIds.user_card.onClick = function()
      if canOpen then
        Router.go(Routes.people, { id = author.id, data = author })
      end
    end
  end

  if pageIds.user_name then
    pageIds.user_name.text = data.author and data.author.name or "未知用户"
  end
  if pageIds.user_headline then
    local headline = (data.author and data.author.headline) or ""
    pageIds.user_headline.text = (headline ~= "" and headline .. "  ·  " or "") ..
    Helpers.UI.formatNumber(data.voteupCount) .. " 人赞同"
  end
  if pageIds.user_avatar and data.author then
    Helpers.Image.load(pageIds.user_avatar, data.author.avatarUrl)
  end
end

return M
