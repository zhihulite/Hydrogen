-- core/app_info.lua
-- app信息管理


local M = {}

M.name = "Hydrogen"
M.packageName = activity.packageName
local packageInfo = activity.packageManager.getPackageInfo(activity.packageName, 0)
M.versionName = packageInfo.versionName
M.versionCode = packageInfo.versionCode

function M.getIgnoredVersion()
  return Extensions.Config.getString(Constants.SharedDataKeys.IGNORED_VERSION, "")
end

function M.setIgnoredVersion(version)
  Extensions.Config.set(Constants.SharedDataKeys.IGNORED_VERSION, tostring(version))
end

function M.clearIgnoredVersion()
  Extensions.Config.delete(Constants.SharedDataKeys.IGNORED_VERSION)
end

local isChecking = false

--- 比较版本名，remote 大于 local 时返回 true
--- @param remote string 远端版本名
--- @param localVersion string 本地版本名
--- @return boolean
local function compareVersionName(remote, localVersion)
  local function parts(v)
    local list = {}
    for n in tostring(v):gmatch("%d+") do
      list[#list + 1] = tonumber(n)
    end
    return list
  end

  local a, b = parts(remote), parts(localVersion)
  for i = 1, math.max(#a, #b) do
    local x, y = a[i] or 0, b[i] or 0
    if x ~= y then return x > y end
  end
  return false
end

--- 检查更新
--- @param callback function|nil 回调 (hasNew, msg, result)
--- @param silent boolean|nil true 时只回调、不弹提示
function M.checkUpdate(callback, silent)
  if isChecking then
    tip("正在检测中")
    return
  end

  isChecking = true

  local update_api = "https://api.github.com/repos/zhihulite/Hydrogen/releases/latest"
  local started = NetWork.get(update_api, { ["User-Agent"] = "Hydrogen", ["Accept"] = "application/vnd.github+json" }, function(code, content)
    isChecking = false
    if code ~= 200 then
      if not silent then tip("检测更新失败，请检查网络连接") end
      return
    end

    local ok, release = pcall(json.decode, content)
    if not ok or type(release) ~= "table" or not release.tag_name then
      if not silent then tip("解析更新信息失败") end
      return
    end

    local updateVersion = release.tag_name:match("v([%d%.]+)")
    local updateVersionName = updateVersion or release.name or release.tag_name
    local updateInfo = release.body or "暂无更新说明"
    local updateUrl = release.html_url
    local assets = release.assets or {}
    for _, asset in ipairs(assets) do
      if type(asset.name) == "string" and asset.name:match("%.apk$") and asset.browser_download_url then
        updateUrl = asset.browser_download_url
        break
      end
    end

    local hasNewVersion = updateVersion ~= nil and compareVersionName(updateVersion, M.versionName)
    if callback then
      callback(hasNewVersion, hasNewVersion and "发现新版本" or "已是最新版本", {
        hasNew = hasNewVersion,
        version = updateVersion,
        versionName = updateVersionName,
        info = updateInfo,
        url = updateUrl,
      })
    end
  end)

  -- canLoad 被置 false 时 NetWork.get 同步返回 false 且不触发回调，此处复位检测标记
  if started == false then
    isChecking = false
  end
end

function M.showUpdateDialog(force)
  M.checkUpdate(function(hasNew, msg, result)
    -- 检测是异步的，宿主 Activity 可能已结束，此时不能再弹窗
    if activity.isFinishing() or activity.isDestroyed() then
      return
    end
    if hasNew then
      -- 有新版本
      if not force then
        local ignoredVersion = M.getIgnoredVersion()
        if ignoredVersion and ignoredVersion == result.version then
          return
        end
      end
      local versionStr = result.versionName or result.version
      local message = string.format("发现新版本 %s\n\n%s", versionStr, result.info or "")

      local opts = {
        title = "发现新版本",
        message = message,
        positiveText = "立即更新",
        onPositive = function()
          if result.url then
            Helpers.UI.openUrl(result.url)
          end
        end,
        negativeText = "取消",
      }
      if not force then
        opts.neutralText = "忽略此版本"
        opts.onNeutral = function()
          M.setIgnoredVersion(result.version)
          tip("已忽略版本 " .. versionStr)
        end
      end
      Helpers.MaterialDialog.show(opts)
     else
      -- 已是最新版本，只有手动检查才提示
      if force then
        Helpers.BottomDialog.confirm("当前已是最新正式版\n\n是否前往 GitHub Actions 下载测试版？", function()
          Helpers.UI.openUrl("https://github.com/zhihulite/Hydrogen/actions")
        end)
      end
    end
  end, not force)
end

return M
