-- pages/fragment/home/home_toolbar.lua
-- 首页与抽屉页面的工具栏和收藏操作

import "android.view.Gravity"

local M = {}

function M:updateToolbarMenu(pageName)
  local toolbar = self.views.toolbar
  local isCollection = pageName == "收藏"
  local menuItems = {}
  if pageName == "主页" or isCollection then
    menuItems = {
      {
        id = isCollection and "add" or "scan",
        title = isCollection and "新建收藏夹" or "扫一扫",
        icon = Helpers.Static.materialDrawable(isCollection and "twotone_add" or "twotone_qr_code_scanner", 24),
        asAction = "always",
        click = function()
          if isCollection then self:showCreateCollectionSheet() else Router.go(Routes.scan) end
        end,
      },
      {
        id = isCollection and "search_collection" or "search",
        title = isCollection and "搜索收藏" or "搜索",
        icon = Helpers.Static.materialDrawable("twotone_search", 24),
        asAction = "always",
        click = function()
          if isCollection then self:searchInCollection() else Router.go(Routes.search) end
        end,
      },
    }
   else
    menuItems = {
      { id = "refresh", title = "刷新", click = function() self:_getCurrentModel():refresh() end },
      { id = "scan", title = "扫一扫", click = function() Router.go(Routes.scan) end },
      { id = "search", title = "搜索", click = function() Router.go(Routes.search) end },
    }
  end
  if pageName ~= "主页" then
    table.insert(menuItems, { id = "feedback", title = "反馈", click = function() Router.go(Routes.feedback) end })
    table.insert(menuItems, { id = "about", title = "关于", click = function() Router.go(Routes.about) end })
  end
  Helpers.UI.setupToolbar(toolbar, {
    menu = menuItems,
    navIcon = Helpers.Static.materialDrawable("twotone_menu", 24),
    navCallback = function() self.views.drawer.openDrawer(Gravity.START) end,
  })
  toolbar.titleCentered = false
end

function M:searchInCollection()
  if not Extensions.Account.isLoggedIn() then
    tip("请登录后使用本功能")
    return
  end

  local views = {}
  Helpers.MaterialDialog.show({
    title = "搜索收藏",
    view = loadlayout(Layouts.common.search_input, views),
    onPositive = function()
      local keyword = views.edit and views.edit.text
      if keyword == "" then
        tip("请输入关键词")
        return false
      end
      Router.go(Routes.search_result, { keyword = keyword, scope = "collection" })
    end,
    negativeText = "取消",
  })
end

function M:showCreateCollectionSheet()
  local CollectionEditSheet = require("components.dialog.collection_edit_sheet")
  CollectionEditSheet.show({
    name = "",
    description = "",
    isPublic = true,
    isDefault = false,
    onSuccess = self:runIfAlive(function(collectionId, name)
      tip("创建成功：" .. name)
      -- 刷新收藏夹列表
      if self.pageModels.collections then
        self.pageModels.collections:refresh()
      end
    end),
    onError = self:runIfAlive(function(err)
      tip("创建失败：" .. err)
    end),
  })
end

return M
