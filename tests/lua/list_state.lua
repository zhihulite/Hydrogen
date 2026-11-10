-- tests/lua/08_list_state.lua
-- 首屏加载、筛选切换与回调释放

local function noop() end
import = noop
RecyclerView = { OnScrollListener = {} }
luajava = {
  bindClass = function() return noop end,
  instanceof = function(_, class) return class == RecyclerView end,
  override = function(_, methods) return methods end,
}
Constants = { SharedDataKeys = {}, RequestHeadKeys = {} }
Extensions.Config = { getString = function() return "" end }
Helpers = { UI = { isViewAlive = function(view) return view ~= nil end } }
json = { decode = function(value) return value end }
tip = noop
local rv = { layoutManager = {}, addOnScrollListener = noop, removeOnScrollListener = noop }
local events = {}
package.loaded["components.views.list_skeleton"] = {
  attach = function(_, _, retry)
    return {
      retry = retry,
      show = function() events[#events + 1] = "loading" end,
      finish = function(_, count, error)
        events[#events + 1] = error and "error" or count == 0 and "empty" or "content"
      end,
      hide = noop,
      destroy = noop,
    }
  end,
}
local pending
NetWork = { get = function(_, _, callback) pending = callback end }
local tool = require("components.views.page_tool").new({
  contentView = rv,
  baseUrlGetter = function() return "feed" end,
  adapterCreator = function() return { notifyDataSetChanged = noop } end,
  itemParser = function(item, list) list[#list + 1] = item.title end,
})
tool:initPage()
local data = tool:getDataList()
tool:refresh()
assert(events[1] == "loading")
local stale = pending
tool:clearPage():refresh()
stale(200, { data = { { title = "过期" } } })
assert(#data == 0 and #events == 2)
pending(200, { data = {} })
assert(events[3] == "empty")
tool:refresh()
pending(503)
assert(events[5] == "error")
tool.pages[tool.singleKey].skeleton.retry()
pending(200, { data = { { title = "有效" } } })
assert(events[7] == "content" and data[1] == "有效" and tool:getDataList() == data)
tool:refresh()
assert(#events == 7)
pending(200, "invalid")
assert(data[1] == "有效" and #events == 8)
tool:clearPage()
NetWork.get = function(_, _, callback) callback(401) return false end
tool:refresh()
assert(#events == 10 and events[10] == "error")
NetWork.get = function() return false end
tool:refresh()
assert(events[12] == "error")
NetWork.get = function(_, _, callback) pending = callback end
tool:refresh():destroy()
pending(200, { data = { { title = "已销毁" } } })
assert(#events == 13 and #data == 0)
