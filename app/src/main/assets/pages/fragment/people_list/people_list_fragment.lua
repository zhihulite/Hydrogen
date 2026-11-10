-- pages/fragment/people_list/people_list_fragment.lua
-- 用户关系与当前账号的屏蔽列表筛选

import "android.view.View"

local SimpleListFragment = require("pages.fragment.base.simple_list_fragment")
local PeopleListModel = require("models.user.people_list_model")

local TYPES = {
  { key = "followers", name = "粉丝", title = "粉丝列表" },
  { key = "followees", name = "关注", title = "关注列表" },
  { key = "block_all", name = "屏蔽用户", title = "屏蔽用户列表" },
  { key = "block_walle", name = "瓦力黑名单", title = "瓦力黑名单" },
}

local PeopleListFragment = Extensions.Class(SimpleListFragment, { "people_list" })

function PeopleListFragment:onCreate(params)
  local listType = params.type or "followers"
  local userId = params.id == "self" and Extensions.Account.getUserId() or params.id
  self.model = PeopleListModel(userId, listType)
  self.title = params.title or "用户列表"
  self.menuItems = { { title = "刷新", click = function() self:refresh() end } }
end

function PeopleListFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.people_list.main, self.views)
end

function PeopleListFragment:initViews()
  local views = self.views
  local listType = self.model.listType
  if listType == "voter" then
    views.filter_scroll.visibility = View.GONE
   else
    local ownList = self.model.userId == Extensions.Account.getUserId()
    for _, option in ipairs(TYPES) do
      local isBlock = option.key:find("block") ~= nil
      if not isBlock or ownList or listType:find("block") then
        local chip = Helpers.MaterialWidgets.Chip_Suggestion(activity)
        chip.text = option.name
        chip.typeface = Fonts.medium
        -- 点击只触发动作，不保留选中态
        chip.checkable = false
        chip.ensureMinTouchTargetSize = true
        views.filters.addView(chip)
        if listType == option.key then self.title = option.title end
        chip.onClick = function()
          -- 重复点击当前项时刷新列表
          if self.model.listType == option.key then
            self:refresh()
            return
          end
          self.title = option.title
          views.toolbar.title = self.title
          self.model:setListType(option.key)
        end
      end
    end
  end
  SimpleListFragment.initViews(self)
end

return PeopleListFragment
