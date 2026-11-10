-- pages/activity/welcome/welcome_activity.lua
-- 首次启动引导、逐项协议确认与入口转发

require("init_app")
import "android.view.View"
import "android.widget.CompoundButton"
import "androidx.appcompat.widget.AppCompatImageView"
import "androidx.appcompat.widget.LinearLayoutCompat"
import "androidx.core.widget.NestedScrollView"
import "com.google.android.material.card.MaterialCardView"
import "com.google.android.material.checkbox.MaterialCheckBox"
import "com.google.android.material.imageview.ShapeableImageView"
import "com.google.android.material.shape.ShapeAppearanceModel"

local LinkMovementMethod = luajava.bindClass("android.text.method.LinkMovementMethod")
local BaseActivity = require("pages.base.base_activity")
local WelcomeActivity = Extensions.Class(BaseActivity)
local agreements = Constants.Agreements
local L = Helpers.Layout

function WelcomeActivity:ctor()
  self.currentPage = 0
  self.maxPage = #agreements + 3
  self.agreementStatus = {}
end

function WelcomeActivity:onCreate(params)
  -- 深链冷启动时保存入口参数，签署协议后转发给主页
  self.startupParams = params
end

function WelcomeActivity:initLayout()
  self.root_view = loadlayout(Layouts.pages.welcome.main, self.views)
end

function WelcomeActivity:initViews()
  local views = self.views
  views.nextButton.onClick = function() self:goToNext() end
  views.stepProgress.max = self.maxPage
  Helpers.UI.setupToolbar(views.toolbar, {
    navCallback = function() self:goToPrev() end,
  })
  self.navIcon = views.toolbar.navigationIcon
  self.backCallback = self:addBackPressedCallback({
    enabled = false,
    handleOnBackPressed = function() self:goToPrev() end,
  })
  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.bottom_bar },
  })
  self:showPage(0)
end

function WelcomeActivity:showPage(index)
  local views = self.views
  local agreement = agreements[index]
  local page, title
  if index == 0 then
    title = "欢迎使用"
    page = self:createIntroPage("Hydrogen", "知乎第三方客户端", "先阅读协议，再了解需要的权限。")
   elseif agreement then
    title = agreement.title
    page = self:createAgreementPage(agreement, index)
   elseif index == #agreements + 1 then
    title = "权限说明"
    page = self:createPermissionPage()
   else
    title = "设置完成"
    page = self:createIntroPage("准备好了", "从推荐开始，发现感兴趣的问题。")
  end

  self.currentPage = index
  views.pageContainer.removeAllViews()
  views.pageContainer.addView(page)
  views.toolbar.title = title
  if index == 0 then
    views.toolbar.setNavigationIcon(nil)
   else
    views.toolbar.navigationIcon = self.navIcon
  end
  self.backCallback.enabled = index > 0
  views.stepProgress.progress = index + 1
  views.stepLabel.text = string.format("第 %d 步，共 %d 步", index + 1, self.maxPage)
  views.nextButton.text = index == 0 and "阅读协议" or index == self.maxPage - 1 and "开始体验" or "下一步"
  views.nextButton.enabled = self:canGoToNext()
end

function WelcomeActivity:canGoToNext()
  return not agreements[self.currentPage] or self.agreementStatus[self.currentPage] == true
end

function WelcomeActivity:goToNext()
  if not self:canGoToNext() then return end
  if self.currentPage + 1 < self.maxPage then
    self:showPage(self.currentPage + 1)
   else
    self:finishWelcome()
  end
end

function WelcomeActivity:goToPrev()
  if self.currentPage > 0 then
    self:showPage(self.currentPage - 1)
  end
end

-- 首尾页共用品牌图形，横屏和大字号下可滚动阅读。
function WelcomeActivity:createIntroPage(title, subtitle, description)
  local shape = ShapeAppearanceModel.builder()
  shape.setAllCornerSizes(dp2px(44))
  shape.setBottomRightCornerSize(dp2px(20))
  return loadlayout({
    NestedScrollView,
    layout_width = "fill",
    layout_height = "fill",
    fillViewport = true,
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap",
      orientation = "vertical",
      gravity = "center",
      padding = "24dp",
      {
        ShapeableImageView,
        layout_width = "88dp",
        layout_height = "88dp",
        shapeAppearanceModel = shape.build(),
        imageBitmap = Helpers.Static.image("logo"),
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
      },
      L.text(nil, description and AppTextStyle.displaySmall or AppTextStyle.headlineMedium, title, {
        layout_marginTop = "24dp",
        gravity = "center",
        typeface = Fonts.bold,
        textColor = AppTheme.colors.primary,
      }),
      L.text(nil, AppTextStyle.titleMedium, subtitle, {
        layout_marginTop = AppSpacing.xl,
        gravity = "center",
      }),
      description and L.text(nil, AppTextStyle.bodyMedium, description, {
        layout_marginTop = AppSpacing.xl,
        gravity = "center",
      }),
    },
  })
