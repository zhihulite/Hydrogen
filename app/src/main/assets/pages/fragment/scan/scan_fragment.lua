-- pages/fragment/scan/scan_fragment.lua
-- 扫描画面 Fragment

import "java.util.ArrayList"
import "com.google.zxing.BarcodeFormat"
import "com.journeyapps.barcodescanner.BarcodeCallback"
import "com.journeyapps.barcodescanner.DefaultDecoderFactory"

local BaseFragment = require("pages.base.base_fragment")

local ScanFragment = Extensions.Class(BaseFragment, {"scan"})

function ScanFragment:ctor()
  self.hasHandledResult = false
  self.barcodeView = nil
  self.hasCameraPermission = false
  self.resumed = false
end

function ScanFragment:onCreate(params)
  self.hasHandledResult = false
end

function ScanFragment:initLayout()
  self.root_view = loadlayout(Layouts.pages.scan.main, self.views)
end

function ScanFragment:initViews()
  local views = self.views
  self.barcodeView = views.barcode_scanner_view

  Helpers.UI.setupToolbar(views.toolbar, { title = "扫一扫" })

  self:setupEdgeToEdge({
    top = { views.main_container },
    bottom = { views.hint },
  })

  Services.Permission.request("android.permission.CAMERA", self:runIfAlive(function(granted)
    self.hasCameraPermission = granted
    if granted then
      self:startScan()
     else
      tip("请授予相机权限后重试")
      self:back()
    end
    end), {
    title = "相机权限",
    message = "扫码功能需要使用相机"
  })
end

function ScanFragment:startScan()
  if not self.resumed or not self.hasCameraPermission or self.hasHandledResult then return end

  local formats = ArrayList()
  formats.add(BarcodeFormat.QR_CODE)
  self.barcodeView.barcodeView.decoderFactory = DefaultDecoderFactory(formats)

  self.barcodeView.decodeSingle(BarcodeCallback({
    barcodeResult = self:runIfAlive(function(result)
      if self.hasHandledResult or result == nil then return end

      local text = tostring(result.text or "")
      if text == "" then
        tip("未识别到内容，请重试")
        self:startScan()
        return
      end

      self.hasHandledResult = true
      self.barcodeView.pause()

      if text:find("^https?://") then
        self:handleUrl(text)
       else
        Helpers.BottomDialog.confirm("扫码结果：\n" .. text,
        self:runIfAlive(function() Helpers.UI.copyText(text) self:back() end),
        self:runIfAlive(function() self:back() end)
        )
      end
    end)
  }))

  self.barcodeView.resume()
end

function ScanFragment:handleUrl(url)
  self:back()
  self:later(120, function()
    Helpers.ZhihuParser.goUrl(url)
  end)
end

function ScanFragment:onResume()
  self.resumed = true
  self:startScan()
end

function ScanFragment:onPause()
  self.resumed = false
  if self.barcodeView then
    self.barcodeView.pause()
  end
end

function ScanFragment:onDestroy()
  if self.barcodeView then
    self.barcodeView.pauseAndWait()
    self.barcodeView = nil
  end
end

return ScanFragment
