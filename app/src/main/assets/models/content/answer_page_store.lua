-- models/content/answer_page_store.lua
-- 回答页每页状态仓库：集中管理 loaded/loading/data/ids/cardHeight/helper/cardHeight

local Store = Extensions.Class()

function Store:ctor()
  self.pages = {}
  self.order = {}
end

--- 确保页面存在
--- @param id string 回答 id
--- @return table 页面状态
function Store:ensure(id)
  local page = self.pages[id]
  if not page then
    page = { id = id, loaded = false, loading = false, data = nil, ids = nil, cardHeight = 0, helper = nil }
    self.pages[id] = page
    self.order[#self.order + 1] = id
  end
  return page
end

--- 在指定位置插入页面
--- @param position number 1-based
--- @param id string 回答 id
--- @return table 页面状态
function Store:insertAt(position, id)
  if self.pages[id] then return self.pages[id] end
  local page = { id = id, loaded = false, loading = false, data = nil, ids = nil, cardHeight = 0, helper = nil }
  self.pages[id] = page
  table.insert(self.order, position, id)
  return page
end

--- 取页面状态
--- @param id string
--- @return table|nil
function Store:get(id)
  return self.pages[id]
end

--- 是否存在
--- @param id string
--- @return boolean
function Store:has(id)
  return self.pages[id] ~= nil
end

--- 标记加载中
function Store:markLoading(id, loading)
  local page = self.pages[id]
  if page then page.loading = loading end
end

--- 标记已加载
function Store:markLoaded(id, loaded)
  local page = self.pages[id]
  if page then page.loaded = loaded end
end

--- 设置数据
function Store:setData(id, data)
  local page = self.pages[id]
  if page then page.data = data end
end

--- 设置视图 id 表
function Store:setIds(id, ids)
  local page = self.pages[id]
  if page then page.ids = ids end
end

--- 设置卡片高度（0 时忽略）
function Store:setCardHeight(id, height)
  local page = self.pages[id]
  if page and height and height > 0 then page.cardHeight = height end
end

--- 取卡片高度
--- @param id string
--- @return number
function Store:getCardHeight(id)
  local page = self.pages[id]
  return page and page.cardHeight or 0
end

--- 设置 WebView helper
function Store:setHelper(id, helper)
  local page = self.pages[id]
  if page then page.helper = helper end
end

--- 页面顺序
--- @return table
function Store:orderList()
  return self.order
end

--- 按 id 查索引
--- @param id string
--- @return number|nil
function Store:indexOf(id)
  for i, pageId in ipairs(self.order) do
    if pageId == id then return i end
  end
  return nil
end

--- 销毁所有 helper 与状态
function Store:destroy()
  for _, page in pairs(self.pages) do
    if page.helper then page.helper:destroy() end
  end
  self.pages = {}
  self.order = {}
end

return Store
