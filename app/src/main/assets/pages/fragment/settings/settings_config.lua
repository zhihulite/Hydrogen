-- pages/fragment/settings/settings_config.lua
-- 设置项定义、分组形状与过滤逻辑

local ShapeAppearanceModel = luajava.bindClass("com.google.android.material.shape.ShapeAppearanceModel")
local SharedDataKeys = Constants.SharedDataKeys

-- 直接获取主题中的 ShapeAppearanceModel
local function getShapeModelFromAttr(attrName)
  local ok, resourceId = pcall(function() return Helpers.Resources.app.attr[attrName] end)
  if ok and resourceId and resourceId ~= 0 then
    return ShapeAppearanceModel.builder(activity, resourceId, 0).build()
  end
  return ShapeAppearanceModel.builder().setAllCornerSizes(dp2px(16)).build()
end

-- 分组边界由当前可见条目决定，搜索后复用同一组主题形状。
local shapeModels = {
  top = getShapeModelFromAttr("listItemShapeAppearanceFirst"),
  middle = getShapeModelFromAttr("listItemShapeAppearanceMiddle"),
  bottom = getShapeModelFromAttr("listItemShapeAppearanceLast"),
  single = getShapeModelFromAttr("listItemShapeAppearanceSingle"),
}

-- RecyclerView 的 position 从 0 开始，两侧的标题和列表端点都是组边界。
local function groupShape(items, position)
  local prev = items[position]
  local nextItem = items[position + 2]
  local isFirst = not prev or prev.type == "title"
  local isLast = not nextItem or nextItem.type == "title"
  if isFirst then return isLast and shapeModels.single or shapeModels.top end
  return isLast and shapeModels.bottom or shapeModels.middle
end

local DIALOGS = {
  block_words = Layouts.pages.settings.dialogs.block_words,
  home_location = Layouts.pages.settings.dialogs.home_location,
}

local ITEM_LAYOUTS = {
  Layouts.pages.settings.items.title,
  Layouts.pages.settings.items.item_card,
  Layouts.pages.settings.items.switch_card,
  Layouts.pages.settings.items.slider_card,
}

