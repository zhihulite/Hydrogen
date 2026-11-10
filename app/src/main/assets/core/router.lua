-- core/router.lua
-- 路由模块

local M = {}

local routes = {}
local fragmentLoader = nil

local PageType = {
  ACTIVITY = 1,
  FRAGMENT = 2,
}

-- 大数据缓存（使用 Storage，基于文件，可跨虚拟机）
local Storage = require("services.cache.storage")

local FragmentManager = luajava.bindClass("androidx.fragment.app.FragmentManager")

-- Activity 参数的存活与清理：承载 Activity 被 recreate 时会带着同一个 key 重放脚本
-- 入口，参数须在页面真正结束前始终可读，故读取不删、由 blank_activity 的 onDestroy
-- 统一按 isFinishing 释放，start 抛错时由其清理函数直接释放。强杀/崩溃时无人释放，
-- 兜底收紧挂在 storeParams：每次跳转把参数按 key 里的时间戳从新到旧收敛到
-- 条数与字节双上限内
local PARAMS_PREFIX = "router_params_"
local PARAMS_KEEP = 8
local PARAMS_MAX_BYTES = 4 * 1024 * 1024

local function sweepParams()
  local entries = {}
  for _, key in ipairs(Storage.keys()) do
    local stamp = key:match("^" .. PARAMS_PREFIX .. "(%d+)_")
    if stamp then entries[#entries + 1] = { key = key, stamp = tonumber(stamp) } end
  end
  table.sort(entries, function(a, b) return a.stamp > b.stamp end)
  local total = 0
  for i, entry in ipairs(entries) do
    local size = Storage.size(entry.key)
    if i > PARAMS_KEEP or total + size > PARAMS_MAX_BYTES then
      Storage.delete(entry.key)
     else
      total = total + size
    end
  end
end

-- 存储参数，返回 key
function M.storeParams(data)
  sweepParams()
  local key = PARAMS_PREFIX .. tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))
  Storage.set(key, data)
  return key
end

-- 根据 key 获取参数，不删除
function M.readParams(key)
  if not key or type(key) ~= "string" then
    return nil
  end
  return Storage.get(key)
end

-- 释放参数，页面真正结束时调用
function M.releaseParams(key)
  if type(key) == "string" then
    Storage.delete(key)
  end
end

-- 解析参数
function M.resolveParams(data)
  if type(data) == "table" then
    return data
  end
  if type(data) == "string" then
    return M.readParams(data) or {}
  end
  return {}
end

-- 基础路由

function M.register(name, path, pageType, replace)
  routes[name] = {
    path = path,
    pageType = pageType or PageType.FRAGMENT,
    replace = replace or false,
  }
end

function M.registerActivity(name, path, replace)
  return M.register(name, path, PageType.ACTIVITY, replace)
end

function M.registerFragment(name, path)
  return M.register(name, path, PageType.FRAGMENT)
end

-- 分发路由

function M.registerDispatch(name, resolver)
  routes[name] = {
    dispatch = true,
    resolver = resolver,
  }
end

-- Fragment 加载器

function M.setFragmentLoader(loader)
  fragmentLoader = loader
end

function M.hasFragmentLoader()
  return fragmentLoader ~= nil
end

function M.get(name)
  return routes[name]
end

local function getBlankActivityPath()
  return _G.ROOT .. "/pages/activity/blank/blank_activity.lua"
end

-- 核心跳转

function M.go(name, params, options)
  params = params or {}
  options = options or {}

  local route = routes[name]
  if not route then
    print("路由不存在: " .. name)
    return false
  end

  -- 处理分发路由
  if route.dispatch then
    local result = route.resolver(params, options)

    if result == false then
      return false
    end

    if type(result) == "string" then
      name = result
     elseif type(result) == "table" then
      name = result.name
      params = result.params or params
      options = result.options or options
    end

    route = routes[name]
    if not route then
      print("路由不存在: " .. name)
      return false
    end
  end

  -- Activity 模式跨虚拟机，params 经 Storage 落盘传递；
  -- Fragment 模式与目标页面同在一个 VM，直接传表
  if route.pageType == PageType.ACTIVITY then
    -- options 如果传入 LuaTable 需要序列化，过于复杂。
    -- 其实可以传入 Object{ options }，取出再 astable。
    local paramsKey = M.storeParams(params)
    local blankPath = getBlankActivityPath()
    local arg = { name, paramsKey }
    if route.replace then
      activity.replaceActivity(blankPath, arg)
     else
      activity.startDocumentActivity(blankPath, arg)
    end
    return true
   else
    if not fragmentLoader then
      print("错误: Fragment 模式需要先调用 router.setFragmentLoader()")
      return false
    end
    return fragmentLoader({
      name = name,
      paramsKey = params,
      options = options,
      path = route.path,
      noBackStack = options.noBackStack == true,
      sharedElement = options.sharedElement
    })
  end
end

-- 返回栈

--- 返回上一页。双栏模式下传 containerId 可精确弹出该容器栈顶，
--- 不传时弹出全局栈顶（兼容单栏与通用调用）。
--- @param containerId number|nil 容器 View id
function M.back(containerId)
  local fm = activity.supportFragmentManager
  if not fm then
    activity.finish()
    return
  end

  if containerId and fm.backStackEntryCount > 0 then
    local fragment = fm.findFragmentById(containerId)
    local tag = fragment and fragment.tag or nil
    if tag and fm.popBackStackImmediate(tag, 0) then
      return
    end
  end

  if fm.backStackEntryCount > 0 then
    fm.popBackStack()
   else
    activity.finish()
  end
end

function M.clearBackStack()
  local fm = activity.supportFragmentManager
  if fm and fm.backStackEntryCount > 0 then
    fm.popBackStack(nil, FragmentManager.POP_BACK_STACK_INCLUSIVE)
  end
end

function M.getBackStackCount()
  local fm = activity.supportFragmentManager
  return fm and fm.backStackEntryCount or 0
end

function M.exists(name)
  return routes[name] ~= nil
end

function M.unregister(name)
  routes[name] = nil
end

return M