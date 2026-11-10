-- pages/fragment/settings/settings_fragment.lua
-- 设置页面 Fragment

import "com.google.android.material.slider.Slider"
import "android.view.View"
import "androidx.core.view.ViewCompat"
import "android.content.Intent"
import "android.content.ComponentName"
import "android.content.pm.PackageManager"
import "android.net.Uri"

local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local HomeTabOrderDialog = require("components.dialog.home_tab_order_dialog")
local SettingsActions = require("pages.fragment.settings.settings_actions")
local CustomWebFontDialog = require("components.dialog.custom_web_font_dialog")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")
local TextWatcher = luajava.bindClass("android.text.TextWatcher")

local SettingsFragment = Extensions.Class(BaseFragment, { "settings" })
local SharedDataKeys = Constants.SharedDataKeys
local SettingsConfig = require("pages.fragment.settings.settings_config")
local DIALOGS = SettingsConfig.DIALOGS
local ITEM_LAYOUTS = SettingsConfig.ITEM_LAYOUTS
local settingsConfig = SettingsConfig.settingsConfig
local groupShape = SettingsConfig.groupShape
local clampValue = SettingsConfig.clampValue
local filterSettings = SettingsConfig.filterSettings

function SettingsFragment:ctor()
  self.adapter = nil
  -- 适配器闭包持有 self.items 的引用，过滤时原地更新这张表
  self.items = {}
  -- 全量配置数据，过滤在它的副本上进行
  self.allItems = {}
end

function SettingsFragment:onCreate(params)
  self:buildSettingsData()
end

function SettingsFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.settings.main, self.views)
end

function SettingsFragment:initViews()
  local views = self.views
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.recycler_view },
  })

  Helpers.UI.setupToolbar(views.toolbar, { title = "设置" })
  views.search_input.addTextChangedListener(luajava.createProxy(TextWatcher, {
    beforeTextChanged = function() end,
    onTextChanged = function() end,
    afterTextChanged = self:runIfAlive(function(s)
      local query = tostring(s)
      views.search_clear_btn.visibility = query == "" and View.GONE or View.VISIBLE
      self:applySearchFilter(query)
    end),
  }))
  views.search_clear_btn.onClick = function() views.search_input.text = "" end

  self:initListView()
end

function SettingsFragment:buildSettingsData()
  local list = {}
  for _, config in ipairs(settingsConfig) do
    local item = table.clone(config)
    if item.key == SharedDataKeys.THEME_SETTING then
      item.summary = AppTheme.getThemeDisplayName()
     elseif item.type == "switch" then
      item.checked = Extensions.Config.getBool(item.key)
     elseif item.type == "slider" then
      local value = Extensions.Config.getNumber(item.key, Constants.defaults[item.key])
      item.value = clampValue(value, item.from, item.to)
    end
    table.insert(list, item)
  end
  self.allItems = list
  self:showItems(list)
end

