-- pages/fragment/theme_picker/theme_picker_fragment.lua
-- 主题选择器 Fragment：选择只更新选中态与预览，底部「应用主题」按钮统一提交（重启生效）

import "android.graphics.BitmapFactory"
import "android.widget.FrameLayout"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.appcompat.widget.AppCompatEditText"
import "android.text.InputType"
import "com.google.android.material.card.MaterialCardView"

local BitmapFactoryOptions = luajava.bindClass("android.graphics.BitmapFactory$Options")
local ColorUtils = luajava.bindClass("androidx.core.graphics.ColorUtils")
local BaseFragment = require("pages.base.base_fragment")
local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")
local ThemeColors = luajava.bindClass("io.github.zhihulite.hydrogen.theme.ThemeColors")

local ThemePickerFragment = Extensions.Class(BaseFragment)

-- 预设静态主题 ID 列表
local allThemeIds = {
  "Default",
  "Monet",
  "Teal",
  "Orange",
  "Pink",
  "Red",
}

-- 预设种子色板：跨色相的常用取色，hex 与存储格式一致
local seedColors = {
  { name = "红", hex = "#B3261E" },
  { name = "玫红", hex = "#B3235C" },
  { name = "紫", hex = "#7D3FBF" },
  { name = "靛蓝", hex = "#3F51B5" },
  { name = "蓝", hex = "#1565C0" },
  { name = "青", hex = "#00838F" },
  { name = "绿", hex = "#2E7D32" },
  { name = "黄绿", hex = "#689F38" },
  { name = "琥珀", hex = "#B26A00" },
  { name = "棕", hex = "#795548" },
  { name = "石墨", hex = "#546E7A" },
}

-- 配色方案名直接用原名：key 与 Java 侧 ThemeColors.variantNames 一致
local variantNames = {
  { key = "Content" },
  { key = "Vibrant" },
  { key = "Expressive" },
  { key = "Fidelity" },
  { key = "FruitSalad" },
  { key = "Neutral" },
  { key = "Monochrome" },
  { key = "Rainbow" },
  { key = "TonalSpot" },
}

-- 对比度等级：与 Scheme 构造的 contrastLevel 对应
local contrastLevels = {
  { value = -1, title = "降低" },
  { value = 0, title = "标准" },
  { value = 1, title = "提高" },
}

local resources = activity.resources
local packageName = activity.packageName

-- 主题角色色属性 ID（primary/onPrimary/secondary/tertiary），惰性解析缓存
local roleAttrIds

-- 取某静态主题的角色色，用于预设主题的即时预览
local function getThemeRoleColors(themeId)
  local resId = resources.getIdentifier("Theme." .. themeId, "style", packageName)
  if resId == 0 then return nil end
  if not roleAttrIds then
    roleAttrIds = {
      resources.getIdentifier("colorPrimary", "attr", packageName),
      resources.getIdentifier("colorOnPrimary", "attr", packageName),
      resources.getIdentifier("colorSecondary", "attr", packageName),
      resources.getIdentifier("colorTertiary", "attr", packageName),
      resources.getIdentifier("colorSurface", "attr", packageName),
      resources.getIdentifier("colorOnSurface", "attr", packageName),
      resources.getIdentifier("colorOnSurfaceVariant", "attr", packageName),
    }
  end
  local ta = activity.obtainStyledAttributes(resId, roleAttrIds)
  local c = { ta.getColor(0, 0), ta.getColor(1, 0), ta.getColor(2, 0), ta.getColor(3, 0), ta.getColor(4, 0), ta.getColor(5, 0), ta.getColor(6, 0) }
  ta.recycle()
  return c
end

-- 静态主题的 primary，用于主题色块填充色
local function getThemePrimaryColor(themeId)
  local c = getThemeRoleColors(themeId)
  return c and c[1] or 0
end

-- 种子色 hex 转 ARGB int
local function hexToColor(hex)
  local rgb = hex:match("^#(%x%x%x%x%x%x)$")
  if not rgb then return 0 end
  return 0xFF000000 | tonumber(rgb, 16)
end

function ThemePickerFragment:ctor()
  self.adapter = nil
  self.items = {}
end

