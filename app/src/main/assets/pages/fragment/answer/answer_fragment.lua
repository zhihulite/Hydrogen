-- pages/fragment/answer/answer_fragment.lua
-- 回答页面 Fragment

import "androidx.viewpager2.widget.ViewPager2"
import "android.view.View"
import "android.view.GestureDetector"
import "androidx.recyclerview.widget.RecyclerView"

local LuaPager2Adapter = luajava.bindClass("io.github.zhihulite.hydrogen.lua.widget.LuaPager2Adapter")

local BaseFragment = require("pages.base.base_fragment")
local AnswerModel = require("models.content.answer_model")
local WebViewHelper = require("components.views.web_view_helper")
local AnswerPageStore = require("models.content.answer_page_store")

local AnswerFragment = Extensions.Class(BaseFragment, {"answer"})
AnswerFragment:mixin(
  require("pages.fragment.answer.answer_actions"),
  require("pages.fragment.answer.answer_webview_actions"),
  (require("pages.fragment.answer.answer_ui_actions"))
)

function AnswerFragment:ctor()
  self.model = nil
  self.pagerAdapter = nil
  self.pageStore = AnswerPageStore()
  self.currentAnswerId = nil
  self.currentPageIds = nil
  self.currentHelper = nil
  self.isFirstLoad = true
  self.isAdding = false
  self.singlePage = Extensions.Config.getBool(Constants.SharedDataKeys.ANSWER_SINGLE_PAGE)
end

function AnswerFragment:onCreate(params)
  self.questionId = params.questionId
  self.answerId = tostring(params.id)
  self.currentAnswerId = self.answerId
  self.model = AnswerModel(self.answerId)
end

function AnswerFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.answer.main, self.views)
end

function AnswerFragment:getCurrentHelper()
  if not self.currentHelper then
    tip("无法获取当前页面")
    return nil
  end
  return self.currentHelper
end

function AnswerFragment:bindQuestion(question)
  if not question then return end
  self.questionId = question.id or self.questionId
  self.questionTitle = question.title or self.questionTitle
  self.views.toolbar.title = self.questionTitle or "回答"
  local count = question.answerCount or question.answer_count
  if count then self.views.toolbar.subtitle = count .. " 个回答" end
  for _, id in ipairs(self.pageStore:orderList()) do
    local page = self.pageStore:get(id)
  end
end

function AnswerFragment:setupWebView(webview, answerId, pageIds)
  local page = self.pageStore:get(answerId)
  webview.onScrollChange = self:runIfAlive(function(view, sx, sy, osx, osy)
    self:onWebViewScroll(pageIds, sx, sy, osx, osy)
  end)
  pageIds.user_card_wrapper.addOnLayoutChangeListener(luajava.createProxy(View.OnLayoutChangeListener, {
    onLayoutChange = self:runIfAlive(function(view)
      if view.height == page.cardHeight then return end
      self.pageStore:setCardHeight(answerId, view.height)
      if page.loaded then self:updateWebViewPadding(pageIds, answerId) end
    end),
  }))

  local helper = WebViewHelper.new(webview)
  helper:initSettings():setZhiHuUA():initNoImageMode():initDownloadListener()
  -- 设置回答页配置
  helper:setSettings({
    pageType = "answer",
    enable_scroll_tracking = self.isFirstLoad,
    -- true: 代码块换行；false: 横滑手势
    answer_code_wrap = Extensions.Config.getBool(Constants.SharedDataKeys.CODE_WRAP),
    enable_screenshot = true
  })
  helper:setMessageListener(self:runIfAlive(function(action, data)
    self:ui(function()
      if answerId == self.currentAnswerId then self:onBridgeMessage(action, data) end
    end)
  end))

  helper:setWebViewClient({
    shouldOverrideUrlLoading = self:runIfAlive(function(view, url)
      if url ~= page.url then
        Router.go(Routes.browser, { url = url })
        return true
      end
      return false
    end),
    onPageFinished = self:runIfAlive(function(view, url)
      -- WebView 在错误回调之后仍会发出完成事件。
      if page.failed or not page.loading then return end
      page.loading, page.loaded = false, true
      self:updateWebViewPadding(pageIds, answerId)
      pageIds.reading_skeleton.visibility = View.GONE
      pageIds.progress.visibility = View.GONE
      webview.visibility = View.VISIBLE
      self:handleVideoAttachment(pageIds, page.data)
    end),
    onReceivedError = self:runIfAlive(function(view, code, description, failingUrl)
      if failingUrl and failingUrl ~= view.url and failingUrl ~= page.url then return end
      self:showPageError(page)
    end),
    onReceivedSslError = self:runIfAlive(function(view, handler, err)
      if err.url == page.url then self:showPageError(page) end
    end),
  })
  helper:setWebChromeClient({
    onProgressChanged = self:runIfAlive(function(view, progress)
      if page.loading then pageIds.progress.progress = progress end
    end),
  })
  -- 保存 WebView helper
  self.pageStore:setHelper(answerId, helper)
end

