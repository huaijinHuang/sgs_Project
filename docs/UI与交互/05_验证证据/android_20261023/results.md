# Android 首轮测试包验证（2026-10-23）

> 2026-10-24 状态更正：用户反馈该原型在手机上不可玩，已停止作为移动版起点。下文通过数仅表示原自动检查范围，不构成移动体验验收；当时的移动基线为 Gemini v4。现行版本见 [移动端入口](../../../../releases/android/移动端安装与源码入口.md)。原报告内容作为历史保留。

本轮目标：打通 Windows 手机布局预览、Android APK 导出、模拟器安装和实际输入/截图调试流程。基础为当前工作树 `codex/project-development4`、HEAD `7b30bee5c9288899dff8216de37a0d0feca2dc08`，项目修改尚未提交。

## 交付

- APK：`builds/android/sgs-android-test.apk`，58,072,539 字节，签名校验通过（v2/v3）。包名 `org.sgsproject.playtest`，版本 `0.1.0-test`，ARM64 与 x86_64，最低 API 24、目标 API 36。SHA-256 见 `apk_manifest.json`。
- Godot：4.7.2 stable；模拟器：Android 15/API 35，Pixel 5，1080×2340，DPI 440，GPU host。
- 预览：根目录 `手机界面预览.cmd`；构建：`打包Android测试版.cmd`；完整操作见 `tools/android/Android构建与预览工具指南.md`。
- Android 使用可写的 `user://` 存档和设置位置。保留原始随机五选一、规则和 AI；手机模式仅调整展示与输入。

## 验证结果

| 检查 | 用例 | 断言 | 结果 |
| --- | ---: | ---: | --- |
| 手机与桌面布局，五人/八人，三类手机/平板比例 | 12 | 187 | 全部通过 |
| 现有主题和背景回归 | 5 | 209 | 全部通过 |
| 完整 UI 对局、保存/载入、公开信息与输入信号 | 4 | 22,857 | 全部通过 |
| 合计 | 21 | 23,253 | 无失败 |

以上属于自动验证。扫描最终测试日志及 APK 导出日志，未发现 SCRIPT ERROR、Parse Error、Compile Error、Invalid call、ERROR、WARNING 或 leaked。

在 Android 模拟器通过 ADB 实际点击验证：大厅 → 五人/八人模式 → 五选一 → 确认入席；选择麒麟弓并确认装备，界面显示已装备且手牌减少；保存生成非空 `files/saves/slot1.json`，载入后显示“已恢复存档”；最终 APK 覆盖安装后仍可恢复存档；Android 返回键在牌桌打开设置、再次返回关闭设置。实际截图覆盖 2340×1080、1920×1080 和 1600×1200。属于模拟器真实运行与自动输入，并非人工触屏验收或完整 Android 整局验收。

## 发现与修复

1. 导出需要开启 ETC2/ASTC 导入；补齐应用图标，并用当前 JDK 的原生访问选项消除工具警告。
2. 默认排除 tests 目录导致开局所需的两份运行时牌表未打包。现只保留 `treasure_test_cards.json` 与 `deck_expectation_from_a.json`，并排除测试脚本和 AI 实验计划。
3. 原有开发存档和设置写入 res://，Android 改为 user://；电脑路径保持原状。
4. 软件图形后端 SwiftShader 报 GLES uniform 上限并黑屏，模拟器切换为电脑 GPU host 后正常。此前缓存出现非致命“Failed to load cached shader, recompiling”警告；已仅清理本测试应用 shader_cache，保存数据保留，最终清理缓存后冷启动正常；新进程日志无脚本错误、着色器错误或缓存警告，见 app_cold_start_logcat.txt。
5. 调大手机字号后，公共出牌记录的窄栏可能折成三行。手机端改为两行并裁切溢出；桌面显示不变。
6. 旧完整 UI 验收脚本计算原始 160 张牌时，没有过滤五谷池中的牌堆外专属牌，导致 25 次相差一张的失败。生产 public_tracker.gd 未修改；修正测试的独立预期过滤，并新增牌堆外卡不计入 160 张的断言。原失败报告保留为 `interaction_before_results.md`，重跑结果见 `interaction_results.md`。

## 截图说明

`lobby.png`、`select5.png`、`select8.png`：调试过程的大厅和五选一页面；`final-table.png`：带手机返回键处理的五人对局；`settings.png`：返回键打开的设置；`final8.png`、`phone16x9.png`、`tablet.png`：最终交付包在三种比例中的八人对局。均为 ADB 从实际 Android 运行画面截取。

## 尚待验收

这是一版可安装、可运行的横屏测试基础。真机触摸舒适度、刘海/挖孔安全区、更多 Android 版本、全部技能与弹窗、Android 整局体验仍需后续验证。自定义背景文件选择与主观音效尚未做移动端验收。模拟器使用无音频模式，未宣称人工听音验收。
