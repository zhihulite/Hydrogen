-- components/views/page_tool.lua

-- 页面管理工具

local M = {}

import "androidx.viewpager.widget.ViewPager"
import "androidx.viewpager2.widget.ViewPager2"
import "androidx.recyclerview.widget.RecyclerView"
import "io.github.zhihulite.hydrogen.view.CustomSwipeRefresh"
import "com.google.android.material.tabs.TabLayout"
import "io.github.zhihulite.hydrogen.lua.widget.LuaPagerAdapter"
import "com.bumptech.glide.Glide"

local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")
local Pipeline = require("core.pipeline")
local ListSkeleton = require("components.views.list_skeleton")

local function toInternal(idx) return idx + 1 end
local function toExternal(internalIdx) return internalIdx - 1 end

local function copyTable(original)
  local copy = {}
  for k, v in pairs(original) do copy[k] = v end
  return copy
end

local function clearTable(t)
  for k in pairs(t) do t[k] = nil end
end

local function getBlockWords()
  return Pipeline.splitWords(Extensions.Config.getString(Constants.SharedDataKeys.BLOCK_WORDS))
end

local function setupSwipeRefresh(sr, onRefresh)
  Helpers.UI.setupSwipeRefresh(sr, onRefresh)
end

local function setupRecyclerView(self, rv, adapter, onLoadMore)
  if not rv.layoutManager then
    rv.layoutManager = SafeLinearLayoutManager(activity, RecyclerView.VERTICAL, false)
  end
  rv.adapter = adapter

  local lm = rv.layoutManager
  local listener = luajava.override(RecyclerView.OnScrollListener, {
    onScrollStateChanged = function(super, recyclerView, newState)
      if newState == RecyclerView.SCROLL_STATE_IDLE then
        Glide.with(activity).resumeRequests()
       else
        Glide.with(activity).pauseRequests()
      end
    end,
    onScrolled = function(super, recyclerView, dx, dy)
      if not self:isAlive() or not Helpers.UI.isViewAlive(rv) then return end
      if dy > 0 then
        local lastVisible = lm.findLastVisibleItemPosition()
        local totalCount = rv.adapter.itemCount
        if lastVisible >= totalCount - 5 then
          onLoadMore()
        end
      end
    end
  })
  rv.addOnScrollListener(listener)
  self.scrollListeners = self.scrollListeners or {}
  self.scrollListeners[#self.scrollListeners + 1] = { view = rv, listener = listener }
end

local function finishRefresh(sr)
  if Helpers.UI.isViewAlive(sr) then sr.refreshing = false end
end

local function isLastItemVisible(rv)
  local lm = rv.layoutManager
  return lm.findLastVisibleItemPosition() >= rv.adapter.itemCount - 1
end

-- 未登录守卫：未登录时提示并返回 false，调用方据此中断加载
local function requireLogin()
  if Extensions.Account.isLoggedIn() then
    return true
  end
  tip("请登录后使用")
  return false
end

local DEFAULT_PAGE_STATE = {
  prevUrl = false,
  nextUrl = false,
  isEnd = false,
  canLoad = true,
  isFirstLoad = true,
  needCheckFullPage = true,
  loadPrev = false,
}

--- 创建 PageTool 实例
--- @param config.contentView RecyclerView|ViewPager 列表视图或 ViewPager
--- @param config.swipeRefresh SwipeRefreshLayout 可选，下拉刷新组件
--- @param config.tabLayout TabLayout 可选，Tab 布局
--- @param config.needLogin boolean 是否需要登录
--- @param config.allowLoadPrev boolean 是否允许加载上一页
--- @param config.baseUrlGetter function(key) 获取初始 URL 的函数（单页模式）
--- @param config.baseUrlsGetter function() 获取所有初始 URL 的函数（多页模式）
--- @param config.headersGetter function(key) 获取请求头的函数
--- @param config.urlProcessor function(url, headers) URL 和 Headers 处理器
--- @param config.adapterCreator function(dataList, key) 适配器创建函数
--- @param config.itemParser function(item, dataList) 单页数据解析器（仅单页）
--- @param config.itemParsers table 多页数据解析器 key->function
--- @param config.onLoad function(data, dataList, key, isFirst) 加载回调
--- @param config.prePageCount number 前置页面数量
--- @param config.prePageCreator function(key, idx) 前置页面创建函数
--- @param config.tabClickThrottle boolean 是否启用 Tab 点击节流
function M.new(config)
  if config.prePageCount and config.prePageCount > 0 and not config.prePageCreator then
    error("设置了 prePageCount 必须提供 prePageCreator")
  end

  local isSingle = luajava.instanceof(config.contentView, RecyclerView)
  local singleKey = "__single__"

  local self = {
    contentView = config.contentView,
    swipeRefresh = config.swipeRefresh,
    tabLayout = config.tabLayout,
    needLogin = config.needLogin or false,
    allowLoadPrev = config.allowLoadPrev or false,
    baseUrlGetter = config.baseUrlGetter,
    baseUrlsGetter = config.baseUrlsGetter,
    headersGetter = config.headersGetter,
    urlProcessor = config.urlProcessor,
    adapterCreator = config.adapterCreator,
    itemParsers = {},
    onLoad = config.onLoad,
    emptyTitle = config.emptyTitle,
    emptySubtitle = config.emptySubtitle,
    prePageCount = config.prePageCount or 0,
    prePageCreator = config.prePageCreator,
    tabClickThrottle = config.tabClickThrottle or false,
    tabThrottleFlags = {},
    viewIds = {},
    pages = {},
    pageKeys = {},
    loadFunction = nil,
    isSingle = isSingle,
    singleKey = singleKey,
    isDestroyed = false,
  }

  if isSingle then
    if config.itemParsers then
      error("单页模式下不能使用 itemParsers，请使用 itemParser")
    end
    if not config.itemParser then
      error("单页模式下必须提供 itemParser")
    end
    self.itemParsers[singleKey] = config.itemParser
   else
    if config.itemParser then
      error("多页模式下不能使用 itemParser，请使用 itemParsers")
    end
    if not config.itemParsers then
      error("多页模式下必须提供 itemParsers")
    end
    for key, parser in pairs(config.itemParsers) do
      self.itemParsers[key] = parser
    end
  end

  setmetatable(self, { __index = M })

  if not self.contentView then
    error("必须提供 contentView")
  end

  if luajava.instanceof(self.contentView, ViewPager) then
    if self.contentView.adapter then
      error("ViewPager 已有 adapter，PageTool 需要自己管理 adapter")
    end
    self.contentView.adapter = LuaPagerAdapter()
  end
  if luajava.instanceof(self.contentView, ViewPager2) then
    error("PageTool 不支持 ViewPager2，请更改为ViewPager")
  end

  return self
end

-- 检测是否存活
function M:isAlive()
  return not self.isDestroyed
end

-- 安全执行回调
function M:runIfAlive(callback)
  if not callback then
    error("PageTool:runIfAlive 必须为 function 类型")
  end

  return function(...)
    if self:isAlive() then
      return callback(...)
    end
  end
end

-- 内部规范化 key
function M:_getKey(key)
  if self.isSingle then
    return key or self.singleKey
   else
    if not key then
      error("多页模式下必须传入 key")
    end
    return key
  end
end

-- 获取页面对象，不存在则报错
function M:_getPage(key)
  key = self:_getKey(key)
  local page = self.pages[key]
  if not page then
    error("未找到 key 为 " .. tostring(key) .. " 的页面，请先调用 initPage")
  end
  return page
end

function M:resetPageState(page)
  for k, v in pairs(DEFAULT_PAGE_STATE) do
    page.state[k] = v
  end
end

--- 初始化页面
function M:initPage(key, pageType, tabName)
  key = self:_getKey(key)
  if self.pages[key] then
    error("页面 key " .. tostring(key) .. " 已经存在，不允许重复初始化")
  end

  local page = {
    data = {},
    state = copyTable(DEFAULT_PAGE_STATE),
    adapter = nil,
  }
  self.pages[key] = page

  if self.tabClickThrottle then
    self.tabThrottleFlags[key] = true
  end

  local rv, sr = self:getPageView(key)

  if self.adapterCreator then
    page.adapter = self.adapterCreator(self:getDataList(key), key)
  end

  if not self.itemParsers[key] then
    error("未找到 key 为 " .. tostring(key) .. " 的 itemParser")
  end

  if not page.adapter then error("必须设置适配器") end
  local retry = self:runIfAlive(function() self:refresh(key) end)
  if sr then setupSwipeRefresh(sr, retry) end
  setupRecyclerView(self, rv, page.adapter, function()
    if page.state.canLoad and #page.data > 0 then self.loadFunction(key, false) end
  end)
  page.skeleton = ListSkeleton.attach(rv, page.adapter, retry, self.emptyTitle, self.emptySubtitle)

  if not self.loadFunction then
    self:setupLoadFunction()
  end

  return self
end

function M:setupLoadFunction()
  if self.loadFunction then
    error("loadFunction 已经创建，不能重复初始化")
  end

  self.loadFunction = function(key, loadPrev, isRefresh)
    local page = self:_getPage(key)
    local state = page.state

    if isRefresh and state.isEnd then
      state.isEnd = false
      state.canLoad = true
    end

    if not state.canLoad then return end

    if state.isEnd and not isRefresh then
      tip("已经到底了")
      return
    end

    if loadPrev then
      state.loadPrev = true
    end

    -- 获取请求 URL（优先使用分页 URL，否则使用 baseUrlGetter）
    local url = self:getRequestUrl(key, isRefresh, state)

    local rv, sr = self:getPageView(key)
    if not rv then return end
    if self.needLogin and not requireLogin() then
      state.loadPrev = false
      finishRefresh(sr)
      page.skeleton:finish(#page.data, "请登录后使用")
      return
    end

    -- 获取请求头
    local headers = {}
    if self.headersGetter then
      headers = self.headersGetter(key) or {}
    end

    if self.urlProcessor then
      url, headers = self.urlProcessor(url, headers)
    end

    local adapter = page.adapter
    if #page.data == 0 then
      page.skeleton:show()
      finishRefresh(sr)
     elseif isRefresh and sr then
      sr.refreshing = true
    end
    state.canLoad = false

    local function fail(message)
      state.canLoad = true
      finishRefresh(sr)
      page.skeleton:finish(#page.data, message)
      if #page.data > 0 then tip(message) end
    end

    local function parse(data)
      local items = data.data or { data }
      local blockWords = getBlockWords()
      local parsed = {}
      for _, item in ipairs(items) do
        local title = item.title or item.question and item.question.title or ""
        local preview = item.excerpt or item.content or ""
        if not Pipeline.containsBlocked(tostring(title) .. tostring(preview), blockWords) then
          self.itemParsers[key](item, parsed)
        end
      end
      return parsed
    end

    local completed = false
    local callback = self:runIfAlive(function(code, content)
      if completed or page.state ~= state then return end
      completed = true
      state.loadPrev = false
      if code == 401 then return fail("请登录后重试") end
      if code == 403 then return fail("暂无查看权限") end
      if code == 404 then return fail("内容不存在或已移除") end
      if code ~= 200 then return fail("请检查网络连接后重试") end
      local ok, data = pcall(json.decode, content)
      if not ok or type(data) ~= "table" then return fail("数据解析失败") end
      local parsed, items = pcall(parse, data)
      if not parsed then
        print("[PageTool] " .. tostring(items))
        return fail("数据解析失败")
      end

      if isRefresh then
        clearTable(page.data)
        self:resetPageState(page)
      end
      local oldCount = #page.data
      for _, item in ipairs(items) do page.data[#page.data + 1] = item end
      local paging = type(data.paging) == "table" and data.paging or nil
      state.isEnd = not paging or paging.is_end == true
      state.prevUrl = paging and paging.previous
      state.nextUrl = paging and paging.next
      state.canLoad = not state.isEnd
      local isFirst = state.isFirstLoad
      state.isFirstLoad = false
      if self.onLoad then self.onLoad(data, page.data, key, isFirst) end
      if not self:isAlive() or page.state ~= state then return end
      local count = #page.data
      finishRefresh(sr)
      page.skeleton:finish(count)
      if isRefresh or oldCount == 0 then
        adapter.notifyDataSetChanged()
       elseif count > oldCount then
        adapter.notifyItemRangeInserted(oldCount, count - oldCount)
       elseif state.isEnd then
        tip("没有新内容了")
      end

      if state.needCheckFullPage and state.canLoad and count > oldCount then
        rv.postDelayed({
          run = self:runIfAlive(function()
            if page.state ~= state or not Helpers.UI.isViewAlive(rv) then return end
            if isLastItemVisible(rv) and state.canLoad then
              self.loadFunction(key, false, false)
             else
              state.needCheckFullPage = false
            end
          end)
        }, 50)
      end
    end)
    if NetWork.get(url, headers, callback) == false then callback(-1) end
  end
end

--- 获取请求 URL
function M:getRequestUrl(key, isRefresh, state)
  -- 优先使用分页 URL（prevUrl/nextUrl）；只有初始 URL 是 www 时才统一到 www。
  local initialUrl = nil
  if self.baseUrlsGetter then
    local urls = self.baseUrlsGetter()
    initialUrl = type(urls) == "table" and urls[key] or nil
   elseif self.baseUrlGetter then
    initialUrl = self.baseUrlGetter(key)
  end
  if state.loadPrev and state.prevUrl and state.prevUrl ~= "" then
    return NetWork.normalizeZhihuUrl(state.prevUrl, initialUrl)
  end
  if not isRefresh and state.nextUrl and state.nextUrl ~= "" then
    return NetWork.normalizeZhihuUrl(state.nextUrl, initialUrl)
  end

  -- 没有分页 URL 时，使用 baseUrlGetter 获取初始 URL
  if self.baseUrlsGetter then
    local urls = self.baseUrlsGetter()
    local url = urls and urls[key]
    if url then return url end
  end

  if self.baseUrlGetter then
    return self.baseUrlGetter(key)
  end

  error("无法获取 URL，请设置 baseUrlGetter 或 baseUrlsGetter")
end

--- 添加多个页面（ViewPager 模式）
function M:addPages(config)
  if self.isSingle then
    error("单页模式不支持 addPages")
  end

  if not config.tabConfigs or #config.tabConfigs == 0 then
    error("必须传入 tabConfigs，且每个配置必须包含 key 和 name")
  end

  for _, tabConfig in ipairs(config.tabConfigs) do
    if not tabConfig.key or tabConfig.key == "" then
      error("每个 tabConfig 必须包含非空的 key 字段")
    end
  end

  local pageType = config.pageType or 2
  local tabConfigs = config.tabConfigs
  local defaultKey = config.defaultTab
  local adapter = self.contentView.adapter

  -- 收集所有页面的 key（按顺序）
  self.pageKeys = {}
  for _, tabConfig in ipairs(tabConfigs) do
    table.insert(self.pageKeys, tabConfig.key)
  end

  -- 前置页面
  for i = 1, self.prePageCount do
    if i > #tabConfigs then
      error("前置页面数量超出 tabConfigs 总数")
    end
    local tabConfig = tabConfigs[i]
    local externalIdx = toExternal(i)
    local view = self.prePageCreator(tabConfig.key, externalIdx)
    if view then
      adapter.add(view, tabConfig.name)
      adapter.notifyDataSetChanged()
    end
  end

  -- 列表页面
  local listCount = #tabConfigs - self.prePageCount
  for i = 1, listCount do
    local tabConfig = tabConfigs[self.prePageCount + i]
    self:addSinglePage(tabConfig.key, pageType, tabConfig.name)
    adapter.notifyDataSetChanged()
  end

  self.tabLayout.setupWithViewPager(self.contentView)

  if defaultKey then
    for i, tabConfig in ipairs(tabConfigs) do
      if tabConfig.key == defaultKey then
        self.tabLayout.getTabAt(toExternal(i)).select()
        break
      end
    end
  end

  return self
end

--- 添加单个列表页（内部使用）
function M:addSinglePage(key, pageType, tabName)
  if not key or key == "" then
    error("addSinglePage 必须传入非空的 key")
  end

  local listId = "list_" .. key
  local srId = "sr_" .. key

  local layout = pageType == 1 and {
    RecyclerView,
    layout_width = "fill",
    layout_height = "fill",
    id = listId,
    nestedScrollingEnabled = true,
    } or {
    CustomSwipeRefresh,
    id = srId,
    layout_height = "fill",
    layout_width = "fill",
    {
      RecyclerView,
      layout_width = "fill",
      id = listId,
      layout_height = "fill",
      nestedScrollingEnabled = true,
    }
  }

  self.contentView.adapter.add(loadlayout(layout, self.viewIds), tabName or "")
  self:initPage(key, pageType, tabName)
  return self
end

--- 设置 Tab 切换监听
function M:setOnTabListener(callback)
  if not self.loadFunction then
    error("先调用 initPage 或 addPages")
  end

  callback = callback or function() end

  self.tabListener = luajava.createProxy(TabLayout.OnTabSelectedListener, {
    onTabSelected = function(tab)
      local pos = tab.position
      local key = self.pageKeys[pos + 1]
      callback(self, key)
      -- 跳过前置页面
      if self:isCurrentPagePrePage() then
        return
      end
      self:throttleTabClick(key, function()
        self:loadPage(key, false, true)
      end)
    end,
    onTabReselected = function(tab)
      local pos = tab.position
      local key = self.pageKeys[pos + 1]
      callback(self, key)
      -- 跳过前置页面
      if self:isCurrentPagePrePage() then
        return
      end
      self:throttleTabClick(key, function()
        self:refresh(key)
      end)
    end
  })
  self.tabLayout.addOnTabSelectedListener(self.tabListener)
  return self
end

function M:throttleTabClick(key, action)
  if not self.tabClickThrottle then
    action()
    return
  end

  if self.tabThrottleFlags[key] then
    self.tabThrottleFlags[key] = false
    self:later(1050, function() self.tabThrottleFlags[key] = true end)
    action()
  end
end

--- 加载页面（单页可省略 key）
function M:loadPage(key, loadPrev, skipIfHasData)
  key = self:_getKey(key)
  local page = self:_getPage(key)
  if skipIfHasData and #page.data > 0 then
    return self
  end
  if not self.loadFunction then
    error("loadFunction 未初始化")
  end
  self.loadFunction(key, loadPrev, false)
  return self
end

--- 刷新页面（单页可省略 key）
function M:refresh(key)
  key = self:_getKey(key)
  self:_getPage(key)
  if not self.loadFunction then
    error("loadFunction 未初始化")
  end
  self.loadFunction(key, false, true)
  return self
end

--- 清空页面数据
function M:clearPage(key)
  key = self:_getKey(key)
  local page = self.pages[key]
  if page then
    page.state = copyTable(DEFAULT_PAGE_STATE)
    page.skeleton:hide()
    local _, sr = self:getPageView(key)
    finishRefresh(sr)
    clearTable(page.data)
    if page.adapter then
      page.adapter.notifyDataSetChanged()
    end
  end
  return self
end

--- 获取页面数据
function M:getDataList(key)
  local page = self:_getPage(key)
  return page.data
end

--- 获取当前页面 key（仅多页模式有效）
function M:getCurrentPageKey()
  if self.isSingle then
    return self.singleKey
  end
  local pos = self.contentView.currentItem
  return self.pageKeys[pos + 1]
end

--- 判断当前页面是否为前置页面
function M:isCurrentPagePrePage()
  if self.isSingle then
    return false
  end
  local pos = self.contentView.currentItem
  return pos < self.prePageCount
end

--- 判断指定 key 的页面是否为前置页面
function M:isPrePageByKey(key)
  if self.isSingle then
    return false
  end
  for i = 1, self.prePageCount do
    if self.pageKeys[i] == key then
      return true
    end
  end
  return false
end

--- 获取当前页面索引（包含前置页面）
function M:getCurrentPageIndex()
  if self.isSingle then
    return 0
  end
  return self.contentView.currentItem
end

--- 获取管理索引（排除前置页面）
function M:toManagedIndex(viewPagerPosition)
  return viewPagerPosition - self.prePageCount
end

--- 获取页面视图
function M:getPageView(key)
  if self.isSingle then
    return self.contentView, self.swipeRefresh
  end
  local listId = "list_" .. key
  local srId = "sr_" .. key
  local rv = self.viewIds[listId]
  if not rv then
    error("未找到 key 为 " .. tostring(key) .. " 的 RecyclerView 视图")
  end
  return rv, self.viewIds[srId]
end

function M:destroy()
  if self.isDestroyed then return end
  self.isDestroyed = true
  for _, page in pairs(self.pages) do
    if page.skeleton then page.skeleton:destroy() end
  end
  if self.scrollListeners then
    for _, entry in ipairs(self.scrollListeners) do
      if Helpers.UI.isViewAlive(entry.view) then
        entry.view.removeOnScrollListener(entry.listener)
      end
    end
    self.scrollListeners = nil
  end
  if self.tabListener and Helpers.UI.isViewAlive(self.tabLayout) then
    self.tabLayout.removeOnTabSelectedListener(self.tabListener)
  end
  self.tabListener = nil
  self.pages = nil
  self.viewIds = nil
  self.pageKeys = nil
  self.contentView = nil
  self.swipeRefresh = nil
  self.tabLayout = nil
  self.itemParsers = nil
  self.onLoad = nil
end

return M