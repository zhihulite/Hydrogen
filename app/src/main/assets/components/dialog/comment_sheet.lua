-- components/dialog/comment_sheet.lua
-- 评论sheet

local M = {}

import "com.google.android.material.bottomsheet.BottomSheetDialog"
import "com.google.android.material.bottomsheet.BottomSheetBehavior"
import "com.google.android.material.divider.MaterialDividerItemDecoration"
import "androidx.recyclerview.widget.RecyclerView"
import "androidx.appcompat.widget.PopupMenu"

local CommentModel = require("models.content.comment_model")

function M:initListView()
  local model = self.model
  local views = self.sheetViews
  -- 是否为子评论的判断
  local isSubComment = self.parentContentType
  and self.parentContentType ~= self.contentType

  self.isSubComment = isSubComment
  local menuItems = {
    { title = "刷新", click = function() self.model:refresh() end },
  }

  Helpers.UI.setupToolbar(views.toolbar, {
    title = isSubComment and "评论回复" or "评论",
    menu = menuItems,
    navCallback = function()
      self.bottomSheet.dismiss()
    end,
  })

  model:setupSingle(views.recycler_view)

  -- 评论项之间的横向分割线：M3 材质，左右留白，最后一项不画
  local divider = MaterialDividerItemDecoration(activity, RecyclerView.VERTICAL)
  divider.dividerInsetStart = dp2px(24)
  divider.dividerInsetEnd = dp2px(24)
  divider.lastItemDecorated = false
  views.recycler_view.addItemDecoration(divider)

  model:addListener("commentClick", function(item, position)
    self:onCommentClick(item)
  end)

  model:addListener("commentLongClick", function(item, position, anchorView)
    self:showCommentMenu(item, anchorView)
  end)

  model:addListener("moreCommentsClick", function(parentId)
    self.child = M.show({
      contentId = parentId,
      contentType = "comment",
      parentContentType = self.model.parentContentType or self.contentType,
      rootId = self.rootId,
      onDismiss = function() self.child = nil end,
    })
  end)

  model:addListener("totalCountChanged", function(count)
    self.totalCount = count
    self:updateHeader()
  end)
  model:ensureLoaded()
end

function M:setupEvents()
  local views = self.sheetViews

  views.bottom_card.onClick = function()
    self:openCommentEditor()
  end

  -- 排序 chip：子评论没有排序切换，隐藏整行
  if self.isSubComment then
    views.sort_chips.visibility = 8
    return
  end
  local score, ts = views.sort_score, views.sort_ts
  Helpers.ChipSelector.bind({ score, ts }, self.currentOrder == "ts" and 2 or 1, function(i)
    self:changeSortOrder(i == 2 and "ts" or "score")
  end)
end

function M:openCommentEditor()
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用")
    Router.go(Routes.login)
    return
  end

  return self:showReplyEditor(nil, nil, "发布失败")
end

function M:changeSortOrder(orderBy)
  -- 重复点击当前排序时刷新列表，让 chip 始终有反馈
  if self.currentOrder == orderBy then
    self.model:refresh()
    return
  end
  self.currentOrder = orderBy
  self.model:setOrderBy(orderBy)
end

function M:updateHeader()
  local format = self.isSubComment and "%d 条回复" or "%d 条评论"
  self.sheetViews.toolbar.title = string.format(format, self.totalCount)
end

function M:onCommentClick(item)
  -- item.title 是带「作者」标签与被回复人的展示串，编辑器 placeholder 只要纯昵称
  self:showReplyEditor(item.id, item.author and item.author.name or item.title, nil, item.content)
end

--- 打开评论编辑器
--- @param commentId string|nil 被回复的评论 ID，nil 表示发表新评论
--- @param authorName string|nil 被回复人昵称，用于编辑器 placeholder
--- @param errorTip string|nil 失败提示兜底文案
function M:showReplyEditor(commentId, authorName, errorTip, replyContent)
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用")
    return
  end

  local CommentEditorSheet = require("components.dialog.comment_editor_sheet")

  self.editor = CommentEditorSheet.show({
    contentType = self.parentContentType or self.contentType, -- 父内容类型（来自 M.show 时传入的 parentContentType）
    contentId = self.rootId,
    replyId = commentId or (self.isSubComment and self.contentId or nil),
    replyContent = replyContent,
    onDismiss = function() self.editor = nil end,
    authorName = authorName,
    onSuccess = self.model:runIfAlive(function() self.model:refresh() end),
    onError = self.model:runIfAlive(function(err) tip(err or errorTip or "回复失败") end),
  })