end

function WelcomeActivity:createAgreementPage(agreement, index)
  local html = self:readAgreement(agreement.name)
  local views = {}
  local page = loadlayout({
    LinearLayoutCompat,
    layout_width = "fill",
    layout_height = "fill",
    orientation = "vertical",
    paddingStart = AppSpacing.content,
    paddingEnd = AppSpacing.content,
    {
      MaterialCardView,
      layout_width = "fill",
      layout_height = 0,
      layout_weight = 1,
      radius = "24dp",
      strokeWidth = 0,
      cardElevation = 0,
      cardBackgroundColor = AppTheme.colors.surfaceContainerLow,
      {
        NestedScrollView,
        layout_width = "fill",
        layout_height = "fill",
        L.text("content", AppTextStyle.bodyLarge, html and fromHtml(html) or "协议加载失败，请返回重试。", {
          layout_width = "fill",
          padding = "20dp",
          textColor = AppTheme.colors.onSurface,
          movementMethod = LinkMovementMethod.instance,
        }),
      },
    },
    {
      MaterialCheckBox,
      id = "check",
      text = "我已阅读并同意《" .. agreement.title .. "》",
      layout_width = "fill",
      layout_height = "wrap",
      layout_marginTop = AppSpacing.md,
      minHeight = "48dp",
      enabled = html ~= nil,
      textSize = AppTextStyle.bodyMedium.size,
      textColor = AppTheme.colors.onSurface,
      typeface = AppTextStyle.bodyMedium.font,
    },
  }, views)

  self.agreementStatus[index] = false
  views.check.setOnCheckedChangeListener(luajava.createProxy(CompoundButton.OnCheckedChangeListener, {
    onCheckedChanged = function(buttonView, isChecked)
      self.agreementStatus[index] = isChecked
      self.views.nextButton.enabled = self:canGoToNext()
    end,
  }))
  return page
end

local function permissionCard(icon, title, summary)
  return L.card({
    horizontal = true,
    clickable = false,
    inner = { layout_width = "fill", gravity = "center_vertical", minHeight = "72dp" },
  }, {
    AppCompatImageView,
    layout_width = "28dp",
    layout_height = "28dp",
    layout_marginEnd = AppSpacing.xl,
    imageBitmap = Helpers.Static.materialIcon(icon),
    colorFilter = AppTheme.colors.primary,
    importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
  }, {
    LinearLayoutCompat,
    layout_width = 0,
    layout_weight = 1,
    orientation = "vertical",
    L.text(nil, AppTextStyle.titleMedium, title),
    L.text(nil, AppTextStyle.bodyMedium, summary, { layout_marginTop = AppSpacing.sm }),
  })
end

function WelcomeActivity:createPermissionPage()
  return loadlayout({
    NestedScrollView,
    layout_width = "fill",
    layout_height = "fill",
    fillViewport = true,
    {
      LinearLayoutCompat,
      layout_width = "fill",
      layout_height = "wrap",
      orientation = "vertical",
      gravity = "center",
      paddingTop = AppSpacing.xl,
      paddingBottom = AppSpacing.xl,
      {
        MaterialCardView,
        layout_width = "56dp",
        layout_height = "56dp",
        radius = "28dp",
        cardElevation = 0,
        strokeWidth = 0,
        cardBackgroundColor = AppTheme.colors.secondaryContainer,
        {
          AppCompatImageView,
          layout_width = "28dp",
          layout_height = "28dp",
          layout_gravity = "center",
          imageBitmap = Helpers.Static.materialIcon("twotone_lock"),
          colorFilter = AppTheme.colors.onSecondaryContainer,
          importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO,
        },
      },
      L.text(nil, AppTextStyle.headlineSmall, "需要时再授权", {
        typeface = Fonts.bold,
        layout_marginTop = AppSpacing.xl,
      }),
      L.text(nil, AppTextStyle.bodyMedium, "现在无需授予任何权限", {
        layout_marginTop = AppSpacing.md,
        layout_marginBottom = "24dp",
      }),
      permissionCard("twotone_qr_code_scanner", "相机", "仅在拍照和扫码时使用"),
      permissionCard("twotone_folder", "访问全部文件", "用于调试应用"),
    },
  })
end

function WelcomeActivity:readAgreement(name)
  local path = ROOT .. "/agreements/" .. name .. ".html"
  local file = io.open(path, "r")
  if file then
    local content = file:read("*a")
    file:close()
    return content
  end
  return nil
end

function WelcomeActivity:finishWelcome()
  for i, agreement in ipairs(agreements) do
    if self.agreementStatus[i] then
      Extensions.Config.set(agreement.name .. "_agreed", 1)
    end
  end
  Router.go(Routes.main, self.startupParams)
  activity.finish()
end

function WelcomeActivity:onDestroy()
  self.navIcon = nil
  self.backCallback = nil
  self.views = nil
end

return WelcomeActivity
