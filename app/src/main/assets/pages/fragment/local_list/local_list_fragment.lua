-- pages/fragment/local_list/local_list_fragment.lua
-- 本地网页保存内容列表页面（专门用于 answer）

import "java.io.File"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local RecyclerViewHelper = require("components.views.recycler_view_helper")
local BottomDialog = require("helpers.bottom_dialog")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local LocalListFragment = Extensions.Class(BaseFragment, {"local_list"})

function LocalListFragment:ctor()
  self.items = {}
  self.allItems = {}
  self.downloadDir = Extensions.File.getAppDir("Download")
end

function LocalListFragment:onCreate(params) end

function LocalListFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.local_list.main, self.views)
end

function LocalListFragment:initViews()
  local views = self.views
  views.toolbar.minimumHeight = dp2px(64)
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.recycler_view },
  })

  Helpers.UI.setupToolbar(views.toolbar, {
    title = "本地内容",
    menu = {
      { id = "search", title = "搜索", asAction = "always", icon = Helpers.Static.materialDrawable("twotone_search", 24), click = function() self:showSearchDialog() end },
      { id = "clear", title = "清空", click = function() self:clearAll() end },
    }
  })

  Helpers.UI.setupSwipeRefresh(views.swipe_refresh, function() self:loadData() end)
  self:initListView()
  self:loadData()
end

function LocalListFragment:loadData()
  self.keyword = nil
  local items = self:scanTitles()
  table.sort(items, function(a,b) return a.timestamp > b.timestamp end)
  table.clear(self.allItems)
  for _, item in ipairs(items) do table.insert(self.allItems, item) end
  table.clear(self.items)
  for _, item in ipairs(items) do table.insert(self.items, item) end
  self.adapter.notifyDataSetChanged()
  self.views.swipe_refresh.refreshing = false
  self:updateEmptyState()
end

function LocalListFragment:scanTitles()
  local results = {}
  local dir = File(self.downloadDir)
  if not dir.exists() then return results end
  local titleDirs = luajava.astable(dir.listFiles() or {})
  for _, titleDir in ipairs(titleDirs) do
    if titleDir.isDirectory() then
      local titleName = titleDir.name
      local titlePath = tostring(titleDir)
      local authors = {}
      local authorDirs = luajava.astable(titleDir.listFiles() or {})
      for _, authorDir in ipairs(authorDirs) do
        if authorDir.isDirectory() then
          local htmlPath = tostring(authorDir) .. "/html.html"
          if Extensions.File.exists(htmlPath) then
            table.insert(authors, {
              name = authorDir.name,
              path = tostring(authorDir),
              timestamp = authorDir.lastModified(),
            })
          end
        end
      end
      if #authors > 0 then
        table.insert(results, {
          title = titleName,
          path = titlePath,
          timestamp = titleDir.lastModified(),
          authors = authors,
        })
      end
    end
  end
  return results
end

function LocalListFragment:deleteTitle(titleItem)
  if Extensions.File.exists(titleItem.path) then
    Extensions.File.delete(titleItem.path)
    self:loadData()
  end
end

function LocalListFragment:search(keyword)
  local results = {}
  keyword = keyword:lower()
  -- 全量列表独立于展示列表：搜索结果会替换 self.items，收窄后的列表不能作为下一次搜索的来源
  for _, item in ipairs(self.allItems) do
    if item.title:lower():find(keyword, 1, true) then
      table.insert(results, item)
    end
  end
  return results
end

function LocalListFragment:initListView()
  local views = self.views
  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    onCreateView = function() return SimpleRecyclerAdapter.inflate(Layouts.cards.local_list) end,
    onBind = function(views, item, position)
      views.title.text = htmlToText(item.title)
      local byline = #item.authors == 1 and item.authors[1].name or string.format("%d 篇回答", #item.authors)
      views.time.text = byline .. " · " .. os.date("%Y-%m-%d %H:%M", math.floor(item.timestamp / 1000)) .. " 保存"
      views.card.onClick = function() self:showAuthorsDialog(item) end
      views.card.onLongClick = function() self:confirmDeleteTitle(item) return true end
    end,
  })
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
  self.header = {}
  local helper = RecyclerViewHelper.new(self.adapter)
  helper:addHeader(loadlayout(Layouts.pages.local_list.header, self.header))
  views.recycler_view.adapter = helper:getAdapter()
