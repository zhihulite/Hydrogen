--- 工具属性
tool={
  version="1.1",
}
appName="Hydrogen"--应用名称
packageName="io.github.zhihulite.hydrogen"--应用包名

include={"project:app"}--导入，第一个为主程序
debugActivity="io.github.zhihulite.hydrogen.LuaRunActivity"--运行Lua的Activity
compileLua=false--编译Lua，nil为跟随全局
alignZip = nil --优化APK，nil为跟随全局

---图标
---相对路径位于工程根目录下
icon={
  day="app/src/main/ic_launcher-playstore.png",--图标
  night="app/src/main/ic_launcher_night-playstore.png",--暗色模式图标
}
