# 移动端 v6 · 2026-10-27

[下载安装包](sgs-android-mobile-v6.apk)：66,724,193 字节，版本 `0.6.0-mobile` / versionCode `6`，ARM64 / x86_64，最低 API 24，targetSdk 36。

## 本版更新

- **应用封面 Logo 图标**：
  - 仅针对移动端安装包配置应用主图标（`application/config/icon="res://assets/logo.png"`），生成 Android 各尺寸 mipmap 应用封面图标；保持启动屏（boot_splash）为引擎默认，不修改启动封面；PC 工程源码保持 0 修改。
- **同步红莲魔尊平衡性调整**：
  - 【独尊】削弱与规范化：调整为“锁定技。你使用的牌无距离限制，且不可被响应（无穿透效果，按最低优先级结算）”。移除对防具（如藤甲、仁王盾）、伤害防止与特定免疫（如司命保护监天塔、慧剑免乐等）的强行穿透判定。
  - 【春秋】手牌上限平衡：调整为“锁定技。你的手牌上限+x（x为当前的气运值）”。移除无限制手牌上限，改为动态跟随春秋气运值（初始9递减）。
  - AI 评估模型与结算链路同步：AI 决策同步适配非穿透机制，修正对防具与保护效果的判定；`src/rules/effects/` 与 `src/rules/settlement/` 中链式传导与牌使用状态同步更新。
- **底层同步与一致性保障**：
  - 移动工程的 `src/rules/`、`src/ai/`、`src/data/` 和 `data/` 与当前桌面最新版本保持逐字节完全一致（0差异）。
  - 维持 8 个核心展示层脚本（`mobile_overlay_files`）的移动端适配（960×520 画布、紧凑横向座位卡、横向技能操作带及中央响应区）。

## 安装与兼容性

- **签名证书**：`47014f950c9fc067f3c1f1c9152fbe9620d30ed610acef73f6c3261c6aea715b`（与 v5 本地调试证书完全相同）。
- **升级与存档**：与 v5 共享包名 `org.sgsproject.yunting.mobile` 与相同签名证书，支持在 Android 设备/模拟器上直接覆盖升级安装，且对局存档与设置完整保留。
- **与 v4 隔离**：继续与旧版 v4（`org.sgsproject.playtest`）并存，互不影响。

## 验证结论

- **单元与规则回归测试**：
  - `run_honglian_tests.gd`：23 用例 / 1,392 断言全部通过（包含藤甲抵挡普通杀、手牌上限动态匹配气运等最新断言）。
  - `run_mobile_v5_ui_tests.gd`：28 用例 / 496 断言全部通过。
  - `run_mobile_v5_qihai_ui_tests.gd`：13 用例 / 286 断言全部通过。
- **静态包体核验**：
  - ZIP CRC、APK 资源解包核验通过，sparsepck 资源索引消费完整，`honglian_rules.gdc` 与 `qihai_rules.gdc` 均已正常编译入包。
  - 无测试工具、文档或缓存文件泄露混入 APK。

## 源码与重建

[source-mobile-v6.zip](source-mobile-v6.zip) 包含移动版完整运行工程，附带 [桌面输入指纹](桌面输入指纹.json)、[移动布局补丁](移动布局相对桌面补丁.patch) 与 [版本信息](版本信息.json)。

在工作树根目录可通过标准脚本重建：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```
