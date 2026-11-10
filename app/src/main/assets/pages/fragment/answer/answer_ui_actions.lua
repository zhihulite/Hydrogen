-- pages/fragment/answer/answer_ui_actions.lua
-- 回答页工具栏、桥消息、截图与保存

import "android.view.GestureDetector"

local M = {}

function M:setupToolbar()
  local toolbar = self.views.toolbar

  Helpers.UI.setupToolbar(toolbar, {
    title = self.questionTitle or "回答",
    menu = {
      { id = "refresh", title = "刷新", click = function()
          local page = self.pageStore:get(self.currentAnswerId)
          if page then self:retryPage(page) end
      end },
      { id = "find", title = "查找", click = function()
          local helper = self:getCurrentHelper()
          if not helper then return end
          helper:showSearchDialog()
      end },
      { id = "share", title = "分享", click = function()
          Helpers.UI.shareText("https://www.zhihu.com/answer/" .. (self.currentAnswerId or self.answerId))
      end },
      { id = "report", title = "举报", click = function()
          Router.go(Routes.report, { id = (self.currentAnswerId or self.answerId), type="answer" })
      end },
      { id = "saveAsPic", title = "以图片形式保存", click = function()
          local helper = self:getCurrentHelper()
          if not helper then return end
          helper:evaluateJavascript("captureScreen()", nil)
          tip("正在截图...")
      end },
      { id = "copyMd", title = "复制Markdown", click = function()
          local helper = self:getCurrentHelper()
          if not helper then return end
          helper:evaluateJavascript("MarkdownCopy.copy()", nil)
          tip("正在复制...")
      end },
      { id = "saveLocal", title = "保存到本地", click = function() self:saveToLocal() end },
    }
  })

  self:bindTitle(toolbar, true)
end

function M:bindTitle(title, toolbar)
  if toolbar then
    title.text = self.questionTitle or "查看问题"
    title.onClick = function()
      if self.questionId then Router.go(Routes.question, { id = self.questionId }) end
    end
  end
  if toolbar then return end
  local listener = luajava.override(GestureDetector.SimpleOnGestureListener, {
    onDown = function() return true end,
    onSingleTapConfirmed = function()
      title.performClick()
      return true
    end,
  })
  local detector = GestureDetector(activity, listener)
  title.onTouch = function(v, event) return detector.onTouchEvent(event) end
end

function M:onBridgeMessage(action, data)
  if action == "disableParentScroll" then
    self.views.view_pager.userInputEnabled = false
   elseif action == "enableParentScroll" then
    self.views.view_pager.userInputEnabled = not self.singlePage
   elseif action == "screenshotResult" then
    self:showScreenshotPreview(data)
  end
end

function M:showScreenshotPreview(base64)
  -- IO 线程解码期间可能翻页，先固定所属回答
  local answerId = self.currentAnswerId
  local pageIds = self.currentPageIds

  Helpers.Screenshot.decodeBase64(base64, self:runIfAlive(function(bmp)
    -- 解码期间翻了页：位图属旧回答
    if answerId ~= self.currentAnswerId then
      bmp.recycle()
      return
    end

    -- 视图表已清空（页面销毁竞态）时放弃合成
    if not pageIds or not pageIds.user_card_wrapper then
      bmp.recycle()
      return
    end

    -- 裁剪高度取自卡片，先同步进网页 paddingTop
    self:updateWebViewPadding(pageIds, answerId)

    Helpers.Screenshot.composeAndPreview(bmp, {
      cropTop = pageIds.user_card_wrapper.height,
      title = self.questionTitle or "回答",
      author = pageIds.user_name.text,
      avatar = pageIds.user_avatar.drawable,
      shareUrl = "https://www.zhihu.com/answer/" .. (answerId or ""),
      fileName = "zhihu_answer_" .. os.time() .. ".jpg",
      onDismiss = self:runIfAlive(function()
        local webview = pageIds.webview
        if webview then webview.scrollBy(0, 1) end
      end),
    })
  end))
end

function M:saveToLocal()
  local webView = self.currentPageIds and self.currentPageIds.webview
  if not webView then
    tip("无法获取当前页面")
    return
  end

  local url = webView.url
  if not url or url == "" then
    tip("无法获取当前页面URL")
    return
  end

  local title = self.questionTitle or "回答"
  local id = self.currentAnswerId
  local authorText = self.currentPageIds.user_name.text

  Router.go(Routes.local_content, {
    mode = "save",
    url = url,
    title = title,
    id = id,
    author = authorText,
    -- questionId 为 nil（问题信息未回填）时本地不落该字段
    questionId = self.questionId
  })
end

return M
