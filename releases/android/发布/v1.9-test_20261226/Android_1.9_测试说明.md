# 云源杀 · Android 1.9 测试版

2026-12-26 · versionCode 16 · Android 7.0 及以上 · ARM64 / x86_64

[下载安装包](yunyuansha-android-v1.9-test.apk) · [可重建移动源码](source-mobile-v1.9-test.zip) · [版本信息](版本信息.json) · [SHA-256 校验](SHA256SUMS.txt)

- 从 Android 1.8 移动源码同步电脑端提交 `9cc9bc8`。凤九歌的三级「命歌」只将势力改为「命运」。凤九歌和不同阵营角色获得增益，同阵营的其他角色承受减益。移动端的身份徽章、武将说明和战报与新规则一致。
- 同步凤九歌 Bot 对「未来身」、4/5 蓄力时的「护道」转伤和三级命歌攻防的判断，并兼容 1.8 存档中的武将目录指纹。吴帅和龙宫的修订已包含在 1.8 移动基线中。

测试包使用应用 ID `org.sgsproject.yunting.mobile.test` 和本地测试签名，可与正式版 1.8 并存，使用独立存档。覆盖升级正式版需要原签名证书对应的密钥库。

## 验证

Godot 无头回归通过 15 个脚本、228 个用例、9,420 个断言，覆盖三级命歌的身份徽章和战报、旧存档目录指纹、吴帅与龙宫、寒冰剑和当前衣橱入口。历史 1.2 界面脚本在 1.8 基线和本版均有相同的 6 项旧衣橱按钮断言失败。

已核验 APK 签名、对齐、文件完整性、Android 启动入口和两种架构，并用 APK 内的资源启动了 Godot 无头预览。源码 ZIP 已在独立目录重建并通过签名校验。未做 Android 真机安装测试。

## 重建

使用 Godot 4.7.2、Android 导出模板、SDK 和 JDK。Windows 可从项目根目录执行以下命令，使用本机已配置的调试签名。需要覆盖本测试包时，重建也需使用同一测试签名。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1 -ReleaseManifest 'releases/android/发布/v1.9-test_20261226/版本信息.json' -OutputPath 'builds/android/yunyuansha-android-v1.9-test.apk'
```

解压源码 ZIP 后，也可在 Godot 编辑器打开 `project.godot`，使用 `Android Mobile` 预设导出测试 APK。
