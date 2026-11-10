-- pages/fragment/search/search_fragment.lua
-- 搜索输入、热词、历史记录与联想建议

import "androidx.appcompat.widget.SearchView"
import "androidx.core.view.ViewCompat"
import "android.view.View"
import "androidx.recyclerview.widget.RecyclerView"
import "android.content.Context"
import "com.google.android.material.shape.ShapeAppearanceModel"

local InputMethodManager = luajava.bindClass("android.view.inputmethod.InputMethodManager")
local androidxR = luajava.bindClass("androidx.appcompat.R")
local GridLayoutManager = luajava.bindClass("androidx.recyclerview.widget.GridLayoutManager")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local BaseFragment = require("pages.base.base_fragment")
local SearchModel = require("models.search.search_model")
local SearchHistoryService = require("services.cache.search")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")

local SearchFragment = Extensions.Class(BaseFragment, {"search"})

function SearchFragment:onCreate(params)
  self.keyword = params.keyword or ""
  self.editing = true
  self.scopeType = params.scope
  self.extraId = params.extraId
  self.model = SearchModel()
  self.suggestSeq = 0
  self.suggestItems = {}
end

function SearchFragment:onResume()
  self:loadHistory()
end

function SearchFragment:onDestroy()
  if self.model then
    self.model:destroy()
    self.model = nil
  end
  self.suggestAdapter = nil
  self.searchView = nil
end

function SearchFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.search.main, self.views)
end

function SearchFragment:initViews()
  local views = self.views
  self.searchView = views.search_view
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.main_container },
  })
  Helpers.UI.setupToolbar(views.toolbar, { title = "搜索" })
  ViewCompat.setAccessibilityHeading(views.hot_title, true)
  ViewCompat.setAccessibilityHeading(views.history_title, true)

  views.suggest_list.layoutManager = SafeLinearLayoutManager(activity, RecyclerView.VERTICAL, false)
  self.suggestAdapter = self:createAdapter(self.suggestItems, false)
  views.suggest_list.adapter = self.suggestAdapter
  views.submit_btn.onClick = function() self:performSearch(self.keyword) end
  self:setupSearchView()
  self:setupClearHistoryButton()

  if Extensions.Config.getBool(Constants.SharedDataKeys.CLOSE_HOT_SEARCH) then
    views.hot_section.visibility = View.GONE
   else
    views.hot_grid.layoutManager = GridLayoutManager(activity, 2)
    local items = self.model:getHotItems()
    local adapter = self:createAdapter(items, true)
    views.hot_grid.adapter = adapter
    local function refresh()
      views.refresh_btn.enabled = false
      views.hot_status.text = "正在加载热门搜索…"
      views.hot_status.visibility = #items == 0 and View.VISIBLE or View.GONE
      self.model:loadHotSearch(self:runIfAlive(function(success)
        views.refresh_btn.enabled = true
        views.hot_status.visibility = #items == 0 and View.VISIBLE or View.GONE
        views.hot_status.text = success and "暂无热门搜索" or "加载失败，请点刷新重试"
        if success then
          adapter.notifyDataSetChanged()
         elseif #items > 0 then
          tip("热门搜索刷新失败")
        end
      end))
    end
    views.refresh_btn.onClick = refresh
    refresh()
  end
end

function SearchFragment:setupSearchView()
  local colors = AppTheme.colors
  local search = self.searchView
  local plate = search.findViewById(androidxR.id.search_plate)
  if plate then plate.backgroundColor = 0 end
  local icon = search.findViewById(androidxR.id.search_mag_icon)
  if icon then
    icon.colorFilter = colors.primary
    icon.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
  end

  local close = search.findViewById(androidxR.id.search_close_btn)
  if close then
    close.contentDescription = "清空搜索内容"
    close.colorFilter = colors.primary
    close.imageBitmap = Helpers.Static.materialIcon("twotone_close")
    local size = dp2px(48)
    local params = close.layoutParams
    params.width = size
    params.height = size
    close.layoutParams = params
    local padding = dp2px(12)
    close.setPadding(padding, padding, padding, padding)
  end

  search.setOnQueryTextListener(luajava.createProxy(SearchView.OnQueryTextListener, {
    onQueryTextSubmit = function(query)
      local text = tostring(query):match("^%s*(.-)%s*$")
      if text ~= "" then self:performSearch(text) end
      return true
    end,
    onQueryTextChange = function(newText)
      self:updateSuggestions(tostring(newText):match("^%s*(.-)%s*$"))
      return false
    end,
  }))

  local input = search.findViewById(androidxR.id.search_src_text)
  input.textColor = colors.onSurface
  input.hintTextColor = colors.onSurfaceVariant
  input.textSize = AppTextStyle.bodyLarge.size
  input.typeface = AppTextStyle.bodyLarge.font
  if self.scopeType == "people" then
    search.queryHint = "搜索用户创作内容"
   elseif self.scopeType == "collection" then
    search.queryHint = "搜索收藏夹"
  end
  if not self.editing then
    search.clearFocus()
    return
  end
  if self.keyword ~= "" then search.setQuery(self.keyword, false) end
  input.requestFocus()
  self:later(100, function()
    if input.hasFocus() then
      local imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE)
      imm.showSoftInput(input, InputMethodManager.SHOW_IMPLICIT)
    end
  end)