function ThemePickerFragment:onCreate(params)
  -- 已应用的配置（快照，用于判断是否有改动）
  self.appliedTheme = Extensions.Config.getString(Constants.SharedDataKeys.THEME_SETTING) or "Default"
  self.appliedSeed = Extensions.Config.getString(Constants.SharedDataKeys.CUSTOM_SEED_COLOR)
  self.appliedVariant = Extensions.Config.getString(Constants.SharedDataKeys.CUSTOM_COLOR_VARIANT) or "Content"
  self.appliedContrast = tonumber(Extensions.Config.get(Constants.SharedDataKeys.CUSTOM_COLOR_CONTRAST)) or 0

  -- 待应用（pending）：选择只改这些，点「应用主题」才写回配置并重启
  self.pendingTheme = self.appliedTheme
  self.pendingSeed = self.appliedSeed
  self.pendingVariant = self.appliedVariant
  self.pendingContrast = self.appliedContrast

  self:buildThemeData()
end

function ThemePickerFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.theme_picker.main, self.views)
end

function ThemePickerFragment:initViews()
  local views = self.views

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.apply_bar },
  })

  if views.toolbar then
    Helpers.UI.setupToolbar(views.toolbar, {
      title = "主题色",
      menu = {
        { id = "restore_default", title = "恢复默认", click = function() self:onRestoreDefault() end },
      },
    })
  end

  if views.apply_btn then
    views.apply_btn.onClick = function() self:onApply() end
  end

  self:initListView()
  self:updateApplyBar()
end

function ThemePickerFragment:buildThemeData()
  self.items = { { type = "preview" } }

  -- 主题色：预设 + 动态取色统一为大圆色块，选中加描边环
  local themeSwatches = {}
  for _, themeId in ipairs(allThemeIds) do
    themeSwatches[#themeSwatches + 1] = {
      value = themeId,
      color = getThemePrimaryColor(themeId),
      caption = AppTheme.themeNames[themeId],
    }
  end
  if AppTheme.isDynamicColorAvailable() then
    themeSwatches[#themeSwatches + 1] = {
      value = "Dynamic",
      color = self:getDynamicPreviewColor(),
      caption = AppTheme.themeNames.Dynamic,
    }
  end
  table.insert(self.items, {
    type = "swatches",
    title = "主题色",
    key = "theme",
    entries = themeSwatches,
  })

  table.insert(self.items, { type = "title", title = "自定义取色与对比度" })
  table.insert(self.items, { type = "note", text = "配色方案与对比度仅对自定义种子色生效" })
  table.insert(self.items, {
    type = "chips",
    title = "对比度",
    key = "contrast",
    entries = contrastLevels,
  })

  local seedSwatches = {}
  for _, seed in ipairs(seedColors) do
    seedSwatches[#seedSwatches + 1] = {
      value = seed.hex,
      color = hexToColor(seed.hex),
      caption = seed.name,
    }
  end
  table.insert(self.items, {
    type = "swatches",
    title = "种子色",
    key = "seed",
    entries = seedSwatches,
  })

  -- 配色方案：9 项 chip 单选组
  table.insert(self.items, {
    type = "chips",
    title = "配色方案",
    key = "variant",
    entries = variantNames,
  })
end

-- 动态取色色块的预览色：已处于动态模式时取当前实际 primary，否则取系统 accent 预览色
function ThemePickerFragment:getDynamicPreviewColor()
  if self.appliedTheme == "Dynamic" then
    return AppTheme.colors.primary
  end
  local colorId = resources.getIdentifier("dynamic_primary", "color", packageName)
  if colorId == 0 then return 0 end
  return resources.getColor(colorId, nil)
end

