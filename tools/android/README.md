# Android 移动版工具

当前版本：[正式版 1.2](../../移动端/发布/v1.2_20261104/README.md)。安装包及可重建源码在 `移动端/发布/v1.2_20261104/`，历史基线保留在 `移动端/发布/v5_20261026/` 与 `移动端/基线/`。

```powershell
# 从冻结源包重建，不修改 PC 工程或发行归档
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
# 根目录快捷入口也使用当前正式版 1.2
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_android.ps1
# Phone / WidePhone / Tablet
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
# 仅校验当前指针与 APK
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -ValidateOnly
# 安装并启动；串号须对应测试设备
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```

需要 Godot 4.7.2、Android 模板、SDK 与 JDK，复用本机已配置的调试导出。先按版本信息核对源码 ZIP 哈希，解压至独立 `.local/android/prepared/`；输出 `builds/android/sgs-android-mobile-v1.2.apk`，日志在对应的 `-logs` 目录。

v6 包名 `org.sgsproject.yunting.mobile`，保持与 v5 相同的调试签名证书，支持同签名覆盖升级保留存档；与证书不同的 v4 并存。安装脚本从当前指针取得包名；指定其他 APK 时通过 aapt 解析，避免启动错误应用。

历史原型仍可用 `-LegacyPrototype` 构建/预览，仅供诊断，不得覆盖归档。未来桌面更新不会自动合入冻结的源包，需要另发移动版本。

模拟器使用电脑 GPU：`start_emulator.ps1 -Headless -SdkPath C:/Users/junxu/AppData/Local/Android/Sdk`，串号 `emulator-5556`。软件 SwiftShader 存在已观察到的 GLES uniform 上限问题。真机/音效需另外验收。
