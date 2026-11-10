-- components/views/list_skeleton.lua
-- 首屏状态共用内容列表的布局管理器和刷新容器

import "android.view.View"
import "android.view.animation.AlphaAnimation"
import "android.view.animation.Animation"
import "androidx.recyclerview.widget.ConcatAdapter"
import "androidx.recyclerview.widget.GridLayoutManager"
import "com.google.android.material.button.MaterialButton"

local Adapter = require("components.adapter.simple_recycler_adapter")
local M = {}

local function messageLayout(message, retry, emptyTitle, emptySubtitle)
  local layout = Helpers.Layout.emptyState({
    icon = Helpers.Static.materialIcon(message and "twotone_refresh" or "twotone_inbox"),
    iconTint = AppTheme.colors.primary,
    title = message and "加载失败" or emptyTitle or "暂无内容",
    subtitle = message or emptySubtitle or "稍后再来看看",
  })
  layout.visibility = View.VISIBLE
  layout.padding = AppSpacing.xl
  layout[#layout + 1] = {
    MaterialButton,
    layout_marginTop = AppSpacing.xl,
    minHeight = "48dp",
    text = message and "重新加载" or "刷新",
    onClick = retry,
  }
  return layout
end

--- @param rv RecyclerView
--- @param adapter LuaCustRecyclerAdapter
--- @param retry function
--- @param emptyTitle string|nil
--- @param emptySubtitle string|nil
--- @return table
function M.attach(rv, adapter, retry, emptyTitle, emptySubtitle)
  local state = { adapter = adapter }

  local function currentConcat()
    local cur = rv.adapter
    if cur and luajava.instanceof(cur, ConcatAdapter) then return cur end
    return nil
  end

  -- 在 ConcatAdapter 内定位内容 adapter，便于把状态段紧跟其后插入并保留 header/footer。
  local function insertInConcat(concat, statusAdapter)
    local list = concat.getAdapters()
    local count = list.size()
    local index = count
    for i = 0, count - 1 do
      if list.get(i) == state.adapter then
        index = i + 1
        break
      end
    end
    concat.addAdapter(index, statusAdapter)
    state.concat = concat
  end

  local function restore()
    if not state.current then return end
    rv.clearAnimation()
    if state.spans then
      rv.layoutManager.spanCount = state.spans
      state.spans = nil
    end
    if state.concat then
      state.concat.removeAdapter(state.current)
      state.concat = nil
     elseif rv.adapter == state.current then
      rv.adapter = state.adapter
    end
    state.current = nil
  end

  local function mount(statusAdapter, animate)
    local concat = currentConcat()
    state.current = statusAdapter
    if concat then
      insertInConcat(concat, statusAdapter)
     else
      rv.adapter = statusAdapter
      if animate then
        local fade = AlphaAnimation(1, 0.55)
        fade.duration = 800
        fade.repeatCount = Animation.INFINITE
        fade.repeatMode = Animation.REVERSE
        rv.startAnimation(fade)
      end
    end
  end

  function state:show()
    restore()
    local lm = rv.layoutManager
    local spans = luajava.instanceof(lm, GridLayoutManager) and lm.spanCount or 1
    local items = {}
    for i = 1, spans * 8 do items[i] = true end
    local sk = Adapter.new({
      items = items,
      onCreateView = function()
        local view, views = Adapter.inflate(Layouts.cards.skeleton)
        if state.concat then
          local fade = AlphaAnimation(1, 0.55)
          fade.duration = 800
          fade.repeatCount = Animation.INFINITE
          fade.repeatMode = Animation.REVERSE
          view.startAnimation(fade)
        end
        return view, views
      end,
      onBind = function() end,
    })
    mount(sk, true)
  end

  function state:finish(count, message)
    restore()
    if count > 0 then return end
    local lm = rv.layoutManager
    if luajava.instanceof(lm, GridLayoutManager) then
      self.spans = lm.spanCount
      lm.spanCount = 1
    end
    local msg = Adapter.new({
      items = { true },
      onCreateView = function() return Adapter.inflate(messageLayout(message, retry, emptyTitle, emptySubtitle)) end,
      onBind = function() end,
    })
    mount(msg, false)
  end

  function state:hide()
    restore()
  end

  function state:destroy()
    if Helpers.UI.isViewAlive(rv) then
      restore()
      rv.setAdapter(nil)
    end
    state.concat = nil
    state.current = nil
  end

  return state
end

return M
