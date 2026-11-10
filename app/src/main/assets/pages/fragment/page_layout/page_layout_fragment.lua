-- pages/fragment/page_layout/page_layout_fragment.lua
-- 页面布局设置 Fragment：字号与卡片边距，改动实时反映到预览卡

import "android.util.TypedValue"
import "com.google.android.material.slider.Slider"

local BaseFragment = require("pages.base.base_fragment")

local PageLayoutFragment = Extensions.Class(BaseFragment, { "page_layout" })
local SharedDataKeys = Constants.SharedDataKeys

-- 基准字号：LuaActivity 用 font_size / BASE_FONT_SIZE 换算 Configuration.fontScale
local BASE_FONT_SIZE = 20

-- 四项滑块：id 前缀对应布局里的 <id>_slider / <id>_value / <id>_title
local SLIDERS = {
  { id = "font", key = SharedDataKeys.FONT_SIZE, from = 12, to = 30, unit = "sp" },
  { id = "margin", key = SharedDataKeys.PAGE_MARGIN, from = 4, to = 32, unit = "dp" },
  { id = "gap", key = SharedDataKeys.CARD_GAP, from = 0, to = 16, unit = "dp" },
  { id = "padding", key = SharedDataKeys.CARD_PADDING, from = 4, to = 24, unit = "dp" },
}

local function clamp(value, minVal, maxVal)
  if value < minVal then return minVal end
  if value > maxVal then return maxVal end
  return value
end

local function bindPreview(views)
  views.card.clickable = false
  views.title.text = "在城市里，能用肉眼看到银河吗？"
  views.preview.text = "如果只抬头看一眼，可能什么也看不见。上周五我带着一张星图，沿着江堤往城外走了两公里。"
  views.author.text = "林屿"
  views.avatar.imageBitmap = Helpers.Static.image("logo")
  views.like_count.text = "1,268"
  views.comment_count.text = "86"
end

function PageLayoutFragment:ctor()
  -- 当前值与进页快照：返回时比对，决定是否需要重启
  self.values = {}
  self.snapshot = {}
end

function PageLayoutFragment:onCreate(params)
  for _, conf in ipairs(SLIDERS) do
    local raw = Extensions.Config.getNumber(conf.key)
    local value = math.floor(clamp(raw, conf.from, conf.to) + 0.5)
    self.values[conf.id] = value
    self.snapshot[conf.id] = value
  end
end

function PageLayoutFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.page_layout.main, self.views)
end

function PageLayoutFragment:initViews()
  local views = self.views

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.content_scroll },
  })

  Helpers.UI.setupToolbar(views.toolbar, {
    title = "页面布局",
    navCallback = function() self:leave() end,
  })

  self:addBackPressedCallback({
    handleOnBackPressed = function() self:leave() end,
  })

  bindPreview(views)
  for _, conf in ipairs(SLIDERS) do
    self:setupSlider(conf)
  end

  if views.reset_btn then
    views.reset_btn.onClick = function() self:resetDefaults() end
  end

  self:refreshPreview()
end

--- 绑定单个滑块：拖动中只刷预览，抬手才写配置
--- @param conf table SLIDERS 中的一项
function PageLayoutFragment:setupSlider(conf)
  local views = self.views
  local slider = views[conf.id .. "_slider"]
  if not slider then return end

  slider.contentDescription = views[conf.id .. "_title"].text
  slider.valueFrom = conf.from
  slider.valueTo = conf.to
  slider.stepSize = 1
  slider.value = self.values[conf.id]
  self:updateValueLabel(conf)

  local dragging = false
  local pendingValue = nil

  slider.addOnChangeListener(luajava.createProxy(Slider.OnChangeListener, {
    onValueChange = function(view, value, fromUser)
      if not fromUser then return end
      local saveValue = math.floor(value + 0.5)
      self.values[conf.id] = saveValue
      self:updateValueLabel(conf)
      self:refreshPreview()
      if dragging then
        pendingValue = saveValue
       else
        -- 无障碍与按键改值不走触摸回调，当场写入
        Extensions.Config.set(conf.key, saveValue)
      end
    end
  }))

  slider.addOnSliderTouchListener(luajava.createProxy(Slider.OnSliderTouchListener, {
    onStartTrackingTouch = function()
      dragging = true
      pendingValue = nil
    end,
    onStopTrackingTouch = function()
      dragging = false
      if pendingValue then
        Extensions.Config.set(conf.key, pendingValue)
        pendingValue = nil
      end
    end
  }))
end

--- 刷新滑块右侧的数值标签
--- @param conf table SLIDERS 中的一项
function PageLayoutFragment:updateValueLabel(conf)
  local label = self.views[conf.id .. "_value"]
  if label then
    label.text = self.values[conf.id] .. " " .. conf.unit
  end
end

--- 按滑块目标字号直接设置像素值，避免叠加当前 Activity 的字号缩放。
function PageLayoutFragment:refreshPreview()
  local views, values = self.views, self.values
  local margin, padding = dp2px(values.margin), dp2px(values.padding)
  local params = views.card.layoutParams
  params.setMarginStart(margin)
  params.setMarginEnd(margin)
  params.topMargin = dp2px(values.gap)
  views.card.layoutParams = params
  views.card_content.setPaddingRelative(padding, padding, padding, padding)
  local scale = Screen.density * values.font / BASE_FONT_SIZE
  local function resize(node)
    if node.id and node.textSize then
      views[node.id].setTextSize(TypedValue.COMPLEX_UNIT_PX, node.textSize * scale)
    end
    for _, child in ipairs(node) do
      if type(child) == "table" then resize(child) end
    end
  end
  resize(Layouts.cards.recommend)
end

--- 四项回到默认值并写入配置
function PageLayoutFragment:resetDefaults()
  for _, conf in ipairs(SLIDERS) do
    local default = Constants.defaults[conf.key] or conf.from
    local value = math.floor(clamp(default, conf.from, conf.to) + 0.5)
    self.values[conf.id] = value
    Extensions.Config.set(conf.key, value)
    local slider = self.views[conf.id .. "_slider"]
    if slider then slider.value = value end
    self:updateValueLabel(conf)
  end
  self:refreshPreview()
  tip("已恢复默认")
end

--- 是否有值与进页时不同
--- @return boolean
function PageLayoutFragment:isDirty()
  for id, value in pairs(self.values) do
    if self.snapshot[id] ~= value then return true end
  end
  return false
end

--- 离开页面：有改动时确认重启，字号经 attachBaseContext 生效，
--- 已构建的视图也要重建才能跟上新边距
function PageLayoutFragment:leave()
  if not self:isDirty() then
    self:back()
    return
  end
  Helpers.BottomDialog.confirm("布局改动必须重启软件才能完全生效，是否立即重启？", self:runIfAlive(function()
    activity.recreate()
  end), self:runIfAlive(function()
    self:back()
  end))
end

return PageLayoutFragment
