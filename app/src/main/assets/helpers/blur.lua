-- helpers/blur.lua
-- 窗口内容高斯模糊，按窗口计数复用动画

import "android.os.Build"
import "android.animation.ValueAnimator"
import "android.graphics.Shader"

local M = {}

local BLUR_RADIUS = 15
local BLUR_DURATION = 200

-- RenderEffect 自 Android 12 起提供，低版本上不存在该类
local RenderEffect = Build.VERSION.SDK_INT >= 31 and luajava.bindClass("android.graphics.RenderEffect") or nil

-- 已加模糊的窗口，每项 { view = decorView, count = 弹出中的对话框数, animator }
local blurStates = {}

local function findBlurState(decorView)
  for i, state in ipairs(blurStates) do
    if state.view == decorView then return state, i end
  end
end

--- 窗口内容高斯模糊渐入，该窗口已在模糊中时只累计计数
---@param decorView View|nil 要模糊的窗口 decorView，缺省为当前 activity
function M.blurIn(decorView)
  if not RenderEffect then return end
  decorView = decorView or activity.getWindow().getDecorView()
  -- 宿主 activity 已销毁的对话框不会再回调 dismiss，其窗口已不存在，记录直接丢弃
  for i = #blurStates, 1, -1 do
    if not blurStates[i].view.isAttachedToWindow then table.remove(blurStates, i) end
  end
  local state = findBlurState(decorView)
  if state then
    state.count = state.count + 1
    return
  end
  local radii = luajava.newArray(float, 2)
  radii[0] = 0
  radii[1] = BLUR_RADIUS
  local animator = ValueAnimator.ofFloat(radii)
  animator.setDuration(BLUR_DURATION)
  animator.addUpdateListener(luajava.createProxy(ValueAnimator.AnimatorUpdateListener, {
    onAnimationUpdate = function(animation)
      local radius = animation.animatedFraction * BLUR_RADIUS
      -- Skia 在半径为 0 时无法分配原生指针
      if radius > 0.01 then
        decorView.setRenderEffect(RenderEffect.createBlurEffect(radius, radius, Shader.TileMode.CLAMP))
       else
        decorView.setRenderEffect(nil)
      end
    end,
  }))
  animator.start()
  blurStates[#blurStates + 1] = { view = decorView, count = 1, animator = animator }
end

--- 与 blurIn 成对调用，该窗口最后一个对话框关闭时移除模糊
---@param decorView View|nil 同 blurIn
function M.blurOut(decorView)
  local state, index = findBlurState(decorView or activity.getWindow().getDecorView())
  if not state then return end
  state.count = state.count - 1
  if state.count > 0 then return end
  table.remove(blurStates, index)
  state.animator.cancel()
  state.view.setRenderEffect(nil)
end

return M