function ThemePickerFragment:initListView()
  local views = self.views
  if not views.recycler_view then return end

  self.adapter = SimpleRecyclerAdapter.new({
    items = self.items,
    getItemViewType = function(position, item)
      if item.type == "title" then return 1 end
      if item.type == "chips" or item.type == "swatches" then return 2 end
      if item.type == "preview" then return 3 end
      if item.type == "note" then return 4 end
      return 0
    end,
    onCreateView = function(viewType)
      if viewType == 1 then
        return SimpleRecyclerAdapter.inflate(Layouts.pages.theme_picker.title)
       elseif viewType == 2 then
        return SimpleRecyclerAdapter.inflate(Layouts.pages.theme_picker.chips)
       elseif viewType == 3 then
        return SimpleRecyclerAdapter.inflate(Layouts.pages.theme_picker.preview)
       elseif viewType == 4 then
        return SimpleRecyclerAdapter.inflate(Layouts.pages.theme_picker.note)
       else
        return SimpleRecyclerAdapter.inflate(Layouts.pages.theme_picker.item)
      end
    end,
    onBind = function(views, item, position, holder)
      if item.type == "title" then
        views.title.text = item.title
        views.input_btn.onClick = function() self:onSeedInputClick() end
        views.image_btn.onClick = function() self:onSeedImageClick() end
        return
      end

      if item.type == "swatches" then
        self:bindSwatches(views, item)
        return
      end

      if item.type == "chips" then
        self:bindChips(views, item)
        return
      end

      if item.type == "preview" then
        self:updatePreview(views)
        return
      end

      if item.type == "note" then
        if views.note then views.note.text = item.text end
        return
      end
    end
  })

  views.recycler_view.adapter = self.adapter
  views.recycler_view.layoutManager = SafeLinearLayoutManager(activity)
end

-- pending 改变后：刷新列表选中态与预览、更新应用按钮状态
function ThemePickerFragment:onPendingChanged()
  if self.adapter then self.adapter.notifyDataSetChanged() end
  self:updateApplyBar()
end

function ThemePickerFragment:isChanged()
  if self.pendingTheme ~= self.appliedTheme then return true end
  if self.pendingTheme == "Custom" then
    return self.pendingSeed ~= self.appliedSeed
      or self.pendingVariant ~= self.appliedVariant
      or self.pendingContrast ~= self.appliedContrast
  end
  return false
end

function ThemePickerFragment:updateApplyBar()
  self.views.apply_btn.enabled = self:isChanged()
end

-- 应用：写回配置并重启生效（唯一一次 recreate）
function ThemePickerFragment:onApply()
  if not self:isChanged() then
    tip("未更改")
    return
  end
  if self.pendingTheme == "Custom" and not self.pendingSeed then
    tip("请先选择种子色")
    return
  end
  if self.pendingTheme == "Custom" then
    Extensions.Config.set(Constants.SharedDataKeys.CUSTOM_SEED_COLOR, self.pendingSeed)
    Extensions.Config.set(Constants.SharedDataKeys.CUSTOM_COLOR_VARIANT, self.pendingVariant)
    Extensions.Config.set(Constants.SharedDataKeys.CUSTOM_COLOR_CONTRAST, self.pendingContrast)
  end
  AppTheme.setThemeConfig(self.pendingTheme)
  tip("应用中，即将重启")
  self:later(500, function()
    activity.recreate()
  end)
end

function ThemePickerFragment:onSeedInputClick()
  local views = {}
  Helpers.MaterialDialog.show({
    title = "输入颜色值",
    message = "十六进制颜色，格式 #RRGGBB",
    view = loadlayout({
      LinearLayoutCompat,
      orientation = "vertical",
      padding = "24dp",
      {
        AppCompatEditText,
        id = "edit",
        layout_width = "fill",
        hint = "#0066CC",
        inputType = InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS,
      },
    }, views),
    onPositive = function()
      local hex = tostring(views.edit.text):match("^%s*(#%x%x%x%x%x%x)%s*$")
      if not hex then
        tip("格式错误，应为 #RRGGBB")
        return false
      end
      self:setPendingSeed(hex)
    end,
    negativeText = "取消",
  })
  if self.pendingSeed then views.edit.text = self.pendingSeed end
end

--- SAF 选图（无权限）
function ThemePickerFragment:onSeedImageClick()
  activity.pickFile("image/*", self:runIfAlive(function(uri, name)
    if uri then self:applySeedFromImage(uri) end
  end))
end

