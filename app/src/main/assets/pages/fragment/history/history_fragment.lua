-- pages/fragment/history/history_fragment.lua
-- 历史记录 Fragment

import "android.view.View"
import "com.google.android.material.shape.ShapeAppearanceModel"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local HistoryFragment = Extensions.Class(BaseFragment)

local tabConfig = {
  { id = "all", display = "全部" },
  { id = "answer", display = "回答" },
  { id = "article", display = "文章" },
  { id = "pin", display = "想法" },
  { id = "question", display = "问题" },
  { id = "people", display = "用户" },
  { id = "zvideo", display = "视频" },
}

local typeMap = {}
for _, v in ipairs(tabConfig) do
  typeMap[v.id] = v.display
end

function HistoryFragment:ctor()
  self.items = {}
  self.currentTab = "all"
  self.tabs = nil
end

function HistoryFragment:onCreate(params) end

function HistoryFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.history.main, self.views)
end

function HistoryFragment:initViews()
  local views = self.views
  views.toolbar.minimumHeight = dp2px(64)

  self:setupEdgeToEdge({
    top = views.main_container,
    bottom = views.recycler_view
  })

  Helpers.UI.setupToolbar(views.toolbar, {
    title = "历史记录",
    menu = {
      { id = "search", title = "搜索", asAction = "always", icon = Helpers.Static.materialDrawable("twotone_search", 24),
        click = function() self:showSearchDialog() end },
      { id = "clear", title = "清空",
        click = function() self:clearAll() end },
    }
  })

  Helpers.UI.setupSwipeRefresh(views.swipe_refresh, function()
    self:loadData()
  end)

  self:initTabs()
  self:initListView()
  self:loadData()
end

function HistoryFragment:initTabs()
  self.tabs = {}
  for index, config in ipairs(tabConfig) do
    local chip = loadlayout({
      Helpers.MaterialWidgets.Chip_Filter,
      layout_width = "wrap",
      layout_height = "wrap",
      text = config.display,
      checkable = true,
      textSize = AppTextStyle.labelLarge.size,
    }, {})
    chip.checked = self.currentTab == config.id
    self.tabs[index] = chip
    chip.onClick = function()
      for i, tab in ipairs(self.tabs) do tab.checked = i == index end
      if self.currentTab == config.id then return end
      self.currentTab = config.id
      self:loadData()
    end
    self.views.tab_layout.addView(chip)
    local params = chip.layoutParams
    params.marginEnd = AppSpacing.md
    chip.layoutParams = params
  end
  self.views.tab_layout.setPaddingRelative(AppSpacing.lg, 0, AppSpacing.lg, 0)
end

function HistoryFragment:loadData()
  local data = (self.currentTab == "all")
  and HistoryService.getAll()
  or HistoryService.filterByType(self.currentTab)

  self.views.section_title.text = "最近浏览"
  self:setItems(data)

  self.views.swipe_refresh.refreshing = false
end

function HistoryFragment:setItems(data)
  table.clear(self.items)
  for _, item in ipairs(data) do
    table.insert(self.items, {
      id = item.id,
      type = item.type,
      typeName = typeMap[item.type] or "内容",
      title = item.title,
      preview = item.preview,
    })
  end

  self.adapter.notifyDataSetChanged()
  self:updateEmptyState()
end

function HistoryFragment:updateEmptyState()
  local isEmpty = #self.items == 0
  self.views.section_title.visibility = isEmpty and View.GONE or View.VISIBLE
  self.state = self.state or PageState.new(self.views)
  if isEmpty then
    local title, subtitle = "暂无历史记录", "浏览过的内容会显示在这里"
    -- 全部 tab 空是真的没有历史；具体分类空只是过滤结果，提示仍可切回全部
    if self.currentTab ~= "all" then
      title, subtitle = "该分类暂无记录", "其他分类可能仍有内容，切到「全部」查看"
    end
    self.state:showEmpty(title, subtitle)
   else
    self.state:showContent()
  end
end

function HistoryFragment:initListView()
  local views = self.views
  if not views.recycler_view then return end

  local shapes = {}
  local function rowShape(first, last)
    local key = (first and 1 or 0) + (last and 2 or 0)
    if not shapes[key] then
      local top, bottom = dp2px(first and 28 or 8), dp2px(last and 28 or 8)
      shapes[key] = ShapeAppearanceModel.builder()
      .setTopLeftCornerSize(top).setTopRightCornerSize(top)
      .setBottomLeftCornerSize(bottom).setBottomRightCornerSize(bottom).build()
    end
    return shapes[key]
  end

  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    onCreateView = function()
      return SimpleRecyclerAdapter.inflate(Layouts.cards.history)
    end,
    onBind = function(views, item, position)
      views.card.shapeAppearanceModel = rowShape(position == 0, position == #self.items - 1)
      views.type_text.text = item.typeName or "内容"
      views.title.text = htmlToText(item.title)
      local hasPreview = item.preview and item.preview ~= ""
      views.preview.visibility = hasPreview and View.VISIBLE or View.GONE
      views.preview.text = hasPreview and (" · " .. item.preview) or ""
      views.card.onClick = function()
        self:onItemClick(item, position)
      end
      views.card.onLongClick = function()
        self:showDeleteConfirm(item)
        return true
      end
    end,
  })

  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
  views.recycler_view.adapter = self.adapter
end

function HistoryFragment:onItemClick(item, position)
  Helpers.ZhihuParser.go(item.type, { id = item.id })
end

function HistoryFragment:showDeleteConfirm(item)
  self.dialog = Helpers.BottomDialog.delete("删除该历史记录？该操作不可撤消！", self:runIfAlive(function()
    HistoryService.remove(item.id, item.type)
    self:loadData()
    tip("已删除")
  end))
end

function HistoryFragment:showSearchDialog()
  local views = {}
  self.dialog = Helpers.MaterialDialog.show({
    title = "搜索历史记录",
    view = loadlayout(Layouts.common.search_input, views),
    positiveText = "搜索",
    onPositive = self:runIfAlive(function()
      local keyword = views.edit.text
      if keyword ~= "" then
        local results = HistoryService.search(keyword)
        self.views.section_title.text = "搜索结果"
        self:setItems(results)
        if #results > 0 then
          tip(string.format("找到 %d 条结果", #results))
       else
          self.views.empty_title.text = "未找到\"" .. keyword .. "\""
          self.views.empty_subtitle.text = "换个关键词，或清空搜索框后搜索"
        end
     else
        self:loadData()
      end
    end),
    negativeText = "取消",
  }).dialog
end

function HistoryFragment:clearAll()
  self.dialog = Helpers.BottomDialog.confirm("确定清空所有历史记录吗？此操作不可撤销！", self:runIfAlive(function()
    HistoryService.clearAll()
    self:loadData()
    tip("已清空")
  end))
end

function HistoryFragment:onDestroy()
  if self.dialog then self.dialog.dismiss() end
  self.dialog = nil
  self.adapter = nil
  self.items = nil
  self.tabs = nil
end

return HistoryFragment
