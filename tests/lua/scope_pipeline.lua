-- Scope 与 Pipeline 测试
local Scope = require("core.scope")
local Pipeline = require("core.pipeline")

-- Scope: runIfAlive
local s = Scope()
local called = 0
local fn = s:runIfAlive(function(v) called = called + v end)
fn(2)
assert(called == 2, "存活时回调未执行")
s:dispose()
fn(3)
assert(called == 2, "dispose 后回调仍执行")
assert(not s:isAlive(), "dispose 后 isAlive 应为 false")

-- Scope: add 的取消句柄
local s2 = Scope()
local cancelled = 0
s2:add(function() cancelled = cancelled + 1 end)
s2:add(function() cancelled = cancelled + 1 end)
s2:dispose()
assert(cancelled == 2, "dispose 未执行全部取消句柄")
s2:dispose()
assert(cancelled == 2, "dispose 重复执行")
-- dispose 后 add 立即执行
s2:add(function() cancelled = cancelled + 1 end)
assert(cancelled == 3, "dispose 后 add 应立即执行")

-- Scope: net 取消
local s3 = Scope()
local netCalled = 0
local netFn = s3:net(function() netCalled = netCalled + 1 end)
s3:dispose()
netFn()
assert(netCalled == 0, "dispose 后 net 回调仍执行")

-- Pipeline: dedup
local items = { {id=1}, {id=2}, {id=1}, {id=3} }
local d = Pipeline.dedup(items, function(x) return x.id end)
assert(#d == 3, "dedup 数量错误")
assert(d[1].id == 1 and d[2].id == 2 and d[3].id == 3, "dedup 顺序错误")

-- Pipeline: filter
local f = Pipeline.filter(items, function(x) return x.id == 1 end)
assert(#f == 2, "filter 数量错误")

-- Pipeline: sort 不改原表
local nums = { 3, 1, 2 }
local sorted = Pipeline.sort(nums, function(a, b) return a < b end)
assert(nums[1] == 3, "sort 修改了原表")
assert(sorted[1] == 1 and sorted[3] == 3, "sort 结果错误")

local words = Pipeline.splitWords("广告 推广 诈骗")
assert(words and #words == 3, "splitWords 错误")
assert(Pipeline.containsBlocked("这是一条广告", words) == true)
assert(Pipeline.containsBlocked("正常内容", words) == false)

print("scope/pipeline: OK")