-- ViewPager2
function AnswerFragment:setupViewPager2()
  local viewPager = self.views.view_pager

  if self.singlePage then
    viewPager.userInputEnabled = false
  end

  -- 调整滑动灵敏度
  local scrollSense = Extensions.Config.getNumber(Constants.SharedDataKeys.SCROLL_SENSE)

  -- 反射修改 viewpager2 滑动灵敏度
  local recyclerViewField = ViewPager2.getDeclaredField("mRecyclerView")
  recyclerViewField.accessible = true
  local recyclerView = recyclerViewField.get(viewPager)

  local touchSlopField = RecyclerView.getDeclaredField("mTouchSlop")
  touchSlopField.accessible = true
  local touchSlop = touchSlopField.get(recyclerView)
  touchSlopField.setInt(recyclerView, int(touchSlop * scrollSense))

  viewPager.offscreenPageLimit = 2

  self.pagerAdapter = LuaPager2Adapter()
  viewPager.adapter = self.pagerAdapter

  self.pageCallback = luajava.override(ViewPager2.OnPageChangeCallback, {
    onPageSelected = self:runIfAlive(function(super, pos) self:onPageSelected(pos) end),
  })
  viewPager.registerOnPageChangeCallback(self.pageCallback)

  self:addPage(self.answerId)
  self:onPageSelected(0)
end

function AnswerFragment:addPage(answerId)
  local id = tostring(answerId)
  if self.pageStore:has(id) then return end
  self.pageStore:ensure(id)
  self.pagerAdapter.add(self:createPageView(id))
end

function AnswerFragment:insertPageAt(position, answerId)
  local id = tostring(answerId)
  if self.pageStore:has(id) then return end
  self.pageStore:insertAt(position, id)
  self.pagerAdapter.add(position - 1, self:createPageView(id))
end

function AnswerFragment:createPageView(answerId)
  local pageIds = {}
  local view = loadlayout(Layouts.pages.answer.page_item, pageIds)
  local page = self.pageStore:get(answerId)
  page.url = "https://www.zhihu.com/appview/answer/" .. answerId
  self.model:markUsed(answerId)
  self.pageStore:setIds(answerId, pageIds)
  self:setupWebView(pageIds.webview, answerId, pageIds)
  pageIds.login_btn.onClick = self:runIfAlive(function() Router.go(Routes.login) end)
  pageIds.retry_btn.onClick = self:runIfAlive(function() self:retryPage(page) end)
  self:retryPage(page)
  return view
end

function AnswerFragment:showPageError(page, reason, code)
  page.loading, page.loaded, page.failed = false, false, true
  page.ids.reading_skeleton.visibility = View.GONE
  page.ids.user_card_wrapper.visibility = View.INVISIBLE
  page.ids.login_btn.visibility = code == 401 and View.VISIBLE or View.GONE
  page.ids.error_subtitle.text = reason or "网页暂时无法加载，请检查网络连接"
  page.ids.progress.visibility = View.GONE
  page.ids.webview.visibility = View.GONE
  page.ids.error_view.visibility = View.VISIBLE
end

function AnswerFragment:retryPage(page)
  if page.loading or page.fetching then return end
  page.failed, page.loaded = false, false
  page.ids.reading_skeleton.visibility = View.VISIBLE
  page.ids.user_card_wrapper.visibility = View.VISIBLE
  page.ids.error_view.visibility = View.GONE
  page.ids.progress.progress = 0
  page.ids.progress.visibility = View.VISIBLE
  if page.data then
    self:loadWebView(page.id)
    return
  end
  page.fetching = true
  self.model:loadAnswer(page.id, self:runIfAlive(function(success, data, reason, code)
    page.fetching = false
    if not success or not data then
      self:showPageError(page, reason, code)
      return
    end
    self.pageStore:setData(page.id, data)
    if data.question then self:bindQuestion(data.question) end
    self:updatePageCard(page.ids, data)
    if page.id == self.currentAnswerId then self:updateBottomBar(data) end
    page.ids.user_card_wrapper.post(self:runIfAlive(function() self:loadWebView(page.id) end))
    -- 未附着的相邻页要等到滑入后才会执行 post。
    self:later(1000, function() self:loadWebView(page.id) end)
  end))
end

function AnswerFragment:loadWebView(answerId)
  local page = self.pageStore:get(answerId)
  if not page or page.loaded or page.loading or page.failed then return end
  page.loading = true
  page.ids.webview.loadUrl(page.url)

  if answerId == self.currentAnswerId then
    self.isFirstLoad = false
    self:tryAddAdjacent(answerId)
  end
end

function AnswerFragment:tryAddAdjacent(answerId)
  if self.isAdding then return end
  local idx = self.pageStore:indexOf(answerId)
  if not idx then return end

  self.isAdding = true
  local last = idx == #self.pageStore:orderList()

  if idx == 1 then
    local prevId = self.model:getPrevAnswerId(answerId)
    if prevId and not self.pageStore:has(tostring(prevId)) then
      self:insertPageAt(1, prevId)
      self.views.view_pager.setCurrentItem(1, false)
    end
  end

  if last then
    local nextId = self.model:getNextAnswerId(answerId)
    if nextId and not self.pageStore:has(tostring(nextId)) then
      self:addPage(nextId)
    end
  end

  self.isAdding = false
