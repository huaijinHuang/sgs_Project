# Android 移动版工具

当前版本为[云源杀 1.7](../../releases/android/发布/v1.7_20261129/Android_1.7_发布说明.md)。安装包及可重建源码位于 `releases/android/发布/v1.7_20261129/`。

```powershell
# 从冻结源包重建，不修改 PC 工程或发行归档
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
# 根目录快捷入口也使用当前正式版 1.7
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_android.ps1
# Phone / WidePhone / Tablet
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
# 仅校验当前指针与 APK
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -ValidateOnly
# 安装并启动；串号须对应测试设备
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```

需要 Godot 4.7.2、Android 模板、SDK 与 JDK，复用本机已配置的调试导出。构建按版本信息核对源码 ZIP 哈希，解压至独立的 `.local/android/prepared/`。APK 输出到 `builds/android/yunyuansha-android-v1.7.apk`，日志在对应的 `-logs` 目录。

1.7 沿用 1.6 的包名 `org.sgsproject.yunting.mobile` 和签名证书，支持覆盖升级并保留存档。安装脚本从当前指针读取包名，指定其他 APK 时通过 aapt 解析。

历史原型仍可用 `-LegacyPrototype` 构建/预览，仅供诊断，不得覆盖归档。未来桌面更新不会自动合入冻结的源包，需要另发移动版本。

模拟器使用电脑 GPU：`start_emulator.ps1 -Headless -SdkPath C:/Users/junxu/AppData/Local/Android/Sdk`，串号 `emulator-5556`。软件 SwiftShader 存在已观察到的 GLES uniform 上限问题。真机/音效需另外验收。
