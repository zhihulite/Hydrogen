-- pages/fragment/people_more/people_more_fragment.lua
-- 主页更多内容与细分内容列表

local BaseFragment = require("pages.base.base_fragment")
local PeopleMoreModel = require("models.user.people_more_model")

local PeopleMoreFragment = Extensions.Class(BaseFragment, { "people_more" })

function PeopleMoreFragment:onCreate(params)
  self.userId = tostring(params.id)
  local title = params.title or "更多内容"
  self.model = PeopleMoreModel(self.userId, title)
  if title == "更多内容" or title:find("收藏") then
    self.defaultTab = "created"
   elseif title:find("专栏") then
    self.defaultTab = "column"
   elseif title:find("视频合集") and not title:find("详情") then
    self.defaultTab = "videos"
  end
  self.title = self.defaultTab and "更多内容" or title
  self.showFollowed = title:find("关注") and title:find("收藏") and true or false
  self.model.showFollowed = self.showFollowed
end

function PeopleMoreFragment:initLayout()
  local layout = self.defaultTab and Layouts.pages.people_more.collections or Layouts.pages.people_more.main
  self.root_view = loadlayout(layout, self.views)
end

function PeopleMoreFragment:initViews()
  local views = self.views
  local menu = { { title = "刷新", click = function() self.model:refresh() end } }
  if self.defaultTab then
    table.insert(menu, {
      title = self.showFollowed and "创建的收藏夹" or "关注的收藏夹",
      click = function(item)
        self.showFollowed = not self.showFollowed
        self.model.showFollowed = self.showFollowed
        item.title = self.showFollowed and "创建的收藏夹" or "关注的收藏夹"
        self.model:clear("created")
        local tab = views.tab_layout.getTabAt(0)
        tab.text = self.showFollowed and "关注的收藏夹" or "收藏夹"
        tab.select()
        self.model:ensureLoaded("created")
      end,
    })
    self.model:setupTabs(views.view_pager, views.tab_layout, self.defaultTab)
   else
    self.model:setupSingle(views.recycler_view, views.swipe_refresh)
  end
  Helpers.UI.setupToolbar(views.toolbar, { title = self.title, menu = menu })
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = self:collectModelBottomViews(self.model),
  })
  self.model:ensureLoaded(self.defaultTab)
end

function PeopleMoreFragment:onDestroy()
  if self.model then
    self.model:destroy()
    self.model = nil
  end
end

return PeopleMoreFragment