--- 原地更新适配器持有的 items 表并刷新
--- @param list table 要展示的条目列表
function SettingsFragment:showItems(list)
  for i = #self.items, 1, -1 do
    self.items[i] = nil
  end
  for _, it in ipairs(list) do
    self.items[#self.items + 1] = it
  end
  if self.adapter then
    self.adapter.notifyDataSetChanged()
  end
end

--- 按关键词过滤设置项，空关键词恢复全量
--- @param keyword string|nil 搜索框文本
function SettingsFragment:applySearchFilter(keyword)
  keyword = tostring(keyword or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  local items = keyword == "" and self.allItems or filterSettings(self.allItems, keyword)
  self:showItems(items)
  if self.views.empty_view then
    local isEmpty = #items == 0
    self.views.empty_view.visibility = isEmpty and View.VISIBLE or View.GONE
    self.views.recycler_view.visibility = isEmpty and View.GONE or View.VISIBLE
    if isEmpty then
      self.views.empty_title.text = "未找到设置项"
      self.views.empty_subtitle.text = "换个关键词试试"
    end
  end
end

function SettingsFragment:initListView()
  local views = self.views
  if not views.recycler_view then return end

  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item)
      if item.type == "title" then return 0
       elseif item.type == "item" then return 1
       elseif item.type == "switch" then return 2
       elseif item.type == "slider" then return 3
      end
      return 1
    end,
    onCreateView = function(viewType)
      local view, views = SimpleRecyclerAdapter.inflate(ITEM_LAYOUTS[viewType + 1])
      if viewType == 0 then ViewCompat.setAccessibilityHeading(views.title, true) end
      return view, views
    end,
    onBind = function(views, item, position)
      views.title.text = item.title or ""
      if item.type == "title" then return end
      views.card.shapeAppearanceModel = groupShape(self.items, position)

      views.leading_icon.imageBitmap = Helpers.Static.materialIcon(item.icon)
      views.summary.text = item.summary or ""
      views.summary.visibility = item.summary and View.VISIBLE or View.GONE
      if item.type == "item" then
        views.arrow.visibility = item.arrow and View.VISIBLE or View.GONE
        views.card.onClick = function() self:onItemClick(item.key) end
       elseif item.type == "switch" then
        views.switch_btn.checked = item.checked or false
        ViewCompat.setStateDescription(views.card, item.checked and "已开启" or "已关闭")
        views.card.onClick = function()
          local newState = not views.switch_btn.isChecked()
          views.switch_btn.checked = newState
          self:onSwitchChanged(item.key, newState)
        end
       elseif item.type == "slider" then
        views.slider.contentDescription = item.title
        views.slider.clearOnChangeListeners()
        views.slider.clearOnSliderTouchListeners()
        views.slider.valueFrom = item.from
        views.slider.valueTo = item.to
        views.slider.value = item.value or item.from
        if item.step then views.slider.stepSize = item.step end

        local function formatValue(val)
          if item.step then
            return string.format("%.1f", val):gsub("%.0$", "") .. (item.unit or "")
           else
            return string.format("%.0f", val) .. (item.unit or "")
          end
        end

        -- 拖动中只刷 UI，抬手时才写配置与提示
        local dragging = false
        local pendingValue = nil

        views.value.text = formatValue(views.slider.value)
        views.slider.addOnChangeListener(luajava.createProxy(Slider.OnChangeListener, {
          onValueChange = function(slider, value, fromUser)
            if fromUser then
              local saveValue = item.step and tonumber(string.format("%.1f", value)) or math.floor(value + 0.5)
              item.value = saveValue
              views.value.text = formatValue(saveValue)
              if dragging then
                pendingValue = saveValue
               else
                -- 无障碍与按键改值不走触摸回调，当场写入
                self:onSliderChanged(item.key, saveValue)
              end
            end
          end
        }))
        views.slider.addOnSliderTouchListener(luajava.createProxy(Slider.OnSliderTouchListener, {
          onStartTrackingTouch = function()
            dragging = true
            pendingValue = nil
          end,
          onStopTrackingTouch = function()
            dragging = false
            if pendingValue then
              self:onSliderChanged(item.key, pendingValue)
              pendingValue = nil
            end
          end
        }))
      end
    end
  })

  views.recycler_view.adapter = self.adapter
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
end

-- 更新 items 中的开关状态（单个）
function SettingsFragment:updateItemChecked(key, value)
  self:updateMultipleItems({ [key] = value })
end

-- 批量更新多个开关项的 UI 状态
function SettingsFragment:updateMultipleItems(updates)
  if not self.adapter then return end

  -- 过滤结果和全量列表共享条目，隐藏的互斥项也需要同步。
  for _, item in ipairs(self.allItems) do
    if updates[item.key] ~= nil then item.checked = updates[item.key] end
  end
  for i, item in ipairs(self.items) do
    if updates[item.key] ~= nil then self.adapter.notifyItemChanged(i - 1) end
  end
end