function ThemePickerFragment:applySeedFromImage(uri)
  if not uri then return end
  task(function()
    -- 采样解码：限制到约 112x112 像素，提取主色足够且省内存
    local opts = BitmapFactoryOptions()
    opts.inJustDecodeBounds = true
    local resolver = activity.getContentResolver()
    local stream = resolver.openInputStream(uri)
    BitmapFactory.decodeStream(stream, nil, opts)
    stream.close()

    local sample = 1
    while opts.outWidth / (sample * 2) >= 112 and opts.outHeight / (sample * 2) >= 112 do
      sample = sample * 2
    end

    local decodeOpts = BitmapFactoryOptions()
    decodeOpts.inSampleSize = sample
    stream = resolver.openInputStream(uri)
    local bitmap = BitmapFactory.decodeStream(stream, nil, decodeOpts)
    stream.close()
    if not bitmap then return nil end

    local w = bitmap.getWidth()
    local h = bitmap.getHeight()
    local pixels = luajava.newArray(int, w * h)
    bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
    bitmap.recycle()

    local seed = ThemeColors.seedColorFromPixels(pixels)
    if seed == 0 then return nil end
    return string.format("#%06X", seed & 0xFFFFFF)
    end, self:runIfAlive(function(hex)
    if not hex or hex == "" then
      tip("取色失败，换张图片试试")
      return
    end
    self:setPendingSeed(hex)
  end))
end

--- 选定种子色（输入/图片/色块共用）：切到自定义并刷新预览，不重启
function ThemePickerFragment:setPendingSeed(hex)
  self.pendingSeed = hex
  self.pendingTheme = "Custom"
  self:onPendingChanged()
end

--- 预览行刷新：反映 pending 选择。自定义走 Scheme 计算，预设读该主题角色色
function ThemePickerFragment:updatePreview(views)
  local colors = AppTheme.colors
  local primary, onPrimary, secondary, tertiary, surface, onSurface, onSurfaceVariant
  local prefix, hex

  if self.pendingTheme == "Custom" and self.pendingSeed then
    local ok, r = pcall(ThemeColors.previewColors, hexToColor(self.pendingSeed),
      self.pendingVariant, self.pendingContrast, AppTheme.isAppNight())
    if ok and r then
      primary, onPrimary, secondary, tertiary, surface, onSurface, onSurfaceVariant = r[0], r[1], r[2], r[3], r[4], r[5], r[6]
    end
    prefix = self.pendingVariant
    hex = self.pendingSeed
   elseif self.pendingTheme == "Dynamic" then
    primary = self:getDynamicPreviewColor()
    prefix = AppTheme.themeNames.Dynamic
   elseif self.pendingTheme and self.pendingTheme ~= "Custom" then
    local c = getThemeRoleColors(self.pendingTheme)
    if c then
      primary, onPrimary, secondary, tertiary, surface, onSurface, onSurfaceVariant = c[1], c[2], c[3], c[4], c[5], c[6], c[7]
    end
    prefix = AppTheme.themeNames[self.pendingTheme] or self.pendingTheme
  end

  primary = primary or colors.primary
  onPrimary = onPrimary or colors.onPrimary
  secondary = secondary or colors.secondary
  tertiary = tertiary or colors.tertiary
  surface = surface or colors.surface
  onSurface = onSurface or colors.onSurface
  onSurfaceVariant = onSurfaceVariant or colors.onSurfaceVariant
  hex = hex or string.format("#%06X", primary & 0xFFFFFF)

  views.preview_card.cardBackgroundColor = ColorUtils.blendARGB(surface, secondary, 0.12)
  if views.preview_title then views.preview_title.textColor = onSurface end
  if views.preview_body then views.preview_body.textColor = onSurfaceVariant end
  if views.preview_secondary then views.preview_secondary.cardBackgroundColor = secondary end
  if views.preview_tertiary then views.preview_tertiary.cardBackgroundColor = tertiary end
  if views.preview_btn then views.preview_btn.cardBackgroundColor = primary end
  if views.preview_btn_label then views.preview_btn_label.textColor = onPrimary end
  if views.preview_hex then
    views.preview_hex.text = (prefix and (prefix .. " · ") or "") .. hex
  end
end

