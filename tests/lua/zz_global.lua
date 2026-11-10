-- 验证 luajvm 是否支持 Lua 5.5 的 global 声明
local chunk, err = load([[
  global FOO
  FOO = 1
  return FOO
]], "globaltest")
if not chunk then
  print("global_decl:", "unsupported", tostring(err))
  return
end
local ok, v = pcall(chunk)
print("global_decl:", ok, ok and tostring(v) or tostring(v))
