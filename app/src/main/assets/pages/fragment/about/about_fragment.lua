-- pages/fragment/about/about_fragment.lua
-- 关于页面 Fragment

import "android.view.View"
import "android.content.Intent"
import "android.net.Uri"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local AboutFragment = Extensions.Class(BaseFragment)

local developers = {
  { name = "没想到一个名字", qq = 1906327347, message = "维护者之一" },
  { name = "dingyi", qq = 2187778735, message = "软件初期奠定" },
  { name = "ZL", qq = 3543515846, message = "引诱苦手" },
  { name = "orz12", avatar = "https://avatars.githubusercontent.com/u/17450420?v=4", message = "布局优化", url = "https://gitee.com/orz12" },
  { name = "0xdeadc0de", message = "提交PR 修复BUG", avatar = "https://avatars.githubusercontent.com/u/26507452?v=4", url = "https://github.com/1582421598" },
  { name = "NullCola", message = "绘制矢量图标", avatar = "https://cdn5.telesco.pe/file/dIqKSocvTeoZyC6H62pJklUCeE-CdACKaKdoOnYAh4NEqsN8j3eGPjfIapUf4g12wPfuR436kvf4FpgUd7RWb98pXDO-sIEVo3vjGSn1HpicBdLghGPA8Cojhq4kQ7MfAtYLB1DtNsGygXP2uiAUkY5tMhpK6oTLYM4MhBlQqs0LfuZf3mlShf1Gc4gPCk1AcZ9AOZMVqq9UXy_lObNlfvjvWg32L5Oe5SXOd89xdeoIYZh6CIF3WxWX63AZoybG-Uw3UclcmYNit1FDyc3GHIWVFvlY3Fx8qiFUDH18GIW-6dTDDhPlVhMBRUcjDD-U7Qrlw3FT-H2aSjsouzfhBA.jpg", url = "https://t.me/NullCola" },
}

local agreements = Constants.Agreements

local moreItems = {
  { title = "项目主页", summary = "GitHub", icon = "twotone_open_in_new", route = "https://github.com/zhihulite/Hydrogen" },
  { title = "更新日志", icon = "twotone_history", route = "https://zhihulite.github.io/update.html" },
  { title = "开源许可", icon = "twotone_list_alt", route = "open_source" },
  { title = "反馈", icon = "twotone_message", route = "feedback" },
}

function AboutFragment:ctor()
  self.adapter = nil
  self.items = {}
end

function AboutFragment:onCreate(params)
  self:buildAboutData()
end

function AboutFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.about.main, self.views)
end

function AboutFragment:initViews()
  local views = self.views

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.recycler_view },
  })

  Helpers.UI.setupToolbar(views.toolbar, {
    title = "关于"
  })

  self:initListView()
end

function AboutFragment:buildAboutData()
  self.items = {}

  table.insert(self.items, { type = "header" })
  for _, item in ipairs(moreItems) do
    table.insert(self.items, {
      type = "item",
      title = item.title,
      summary = item.summary,
      route = item.route,
      icon = item.icon,
    })
  end

  if #agreements > 0 then
    table.insert(self.items, { type = "title", title = "协议" })
    for _, agreement in ipairs(agreements) do
      table.insert(self.items, {
        type = "item",
        title = agreement.title,
        route = "agreement",
        data = agreement,
        icon = agreement.title == "隐私政策" and "twotone_lock" or "twotone_book",
      })
    end
  end

  table.insert(self.items, { type = "title", title = "开发信息" })

  for _, dev in ipairs(developers) do
    local route = dev.qq and ("qq://" .. dev.qq) or dev.url
    table.insert(self.items, {
      type = "developer",
      title = "@" .. dev.name,
      summary = dev.message,
      avatar = dev.avatar or self:getQQAvatarUrl(dev.qq),
      route = route,
    })
  end
end

function AboutFragment:getQQAvatarUrl(qq, size)
  if qq then
    size = size or 640
    return string.format("http://q.qlogo.cn/headimg_dl?spec=%d&img_type=jpg&dst_uin=%s", size, qq)
  end
  return nil
end

function AboutFragment:initListView()
  local views = self.views

  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item)
      if item.type == "header" then return 0
       elseif item.type == "title" then return 1
       elseif item.type == "developer" then return 2
       else return 3
      end
    end,
    onCreateView = function(viewType)
      if viewType == 0 then return SimpleRecyclerAdapter.inflate(Layouts.pages.about.items.header)
       elseif viewType == 1 then return SimpleRecyclerAdapter.inflate(Layouts.pages.about.items.title)
       elseif viewType == 2 then return SimpleRecyclerAdapter.inflate(Layouts.pages.about.items.developer)
       else return SimpleRecyclerAdapter.inflate(Layouts.pages.about.items.item)
      end
    end,
    onBind = function(views, item, position, holder)
      if item.type == "header" then
        views.version.onClick = function() AppInfo.showUpdateDialog(true) end
        return
      end
      views.title.text = item.title
      if item.type == "title" then return end
      views.summary.text = item.summary or ""
      views.summary.visibility = item.summary and View.VISIBLE or View.GONE
      if item.type == "item" then
        views.leading_icon.imageBitmap = Helpers.Static.materialIcon(item.icon)
        views.arrow.visibility = View.VISIBLE
       elseif item.avatar then
        Helpers.Image.load(views.avatar, item.avatar, { circle = true })
      end
      views.card.onClick = function() self:onItemClick(item) end
    end
  })

  views.recycler_view.adapter = self.adapter
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
end

function AboutFragment:onItemClick(item)
  if not item.route then return end

  if item.route == "agreement" then
    self:showAgreement(item.data)
   elseif item.route == "open_source" then
    Router.go(Routes.open_source)
   elseif item.route == "feedback" then
    Router.go(Routes.feedback)
   elseif item.route:find("^qq://") then
    -- 打开 QQ 对应对话
    local qq = item.route:gsub("qq://", "")
    self:openQQChat(qq)
   elseif item.route:find("^http") then
    Helpers.UI.openUrl(item.route)
   else
    Router.go(item.route)
  end
end

function AboutFragment:openQQChat(qq)
  local url = string.format("mqqapi://card/show_pslcard?src_type=internal&version=1&uin=%s&card_type=person&source=sharecard", qq)
  local intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
  local ok, err = pcall(function()
    activity.startActivity(intent)
  end)
  if not ok then
    -- 没装 QQ 就打开网页版
    Helpers.UI.openUrl(string.format("https://wpa.qq.com/msgrd?v=3&uin=%s&site=qq&menu=yes", qq))
  end
end

function AboutFragment:showAgreement(agreement)
  local path = ROOT .. "/agreements/" .. agreement.name .. ".html"
  if Extensions.File.exists(path) then
    local content = Extensions.File.read(path)
    self:showHtmlDialog(agreement.title, content)
   else
    tip("协议文件不存在")
  end
end

function AboutFragment:showHtmlDialog(title, content)
  local views = {}
  Helpers.MaterialDialog.show({
    title = title,
    view = loadlayout(Layouts.dialogs.html_dialog, views),
    positiveText = "关闭",
  })
  views.content.text = fromHtml(content)
end

function AboutFragment:onDestroy()
  if self.adapter then
    self.adapter = nil
  end
end

return AboutFragment
