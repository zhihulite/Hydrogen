-- pages/fragment/feedback/feedback_fragment.lua
-- 反馈页面 Fragment

import "android.view.View"
import "androidx.core.view.ViewCompat"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local FeedbackFragment = Extensions.Class(BaseFragment, {"feedback"})

function FeedbackFragment:ctor()
  self.adapter = nil
  self.items = {}
end

function FeedbackFragment:onCreate(params)
  self:buildFeedbackData()
end

function FeedbackFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.feedback.main, self.views)
end

function FeedbackFragment:initViews()
  local views = self.views
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.bottom_bar },
  })
  Helpers.UI.setupToolbar(views.toolbar, { title = "反馈" })
  views.button.onClick = function() self:openGithubIssues() end
  self:initListView()
end

function FeedbackFragment:buildFeedbackData()
  self.items = {
    { header = true },
    {
      title = "为什么显示不全？",
      icon = "twotone_book",
      content = "知乎可能会限制未登录用户查看全文。请先登录，付费内容仍需通过官方渠道购买。",
    },
    {
      title = "软件有点卡怎么办？",
      icon = "twotone_settings",
      content = "可以在设置中开启简洁动画。加载图片较慢时，试试无图模式。",
    },
    {
      title = "为什么会出现重复推荐？",
      icon = "twotone_refresh",
      content = "刷新时可能再次收到看过的内容。可在设置中调整「推荐去重窗口」，设为 0 会关闭去重。",
    },
    {
      title = "为什么需要访问存储？",
      icon = "twotone_folder",
      content = "本地保存会使用设备存储空间。访问全部文件权限用于调试，正常浏览无需授权。",
    },
    {
      title = "为什么出现乱码？",
      icon = "twotone_message",
      content = "请先在知乎官方页面检查账号是否能正常登录。如果账号受到限制，请按平台提示处理。",
    },
    {
      title = "登录信息如何处理？",
      icon = "twotone_lock",
      content = "登录在知乎官方页面完成。应用使用登录状态访问账号内容，详情见关于页的隐私政策。",
    },
    {
      title = "内容版权归谁？",
      icon = "twotone_list_alt",
      content = "Hydrogen 是个人兴趣开发的第三方客户端。内容版权归知乎和原作者所有。",
    },
  }
end

function FeedbackFragment:initListView()
  local views = self.views
  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item) return item.header and 1 or 0 end,
    onCreateView = function(viewType)
      if viewType == 1 then
        return SimpleRecyclerAdapter.inflate(Layouts.pages.feedback.items.title_content)
      end
      return SimpleRecyclerAdapter.inflate(Layouts.pages.settings.items.item_card)
    end,
    onBind = function(views, item, position, holder, adapter)
      if item.header then return end
      views.title.text = item.title
      views.leading_icon.imageBitmap = Helpers.Static.materialIcon(item.icon)
      views.summary.text = item.content
      views.summary.visibility = item.expanded and View.VISIBLE or View.GONE
      views.arrow.visibility = View.VISIBLE
      views.arrow.imageBitmap = Helpers.Static.materialIcon(item.expanded and "twotone_expand_less" or "twotone_expand_more")
      ViewCompat.setStateDescription(views.card, item.expanded and "已展开" or "已收起")
      views.card.onClick = function()
        item.expanded = not item.expanded
        adapter.notifyItemChanged(position)
      end
    end,
  })
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
  views.recycler_view.adapter = self.adapter
end

function FeedbackFragment:openGithubIssues()
  Helpers.UI.openUrl("https://github.com/zhihulite/Hydrogen/issues")
end

function FeedbackFragment:onDestroy()
  if self.adapter then self.adapter = nil end
end

return FeedbackFragment
