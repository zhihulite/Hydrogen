-- pages/fragment/home/home_config.lua
-- 首页栏目、抽屉页面元数据与布局映射

local RecommendModel = require("models.feed.recommend_model")
local HotModel = require("models.feed.hot_model")
local FollowModel = require("models.feed.follow_model")

local homeTabs = {
  { name = "推荐", layout = "recommend", modelClass = RecommendModel, needLogin = false },
  { name = "热榜", layout = "hot", modelClass = HotModel, needLogin = false },
  { name = "关注", layout = "followed", modelClass = FollowModel, needLogin = true },
}

local drawerPages = {
  { name = "主页", type = "home", title = "主页", modelKey = "home", icon = "twotone_home", needLogin = false },
  { name = "收藏", type = "collections", modelKey = "collections", icon = "outline_bookmark_border", needLogin = true },
  { name = "日报", type = "daily", modelKey = "daily", icon = "twotone_book", needLogin = false },
  { name = "关注", type = "follow_content", title = "我的关注", modelKey = "follow_content", icon = "twotone_group", needLogin = true },
  { name = "通知", type = "notification", icon = "twotone_notifications", needLogin = true, isSpecial = true },
  { name = "更多", type = "more", icon = "twotone_more_vert", needLogin = false, isSpecial = true },
  { name = "本地", type = "offline", group = 2, icon = "twotone_folder", needLogin = false, isSpecial = true },
  { name = "历史", type = "history", group = 2, icon = "twotone_history", needLogin = false, isSpecial = true },
  { name = "设置", type = "settings", group = 2, icon = "twotone_settings", needLogin = false, isSpecial = true },
}

local function findDrawerPage(pageName)
  for _, item in ipairs(drawerPages) do
    if item.name == pageName then return item end
  end
  return nil
end

local LAYOUT_MAP = {
  home = Layouts.pages.home.page_home,
  collections = Layouts.pages.home.page_collections,
  daily = Layouts.pages.home.page_daily,
  follow_content = Layouts.pages.home.page_follow,
}

return {
  homeTabs = homeTabs,
  drawerPages = drawerPages,
  findDrawerPage = findDrawerPage,
  LAYOUT_MAP = LAYOUT_MAP,
}
