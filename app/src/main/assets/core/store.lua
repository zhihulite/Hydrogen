-- core/store.lua
-- 单一状态源：字段写入有唯一出口，派发细粒度事件，列表就地变更

local Store = Extensions.Class()

function Store:ctor(initial)
  self.state = initial or {}
  self.subscribers = {}
  self.isDestroyed = false
end

function Store:get(key)
  return self.state[key]
end

function Store:set(patch)
  if self.isDestroyed then return end
  for key, value in pairs(patch) do
    if self.state[key] ~= value then
      self.state[key] = value
      self:_emit(key, value)
    end
  end
end

function Store:mutateItems(op, newItems, index)
  if self.isDestroyed then return end
  local items = self.state.items
  if not items then
    items = {}
    self.state.items = items
  end
  if op == "reset" or op == "replace" then
    table.clear(items)
    for _, item in ipairs(newItems or {}) do items[#items + 1] = item end
   elseif op == "append" then
    for _, item in ipairs(newItems or {}) do items[#items + 1] = item end
   elseif op == "remove" then
    if index then table.remove(items, index) end
  end
  self:_emit("itemsChanged", op, index, #(newItems or {}))
end

function Store:observe(key, handler, scope)
  if self.isDestroyed then return end
  local list = self.subscribers[key] or {}
  local entry = { handler = handler }
  list[#list + 1] = entry
  self.subscribers[key] = list
  if scope then
    scope:add(function() self:_remove(key, entry) end)
  end
end

function Store:_remove(key, entry)
  local list = self.subscribers[key]
  if not list then return end
  for i, e in ipairs(list) do
    if e == entry then table.remove(list, i); break end
  end
end

function Store:_emit(key, ...)
  if self.isDestroyed then return end
  for _, entry in ipairs(self.subscribers[key] or {}) do entry.handler(...) end
end

function Store:destroy()
  self.isDestroyed = true
  self.subscribers = {}
  self.state = {}
end

function Store:isAlive()
  return not self.isDestroyed
end

return Store