end

function M:showCommentMenu(item, anchorView)
  local menuItems = {
    { title = "分享", onClick = function() Helpers.UI.shareText(item.content and item.content.toString() or "") end },
    { title = "复制", onClick = function() Helpers.UI.copyText(item.content and item.content.toString() or "") tip("复制成功") end },
    { title = item.isDisliked and "取消踩" or "踩评论", onClick = function() self:handleDislike(item) end },
    { title = "举报", onClick = function() Router.go(Routes.report, { id = item.id, type="comment" }) end },
    { title = "屏蔽用户", onClick = function() self:handleBlockUser(item.authorId) end },
    { title = "查看主页", onClick = function() Router.go(Routes.people, { id = item.authorId, data = item.author }) end },
  }

  if item.isAuthor then
    table.insert(menuItems, {
      title = "删除",
      onClick = function()
        self:handleDeleteComment(item)
      end
    })
  end

  self:showCommentMenuPopup(menuItems, anchorView)
end

function M:handleDeleteComment(item)
  self.confirmDialog = Helpers.MaterialDialog.confirm("确定删除这条评论吗？", self.model:runIfAlive(function()
    self.model:deleteComment(item.id, function(success)
      if success then
        tip("删除成功")
        self.model:refresh()
       else
        tip("删除失败")
      end
    end)
  end), nil, "提示").dialog
end

function M:showCommentMenuPopup(menuItems, anchorView)
  local popup = PopupMenu(activity, anchorView or self.sheetViews.toolbar)
  for _, m in ipairs(menuItems) do popup.menu.add(m.title) end
  popup.onMenuItemClick = function(menuItem)
    for _, m in ipairs(menuItems) do
      if m.title == menuItem.title then
        m.onClick()
        return true
      end
    end
    return false
  end
  self.popup = popup
  popup.onDismiss = function() self.popup = nil end
  popup.show()
end

function M:handleDislike(item)
  if not Extensions.Account.isLoggedIn() then tip("请登录后使用") return end
  local isDislike = not item.isDisliked
  self.model:dislikeComment(item.id, isDislike, function(success)
    if success then item.isDisliked = isDislike tip(isDislike and "踩成功" or "取消踩成功") end
  end)
end

function M:handleBlockUser(userId)
  self.confirmDialog = Helpers.MaterialDialog.confirm("确定拉黑该用户吗？", self.model:runIfAlive(function()
    self.model:post("https://api.zhihu.com/settings/blocked_users", "people_id=" .. userId, nil, function(success)
      if success then tip("已拉黑") end
    end)
  end), nil, "提示").dialog
end

function M:close()
  if self.bottomSheet and self.bottomSheet.isShowing() then
    self.bottomSheet.dismiss()
    return
  end
  if self.child then self.child:close() end
  if self.editor then self.editor.dismiss() end
  if self.popup then self.popup.dismiss() end
  if self.confirmDialog then self.confirmDialog.dismiss() end
  self.child, self.editor, self.popup, self.confirmDialog = nil, nil, nil, nil
  if self.model then
    self.model:destroy()
    self.model = nil
  end
  self.sheetViews = nil
  self.bottomSheet = nil
end

function M.show(options)
  options = options or {}

  local self = {
    contentId = tostring(options.contentId or ""),
    rootId = tostring(options.rootId or options.contentId or ""),
    contentType = options.contentType,
    parentContentType = options.parentContentType
  }

  setmetatable(self, { __index = M })

  self.model = CommentModel(self.contentId, self.contentType, self.parentContentType)
  self.currentOrder = self.model.orderBy

  self.sheetViews = {}
  local sheetView = loadlayout(Layouts.dialogs.comment_sheet, self.sheetViews)

  self:initListView()
  self:setupEvents()

  self.bottomSheet = BottomSheetDialog(activity)
  self.bottomSheet.contentView = sheetView

  -- 面板关闭时销毁 Model：destroy 沿类链上溯销毁 pageTool，飞行中的网络回调
  -- 才会被 runIfAlive 拦下，同时清空监听器与 Java 视图引用
  local decorView = activity.getWindow().getDecorView()
  self.bottomSheet.onDismiss = function()
    Helpers.Blur.blurOut(decorView)
    self:close()
    if options.onDismiss then options.onDismiss() end
  end

  Helpers.Blur.blurIn(decorView)
  self.bottomSheet.show()
  Helpers.BottomDialog.expandFullScreen(self.bottomSheet)

  return self
end

return M