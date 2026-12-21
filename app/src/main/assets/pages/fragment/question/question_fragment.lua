-- pages/fragment/question/question_fragment.lua
-- 问题页面，问题详情头部卡片 + 回答列表

import "androidx.appcompat.widget.LinearLayoutCompat"
import "android.view.View"

local Space = luajava.bindClass("android.widget.Space")

local BaseFragment = require("pages.base.base_fragment")
local QuestionModel = require("models.content.question_model")
local RecyclerViewHelper = require("components.views.recycler_view_helper")
local WebViewHelper = require("components.views.web_view_helper")
local BottomDialog = require("helpers.bottom_dialog")

local QuestionFragment = Extensions.Class(BaseFragment, {"question"})

function QuestionFragment:ctor()
  self.model = nil
  self.questionId = nil
  self.questionTitle = nil
  self.questionData = nil
  self.headerView = nil
  self.headerViews = nil
  self.helper = nil
  self.followMenuItem = nil
  self.excerptWebHelper = nil
end

function QuestionFragment:onCreate(params)
  self.questionId = tostring(params.id)
  self.questionTitle = params.title
  self.model = QuestionModel(self.questionId)
end

function QuestionFragment:onDestroy()
  -- 弹窗可能未走 dismiss 就随页面销毁，这里兜底释放 WebView
  if self.excerptWebHelper then
    self.excerptWebHelper:destroy()
    self.excerptWebHelper = nil
  end
  if self.model then self.model:destroy() end
end

function QuestionFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.question.main, self.views)
end

function QuestionFragment:initViews()
  local views = self.views

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.recycler_view },
  })

  -- 设置 toolbar，并捕获关注菜单项
  local menuIdMap = Helpers.UI.setupToolbar(views.toolbar, {
    title = "问题",
    menu = {
      { id = "share", title = "分享", click = function() self:shareQuestion() end },
      { id = "copy", title = "复制链接", click = function() self:copyQuestionLink() end },
      { id = "follow", title = "关注问题", click = function() self:toggleFollow() end },
      { id = "sort_time", title = "时间排序", click = function() self:changeSortOrder("updated") end },
      { id = "sort_default", title = "默认排序", click = function() self:changeSortOrder("default") end },
      { id = "log", title = "问题日志", click = function() self:showQuestionLog() end },
      { id = "report", title = "举报", click = function() self:reportQuestion() end },
    }
  })

  -- 存储关注菜单项
  if menuIdMap and menuIdMap.follow then
    self.followMenuItem = menuIdMap.follow
  end

  -- 只配置下拉刷新配色，监听与转圈由 PageTool 接管（initAnswerList 里注册）
  Helpers.UI.setupSwipeRefresh(views.swipe_refresh)

  self:initAnswerList()
  self:loadQuestionDetail()
end

function QuestionFragment:initAnswerList()
  local views = self.views

  self:createQuestionHeader()
  self.model:setupSingle(views.recycler_view, views.swipe_refresh)
  self.helper = RecyclerViewHelper.new(views.recycler_view.adapter)
  self.helper:addHeader(self.headerView)
  self.helper:setup(views.recycler_view)
  self.model:ensureLoaded()
end

function QuestionFragment:createQuestionHeader()
  self.headerViews = {}
  self.headerView = loadlayout(Layouts.pages.question.header, self.headerViews)
  self.headerViews.question_title.text = self.questionTitle or ""
  self.headerViews.follow_btn.onClick = function()
    if self.questionData then self:toggleFollow() else self:requestDetail() end
  end
  self.headerViews.sort_btn.onClick = function()
    Helpers.MaterialDialog.show({
      title = "回答排序",
      choice = { "默认排序", "时间排序" },
      choiceSelected = self.model.sortBy == "updated" and 1 or 0,
      noButtons = true,
      onChoice = self:runIfAlive(function(index, dialog)
        self:changeSortOrder(index == 2 and "updated" or "default")
        dialog.dismiss()
      end),
    })
  end
  self.headerViews.excerpt.onClick = function() self:showExcerptDetail() end
  self.headerViews.detail_btn.onClick = function() self:showExcerptDetail() end
end

function QuestionFragment:updateTopics(topics)
  if not self.headerViews or not self.headerViews.topics_container or not self.headerViews.topics_scroll then return end

  local scroll = self.headerViews.topics_scroll
  local container = self.headerViews.topics_container
  container.removeAllViews()

  if not topics or #topics == 0 then
    scroll.visibility = View.GONE
    return
  end

  scroll.visibility = View.VISIBLE

  for i, topic in ipairs(topics) do
    local chip = self:createTopicChip(topic)
    container.addView(chip)
    if i < #topics then
      local spacer = Space(activity)
      spacer.layoutParams = LinearLayoutCompat.LayoutParams(dp2px(8), 0)
      container.addView(spacer)
    end
  end
end

function QuestionFragment:createTopicChip(topic)
  local colors = AppTheme.colors
  local chip = Helpers.MaterialWidgets.Chip_Assist_Elevated(activity)
  chip.text = topic.name
  chip.textColor = colors.primary

  chip.onClick = function()
    local topicId = topic.id or topic.topicId
    if topicId then Router.go(Routes.topic, { id = topicId }) end
  end

  return chip
end

