-- core/pipeline.lua
-- 数据管线：去重、屏蔽词过滤、排序

local M = {}

--- 去重：按 keyFn 结果保留首次出现的条目
--- @param items table 输入列表
--- @param keyFn function 生成 key
--- @return table 新列表
function M.dedup(items, keyFn)
  local seen, out = {}, {}
  for _, item in ipairs(items) do
    local key = keyFn(item)
    if not seen[key] then
      seen[key] = true
      out[#out + 1] = item
    end
  end
  return out
end

--- 过滤：剔除 isBlocked 返回真的条目
--- @param items table 输入列表
--- @param isBlocked function 判定函数
--- @return table 新列表
function M.filter(items, isBlocked)
  local out = {}
  for _, item in ipairs(items) do
    if not isBlocked(item) then out[#out + 1] = item end
  end
  return out
end

--- 排序：不改原表
--- @param items table 输入列表
--- @param less function 比较函数
--- @return table 新列表
function M.sort(items, less)
  local out = {}
  for i, item in ipairs(items) do out[i] = item end
  table.sort(out, less)
  return out
end

--- 按空白切分屏蔽词配置
--- @param raw string|nil 原始配置
--- @return table|nil 词表
function M.splitWords(raw)
  if not raw or raw:gsub("%s", "") == "" then return nil end
  local words = {}
  for word in string.gmatch(raw, "%S+") do words[#words + 1] = word end
  return words
end

--- 文本是否命中任一屏蔽词
--- @param text string 文本
--- @param words table|nil 屏蔽词表
--- @return boolean
function M.containsBlocked(text, words)
  if not text or not words then return false end
  for _, word in ipairs(words) do
    if string.find(text, word, 1, true) then return true end
  end
  return false
end


--- 解析一条推荐 feed 数据；返回 nil 表示丢弃
--- @param rawItem table 原始条目
--- @param ctx table 解析依赖
--- @return table|nil
function M.parseFeedItem(rawItem, ctx)
  if rawItem.type ~= "feed" then return nil end
  local target = ctx.unwrap(rawItem)
  local author = ctx.authorOf(target.author)
  local authorName = author and author.name or ""
  local contentType = target.type
  local id = tostring(target.id)
  local cacheKey = contentType .. "_" .. id

  if ctx.duplicate and ctx.duplicate(cacheKey) then
    if ctx.onDuplicate then ctx.onDuplicate(rawItem) end
    return nil
  end
  if ctx.addKey then ctx.addKey(cacheKey) end

  local title = contentType == "pin" and (authorName .. "发表了想法") or ctx.titleOf(target)
  local excerpt = target.excerpt or target.excerpt_title
  local preview = (excerpt and excerpt ~= "") and ctx.fromHtml(authorName .. " : " .. excerpt) or nil
  return {
    id = id,
    type = contentType,
    title = title,
    preview = preview,
    voteupCount = ctx.voteupOf(target),
    commentCount = target.comment_count or 0,
    author = author,
    readInfo = { isRead = false, data = rawItem.brief },
  }
end

return M
