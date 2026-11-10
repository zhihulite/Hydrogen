-- tests/lua/09_list_skeleton_concat.lua
-- 验证 ListSkeleton 在 ConcatAdapter 下保留 header 并按生命周期插拔状态段

local function noop() end
import = noop

local ConcatAdapter = {}
local GridLayoutManager = {}
View = { VISIBLE = 0 }
Animation = { INFINITE = -1, REVERSE = 2 }
AlphaAnimation = function() return {} end
MaterialButton = {}

luajava = {
  instanceof = function(obj, cls)
    return type(obj) == "table" and obj.__cls == cls
  end,
}

AppTheme = { colors = { primary = 1 } }
AppSpacing = { xl = 16 }
Layouts = { cards = { skeleton = {} } }
Helpers = {
  UI = { isViewAlive = function(v) return v ~= nil end },
  Static = { materialIcon = function(name) return name end },
  Layout = { emptyState = function() return {} end },
}

package.loaded["components.adapter.simple_recycler_adapter"] = {
  new = function(cfg) return { __tag = "status", items = cfg.items } end,
  inflate = function() return { startAnimation = noop }, {} end,
}

local function makeConcat(...)
  local adapters = { ... }
  return {
    __cls = ConcatAdapter,
    adapters = adapters,
    getAdapters = function()
      return {
        size = function() return #adapters end,
        get = function(i) return adapters[i + 1] end,
      }
    end,
    addAdapter = function(index, ad)
      table.insert(adapters, index + 1, ad)
    end,
    removeAdapter = function(ad)
      for i, item in ipairs(adapters) do
        if item == ad then
          table.remove(adapters, i)
          return true
        end
      end
      return false
    end,
  }
end

_G.ConcatAdapter = ConcatAdapter
_G.GridLayoutManager = GridLayoutManager

local ListSkeleton = require("components.views.list_skeleton")

local headerAdapter = { __tag = "header" }
local contentAdapter = { __tag = "content" }
local footerAdapter = { __tag = "footer" }
local concat = makeConcat(headerAdapter, contentAdapter, footerAdapter)
local rv = {
  adapter = concat,
  layoutManager = {},
  clearAnimation = noop,
  startAnimation = noop,
  setAdapter = function(a) rv.adapter = a end,
}

local sk = ListSkeleton.attach(rv, contentAdapter, noop)

-- show: header 保留，骨架插在 content 后、footer 前，rv.adapter 仍是 concat
sk:show()
assert(rv.adapter == concat, "ConcatAdapter 不得被替换")
assert(#concat.adapters == 4, "应有 4 个子 adapter，实际 " .. #concat.adapters)
assert(concat.adapters[1] == headerAdapter, "header 应留在首位")
assert(concat.adapters[2] == contentAdapter, "content 应留在第 2 位")
assert(concat.adapters[3].__tag == "status", "骨架段应插在 content 之后")
assert(concat.adapters[4] == footerAdapter, "footer 应留在末位")

-- finish(0, err): 移除骨架，插错误段，header 仍保留
sk:finish(0, "网络异常")
assert(rv.adapter == concat, "错误态也不得替换 ConcatAdapter")
assert(#concat.adapters == 4)
assert(concat.adapters[1] == headerAdapter)
assert(concat.adapters[3].__tag == "status")
assert(#concat.adapters[3].items == 1)

-- finish(5): 移除错误段，只剩 header + content + footer
sk:finish(5)
assert(rv.adapter == concat)
assert(#concat.adapters == 3)
assert(concat.adapters[1] == headerAdapter)
assert(concat.adapters[2] == contentAdapter)
assert(concat.adapters[3] == footerAdapter)

-- 普通单 adapter（无 ConcatAdapter）仍按整体替换/恢复工作
local rv2 = {
  adapter = contentAdapter,
  layoutManager = {},
  clearAnimation = noop,
  startAnimation = noop,
  setAdapter = function(a) rv2.adapter = a end,
}
local sk2 = ListSkeleton.attach(rv2, contentAdapter, noop)
sk2:show()
assert(rv2.adapter ~= contentAdapter and rv2.adapter.__tag == "status")
sk2:finish(3)
assert(rv2.adapter == contentAdapter)
