-- Store 测试
local Store = require("core.store")
local Scope = require("core.scope")

-- 单一出口：set 派发事件，值不变不派发
local s = Store({ loading = false, title = "a" })
local loadingCalls, titleCalls = 0, 0
s:observe("loading", function(v) loadingCalls = loadingCalls + 1; assert(type(v) == "boolean") end)
s:observe("title", function(v) titleCalls = titleCalls + 1 end)
s:set({ loading = true })
s:set({ loading = true })  -- 值不变，不派发
assert(loadingCalls == 1, "loading 事件次数错误: " .. loadingCalls)
s:set({ title = "b", loading = false })
assert(titleCalls == 1 and loadingCalls == 2, "多字段事件错误")

-- 共享表引用不变
local s2 = Store({ items = {} })
local ref = s2:get("items")
s2:mutateItems("reset", { {id=1}, {id=2} })
assert(s2:get("items") == ref, "mutateItems 改变了共享表引用")
assert(#ref == 2 and ref[1].id == 1, "reset 内容错误")
s2:mutateItems("append", { {id=3} })
assert(#ref == 3 and ref[3].id == 3, "append 内容错误")
s2:mutateItems("remove", nil, 1)
assert(#ref == 2 and ref[1].id == 2, "remove 内容错误")

-- itemsChanged 事件
local changed = 0
s2:observe("itemsChanged", function(op) changed = changed + 1 end)
s2:mutateItems("append", { {id=4} })
assert(changed == 1, "itemsChanged 未派发")

-- Scope 解绑
local scope = Scope()
local s3 = Store({ n = 0 })
local nCalls = 0
s3:observe("n", function() nCalls = nCalls + 1 end, scope)
s3:set({ n = 1 })
assert(nCalls == 1, "订阅未生效")
scope:dispose()
s3:set({ n = 2 })
assert(nCalls == 1, "dispose 后订阅仍生效")

-- destroy 后不再派发
local s4 = Store({ x = 0 })
local xCalls = 0
s4:observe("x", function() xCalls = xCalls + 1 end)
s4:destroy()
s4:set({ x = 1 })
assert(xCalls == 0 and not s4:isAlive(), "destroy 后仍派发")

print("store: OK")
