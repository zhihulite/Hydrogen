-- 模块加载检查
local ok, mod = pcall(require, "core.constants")
print("require core.constants:", ok, ok and type(mod) or tostring(mod))
