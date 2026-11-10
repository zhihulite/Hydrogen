-- 冒烟测试
assert(_VERSION, "无 _VERSION")
local t = { 3, 1, 2 }
table.sort(t)
assert(t[1] == 1 and t[2] == 2 and t[3] == 3, "table.sort 异常")
local ok, err = pcall(function() error("boom") end)
assert(ok == false and tostring(err):find("boom"), "pcall/error 异常")
print("smoke: _VERSION=" .. tostring(_VERSION))
