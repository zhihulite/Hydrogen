-- pages/fragment/content/content_fragment.lua
-- 专栏阅读与其他网页内容

import "android.view.View"

local BaseFragment = require("pages.base.base_fragment")
local ContentModel = require("models.content.content_model")
local WebViewHelper = require("components.views.web_view_helper")
local CollectionMoveSheet = require("components.dialog.collection_move_sheet")

local AnswerModel = require("models.content.answer_model")
local ArticleModel = Extensions.Class(ContentModel)
ArticleModel.like = AnswerModel.like
ArticleModel.thank = AnswerModel.thank

function ArticleModel:ctor()
  self.actionPending = {}
  self.apiUrl = self.apiUrl .. "?include=author,relationship,voteup_count,comment_count,favlists_count,thanks_count"
end

function ArticleModel:parseResponse(response)
  local data = ContentModel.parseResponse(self, response)
  local relationship = response.relationship or {}
  data.thanksCount = response.thanks_count or 0
  data.favlistsCount = response.favlists_count or 0
  data.isLiked = relationship.voting == 1
  data.isThanked = relationship.is_thanked or false
  data.isFavorited = relationship.is_favorited or false
  return data
end

local ContentFragment = Extensions.Class(BaseFragment, {"content"})
ContentFragment:mixin((require("pages.fragment.answer.answer_actions")))

function ContentFragment:ctor()
  self.contentId = nil
  self.contentType = nil
  self.model = nil
  self.webView = nil
  self.webViewHelper = nil
  self.menuItems = {}
  self.backCallback = nil
end

function ContentFragment:onCreate(params)
  self.contentId = tostring(params.id)
  self.contentType = params.type or "article"
  local modelClass = self.contentType == "article" and ArticleModel or ContentModel
  self.model = modelClass(self.contentId, self.contentType)
end

function ContentFragment:onDestroy()
  if self.webViewHelper then
    self.webViewHelper:destroy()
    self.webViewHelper = nil
  end
  self.webView = nil
  if self.model then
    self.model:destroy()
    self.model = nil
  end
end

function ContentFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.content.main, self.views)
end

function ContentFragment:getHelper()
  if not self.webViewHelper then
    tip("无法获取当前页面")
    return nil
  end
  return self.webViewHelper
end

function ContentFragment:initViews()
  local views = self.views
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.swipe_refresh },
  })
  views.retry_btn.onClick = function() self:loadContent() end
  if self.contentType == "article" then
    self:setupBottomBar()
    local header = views.user_card_wrapper
    views.reading_title.textSize = 26
    views.webview.onScrollChange = self:runIfAlive(function(view, x, y)
      header.translationY = -math.min(y, header.height)
    end)
    header.addOnLayoutChangeListener(luajava.createProxy(View.OnLayoutChangeListener, {
      onLayoutChange = self:runIfAlive(function()
        if self.webView and self.webView.url then self:syncArticleHeader() end
      end),
    }))
  end
  self:setupToolbar()
  self:initWebView()
  self:loadContent()
end

-- Toolbar
function ContentFragment:setupToolbar()
  local toolbar = self.views.toolbar
  if not toolbar then return end

  -- 构建菜单项
  local menuItems = {
    { id = "find", title = "查找", click = function() if self:getHelper() then self:getHelper():showSearchDialog() end end },
    { id = "share", title = "分享", click = function() self:shareContent() end },
    { id = "copy", title = "复制链接", click = function() self:copyContent() end },
    { id = "open", title = "浏览器打开", click = function() self:openInBrowser() end },
    { id = "refresh", title = "刷新", click = function() self:refreshContent() end },
  }

  -- 如果允许收藏，添加收藏菜单项
  if self.model:canFavorite() then
    table.insert(menuItems, 2, {
      id = "favorite",
      title = "加入收藏",
      click = function() self:showCollectionMoveSheet() end
    })
  end

  Helpers.UI.setupToolbar(toolbar, {
    title = self.contentType == "article" and "专栏文章" or "加载中...",
    menu = menuItems
  })
