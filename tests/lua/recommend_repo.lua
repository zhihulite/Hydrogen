local Pipeline = require("core.pipeline")
local Repo = { parseItem = Pipeline.parseFeedItem }

-- 解析：普通 feed
local ctx = {
  unwrap = function(raw) return raw.target end,
  authorOf = function(a) return a end,
  titleOf = function(t) return t.title end,
  voteupOf = function(t) return t.vote end,
  fromHtml = function(s) return s end,
  duplicate = function(key) return false end,
  addKey = function(key) end,
}
local raw = {
  type = "feed", brief = "b1",
  target = { id = 42, type = "answer", title = "标题", excerpt = "摘要", vote = 7,
             author = { name = "作者" } },
}
local item = Repo.parseItem(raw, ctx)
assert(item and item.id == "42" and item.type == "answer", "解析 id/type 错误")
assert(item.title == "标题" and item.preview == "作者 : 摘要", "解析标题/摘要错误")
assert(item.voteupCount == 7 and item.commentCount == 0, "解析计数错误")
assert(item.readInfo.data == "b1", "解析 readInfo 错误")

-- pin 类型标题
local rawPin = { type = "feed", brief = "b2",
  target = { id = 43, type = "pin", excerpt = "想法", author = { name = "张三" } } }
local pin = Repo.parseItem(rawPin, ctx)
assert(pin.title == "张三发表了想法", "pin 标题错误")

-- 非 feed 丢弃
assert(Repo.parseItem({ type = "other" }, ctx) == nil)

-- 去重：duplicate 命中时丢弃
local dup = {
  unwrap = ctx.unwrap, authorOf = ctx.authorOf, titleOf = ctx.titleOf,
  voteupOf = ctx.voteupOf, fromHtml = ctx.fromHtml,
  duplicate = function(key) return key == "answer_42" end,
  addKey = function(key) end,
}
assert(Repo.parseItem(raw, dup) == nil, "去重未生效")

print("feed pipeline: OK")