function QuestionFragment:showExcerptDetail()
  if not self.questionData then return end

  if self.excerptWebHelper then
    self.excerptWebHelper:destroy()
    self.excerptWebHelper = nil
  end

  local detail = self.questionData.detail
  local excerpt = self.questionData.excerpt
  local content = detail and detail ~= "" and detail or excerpt or "暂无详情"

  local views = {}
  local scrollView = loadlayout(Layouts.pages.question.excerpt_dialog, views)

  local webHelper = WebViewHelper.new(views.webview)
  self.excerptWebHelper = webHelper
  webHelper:initSettings():initNoImageMode():setWebViewClient({
    shouldOverrideUrlLoading = self:runIfAlive(function(view, url)
      Helpers.ZhihuParser.goUrl(url)
      return true
    end),
    onPageFinished = self:runIfAlive(function(view, url)
      webHelper:evaluateJavascript("document.querySelectorAll('img').forEach(i=>{i.style.maxWidth='100%';i.style.height='auto'})")
    end),
  }):setWebChromeClient()
  :setSettings({
    debug = false, -- 关闭 eruda 调试工具
    md_copy = false, -- 关闭 Markdown 复制
  })

  views.webview.loadDataWithBaseURL(nil, content, "text/html", "UTF-8", nil)
  BottomDialog.show({
    title = "问题详情",
    contentView = scrollView,
    positiveText = "关闭",
    cancelable = true,
    -- 关闭按钮、返回键、点弹窗外关闭都会走 dismiss，WebView 统一在这里销毁
    onDismiss = self:runIfAlive(function()
      if webHelper == self.excerptWebHelper then
        self.excerptWebHelper = nil
      end
      webHelper:destroy()
    end)
  })
end

function QuestionFragment:updateQuestionCard(data)
  if not self.headerViews then return end

  self.questionData = data

  if data.author and data.author.name then
    self.headerViews.author_name.text = data.author.name .. " 提问"
    self.headerViews.author_name.visibility = View.VISIBLE
    if data.author.avatarUrl then
      self.headerViews.author_avatar.visibility = View.VISIBLE
      Helpers.Image.load(self.headerViews.author_avatar, data.author.avatarUrl)
    end

    local authorId = data.author.id
    self.headerViews.author_avatar.onClick = function()
      Router.go(Routes.people, { id = authorId })
    end
    self.headerViews.author_name.onClick = function()
      Router.go(Routes.people, { id = authorId })
    end
   else
    self.headerViews.author_name.visibility = View.GONE
    self.headerViews.author_avatar.visibility = View.GONE
  end

  self.headerViews.question_title.text = data.title or ""
  self.headerViews.answer_count.text = string.format("%d 个回答", data.answerCount or 0)

  self:updateTopics(data.topics)

  if data.excerpt and data.excerpt ~= "" then
    self.headerViews.excerpt.text = htmlToText(data.excerpt)
    self.headerViews.excerpt.visibility = View.VISIBLE
  end
  self.headerViews.detail_btn.visibility =
    (data.detail and data.detail ~= "" or data.excerpt and data.excerpt ~= "")
    and View.VISIBLE or View.GONE

  local raw = self.model:getData()
  self.readCount = raw and (raw.read_count or raw.visit_count)

  -- 更新关注菜单项文本
  self:updateFollowMenuItem()
end

-- 更新关注菜单项文本
function QuestionFragment:updateFollowMenuItem()
  if not self.questionData then return end
  local newTitle = self.questionData.isFollowing and "取消关注" or "关注问题"
  if self.followMenuItem then self.followMenuItem.title = newTitle end
  local views = self.headerViews
  views.follow_btn.enabled = true
  views.follow_btn.text = newTitle
  views.follow_btn.icon = not self.questionData.isFollowing and Helpers.Static.materialDrawable("twotone_add", 20, true) or nil
  views.follower_count.text = Helpers.UI.formatNumber(self.questionData.followerCount) .. " 人关注" ..
  (self.readCount and "  ·  " .. Helpers.UI.formatNumber(self.readCount) .. " 次浏览" or "")
end

function QuestionFragment:loadQuestionDetail()
  self.model:addListener("detailChanged", self:runIfAlive(function(data)
    self:updateQuestionCard(data)
  end))

  -- 关注/取关只影响关注数与菜单文案，单独监听避免整卡重绘
  self.model:addListener("followChanged", self:runIfAlive(function(data)
    if not self.headerViews then return end
    self.questionData = data
    self:updateFollowMenuItem()
  end))

  self:requestDetail()
end

function QuestionFragment:requestDetail()
  local button = self.headerViews.follow_btn
  button.enabled = false
  self.model:loadDetail(self:runIfAlive(function(success)
    if success then return end
    button.text = "加载失败，点击重试"
    button.enabled = true
  end))
end

function QuestionFragment:toggleFollow()
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用")
    Router.go(Routes.login)
    return
  end

  if not self.questionData then return end
  self.model:follow(self:runIfAlive(function(success)
    if not success then
      tip("操作失败")
      return
    end

    tip(self.questionData.isFollowing and "已关注" or "已取消关注")
  end))
end

function QuestionFragment:changeSortOrder(sortBy)
  self.model:setSortBy(sortBy)
  tip(sortBy == "default" and "已切换为默认排序" or "已切换为时间排序")
end

function QuestionFragment:shareQuestion()
  local title = (self.questionData and self.questionData.title) or self.questionTitle or ""
  Helpers.UI.shareText(string.format("【问题】%s：https://www.zhihu.com/question/%s", title, self.questionId))
end

function QuestionFragment:copyQuestionLink()
  Helpers.UI.copyText("https://www.zhihu.com/question/" .. self.questionId)
end

function QuestionFragment:showQuestionLog()
  if not self.questionId then
    tip("无法获取问题ID")
    return
  end

  local logUrl = "https://www.zhihu.com/question/" .. self.questionId .. "/log"
  Router.go(Routes.browser, { url = logUrl })
end

function QuestionFragment:reportQuestion()
  Router.go(Routes.report, { id = self.questionId, type="question" })
end

return QuestionFragment
