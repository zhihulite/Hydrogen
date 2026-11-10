-- models/feed/daily_base_model.lua
-- 日报类列表公共基类 - 日期游标分页与 daily 卡片适配器
-- 子类实现 getFirstPageUrl/getNextPageUrl 构造各自的 URL，日期游标推进由基类统一处理

local PageModel = require("models.base.page_model")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local ListItem = require("layout.pages.home.list_item")
local DailyItem = require("layout.cards.daily_item")
local WebViewPrewarm = luajava.bindClass("io.github.zhihulite.hydrogen.lua.util.WebViewPrewarm")

import "android.view.View"

local DailyBaseModel = Extensions.Class(PageModel)

-- 计算指定日期（YYYYMMDD）前一天
function DailyBaseModel:prevDate(date)
  local t = os.time({
    year = tonumber(date:sub(1, 4)),
    month = tonumber(date:sub(5, 6)),
    day = tonumber(date:sub(7, 8)),
  }) - 86400
  return os.date("%Y%m%d", t)
end

function DailyBaseModel:ctor()
  self.currentDate = nil -- 日期游标（YYYYMMDD），加载更多成功后推进
  self.enableLoadMore = true
  WebViewPrewarm.prewarmNow(activity.applicationContext)
end

function DailyBaseModel:parseResponse(response, params)
  local date = tostring(response.date or "")
  if not date:match("^%d%d%d%d%d%d%d%d$") then
    date = params and params.loadMore and self:prevDate(self.currentDate) or os.date("%Y%m%d")
  end
  self.currentDate = date
  local month, day = tonumber(date:sub(5, 6)), tonumber(date:sub(7, 8))
  local items = {
    { date = string.format("%d 月 %d 日", month, day), divider = true },
  }
  local stories = response.stories or {}
  for i, story in ipairs(stories) do
    local item = {
      id = story.id,
      title = story.title or "",
      url = story.url or string.format("https://daily.zhihu.com/story/%s", story.id),
      hint = story.hint and story.hint ~= "" and story.hint or "阅读全文",
      last = i == #stories,
    }
    items[#items + 1] = item
  end
  return items
end

function DailyBaseModel:hasMore(items)
  return #items > 0
end

function DailyBaseModel:createAdapter()
  return SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item) return item.divider and 1 or 0 end,
    onCreateView = function(viewType)
      return SimpleRecyclerAdapter.inflate(viewType == 1 and Layouts.cards.daily_date or DailyItem)
    end,
    onBind = function(views, item, position)
      if item.divider then
        views.date.text = item.date
        return
      end
      views.title.text = htmlToText(item.title)
      views.subtitle.text = item.hint
      views.subtitle.visibility = View.VISIBLE
      views.card.onClick = function()
        Router.go(Routes.browser, {
          url = item.url,
          title = item.title,
          type = "daily",
        }, { sharedElement = views.card })
      end
    end,
  })
end

return DailyBaseModel