function SettingsFragment:onSwitchChanged(key, value)
  -- 互斥逻辑：夜间模式和自动跟随系统互斥
  if key == SharedDataKeys.NIGHT_MODE then
    if value and Extensions.Config.getBool(SharedDataKeys.AUTO_NIGHT_MODE) then
      Extensions.Config.set(SharedDataKeys.AUTO_NIGHT_MODE, false)
      self:updateMultipleItems({ [SharedDataKeys.AUTO_NIGHT_MODE] = false })
      tip("已自动关闭「自动跟随系统」")
    end
    Extensions.Config.set(key, value)
    self:updateItemChecked(key, value)
    Helpers.BottomDialog.confirm("更改夜间模式可能需要重启才能完全生效，是否立即应用？", function()
      AppTheme.applyNightMode()
    end)
   elseif key == SharedDataKeys.AUTO_NIGHT_MODE then
    if value and Extensions.Config.getBool(SharedDataKeys.NIGHT_MODE) then
      Extensions.Config.set(SharedDataKeys.NIGHT_MODE, false)
      self:updateMultipleItems({ [SharedDataKeys.NIGHT_MODE] = false })
      tip("已自动关闭「夜间模式」")
    end
    Extensions.Config.set(key, value)
    self:updateItemChecked(key, value)
    Helpers.BottomDialog.confirm("更改自动夜间模式可能需要重启才能完全生效，是否立即应用？", function()
      AppTheme.applyNightMode()
    end)
   elseif key == SharedDataKeys.OLED_MODE then
    Extensions.Config.set(SharedDataKeys.OLED_MODE, value)
    self:updateItemChecked(key, value)
    if value then
      tip("OLED纯黑模式仅在夜间模式下生效，如若无效果请先开启夜间模式。")
    end
    Helpers.BottomDialog.confirm("更改OLED模式需要重启应用才能完全生效，是否立即重启？", function()
      activity.recreate()
    end)

   elseif key == SharedDataKeys.SWITCH_WEBVIEW then
    if value then
      local pkg = "com.android.chrome"
      local pm = activity.packageManager
      local installed = pcall(function() return pm.getPackageInfo(pkg, 0) end)
      if not installed then
        Extensions.Config.set(key, false)
        self:updateItemChecked(key, false)
        tip("请先安装谷歌浏览器")
        return
      end
      Helpers.MaterialDialog.show({
        title = "提示",
        message = "切换后将使用谷歌浏览器WebView，请手动下载\n该功能仅提供给无法升级WebView使用",
        positiveText = "我知道了",
        cancelable = false,
      })
      tip("重启App后生效")
      Extensions.Config.set(key, value)
      self:updateItemChecked(key, value)
     else
      Extensions.Config.set(key, false)
      self:updateItemChecked(key, false)
    end

   else
    Extensions.Config.set(key, value)
    self:updateItemChecked(key, value)
    -- 其他 tip 提示
    if key == SharedDataKeys.PARALLEL_WORLD then
      tip(value and "平行世界已开启，重启生效" or "平行世界已关闭，重启生效")
     elseif key == SharedDataKeys.PREDICTIVE_BACK then
      tip(value and "预测性返回已开启，重启生效" or "预测性返回已关闭，重启生效")
     elseif key == SharedDataKeys.DEBUG_MODE then
      tip(value and "调试模式已开启，重启生效" or "调试模式已关闭，重启生效")
     elseif key == SharedDataKeys.NO_IMAGE then
      tip(value and "无图模式已开启，下次刷新生效" or "无图模式已关闭，下次刷新生效")
     elseif key == SharedDataKeys.AUTO_OPEN_CLIPBOARD then
      tip(value and "自动打开剪贴板链接已开启，重启生效" or "自动打开剪贴板链接已关闭，重启生效")
    end
  end
end

function SettingsFragment:onSliderChanged(key, value)
  Extensions.Config.set(key, value)
  if key == SharedDataKeys.FEED_CACHE then
    if not self.cacheTipShown then
      self.cacheTipShown = true
      Extensions.Config.set(SharedDataKeys.FEED_CACHE_TIP, false)
      Helpers.MaterialDialog.show({
        title = "提示",
        message = "是否开启重复内容去重提示？本提示仅在每次进入设置页时显示一次",
        cancelable = false,
        positiveText = "保持关闭",
        neutralText = "开启",
        onNeutral = function()
          Extensions.Config.set(SharedDataKeys.FEED_CACHE_TIP, true)
          tip("已开启")
        end,
      })
    end
    tip("设置为0即关闭缓存推荐以实现去重，知乎仅对重度使用用户推荐流添加重复数据\nEMMC设备推荐关闭该选项以使加载更流畅")
   elseif key == SharedDataKeys.SCROLL_SENSE then
    tip("左右滑动倍数阈值已设置为 " .. string.format("%.1f", value) .. " 倍")
  end
end

