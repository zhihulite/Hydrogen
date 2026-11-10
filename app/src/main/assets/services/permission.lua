-- services/permission.lua
-- 权限申请

local M = {}

import "androidx.core.app.ActivityCompat"
import "androidx.activity.result.contract.ActivityResultContracts"
import "android.content.pm.PackageManager"

local launcher = nil
local pendingQueue = {}

function M.check(permission)
  return ActivityCompat.checkSelfPermission(activity, permission) == PackageManager.PERMISSION_GRANTED
end

-- 启动期注册（经 core/init 调用，处于 Activity STARTED 前的注册窗口）
function M.init()
  if not launcher then
    launcher = activity.registerForActivityResult(
    ActivityResultContracts.RequestPermission(),
    function(granted)
      local next = table.remove(pendingQueue, 1)
      if next and next.callback then next.callback(granted) end
    end
    )
  end
end

function M.request(permission, callback, rationale)
  if M.check(permission) then
    if callback then callback(true) end
    return
  end

  if rationale then
    Helpers.MaterialDialog.show({
      title = rationale.title or "权限说明",
      message = rationale.message or "需要此权限才能继续使用该功能",
      positiveText = "授权",
      onPositive = function()
        M.launch(permission, callback)
      end,
      negativeText = "取消",
      onNegative = function()
        if callback then callback(false) end
      end,
      -- 返回键或点击弹窗外部走 cancel，同样要回调结果，避免调用方悬挂等待
      onCancel = function()
        if callback then callback(false) end
      end,
    })
   else
    M.launch(permission, callback)
  end
end

function M.launch(permission, callback)
  table.insert(pendingQueue, { permission = permission, callback = callback })
  if not launcher then
    error("必须在 onCreate 或 onStart 前调用一次 permission 的 init 方法")
  end
  launcher.launch(permission)
end

return M