-- 色板和种子色共用选中环。
function ThemePickerFragment:bindSwatches(views, item)
  views.label.text = item.title
  local group = views.chip_group
  group.removeAllViews()
  for _, entry in ipairs(item.entries) do
    local selected = item.key == "theme" and entry.value == self.pendingTheme
      or item.key == "seed" and self.pendingTheme == "Custom" and entry.value == self.pendingSeed
    local view = self:buildSwatchView(entry.color, selected, entry.caption)
    view.onClick = function() self:onSwatchSelect(item, entry.value) end
    group.addView(view)
  end
end

function ThemePickerFragment:buildSwatchView(fillColor, selected, caption)
  local colors = AppTheme.colors
  local description = (caption or "颜色") .. (selected and "，已选中" or "")
  local col = {
    contentDescription = description,
    focusable = true,
    selected = selected,
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "wrap",
    layout_height = "wrap",
    gravity = "center_horizontal",
    {
      FrameLayout,
      layout_width = "56dp",
      layout_height = "56dp",
      {
        MaterialCardView,
        layout_width = "46dp",
        layout_height = "46dp",
        layout_gravity = "center",
        radius = "23dp",
        cardElevation = 0,
        strokeWidth = 0,
        cardBackgroundColor = fillColor or 0,
      },
      {
        MaterialCardView,
        layout_width = "56dp",
        layout_height = "56dp",
        layout_gravity = "center",
        radius = "28dp",
        cardElevation = 0,
        cardBackgroundColor = 0,
        strokeWidth = selected and dp2px(3) or 0,
        strokeColor = colors.primary,
      },
    },
  }
  if caption then
    col[#col + 1] = Helpers.Layout.text(nil, AppTextStyle.labelSmall, caption,
      { layout_marginTop = dp2px(2), gravity = "center", textColor = selected and colors.primary or colors.onSurfaceVariant })
  end
  return loadlayout(col, {})
end

--- 色块单选：主题色（含动态）设为 pending；种子色设为 pending 并切自定义
function ThemePickerFragment:onSwatchSelect(item, value)
  if item.key == "theme" then
    self.pendingTheme = value
    self:onPendingChanged()
    return
  end
  self:setPendingSeed(value)
end

--- chips 单选组绑定（配色方案 / 对比度）：每个选项一个 Chip，当前值 checked
function ThemePickerFragment:bindChips(views, item)
  if views.label then views.label.text = item.title end
  local group = views.chip_group
  if not group then return end
  group.removeAllViews()
  for _, entry in ipairs(item.entries) do
    local value = tostring(entry.value ~= nil and entry.value or entry.key)
    local label = entry.label or entry.title or value
    local chip = Helpers.MaterialWidgets.Chip_Filter(activity)
    chip.text = label
    chip.typeface = Fonts.regular
    chip.checkable = true
    chip.ensureMinTouchTargetSize = true
    local current = item.key == "variant" and self.pendingVariant or tostring(self.pendingContrast)
    chip.checked = (value == current)
    chip.onClick = function()
      if item.key == "variant" then
        self.pendingVariant = value
       else
        self.pendingContrast = tonumber(value) or 0
      end
      self:onPendingChanged()
    end
    group.addView(chip)
  end
end

function ThemePickerFragment:onDestroy()
  if self.adapter then
    self.adapter = nil
  end
end

--- 恢复默认：清掉自定义色相关配置、切回默认主题并重启（已是默认则不重启）
function ThemePickerFragment:onRestoreDefault()
  if self.appliedTheme == "Default"
      and self.appliedVariant == "Content"
      and self.appliedContrast == 0 and not self.appliedSeed then
    self.pendingTheme = self.appliedTheme
    self.pendingVariant = self.appliedVariant
    self.pendingSeed = nil
    self.pendingContrast = self.appliedContrast
    self:onPendingChanged()
    tip("已是默认主题")
    return
  end
  Extensions.Config.delete(Constants.SharedDataKeys.CUSTOM_SEED_COLOR)
  Extensions.Config.set(Constants.SharedDataKeys.CUSTOM_COLOR_VARIANT, "Content")
  Extensions.Config.set(Constants.SharedDataKeys.CUSTOM_COLOR_CONTRAST, 0)
  AppTheme.setThemeConfig("Default")
  tip("已恢复默认，即将重启")
  self:later(500, function()
    activity.recreate()
  end)
end

return ThemePickerFragment
