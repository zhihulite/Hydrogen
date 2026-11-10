-- components/dialog/collection_move_sheet.lua
-- 收藏夹操作弹窗（选择收藏夹移动 / 自动切换默认收藏夹）

local M = {}

import "androidx.appcompat.widget.LinearLayoutCompat"
import "com.google.android.material.bottomsheet.BottomSheetDialog"
import "com.google.android.material.appbar.MaterialToolbar"
import "com.google.android.material.bottomsheet.BottomSheetBehavior"
import "android.view.View"
import "androidx.recyclerview.widget.RecyclerView"
import "com.google.android.material.materialswitch.MaterialSwitch"
import "androidx.appcompat.widget.AppCompatImageView"
import "com.google.android.material.card.MaterialCardView"

local L = Helpers.Layout
local Scope = require("core.scope")

local SimpleRecyclerAdapter = require("components.adapter.simple_recycler_adapter")
local CollectionEditSheet = require("components.dialog.collection_edit_sheet")
local SafeLinearLayoutManager = luajava.bindClass("io.github.zhihulite.hydrogen.SafeLinearLayoutManager")

-- form 字符串体引擎不会自动补 content-type，需要显式带上；
-- table.merge 返回新表，Headers.defaultHead 每次读取都是现构建的头表，不受影响
local function formPutHead()
  return table.merge(Headers.defaultHead, {
    ["content-type"] = "application/x-www-form-urlencoded",
  })
end

--- 收藏夹操作
--- @param opts table
--- @param opts.contentId string 内容ID
--- @param opts.contentType string 内容类型
--- @param opts.autoToggle boolean 是否自动切换默认收藏夹（true: 自动取反第一个收藏夹，不显示面板；false: 显示面板让用户选择）
--- @param opts.onSuccess function(stillInAnyCollection, addedCount, removedCount) 成功回调，stillInAnyCollection 表示操作后是否还在任何收藏夹中
--- @param opts.onError function(err) 失败回调
function M.show(opts)
  if opts.autoToggle then
    M:autoToggleDefault(opts)
   else
    return M:showSelectionSheet(opts)
  end
end

--- 自动切换默认收藏夹（取反操作）
function M:autoToggleDefault(opts)
  local url = "https://www.zhihu.com/api/v4/collections/contents/" .. opts.contentType .. "/" .. opts.contentId

  NetWork.get(url, Headers.defaultHead, function(code, content)
    if code ~= 200 then
      if opts.onError then
        opts.onError("获取收藏夹列表失败")
      end
      return
    end

    local ok, data = pcall(json.decode, content)
    if not ok or type(data) ~= "table" then
      if opts.onError then
        opts.onError("收藏夹列表解析失败")
      end
      return
    end
    local collections = data.data or {}

    -- 找到默认收藏夹（第一个）
    local defaultColl = collections[1]
    if not defaultColl then
      tip("未找到收藏夹")
      if opts.onError then
        opts.onError("未找到收藏夹")
      end
      return
    end

    local isFavorited = defaultColl.is_favorited
    local action = isFavorited and "remove" or "add"
    local putUrl = "https://api.zhihu.com/collections/contents/" .. opts.contentType .. "/" .. opts.contentId
    local putData = action .. "_collections=" .. defaultColl.id

    NetWork.put(putUrl, putData, formPutHead(), function(code)
      if code == 200 then
        tip(isFavorited and "已取消收藏" or "收藏成功")
        if opts.onSuccess then
          -- 计算操作后是否还在任何收藏夹中
          local stillInAnyCollection
          if action == "add" then
            -- 添加操作：肯定在收藏夹中
            stillInAnyCollection = true
           else
            -- 移除操作：检查除了默认收藏夹外，是否还有其他收藏夹
            local hasOther = false
            for i = 2, #collections do
              if collections[i].is_favorited then
                hasOther = true
                break
              end
            end
            stillInAnyCollection = hasOther
          end

          opts.onSuccess(stillInAnyCollection, action == "add" and 1 or 0, action == "remove" and 1 or 0)
        end
       else
        tip(isFavorited and "取消收藏失败" or "收藏失败")
        if opts.onError then
          opts.onError(isFavorited and "取消收藏失败" or "收藏失败")
        end
      end
    end)
  end)
end