-- 设置项配置
local settingsConfig = {
  { type = "title", title = "外观与主题" },
  { type = "item", icon = "palette", title = "主题色", summary = "更换应用强调色", key = SharedDataKeys.THEME_SETTING, arrow = true },
  { type = "item", icon = "dashboard", title = "页面布局", summary = "字号、页边距与卡片间距，可实时预览", key = "page_layout", arrow = true },
  { type = "switch", icon = "dark_mode", title = "夜间模式", summary = "手动切换深色界面", key = SharedDataKeys.NIGHT_MODE },
  { type = "switch", icon = "contrast", title = "跟随系统深色模式", summary = "深浅色与系统设置保持一致", key = SharedDataKeys.AUTO_NIGHT_MODE },
  { type = "switch", icon = "circle", title = "OLED 纯黑", summary = "深色界面下背景改为纯黑", key = SharedDataKeys.OLED_MODE },
  { type = "item", icon = "text_fields", title = "自定义网页字体", summary = "网页内使用本地 ttf 字体", key = "custom_web_font", arrow = true },

  { type = "title", title = "浏览与内容" },
  { type = "switch", icon = "hide_image", title = "无图模式", summary = "列表与文章不加载网络图片", key = SharedDataKeys.NO_IMAGE },
  { type = "switch", icon = "wifi", title = "智能无图", summary = "移动网络下提醒切换无图", key = SharedDataKeys.SMART_NO_IMAGE },
  { type = "item", icon = "block", title = "屏蔽词", summary = "过滤含关键词的列表内容", key = "block_words", arrow = true },
  { type = "switch", icon = "fire", title = "关闭热门搜索", summary = "搜索页不展示热门词", key = SharedDataKeys.CLOSE_HOT_SEARCH },

  { type = "title", title = "回答页" },
  { type = "switch", icon = "article", title = "回答单页", summary = "关闭左右滑切换，一次只看一条回答", key = SharedDataKeys.ANSWER_SINGLE_PAGE },
  { type = "switch", icon = "code", title = "代码块自动换行", summary = "过长时换行显示，关闭则横向滑动查看", key = SharedDataKeys.CODE_WRAP },
  { type = "slider", icon = "swipe", title = "滑动翻页灵敏度", summary = "左右滑切换回答的触发倍数", key = SharedDataKeys.SCROLL_SENSE, from = 0.5, to = 5, unit = "倍", step = 0.1 },
  { type = "switch", icon = "volume_up", title = "音量键切换回答", summary = "用音量键代替左右滑", key = SharedDataKeys.VOLUME_SWITCH_TAB },
  { type = "switch", icon = "keyboard_arrow_up", title = "悬浮滚动按钮", summary = "回答页显示上下滚动按钮", key = SharedDataKeys.SHOW_VIRTUAL_SCROLL },

  { type = "title", title = "界面与手势" },
  { type = "switch", icon = "tablet", title = "平行世界", summary = "平板双栏布局，重启生效", key = SharedDataKeys.PARALLEL_WORLD },
  { type = "switch", icon = "arrow_back", title = "预见性返回", summary = "返回手势中预览上一个页面", key = SharedDataKeys.PREDICTIVE_BACK },
  { type = "switch", icon = "animation", title = "简洁动画", summary = "关闭页面共享元素转场", key = SharedDataKeys.USE_SIMPLE_ANIMATION },

  { type = "title", title = "数据与存储" },
  { type = "slider", icon = "delete_history", title = "推荐去重窗口", summary = "记住已读推荐用于去重，0 为关闭", key = SharedDataKeys.FEED_CACHE, from = 0, to = 200, unit = "条", step = 1 },
  { type = "switch", icon = "bolt", title = "自动清理缓存", summary = "启动时清理过期缓存", key = SharedDataKeys.AUTO_CLEAN_CACHE },
  { type = "item", icon = "delete", title = "清理缓存", summary = "立即清除缓存文件", key = "clear_cache", arrow = true },
  { type = "item", icon = "folder", title = "管理应用存储", summary = "用系统文件管理器打开数据目录", key = "manage_storage", arrow = true },
  { type = "switch", icon = "content_paste", title = "自动打开剪贴板链接", summary = "检测到知乎链接时询问是否打开", key = SharedDataKeys.AUTO_OPEN_CLIPBOARD },

  { type = "title", title = "主页" },
  { type = "switch", icon = "hide_image", title = "热榜不显示封面", summary = "热榜条目只保留文字", key = SharedDataKeys.HOT_CLOSE_IMAGE },
  { type = "switch", icon = "fire", title = "热榜不显示热度", summary = "隐藏热榜的热度数值", key = SharedDataKeys.HOT_CLOSE_HOTNESS },
  { type = "switch", icon = "public", title = "隐藏推荐「全站」", summary = "推荐流去掉全站分区", key = SharedDataKeys.CLOSE_RECOMMEND_ALL_SECTION },
  { type = "item", icon = "location_on", title = "推荐地点", summary = "修改推荐流对应的城市", key = "home_location", arrow = true },
  { type = "item", icon = "group", title = "关注默认栏", summary = "打开关注时默认精选、最新或想法", key = "follow_default_tab", arrow = true },
  { type = "item", icon = "reorder", title = "主页栏目顺序", summary = "调整主页顶部栏目的排列", key = "home_layout", arrow = true },

  { type = "title", title = "开发者" },
  { type = "switch", icon = "bug_report", title = "调试模式", summary = "输出额外日志，重启生效", key = SharedDataKeys.DEBUG_MODE },
  { type = "switch", icon = "code", title = "允许加载代码", summary = "页面菜单里显示执行代码入口", key = SharedDataKeys.ALLOW_LOAD_CODE },
  { type = "switch", icon = "terminal", title = "Eruda 调试", summary = "网页内嵌控制台", key = SharedDataKeys.ERUDA },
  { type = "switch", icon = "web", title = "切换 WebView", summary = "改用谷歌浏览器内核，兼容旧设备", key = SharedDataKeys.SWITCH_WEBVIEW },

  { type = "title", title = "关于" },
  { type = "item", icon = "info", title = "关于", summary = "版本、开源许可与反馈", key = "about", arrow = true },
  { type = "switch", icon = "system_update", title = "自动检测更新", summary = "启动时检查新版本", key = SharedDataKeys.AUTO_CHECK_UPDATE },
}

-- 边界检查函数
local function clampValue(value, minVal, maxVal)
  if value < minVal then return minVal end
  if value > maxVal then return maxVal end
  return value
end

--- 条目是否命中关键词：标题与副标题都参与匹配
--- @param item table 设置项
--- @param keyword string 已转小写的关键词
--- @return boolean
local function itemMatches(item, keyword)
  if item.title and item.title:lower():find(keyword, 1, true) then return true end
  if item.summary and item.summary:lower():find(keyword, 1, true) then return true end
  return false
end

-- 标题命中时保留整组，在首个匹配项前插入组标题。
local function filterSettings(all, keyword)
  local result = {}
  local pendingTitle, titleHit
  for _, item in ipairs(all) do
    if item.type == "title" then
      pendingTitle = item
      titleHit = itemMatches(item, keyword)
     elseif titleHit or itemMatches(item, keyword) then
      if pendingTitle then
        result[#result + 1] = pendingTitle
        pendingTitle = nil
      end
      result[#result + 1] = item
    end
  end
  return result
end

return {
  DIALOGS = DIALOGS,
  ITEM_LAYOUTS = ITEM_LAYOUTS,
  settingsConfig = settingsConfig,
  groupShape = groupShape,
  clampValue = clampValue,
  filterSettings = filterSettings,
}
