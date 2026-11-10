-- extensions/file.lua
-- 文件操作

local M = {}

local File = luajava.bindClass("java.io.File")
local LuaUtil = luajava.bindClass("io.github.zhihulite.hydrogen.lua.util.LuaUtil")

function M.exists(path)
  return File(path).exists()
end

function M.read(path)
  local f = io.open(path, "r")
  if not f then return "" end
  local content = f:read("*a")
  f:close()
  return content or ""
end

function M.write(path, content)
  local file = File(path)
  local parent = file.parentFile
  if not parent.exists() then parent.mkdirs() end
  local f = io.open(path, "w")
  if not f then return false end
  f:write(tostring(content))
  f:close()
  return true
end

function M.delete(path)
  local function rm(dir)
    local files = dir.listFiles()
    if files then
      for _, f in ipairs(luajava.astable(files)) do
        if f.isDirectory() then rm(f) else f.delete() end
      end
    end
    dir.delete()
  end
  rm(File(path))
  return true
end

function M.mkdir(path)
  return File(path).mkdirs()
end

--- 拷贝文件或目录
--- @param src string
--- @param dest string
--- @return boolean
function M.copy(src, dest)
  local srcFile = File(src)
  local destFile = File(dest)
  if srcFile.isDirectory() then
    destFile.mkdirs()
    local files = srcFile.listFiles()
    if not files then return false end
    local ok = true
    for _, f in ipairs(luajava.astable(files)) do
      if not M.copy(tostring(f), dest .. "/" .. f.name) then ok = false end
    end
    return ok
  end
  if destFile.isDirectory() then return false end
  return LuaUtil.copyFile(src, dest)
end

--- 列出目录下的文件，返回完整路径列表；recursive 为 true 时包含子目录内文件
--- @param path string
--- @param recursive boolean
--- @return table
function M.list(path, recursive)
  local result = {}
  local files = File(path).listFiles()
  if not files then return result end
  for _, f in ipairs(luajava.astable(files)) do
    if f.isDirectory() then
      if recursive then
        for _, sub in ipairs(M.list(tostring(f), true)) do
          result[#result + 1] = sub
        end
      end
     else
      result[#result + 1] = tostring(f)
    end
  end
  return result
end

--- 目录下所有文件的大小总和（字节）
--- @param path string
--- @return number
function M.getDirSize(path)
  local total = 0
  for _, p in ipairs(M.list(path, true)) do
    total = total + File(p).length()
  end
  return total
end

function M.size(path)
  return File(path).length()
end

function M.getAppDir(subPath)
  local base = activity.getExternalFilesDir(nil).toString()
  if subPath then return base .. "/Hydrogen/" .. subPath end
  return base
end

function M.getCacheDir()
  return activity.cacheDir
end

function M.sanitizeForFilename(name)
  local illegal = {
    ["/"] = "／", [":"] = "：", ["*"] = "＊", ["?"] = "？",
    ['"'] = "＂", ["<"] = "＜", [">"] = "＞", ["|"] = "｜",
    ["\\"] = "＼",
  }
  -- 括号截断 gsub 的第二个返回值（替换计数）
  return (name:gsub("[\\/:*?\"<>|]", illegal))
end

return M
