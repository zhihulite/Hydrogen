local Store = require("models.content.answer_page_store")

local s = Store()
local p = s:ensure("a1")
assert(p and not p.loaded and not p.loading)
assert(s:has("a1") and #s:orderList() == 1)
assert(s:ensure("a1") == p, "ensure 应返回同一对象")

s:markLoading("a1", true)
assert(p.loading == true)
s:markLoaded("a1", true)
s:markLoading("a1", false)
assert(p.loaded and not p.loading)

s:setData("a1", { title = "t" })
s:setIds("a1", { webview = "w" })
s:setCardHeight("a1", 120)
assert(p.data.title == "t" and p.ids.webview == "w")
assert(s:getCardHeight("a1") == 120)
s:setCardHeight("a1", 0)
assert(s:getCardHeight("a1") == 120, "0 高度应忽略")

local p2 = s:insertAt(1, "a0")
assert(p2 and s:orderList()[1] == "a0" and s:indexOf("a0") == 1)
assert(s:indexOf("a1") == 2)

local destroyed = false
s:setHelper("a1", { destroy = function() destroyed = true end })
s:destroy()
assert(destroyed, "destroy 应释放 helper")
assert(not s:has("a1") and #s:orderList() == 0)

print("answer store: OK")