end

function ContentFragment:onBridgeMessage(action, data)
  if action == "showCollection" then
    local contentType = self.contentType
    local contentId = self.contentId
    local callbackId = data
    self:ui(function()
      CollectionMoveSheet.show({
        contentId = contentId,
        contentType = contentType,
        onSuccess = self:runIfAlive(function(stillInAnyCollection, addCount)
          if self.contentType == "article" then
            local article = self.model:getData()
            if article and article.isFavorited ~= stillInAnyCollection then
              article.isFavorited = stillInAnyCollection
              article.favlistsCount = math.max(0, article.favlistsCount + (stillInAnyCollection and 1 or -1))
              self:updateBottomBar(article)
            end
          end
          local sendobj = json.encode({
            id = tostring(callbackId), type = "success",
            params = { contentType = contentType, contentId = contentId, collected = stillInAnyCollection },
          })
          if self:getHelper() then
            self:getHelper():evaluateJavascript('window.zhihuWebApp && window.zhihuWebApp.callback('..sendobj..')')
          end
        end),
        onError = self:runIfAlive(function(err)
          tip(err or "操作失败")
        end)
      })
    end)
  end
end

-- WebView
function ContentFragment:initWebView()
  local views = self.views
  self.webView = views.webview
  self.webViewHelper = WebViewHelper.new(self.webView)
  :initSettings()
  :initNoImageMode()
  :initDownloadListener()
  :setZhiHuUA()
  :setSettings({
    -- 开启滚动位置记录
    enable_scroll_tracking = true
  })
  :setMessageListener(self:runIfAlive(function(action, data)
    self:onBridgeMessage(action, data)
  end))

  self.webViewHelper:setWebViewClient({
    shouldOverrideUrlLoading = self:runIfAlive(function(view, url)
      -- 评论
      local commentType, id = url:match("comment/list/([^/]+)/(%d+)$")
      if commentType and id then
        local CommentSheet = require("components.dialog.comment_sheet")
        CommentSheet.show({ contentId = id, contentType = commentType })
        return true
      end
      -- 专栏
      local contentId, contentType = url:match("column/republish_apply%?id=(%d+)&type=(%w+)")
      if contentId and contentType then
        local ColumnMoveSheet = require("components.dialog.column_move_sheet")
        ColumnMoveSheet.show({
          contentId = contentId,
          contentType = contentType
        })
        return true
      end
      -- 匹配在知乎打开的内容页URL模式（如视频），防止误触发“在知乎打开”按钮
      local isContentPage = url:find(string.format("oia/%s/%s", self.contentType, self.contentId))
      if isContentPage then
        return true
      end
      Helpers.ZhihuParser.goUrl(url)
      return true
    end),
    onPageStarted = self:runIfAlive(function()
      self.webFailed = false
      views.swipe_refresh.refreshing = views.reading_skeleton.visibility ~= View.VISIBLE
    end),
    onReceivedError = self:runIfAlive(function(view, code, message, url)
      if url and url ~= view.url and url ~= self.model:getWebUrl() then return end
      self.webFailed = true
      self:showError()
    end),
    onPageFinished = self:runIfAlive(function()
      if self.webFailed then return end
      views.reading_skeleton.visibility = View.GONE
      views.progress_bar.visibility = View.GONE
      views.swipe_refresh.refreshing = false
      if self.contentType == "article" then self:syncArticleHeader() end
    end),
  })

  self.webViewHelper:setWebChromeClient({
    onProgressChanged = self:runIfAlive(function(view, progress)
      views.progress_bar.visibility = progress < 100 and View.VISIBLE or View.GONE
      views.progress_bar.progress = progress
    end)
  })

  Helpers.UI.setupSwipeRefresh(views.swipe_refresh, self:runIfAlive(function()
    self:refreshContent()
  end))
end