--- 显示收藏夹选择面板
function M:showSelectionSheet(opts)
  local self = {}
  setmetatable(self, { __index = M })

  self.opts = opts
  self.views = {}
  self.collections = {}
  self.adapter = nil
  self.nextUrl = nil
  self.isLoading = false
  self.isSaving = false

  local colors = AppTheme.colors

  self.scope = Scope()
  local layout = {
    LinearLayoutCompat,
    orientation = "vertical",
    layout_width = "fill",
    layout_height = "fill",
    {
      MaterialToolbar,
      id = "toolbar",
      layout_width = "fill",
      layout_height = "64dp",
    },
    L.text(nil, AppTextStyle.headlineSmall, "选择收藏夹", {
      layout_marginStart = AppSpacing.xl, typeface = AppTextStyle.titleMedium.font,
    }),
    L.text(nil, AppTextStyle.bodyMedium, "可以同时添加到多个收藏夹", {
      layout_marginStart = AppSpacing.xl, layout_marginTop = AppSpacing.sm, layout_marginBottom = AppSpacing.lg,
    }),
    {
      RecyclerView,
      id = "recycler_view",
      layout_width = "fill",
      layout_height = 0,
      layout_weight = 1,
    },
    L.text("loading_layout", AppTextStyle.bodyMedium, "加载中…", {
      layout_width = "fill", minimumHeight = "48dp", gravity = "center", visibility = View.GONE,
    }),
    {
      Helpers.MaterialWidgets.Button_Filled_Medium_Round,
      id = "confirm_btn",
      layout_width = "fill",
      layout_height = "wrap_content",
      minHeight = "56dp",
      layout_margin = AppSpacing.xl,
      text = "完成",
    },
  }

  self.root = loadlayout(layout, self.views)

  local function createCollection()
    if self.isSaving or self.editor then return end
    self.editor = CollectionEditSheet.show({
      onDismiss = function() self.editor = nil end,
      onSuccess = self.scope:runIfAlive(function(collectionId, name)
        table.insert(self.collections, 1, {
          id = collectionId,
          title = name,
          checked = true,
          originalChecked = false,
          count = 0,
        })
        self.adapter.notifyItemInserted(0)
        self.views.recycler_view.scrollToPosition(0)
        self.views.loading_layout.visibility = View.GONE
      end),
    })
  end

  Helpers.UI.setupToolbar(self.views.toolbar, {
    title = "收藏",
    navCallback = function() self.bottomSheet.dismiss() end,
    menu = {
      { id = "create", title = "新建收藏夹", asAction = "always", icon = Helpers.Static.materialDrawable("twotone_add", 24), click = createCollection },
    },
  })

  -- 确认按钮
  self.views.confirm_btn.onClick = function()
    if self.isSaving then return end

    local toAdd = {}
    local toRemove = {}

    for _, item in ipairs(self.collections) do
      if item.checked and not item.originalChecked then
        table.insert(toAdd, item.id)
       elseif not item.checked and item.originalChecked then
        table.insert(toRemove, item.id)
      end
    end

    if #toAdd == 0 and #toRemove == 0 then
      self.bottomSheet.dismiss()
      return
    end

    self.isSaving = true
    self.views.confirm_btn.enabled = false

    local putUrl = "https://api.zhihu.com/collections/contents/" .. self.opts.contentType .. "/" .. self.opts.contentId
    local params = {}
    if #toAdd > 0 then
      table.insert(params, "add_collections=" .. table.concat(toAdd, ","))
    end
    if #toRemove > 0 then
      table.insert(params, "remove_collections=" .. table.concat(toRemove, ","))
    end
    local putData = table.concat(params, "&")

    local onSaved = self.scope:runIfAlive(function(code)
      self.isSaving = false
      self.views.confirm_btn.enabled = true
      if code == 200 then
        local stillInAnyCollection = false
        for _, item in ipairs(self.collections) do
          if item.checked then
            stillInAnyCollection = true
            break
          end
        end
        tip("操作成功")
        if self.opts.onSuccess then
          self.opts.onSuccess(stillInAnyCollection, #toAdd, #toRemove)
        end
        self.bottomSheet.dismiss()
       else
        tip("操作失败")
        if self.opts.onError then
          self.opts.onError("操作失败")
        end
      end
    end)
    if NetWork.put(putUrl, putData, formPutHead(), onSaved) == false then onSaved(-1) end
  end

  -- 初始化 RecyclerView
  local lm = SafeLinearLayoutManager(activity)
  self.views.recycler_view.layoutManager = lm

  -- 创建适配器
  self.adapter = SimpleRecyclerAdapter.new({
    items = self.collections,
    onCreateView = function()
      return SimpleRecyclerAdapter.inflate(L.card({
        horizontal = true,
        radius = "16dp",
        layout_marginTop = "3dp",
        inner = {
          layout_width = "fill", minimumHeight = "72dp", gravity = "center_vertical",
          paddingTop = AppSpacing.md, paddingBottom = AppSpacing.md,
        },
      },
        {
          MaterialCardView,
          layout_width = "40dp",
          layout_height = "40dp",
          radius = "20dp",
          cardElevation = 0,
          strokeWidth = 0,
          cardBackgroundColor = colors.primaryContainer,
          {
            AppCompatImageView,
            layout_gravity = "center",
            layout_width = "24dp",
            layout_height = "24dp",
            imageBitmap = Helpers.Static.materialIcon("outline_bookmark_border"),
            colorFilter = colors.onPrimaryContainer,
          },
        },
        {
          LinearLayoutCompat,
          orientation = "vertical",
          layout_width = 0,
          layout_weight = 1,
          layout_marginStart = AppSpacing.lg,
          layout_marginEnd = AppSpacing.md,
          L.text("title", AppTextStyle.bodyLarge, nil, { maxLines = 2, ellipsize = "end" }),
          L.text("count", AppTextStyle.bodyMedium),
        },
        {
          MaterialSwitch,
          id = "toggle",
          layout_width = "wrap",
          layout_height = "wrap",
        }
      ))
    end,
    onBind = function(views, item)
      views.title.text = item.title or ""
      views.count.text = tostring(item.count or 0) .. " 条内容"
      views.toggle.contentDescription = item.title or "收藏夹"
      views.toggle.checked = item.checked
      views.toggle.onClick = function()
        if self.isSaving then
          views.toggle.checked = item.checked
          return
        end
        item.checked = views.toggle.isChecked()
      end
      views.card.onClick = function() views.toggle.performClick() end
    end,
  })
  self.views.recycler_view.adapter = self.adapter

  -- 滚到倒数第 3 项时取 nextUrl 指向的下一页
  self.views.recycler_view.addOnScrollListener(luajava.override(RecyclerView.OnScrollListener, {
    onScrolled = function(super, rv, dx, dy)
      if dy > 0 and not self.isLoading and self.nextUrl then
        if rv.layoutManager.findLastVisibleItemPosition() >= self.adapter.itemCount - 3 then
          self:loadMoreCollections()
        end
      end
    end
  }))

  self.bottomSheet = BottomSheetDialog(activity)
  self.bottomSheet.contentView = self.root

  local behavior = self.bottomSheet.behavior
  behavior.skipCollapsed = true
  behavior.state = BottomSheetBehavior.STATE_EXPANDED
  self.bottomSheet.onDismiss = function()
    self.scope:dispose()
    if self.editor then self.editor.dismiss() end
    self.views.recycler_view.clearOnScrollListeners()
    self.views.recycler_view.setAdapter(nil)
    self.editor, self.adapter, self.root, self.views, self.bottomSheet = nil, nil, nil, nil, nil
  end

  self.bottomSheet.show()

  -- 加载数据
  self:loadMoreCollections()
  return self.bottomSheet
end

function M:loadMoreCollections()
  if self.isLoading or not self.scope:isAlive() then return end

  local url = self.nextUrl
  if not url then
    url = "https://www.zhihu.com/api/v4/collections/contents/" .. self.opts.contentType .. "/" .. self.opts.contentId
  end

  self.isLoading = true
  local status = self.views.loading_layout
  status.text = "加载中…"
  status.visibility = View.VISIBLE
  status.clickable = false

  local onLoaded = self.scope:runIfAlive(function(code, content)
    self.isLoading = false
    self.views.loading_layout.visibility = View.GONE

    local ok, data = pcall(json.decode, content)
    if code ~= 200 or not ok or type(data) ~= "table" or type(data.data) ~= "table" then
      status.text = "加载失败，点此重试"
      status.visibility = View.VISIBLE
      status.onClick = function() self:loadMoreCollections() end
      return
    end
    local items = data.data

    for _, item in ipairs(items) do
      table.insert(self.collections, {
        id = tostring(item.id),
        title = item.title,
        count = item.item_count or 0,
        checked = item.is_favorited or false,
        originalChecked = item.is_favorited or false,
      })
    end

    self.adapter.notifyDataSetChanged()
    if #self.collections == 0 then
      status.text = "暂无收藏夹，点击右上角新建"
      status.visibility = View.VISIBLE
    end

    -- 列表结束后 next 仍会返回地址，只在未结束且地址变化时留作下一页
    local nextPage = data.paging and not data.paging.is_end and data.paging.next
    if type(nextPage) == "string" and nextPage ~= "" and nextPage ~= url then
      self.nextUrl = nextPage
     else
      self.nextUrl = nil
    end
  end)
  if NetWork.get(url, Headers.defaultHead, onLoaded) == false then onLoaded(-1) end
end

return M