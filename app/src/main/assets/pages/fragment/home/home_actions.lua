-- pages/fragment/home/home_actions.lua
-- 首页抽屉动作：特殊页分发、更多选项、抽屉边缘手势

import "java.lang.Runnable"

local M = {}

--- 特殊页分发
--- @param pageName string 页面名
--- @param onMore function 「更多」入口回调
function M.handleSpecialPage(pageName, onMore)
  local actions = {
    ["通知"] = function() Router.go(Routes.browser, { url = "https://www.zhihu.com/notifications" }) end,
    ["更多"] = onMore,
    ["本地"] = function() Router.go(Routes.local_list) end,
    ["历史"] = function() Router.go(Routes.history) end,
    ["设置"] = function() Router.go(Routes.settings) end,
  }
  if actions[pageName] then actions[pageName]() end
end

--- 更多选项对话框
function M.showMoreOptionsDialog()
  local options = { "私信", "知乎账号设置", "屏蔽用户管理", "圆桌", "专题", "提问", "反馈", "关于" }
  local urls = {
    "https://www.zhihu.com/messages",
    "https://www.zhihu.com/settings/account", "block_manage",
    "https://www.zhihu.com/appview/roundtable", "https://www.zhihu.com/appview/special", "ask", "feedback", "about",
  }
  local selectedIndex = 1
  Helpers.MaterialDialog.show({
    title = "请选择",
    choice = options,
    choiceSelected = 0,
    onChoice = function(index) selectedIndex = index end,
    positiveText = "确定",
    onPositive = function()
      local url = urls[selectedIndex]
      if url == "feedback" then
        Router.go(Routes.feedback)
     elseif url == "about" then
        Router.go(Routes.about)
     elseif url == "block_manage" then
        Router.go(Routes.people_list, { title = "屏蔽用户列表", id = "self", type = "block_all" })
     elseif url == "ask" then
        Router.go(Routes.browser, { url = "https://www.zhihu.com", type = "ask", ua = "pc" })
       else
        Router.go(Routes.browser, { url = url })
      end
    end,
    negativeText = "取消",
  })
end

--- 扩大抽屉边缘响应区域
--- @param drawer View DrawerLayout
function M.setupDrawerEdge(drawer)
  if not drawer then return end
  local drawerClass = drawer.class
  local leftDraggerField = drawerClass.getDeclaredField("mLeftDragger")
  leftDraggerField.accessible = true
  local viewDragHelper = leftDraggerField.get(drawer)
  local edgeSizeField = viewDragHelper.class.getDeclaredField("mDefaultEdgeSize")
  edgeSizeField.accessible = true
  edgeSizeField.setInt(viewDragHelper, int(Helpers.UI.screenWidth()))
  local touchSlopField = viewDragHelper.class.getDeclaredField("mTouchSlop")
  touchSlopField.accessible = true
  touchSlopField.setInt(viewDragHelper, int(touchSlopField.getInt(viewDragHelper) * 4))
  local leftCallbackField = drawerClass.getDeclaredField("mLeftCallback")
  leftCallbackField.accessible = true
  local dragCallback = leftCallbackField.get(drawer)
  local peekRunnableField = dragCallback.class.getDeclaredField("mPeekRunnable")
  peekRunnableField.accessible = true
  peekRunnableField.set(dragCallback, luajava.createProxy(Runnable, { run = function() end }))
end

return M
