-- components/dialog/home_tab_order_dialog.lua
-- 主页 Tab 排序弹窗：拖拽调整启用的 Tab 顺序并单选主页

local M = {}

import "android.view.View"
import "androidx.recyclerview.widget.ItemTouchHelper"

local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

local SharedDataKeys = Constants.SharedDataKeys

local LAYOUTS = {
  dialog = Layouts.pages.settings.dialogs.home_tab_order,
  tab_header = Layouts.pages.settings.items.home_tab_header,
  tab_item = Layouts.pages.settings.items.home_tab_item,
}

-- HOME_TAB_ORDER 形如 "推荐,热榜,关注,推荐"：逗号分隔的启用 Tab 顺序，末位重复的那项是主页。
-- 列表把「已启用」「未开启」两个分组标题行与 Tab 项混排，标题行只有 header 字段、没有 title。
local function buildPageData(config)
  local enabledTabs = {}
  for tab in config:gmatch("[^,]+") do
    table.insert(enabledTabs, tab)
  end
  local homeTab = table.remove(enabledTabs)

  local restTabs = { ["推荐"] = true, ["想法"] = true, ["热榜"] = true, ["关注"] = true }
  for _, item in ipairs(enabledTabs) do
    restTabs[item] = nil
  end

  local pageData = {}
  table.insert(pageData, { header = "已启用" })
  for _, item in ipairs(enabledTabs) do
    table.insert(pageData, { title = item, isHome = (item == homeTab) })
  end
  table.insert(pageData, { header = "未开启" })
  for tab in pairs(restTabs) do
    table.insert(pageData, { title = tab, isHome = false })
  end
  return pageData
end

-- 「未开启」标题行之前的 Tab 按列表顺序写入配置，末位再追加一次主页名
local function saveOrder(pageData)
  local selected, conf = nil, {}
  for _, v in ipairs(pageData) do
    if v.title then
      table.insert(conf, v.title)
      if v.isHome then selected = v.title end
     elseif v.header == "未开启" then break
    end
  end
  if #conf < 2 or not selected then
    tip("需至少开启两页且选一个主页")
    return false
  end
  table.insert(conf, selected)
  Extensions.Config.set(SharedDataKeys.HOME_TAB_ORDER, table.concat(conf, ","))
  tip("保存成功，下次启动生效")
  return true
end

--- 显示主页 Tab 排序弹窗，保存后写入 HOME_TAB_ORDER 配置
function M.show()
  local pageData = buildPageData(Extensions.Config.getString(SharedDataKeys.HOME_TAB_ORDER))
  local dialogViews = {}
  local adapter

  local function resetToDefault()
    table.clear(pageData)
    for i, item in ipairs(buildPageData(Constants.defaults[SharedDataKeys.HOME_TAB_ORDER])) do
      pageData[i] = item
    end
    adapter.notifyDataSetChanged()
    tip("已恢复默认，保存后生效")
  end

  -- 校验失败时保留已排好的顺序。
  Helpers.MaterialDialog.show({
    title = "主页栏目顺序",
    view = loadlayout(LAYOUTS.dialog, dialogViews),
    positiveText = "保存",
    onPositive = function()
      if saveOrder(pageData) then return true end
      return false
    end,
    negativeText = "取消",
    neutralText = "恢复默认",
    onNeutral = function()
      resetToDefault()
      return false
    end,
  })

  adapter = SimpleRecyclerAdapter.new({
    items = pageData,
    getItemViewType = function(pos, item)
      return item.header and 1 or 0
    end,
    onCreateView = function(viewType)
      if viewType == 1 then
        return SimpleRecyclerAdapter.inflate(LAYOUTS.tab_header)
       else
        return SimpleRecyclerAdapter.inflate(LAYOUTS.tab_item)
      end
    end,
    onBind = function(views, item, position, holder, adapter)
      if item.header then
        views.header.text = item.header
       else
        views.title.text = item.title
        views.radio.checked = item.isHome
        views.subtitle.visibility = item.isHome and View.VISIBLE or View.GONE
        -- 单选主页：点中项与原选中项各自局部刷新，位置按 holder 的实时下标取
        views.itemRoot.onClick = function()
          local currentPos = holder.getAdapterPosition()
          if currentPos == -1 then return end
          for i = 1, currentPos do
            if pageData[i].header == "未开启" then
              tip("请先将栏目拖到已启用分组")
              return
            end
          end

          local currentHomeIndex = nil
          for i, v in ipairs(pageData) do
            if v.title and v.isHome then
              currentHomeIndex = i
              break
            end
          end
          if currentHomeIndex == currentPos + 1 then return end

          if currentHomeIndex then
            pageData[currentHomeIndex].isHome = false
            adapter.notifyItemChanged(currentHomeIndex - 1)
          end

          item.isHome = true
          adapter.notifyItemChanged(currentPos)
        end
      end
    end,
  })

  local dragCallback = luajava.override(ItemTouchHelper.Callback, {
    -- 拖过「未开启」标题可在两组之间移动栏目。
    getMovementFlags = function(super, recyclerView, viewHolder)
      local pos = viewHolder.adapterPosition
      if pos <= 0 or pageData[pos + 1].header then return int(0) end
      return int(ItemTouchHelper.Callback.makeMovementFlags(ItemTouchHelper.UP | ItemTouchHelper.DOWN, 0))
    end,
    canDropOver = function(super, recyclerView, current, target)
      return target.adapterPosition > 0
    end,
    onMove = function(super, recyclerView, viewHolder, target)
      local from = viewHolder.adapterPosition + 1
      local to = target.adapterPosition + 1
      if from == to or from <= 1 or to <= 1 then return false end

      local moved = table.remove(pageData, from)
      table.insert(pageData, to, moved)
      adapter.notifyItemMoved(from - 1, to - 1)
      if moved.isHome and from < to then
        for i = from, to - 1 do
          if pageData[i].header == "未开启" then
            moved.isHome = false
            adapter.notifyItemChanged(to - 1)
            break
          end
        end
      end
      return true
    end,
  })

  ItemTouchHelper(dragCallback).attachToRecyclerView(dialogViews.recycler)

  dialogViews.recycler.layoutManager = SafeLinearLayoutManager(activity)
  dialogViews.recycler.adapter = adapter
end

return M