function SettingsFragment:onItemClick(key)
  local handlers = {
    block_words = function() self:showBlockWordsDialog() end,
    custom_web_font = function() CustomWebFontDialog.show() end,
    home_layout = function() HomeTabOrderDialog.show() end,
    follow_default_tab = function() self:showStartFollowDialog() end,
    home_location = function() self:showHomeLocationDialog() end,
    clear_cache = function() self:clearCache() end,
    [SharedDataKeys.THEME_SETTING] = function() Router.go(Routes.theme_picker) end,
    page_layout = function() Router.go(Routes.page_layout) end,
    about = function() Router.go(Routes.about) end,
    manage_storage = function() self:manageStorage() end,
  }
  local handler = handlers[key]
  if handler then handler() end
end

function SettingsFragment:manageStorage()
  local resolveIntent = Intent(Intent.ACTION_GET_CONTENT)
  resolveIntent.type = "text/plain"
  resolveIntent.addCategory(Intent.CATEGORY_OPENABLE)
  local info = activity.packageManager.resolveActivity(resolveIntent, PackageManager.MATCH_DEFAULT_ONLY)

  if not info or not info.activityInfo then
    tip("无法找到系统文件管理器，请手动管理存储空间")
    return
  end

  local packageName = info.activityInfo.packageName
  local targetIntent = Intent()
  targetIntent.type = "*/*"
  local uri = Uri.parse("content://com.android.externalstorage.documents/document/primary%3AAndroid%2Fdata%2F" .. activity.packageName .. "%2Ffiles")
  targetIntent.data = uri
  targetIntent.action = Intent.ACTION_VIEW
  local componentName = ComponentName(packageName, "com.android.documentsui.files.FilesActivity")
  targetIntent.component = componentName

  local success, err = pcall(function() activity.startActivity(targetIntent) end)
  if success then
    tip("已跳转，请自行管理")
   else
    tip("启动失败：" .. tostring(err))
  end
end

function SettingsFragment:showBlockWordsDialog()
  SettingsActions.showInputDialog({
    title = "屏蔽词",
    layout = DIALOGS.block_words,
    current = Extensions.Config.getString(SharedDataKeys.BLOCK_WORDS),
    key = SharedDataKeys.BLOCK_WORDS,
  })
end

function SettingsFragment:showStartFollowDialog()
  SettingsActions.showSingleChoice({
    title = "关注默认选中",
    items = {
      { key = "recommend", name = "精选" },
      { key = "timeline", name = "最新" },
      { key = "pin", name = "想法" },
    },
    current = Extensions.Config.getString(SharedDataKeys.FOLLOW_DEFAULT_TAB, "recommend"),
    key = SharedDataKeys.FOLLOW_DEFAULT_TAB,
    tip = "已设置，重启生效",
  })
end

function SettingsFragment:showHomeLocationDialog()
  local headers = Headers["defaultHead"] or {}
  NetWork.get("https://api.zhihu.com/feed-root/sections/cityList", headers, self:runIfAlive(function(code, content)
    if code ~= 200 then
      tip("获取城市列表失败")
      return
    end

    local ok, data = pcall(json.decode, content)
    local infos = ok and type(data) == "table" and data.result_info
    if not infos then
      tip("城市列表解析失败")
      return
    end
    local cities = {}
    for _, v in ipairs(infos) do
      local names = {}
      for _, city in ipairs(v.city_info_list or {}) do
        table.insert(names, city.city_name)
      end
      table.insert(cities, v.city_key .. "\n" .. table.concat(names, " "))
    end
    local showContent = table.concat(cities, "\n\n")
    local views = {}

    local ref
    ref = Helpers.MaterialDialog.show({
      title = "修改城市",
      view = loadlayout(DIALOGS.home_location, views),
      onPositive = function()
        local city = views.edit.text:gsub("%s+", "")
        if city == "" then
          tip("请输入城市名")
          return false
        end
        if not showContent:find(city, 1, true) then
          tip("不支持的城市")
          return false
        end
        local postData = '{"city":"' .. city .. '"}'
        NetWork.post("https://api.zhihu.com/feed-root/sections/saveUserCity", postData, Headers.post, self:runIfAlive(function(code)
          if code == 200 then
            tip("修改成功，重启生效")
            ref.dialog.dismiss()
         else
            tip("修改失败")
          end
        end))
        return false
      end,
      negativeText = "取消",
    })

    views.city_list.text = showContent
  end))
end

function SettingsFragment:clearCache()
  SettingsActions.clearCache()
end

function SettingsFragment:onDestroy()
  if self.adapter then
    self.adapter = nil
  end
end

return SettingsFragment