end

function AnswerFragment:onPageSelected(pos)
  local answerId = self.pageStore:orderList()[pos + 1]
  if not answerId then return end
  self.currentAnswerId = answerId
  local page = self.pageStore:get(answerId)
  if page then
    self.currentPageIds = page.ids
    self.currentHelper = page.helper
    self:updateBottomBar(page.data)
    self:onWebViewScroll(page.ids, 0, page.ids.webview.scrollY)
  end
  if page and page.data and not self.isFirstLoad then
    self:ui(function()
      if self.currentAnswerId == answerId then self:tryAddAdjacent(answerId) end
    end)
  end
end

function AnswerFragment:setupFloatButtons()
  local views = self.views

  -- 根据配置显示/隐藏
  if Extensions.Config.getBool(Constants.SharedDataKeys.SHOW_VIRTUAL_SCROLL) then
    views.float_scroll_container.visibility = View.VISIBLE
   else
    return
  end

  local function scrollWebView(direction)
    if not self.currentPageIds or not self.currentPageIds.webview then return end

    local webview = self.currentPageIds.webview

    if direction == "up" then
      webview.evaluateJavascript("window.scrollY", {
        onReceiveValue = self:runIfAlive(function(scrollY)
          if not self.currentPageIds or self.currentPageIds.webview ~= webview then return end
          local currentScroll = tonumber(scrollY) or 0
          if currentScroll <= 0 then
           else
            webview.evaluateJavascript("window.scrollBy(0, -window.innerHeight)", nil)
          end
        end)
      })
     else -- direction == "down"
      webview.evaluateJavascript("window.scrollBy(0, window.innerHeight)", nil)
    end
  end

  views.scroll_up.onClick = function() scrollWebView("up") end
  views.scroll_down.onClick = function() scrollWebView("down") end
end

function AnswerFragment:initViews()
  local views = self.views
  local toolbarParams = views.toolbar.layoutParams
  if toolbarParams and toolbarParams.setScrollFlags then
    toolbarParams.setScrollFlags(0)
    views.toolbar.layoutParams = toolbarParams
  end
  self:setupEdgeToEdge({
    top = {views.appbar},
    bottom = {
      -- 浮动滚动按钮避让导航栏
      { view = views.float_scroll_container, useMargin = true }
      -- floating_toolbar / ViewPager2 自行适配，不设 bottomMargin
    },
  })

  self:setupToolbar()
  local detector = GestureDetector(activity, { onDown = function() return true end })
  detector.onDoubleTap = self:runIfAlive(function()
    local helper = self.currentHelper
    local webview = helper and helper.webView
    if webview then webview.evaluateJavascript("window.scrollTo(0, 0)", nil) end
    return true
  end)
  views.toolbar.onTouch = function(v, event) return detector.onTouchEvent(event) end
  self:setupBottomBar()
  self:setupViewPager2()
  self:setupFloatButtons()

  self.model:loadQuestionInfo(self:runIfAlive(function(question)
    self:bindQuestion(question)
  end))
end

function AnswerFragment:onVolumeUp()
  -- 检查是否开启音量键切换
  if not Extensions.Config.getBool(Constants.SharedDataKeys.VOLUME_SWITCH_TAB) then
    return false
  end

  local viewPager = self.views.view_pager
  local current = viewPager.currentItem
  if current > 0 then
    viewPager.setCurrentItem(current - 1, true)
    return true
  end
  return false
end

function AnswerFragment:onVolumeDown()
  -- 检查是否开启音量键切换
  if not Extensions.Config.getBool(Constants.SharedDataKeys.VOLUME_SWITCH_TAB) then
    return false
  end

  local viewPager = self.views.view_pager
  local current = viewPager.currentItem
  local adapter = viewPager.adapter
  if adapter and current < adapter.itemCount - 1 then
    viewPager.setCurrentItem(current + 1, true)
    return true
  end
  return false
end

function AnswerFragment:onResume()
  if _G.VolumeController and _G.VolumeController.setActive then
    _G.VolumeController.setActive(self)
  end
  if self.currentPageIds and self.currentPageIds.webview then
    self.currentPageIds.webview.setLayerType(View.LAYER_TYPE_NONE, nil)
  end
end

function AnswerFragment:onPause()
  if _G.VolumeController and _G.VolumeController.activeFragment == self then
    _G.VolumeController.setActive(nil)
  end
  if self.currentPageIds and self.currentPageIds.webview then
    self.currentPageIds.webview.setLayerType(View.LAYER_TYPE_HARDWARE, nil)
  end
end

function AnswerFragment:onDestroy()
  if self.pageCallback then
    self.views.view_pager.unregisterOnPageChangeCallback(self.pageCallback)
    self.pageCallback = nil
  end
  self.pageStore:destroy()
  self.currentPageIds, self.currentHelper, self.pagerAdapter = nil, nil, nil
  if self.model then
    self.model:destroy()
  end
end

return AnswerFragment