end

function LocalListFragment:showAuthorsDialog(titleItem)
  local authors = titleItem.authors
  if not authors or #authors == 0 then tip("该标题下暂无有效内容") return end
  local options = {}
  for _, a in ipairs(authors) do table.insert(options, { title = a.name, path = a.path }) end
  local dialog
  dialog = BottomDialog.select(options,
  self:runIfAlive(function(idx, author)
    Router.go(Routes.local_content, { savePath = author.path, title = titleItem.title, author = author.title })
  end),
  titleItem.title,
  self:runIfAlive(function(idx, author, view)
    self.dialog = Helpers.MaterialDialog.delete(
      string.format("确定删除「%s」中的作者「%s」吗？", titleItem.title, author.title),
      self:runIfAlive(function()
        if Extensions.File.exists(author.path) then Extensions.File.delete(author.path) end
        -- 从内存中移除该作者
        for i, a in ipairs(titleItem.authors) do
          if a.path == author.path then table.remove(titleItem.authors, i) break end
        end
        if #titleItem.authors == 0 then
          dialog.dismiss()
          for i, item in ipairs(self.items) do
            if item.path == titleItem.path then table.remove(self.items, i); break end
          end
          for i, item in ipairs(self.allItems) do
            if item.path == titleItem.path then table.remove(self.allItems, i) break end
          end
          self.adapter.notifyDataSetChanged()
       else
          -- 更新对话框内容
          local newOptions = {}
          for _, a in ipairs(titleItem.authors) do table.insert(newOptions, { title = a.name, path = a.path }) end
          dialog.updateItems(newOptions)
          -- 更新外层列表的计数
          for i, item in ipairs(self.items) do
            if item.path == titleItem.path then
              self.adapter.notifyItemChanged(i - 1)
              break
            end
          end
        end
        self:updateEmptyState()
      end)
    ).dialog
    return true
  end))
  self.authorsDialog = dialog
end

function LocalListFragment:confirmDeleteTitle(titleItem)
  self.dialog = Helpers.BottomDialog.delete(string.format("确定删除整个「%s」吗？", titleItem.title), self:runIfAlive(function()
    self:deleteTitle(titleItem)
  end))
end

function LocalListFragment:updateEmptyState()
  local count = 0
  for _, item in ipairs(self.allItems) do count = count + #item.authors end
  self.header.summary.text = string.format("%d 篇内容 · 离线时也能阅读", count)
  self.header.section_title.text = self.keyword and "搜索结果" or "最近保存"
  self.state = self.state or PageState.new(self.views)
  if #self.items == 0 then
    if self.keyword then
      self.state:showEmpty("未找到「" .. self.keyword .. "」", "换个关键词，或清空搜索框后搜索")
     else
      self.state:showEmpty("暂无本地内容", "在回答页面点击保存即可离线阅读")
    end
   else
    self.state:showContent()
  end
end

function LocalListFragment:showSearchDialog()
  local dv = {}
  self.dialog = Helpers.MaterialDialog.show({
    title = "搜索本地内容",
    view = loadlayout(Layouts.common.search_input, dv),
    positiveText = "搜索",
    onPositive = self:runIfAlive(function()
      local kw = dv.edit and dv.edit.text
      if kw and kw ~= "" then
        self.keyword = kw
        local results = self:search(kw)
        table.clear(self.items)
        for _, item in ipairs(results) do table.insert(self.items, item) end
        self.adapter.notifyDataSetChanged()
        self:updateEmptyState()
        if #results > 0 then
          tip(string.format("找到 %d 条结果", #results))
        end
     else
        self:loadData()
      end
    end),
    negativeText = "取消",
  }).dialog
end

function LocalListFragment:clearAll()
  self.dialog = Helpers.MaterialDialog.confirm("确定清空所有本地内容吗？", self:runIfAlive(function()
    Extensions.File.delete(self.downloadDir)
    Extensions.File.mkdir(self.downloadDir)
    self:loadData()
    tip("已清空")
  end), nil, "清空").dialog
end

function LocalListFragment:onDestroy()
  if self.dialog then self.dialog.dismiss() end
  if self.authorsDialog then self.authorsDialog.dismiss() end
  self.dialog, self.authorsDialog, self.header = nil, nil, nil
  self.adapter = nil
  self.items = nil
  self.allItems = nil
end

return LocalListFragment