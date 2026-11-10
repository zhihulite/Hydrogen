-- pages/fragment/search_result/search_result_fragment.lua
-- 搜索结果、分类筛选与保留搜索范围的再次编辑

import "android.view.View"

local SimpleListFragment = require("pages.fragment.base.simple_list_fragment")
local SearchResultModel = require("models.search.search_result_model")

local SearchResultFragment = Extensions.Class(SimpleListFragment, { "search_result" })
local FILTERS = {
  { key = "general", name = "综合" },
  { key = "answer", name = "回答" },
  { key = "article", name = "文章" },
  { key = "people", name = "用户" },
  { key = "topic", name = "话题" },
}

function SearchResultFragment:onCreate(params)
  self.keyword = params.keyword or ""
  self.searchType = params.scope or "general"
  self.extraId = params.extraId
  self.title = "搜索结果"
  self.model = SearchResultModel(self.keyword, self.searchType, self.extraId)
end

function SearchResultFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.search_result.main, self.views)
end

function SearchResultFragment:initViews()
  local views = self.views
  local function edit(keyword)
    Router.go(Routes.search, { keyword = keyword, scope = self.searchType, extraId = self.extraId })
  end
  views.query.text = self.keyword
  views.query_bar.onClick = function() edit(self.keyword) end
  views.clear_btn.onClick = function() edit("") end
  if self.searchType == "general" then
    for _, filter in ipairs(FILTERS) do
      local chip = Helpers.MaterialWidgets.Chip_Filter(activity)
      chip.text = filter.name
      chip.typeface = Fonts.medium
      chip.checkable = true
      chip.ensureMinTouchTargetSize = true
      views.filters.addView(chip)
      chip.checked = filter.key == self.model.filter
      chip.onClick = function()
        if self.model.filter == filter.key then return end
        self.model.filter = filter.key
        self.model:clear()
        self.model:ensureLoaded()
      end
    end
   else
    views.filter_scroll.visibility = View.GONE
  end
  SimpleListFragment.initViews(self)
end

return SearchResultFragment