function ContentFragment:refreshContent()
  if self.views.retry_btn.visibility == View.VISIBLE then
    self:loadContent()
   elseif self.webViewHelper then
    self.webViewHelper:reload()
  end
end

function ContentFragment:syncArticleHeader()
  local header = self.views.user_card_wrapper
  local height = header.height / activity.resources.displayMetrics.density
  self.webViewHelper:evaluateJavascript([[
    if (document.body) {
      document.body.style.paddingTop = ']] .. height .. [[px';
      document.body.style.paddingBottom = '96px';
      document.querySelectorAll('.Post-Title,.Post-Author,.Post-Header .AuthorInfo').forEach(function(el) {
        el.style.display = 'none';
      });
      document.querySelectorAll('.RichText figure img,.Post-TitleImage').forEach(function(img) {
        img.style.borderRadius = '24px';
      });
    }
  ]])
  header.translationY = -math.min(self.webView.scrollY, header.height)
end

function ContentFragment:bindArticle(data)
  local views = self.views
  local author = data.author
  views.reading_title.text = data.title
  views.user_card_wrapper.visibility = View.VISIBLE
  views.user_card.visibility = author and View.VISIBLE or View.GONE
  if author then
    views.user_name.text = author.name
    local headline = author.headline or ""
    views.user_headline.text = headline ~= "" and headline or "专栏作者"
    Helpers.Image.load(views.user_avatar, author.avatarUrl)
    local canOpen = author.id and author.id ~= ""
    views.author_arrow.visibility = canOpen and View.VISIBLE or View.GONE
    views.user_card.onClick = function()
      if canOpen then Router.go(Routes.people, { id = author.id, data = author }) end
    end
  end
  views.floating_toolbar.visibility = View.VISIBLE
  self:updateBottomBar(data)
end

function ContentFragment:showError()
  local views = self.views
  views.swipe_refresh.refreshing = false
  views.progress_bar.visibility = View.GONE
  views.reading_skeleton.visibility = View.GONE
  views.retry_btn.visibility = View.VISIBLE
  views.webview.visibility = View.INVISIBLE
  views.user_card_wrapper.visibility = View.GONE
  views.floating_toolbar.visibility = View.GONE
end

function ContentFragment:loadContent()
  local views = self.views
  views.retry_btn.visibility = View.GONE
  views.reading_skeleton.visibility = View.VISIBLE
  views.swipe_refresh.refreshing = false
  self.model:load(nil, self:runIfAlive(function(success, data)
    if not success or not data or not data.webUrl then
      self:showError()
      return
    end
    if self.contentType == "article" then
      self:bindArticle(data)
     else
      views.toolbar.title = data.title or "内容"
    end
    views.webview.visibility = View.VISIBLE
    views.webview.loadUrl(data.webUrl)
  end))
end

-- 菜单动作
function ContentFragment:shareContent()
  local data = self.model and self.model:getData()
  local url = data and (data.shareUrl or data.webUrl)
  if url then Helpers.UI.shareText(url) end
end

function ContentFragment:copyContent()
  local data = self.model and self.model:getData()
  local url = data and data.webUrl
  if url then Helpers.UI.copyText(url) end
end

function ContentFragment:openInBrowser()
  local data = self.model and self.model:getData()
  local url = data and data.webUrl
  if url then Helpers.UI.openUrl(url) end
end

function ContentFragment:showCollectionMoveSheet()
  if self.contentType == "article" then return self:onCollect(false) end
  CollectionMoveSheet.show({
    contentId = self.contentId,
    contentType = self.contentType,
    onSuccess = self:runIfAlive(function()
      tip("操作完成")
    end),
    onError = self:runIfAlive(function(err)
      tip(err or "操作失败")
    end)
  })
end

function ContentFragment:onPause()
  if self.webView then
    self.webView.setLayerType(View.LAYER_TYPE_HARDWARE, nil)
  end
end

function ContentFragment:onResume()
  if self.webView then
    self.webView.setLayerType(View.LAYER_TYPE_NONE, nil)
  end
end

return ContentFragment
