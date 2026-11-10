-- components/dialog/collection_edit_sheet.lua
-- 创建/编辑收藏夹表单弹窗

local M = {}

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.bottomsheet.BottomSheetDialog"
import "com.google.android.material.textview.MaterialTextView"
import "com.google.android.material.materialswitch.MaterialSwitch"
import "android.widget.ScrollView"
import "com.google.android.material.bottomsheet.BottomSheetBehavior"

local Scope = require("core.scope")

local L = Helpers.Layout

--- 显示收藏夹弹窗（自动判断创建/编辑）
--- @param opts table
--- @param opts.collectionId string|nil 收藏夹ID（有则为编辑，无则为创建）
--- @param opts.name string 收藏夹名称
--- @param opts.description string 收藏夹描述
--- @param opts.isPublic boolean 是否公开
--- @param opts.isDefault boolean|nil 是否设为默认收藏夹
--- @param opts.onSuccess function(collectionId, name) 成功回调
--- @param opts.onError function(err) 失败回调
function M.show(opts)
  local self = {}
  setmetatable(self, { __index = M })

  self.views = {}
  self.isSaving = false
  local isEdit = opts.collectionId ~= nil and opts.collectionId ~= ""

  local scope = Scope()

  local layout = {
    ScrollView,
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      LinearLayoutCompat,
      orientation = "vertical",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      padding = "16dp",
      {
        MaterialTextView,
        text = isEdit and "编辑收藏夹" or "创建收藏夹",
        textSize = AppTextStyle.headlineSmall.size,
        textColor = AppTextStyle.titleSmall.color,
        typeface = AppTextStyle.titleSmall.font,
        layout_marginBottom = "16dp",
      },
      {
        MaterialTextView,
        text = "收藏夹名称",
        textSize = AppTextStyle.bodySmall.size,
        textColor = AppTextStyle.bodySmall.color,
        typeface = AppTextStyle.bodySmall.font,
        layout_marginBottom = "4dp",
      },
      L.edit("name_input", AppTextStyle.bodyLarge, "请输入收藏夹名称", {
        layout_height = "wrap_content",
        text = opts.name or "",
        singleLine = true,
        layout_marginBottom = "16dp",
      }),
      {
        MaterialTextView,
        text = "描述（选填）",
        textSize = AppTextStyle.bodySmall.size,
        textColor = AppTextStyle.bodySmall.color,
        typeface = AppTextStyle.bodySmall.font,
        layout_marginBottom = "4dp",
      },
      L.edit("desc_input", AppTextStyle.bodyLarge, "请输入描述", {
        layout_height = "wrap_content",
        text = opts.description or "",
        maxLines = 3,
        layout_marginBottom = "16dp",
      }),
      {
        LinearLayoutCompat,
        orientation = "horizontal",
        layout_width = "match_parent",
        layout_height = "wrap_content",
        gravity = "center_vertical",
        layout_marginBottom = "16dp",
        {
          MaterialTextView,
          layout_width = 0,
          layout_weight = 1,
          text = "仅自己可见",
          textSize = AppTextStyle.bodyMedium.size,
          textColor = AppTextStyle.bodyMedium.color,
        },
        {
          MaterialSwitch,
          id = "public_switch",
          contentDescription = "仅自己可见",
          checked = opts.isPublic == false,
        }
      },
      {
        LinearLayoutCompat,
        id = "default_layout",
        orientation = "horizontal",
        layout_width = "match_parent",
        layout_height = "wrap_content",
        gravity = "center_vertical",
        layout_marginBottom = "16dp",
        {
          MaterialTextView,
          layout_width = 0,
          layout_weight = 1,
          text = "设为默认收藏夹",
          textSize = AppTextStyle.bodyMedium.size,
          textColor = AppTextStyle.bodyMedium.color,
        },
        {
          MaterialSwitch,
          id = "default_switch",
          contentDescription = "设为默认收藏夹",
          checked = opts.isDefault or false,
        }
      },
      {
        LinearLayoutCompat,
        orientation = "horizontal",
        layout_width = "match_parent",
        layout_height = "wrap_content",
        gravity = "end",
        {
          Helpers.MaterialWidgets.Button_Text,
          id = "cancel_btn",
          layout_width = "wrap_content",
          layout_height = "wrap_content",
          text = "取消",
          layout_marginEnd = "8dp",
        },
        {
          Helpers.MaterialWidgets.Button_Filled_Medium_Round,
          id = "save_btn",
          layout_width = 0,
          layout_weight = 1,
          layout_height = "wrap_content",
      minHeight = "56dp",
          text = isEdit and "保存" or "创建",
        }
      }
    }
  }

  self.root = loadlayout(layout, self.views)

  self.bottomSheet = BottomSheetDialog(activity)
  self.bottomSheet.contentView = self.root

  local behavior = self.bottomSheet.behavior
  behavior.skipCollapsed = true
  behavior.state = BottomSheetBehavior.STATE_EXPANDED
  self.bottomSheet.onDismiss = function()
    scope:dispose()
    self.views, self.root, self.bottomSheet = nil, nil, nil
    if opts.onDismiss then opts.onDismiss() end
  end

  self.views.cancel_btn.onClick = function()
    self.bottomSheet.dismiss()
  end

  self.views.save_btn.onClick = function()
    if self.isSaving then return end

    local name = self.views.name_input and self.views.name_input.text or ""
    if name == "" then
      tip("请输入收藏夹名称")
      return
    end
    local description = self.views.desc_input and self.views.desc_input.text or ""
    -- 开关文案是「仅自己可见」，勾选时提交 is_public = false
    local privateSwitch = self.views.public_switch
    local isPublic = true
    if privateSwitch then isPublic = not privateSwitch.isChecked() end
    local defaultSwitch = self.views.default_switch
    local isDefault = false
    if defaultSwitch then isDefault = defaultSwitch.isChecked() end

    self.isSaving = true
    self.views.save_btn.enabled = false

    local onSaved = scope:runIfAlive(function(code, content)
      self.isSaving = false
      self.views.save_btn.enabled = true
      local id = opts.collectionId
      if code == 200 and not isEdit then
        local ok, data = pcall(json.decode, content)
        if ok and type(data) == "table" and type(data.collection) == "table" then id = data.collection.id end
      end
      if code == 200 and id and id ~= "" then
        tip(isEdit and "保存成功" or "创建成功")
        if opts.onSuccess then opts.onSuccess(tostring(id), name) end
        self.bottomSheet.dismiss()
       else
        local message = isEdit and "保存失败" or "创建失败"
        if opts.onError then opts.onError(message) else tip(message) end
      end
    end)

    local postData = json.encode({
      title = name,
      description = description,
      is_public = isPublic,
      is_default = isDefault
    })

    local request = isEdit and NetWork.put or NetWork.post
    local url = "https://api.zhihu.com/collections" .. (isEdit and "/" .. opts.collectionId or "")
    if request(url, postData, Headers.post, onSaved) == false then onSaved(-1) end
  end

  self.bottomSheet.show()
  return self.bottomSheet
end

return M