# 发布流程

## 引擎版本

引擎与定制 material 都由 JitPack 按仓库标签构建，坐标 `com.github.zhihulite.luajvm` 与
`com.github.zhihulite:material-components-android`；引擎版本由 `gradle/libs.versions.toml` 的 `luajvm` 指定，即标签名。
Android 宿主层不在引擎里，在本仓库的 `lua` 包。

- `luacTool` 解析 `luajvm-core`，JVM 预编译 Lua 用。
- 运行时解析 `luajvm-core-android`。

解析仓库在 `settings.gradle`。

## Release 签名

本地签名时，在运行 Gradle 的进程中设置以下环境变量。请将私有密钥库和凭据保存在仓库外。

| 环境变量 | 内容 |
| --- | --- |
| `HYDROGEN_KEYSTORE_PATH` | 仓库外密钥库的绝对路径 |
| `HYDROGEN_STORE_PASSWORD` | 密钥库密码 |
| `HYDROGEN_KEY_ALIAS` | 签名密钥别名 |
| `HYDROGEN_KEY_PASSWORD` | 签名密钥密码 |

四项均未设置时，`:app:assembleRelease` 生成未签名 APK，可用于 F-Droid 复现。仅设置部分变量或路径无效会导致 Gradle 配置失败。
签名与未签名产物都叫 `Hydrogen_<versionName>.apk`。本地分发前用 `apksigner verify --print-certs <APK路径>` 验签并核对证书指纹。

GitHub Actions 使用四个 Secrets。将密钥库文件的 Base64 编码保存为 `HYDROGEN_KEYSTORE_BASE64`，其余三项与上表同名。
构建步骤把密钥库临时还原到 runner 的临时目录。仅 `assembleRelease` 允许在未配置签名时上传未签名构建产物。
正式发布、Beta 发布和 Telegram 发送都要求配置签名，且唯一的 Release APK 必须通过 `apksigner verify` 才能继续。

## 构建和验证

使用 JDK 21。在仓库根目录运行以下命令。

```powershell
.\gradlew.bat :app:dependencyInsight --configuration luacTool --dependency luajvm-core
.\gradlew.bat :app:dependencyInsight --configuration releaseRuntimeClasspath --dependency luajvm
.\gradlew.bat :app:precompileLuaAssets
.\gradlew.bat :app:cleanLuaAssets
.\gradlew.bat :app:assembleRelease
```

Debug 默认打包 Lua 源码，Release 默认打包保留调试行号的字节码。`-PluaMode=lua` 或
`-PluaMode=luac` 可覆盖所有选中的变体。预编译失败会中止构建并清理中间文件。

## F-Droid 复现

以发布标签对应的完整提交检出源码，保留 Git 信息和仓库中的文件字节。Windows 可在独立检出时
设置 `core.autocrlf=false` 和 `core.eol=lf`，避免 HTML、JS 等资源发生换行转换。
发布包与重建包使用相同的 LuaJVM 版本、打包模式和 R8 配置（R8 启用但不压缩/不优化/不混淆，仅抹除调试元数据）。Release 使用 APK v2 及以上签名，
覆盖最低版本 Android 7.0。F-Droid 验证器将原包签名复制到未签名重建包后校验整包。

对外发布前核对 `app/build.gradle` 手写的 `versionName/versionCode` 与 APK 文件名，`core/app_info.lua` 只负责更新检查。
F-Droid 构建配方的 `commit` 对应发布 APK 的实际源码。
