-- layout/cards/skeleton.lua
-- 首屏信息流占位卡

import "android.view.View"

local card = Helpers.Layout.skeletonCard()
card.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
return card