end

-- 清空输入也推进序号，同时使排队中和已发出的请求失效。
function SearchFragment:updateSuggestions(text)
  self.suggestSeq = self.suggestSeq + 1
  local seq = self.suggestSeq
  self.keyword = text
  local views = self.views
  views.scroll.scrollTo(0, 0)
  views.main_content.visibility = text == "" and View.VISIBLE or View.GONE
  views.suggest_content.visibility = text == "" and View.GONE or View.VISIBLE
  if #self.suggestItems > 0 then
    table.clear(self.suggestItems)
    self.suggestAdapter.notifyDataSetChanged()
  end
  if text == "" then return end

  views.submit_btn.text = "搜索「" .. text .. "」"
  views.suggest_status.text = "正在查找建议…"
  views.suggest_status.visibility = View.VISIBLE
  self:later(250, function()
    if seq ~= self.suggestSeq then return end
    self.model:loadSuggest(text, self:runIfAlive(function(success, items)
      if seq ~= self.suggestSeq then return end
      if success and #items > 0 then
        table.move(items, 1, #items, 1, self.suggestItems)
        self.suggestAdapter.notifyDataSetChanged()
        views.suggest_status.visibility = View.GONE
       else
        views.suggest_status.text = success and "没有相关建议，可直接搜索" or "建议加载失败，可直接搜索"
      end
    end))
  end)
end

function SearchFragment:performSearch(query)
  if query == "" then return end
  SearchHistoryService.add(query)
  self.searchView.clearFocus()
  self.searchView.setQuery("", false)
  self:loadHistory()
  Router.go(Routes.search_result, { keyword = query, scope = self.scopeType, extraId = self.extraId })
end

local function rowShape(first, last)
  local shape = ShapeAppearanceModel.builder()
  local top = dp2px(first and 28 or 8)
  local bottom = dp2px(last and 28 or 8)
  shape.setTopLeftCornerSize(top)
  shape.setTopRightCornerSize(top)
  shape.setBottomLeftCornerSize(bottom)
  shape.setBottomRightCornerSize(bottom)
  return shape.build()
end

function SearchFragment:createAdapter(items, isHot)
  local layout = isHot and Layouts.cards.search_hot or Layouts.cards.search_suggestion
  return SimpleRecyclerAdapter.new({
    items = items,
    onCreateView = function()
      return SimpleRecyclerAdapter.inflate(layout)
    end,
    onBind = function(views, item, position)
      if isHot then
        views.rank.text = tostring(position + 1)
        views.rank.textColor = position < 3 and AppTheme.colors.primary or AppTheme.colors.onSurfaceVariant
       else
        views.card.shapeAppearanceModel = rowShape(position == 0, position == #items - 1)
      end
      views.text.text = item
      views.card.onClick = function() self:performSearch(item) end
    end,
  })
end

function SearchFragment:setupClearHistoryButton()
  self.views.clear_btn.onClick = function()
    local BottomDialog = require("helpers.bottom_dialog")
    BottomDialog.confirm("确定清空所有搜索历史吗？", self:runIfAlive(function()
      SearchHistoryService.clearAll()
      self:loadHistory()
    end))
  end
end

function SearchFragment:loadHistory()
  local chipGroup = self.views.chip_group
  local history = SearchHistoryService.getAll()
  -- 历史为空时保留区域并显示空态提示，不隐藏整块
  self.views.history_section.visibility = View.VISIBLE
  chipGroup.removeAllViews()
  if #history == 0 then
    local emptyView = loadlayout(Helpers.Layout.text(nil, AppTextStyle.bodySmall, "暂无搜索历史", {
      layout_width = "match_parent",
      textColor = AppTheme.colors.onSurfaceVariant,
    }))
    chipGroup.addView(emptyView)
    return
  end
  local count = self.historyExpanded and #history or math.min(6, #history)
  for i = 1, count do
    chipGroup.addView(self:createChip(history[i].value, history[i].id))
  end
  if #history > 6 then
    local toggle = Helpers.MaterialWidgets.Chip_Suggestion(activity)
    toggle.text = self.historyExpanded and "收起" or "展开全部"
    toggle.checkable = false
    toggle.onClick = function()
      self.historyExpanded = not self.historyExpanded
      self:loadHistory()
    end
    chipGroup.addView(toggle)
  end
end

function SearchFragment:createChip(text, id)
  local chip = Helpers.MaterialWidgets.Chip_Input(activity)
  chip.text = text
  chip.typeface = Fonts.regular
  chip.checkable = false
  chip.closeIconVisible = true
  chip.closeIconContentDescription = "删除搜索记录：" .. text
  chip.ensureMinTouchTargetSize = true
  chip.onClick = function() self:performSearch(text) end
  chip.setOnCloseIconClickListener(luajava.createProxy(View.OnClickListener, {
    onClick = function()
      SearchHistoryService.remove(id)
      self:loadHistory()
    end,
  }))
  return chip
end

return SearchFragment
