# 移动端 正式版 1.1 · 2026-11-03

[下载安装包](sgs-android-mobile-v1.1.apk)：73,021,688 字节，版本 `1.1` / versionCode `8`，ARM64 / x86_64，最低 API 24，targetSdk 36。

## 本版定位与更新

本版本定位为**移动端正式版 1.1**（体验与规则健全化版本），在正式版 1.0 的衣橱换装、动效渲染增强与高阶困难 AI 决策基础之上，合入最新底层规则修正、技能结算优化与战况日志同步，同时完整维持专为移动端定制的 960×520 逻辑分辨率触控布局。

### 1. 正式版 1.1 规范与版本号升级
- **版本号升级**：正式升级至 `1.1`，Android Manifest `versionCode=8`，应用显示名称《三国杀·云庭》。
- **同签名平滑覆盖**：保持与 v1.0、v6、v5 完全相同的调试签名证书，支持 Android 真机与模拟器无缝覆盖升级安装，对局存档与配置持久化兼容。

### 2. 底层规则与结算健全化修复（5项重点修复）
- **藤甲与八卦阵 AOE 判定及防具无视范围规整**：
  - 修复藤甲防具对「南蛮入侵」和「万箭齐发」的全面免疫效果，不再产生不必要的闪/杀询问与伤害结算；
  - 修复八卦阵在面对「万箭齐发」时的判定出闪响应机制，红桃/方块判定牌成功视为出闪；
  - 修正薄青【剑梅】锁定技，明确仅在出「杀」时无视目标防具，使用普通锦囊牌（如南蛮入侵）时不再错误穿透目标藤甲。
  - 同步重构高阶 AI 对防具与群攻锦囊的价值评估模型，AI 准确感知藤甲免伤与八卦阵出闪概率。
- **阵亡【痛风】翻面跳过与回合结束结算协同**：
  - 击杀秦百胜触发【痛风】翻面后，跳过的回合正确翻回正面，且跳过回合期间严禁触发薄青【剑隐】回合结束摸牌。
- **龙公【崩坏】与弃牌阶段手牌上限**：
  - 修正龙公弃牌阶段手牌上限结算顺序，依据【崩坏】扣血前当前体力值计算手牌上限；
  - 完善高阶 AI 在濒死状态下【三气】急救弃牌决策，优先保留桃与闪等高保命牌，优先弃置黑桃杀。
- **薄青【剑遁】中央弃牌展示队列同步**：
  - 薄青发动【剑遁】技能弃置的手牌正确加入中央牌桌展示队列，明确标注「剑遁弃置」，牌桌展示与桌面端完全一致。
- **【顺手牵羊】牌面公开与战况日志投影**：
  - 修复【顺手牵羊】获得手牌事件的观察者投影，向第三方公开获得的手牌牌面，战况日志精准记录所牵卡牌的花色与点数。

### 3. 移动端 UI 适配与展示增强
- **席位翻面变暗与状态标签显示**：席位在处于 `FLIPPED`（翻面）状态时整体灰度变暗（Modulate 0.65），席位状态标签显式前置【翻面】提示，触控交互更直观。
- **触控布局维持**：严格保持 960×520 逻辑视口、横向紧凑座位卡、横向技能操作带、中央响应区弹窗避让及衣橱浮层触控适配。

### 4. 底层数据与架构一致性
- 移动工程的 `src/rules/`、`src/ai/`、`src/data/` 和 `data/` 与当前桌面最新版本保持逐字节完全一致（0差异）。
- 维持 8 个核心展示层脚本（`mobile_overlay_files`）的移动端触控优化。

## 安装与兼容性

- **签名证书**：`47014f950c9fc067f3c1f1c9152fbe9620d30ed610acef73f6c3261c6aea715b`（与 v1.0、v5、v6 本地调试证书完全相同）。
- **覆盖升级**：与 v1.0 共享包名 `org.sgsproject.yunting.mobile` 与相同签名证书，支持直接覆盖升级安装，且已有存档与对局设置完整保留。
- **多版本并存**：与旧版 v4（`org.sgsproject.playtest`）保持包名隔离，互不干扰。

## 验证结论

- **单元与规则回归测试**：
  - `run_five_fixes_tests.gd`：1 套件 / 7 用例 / 35 断言 100% 全部通过（藤甲免伤、八卦阵万箭齐发、痛风翻面、龙公崩坏手牌上限、剑遁中央展示、顺手牵羊公开战况）。
  - `run_official_heroes_ai_tests.gd`：1 套件 / 9 用例 / 112 断言 100% 全部通过（全部6名正式原创武将在各难度下的AI全对局覆盖）。
  - `run_hero_wardrobe_ui_tests.gd`：6 用例 / 328 断言 100% 全部通过（席位浮层菜单、武将衣橱与换装系统）。
  - `run_fangfei_dynamic_ui_tests.gd`：5 用例 / 81 断言 100% 全部通过（芳菲仙子全屏着色器特效与视频粒子渲染）。
  - `run_mobile_wardrobe_dynamic_verify.gd`：2 用例 / 32 断言 100% 全部通过（960×520 移动端分辨率对局内换装与动效专项验证）。
  - `run_mobile_v5_ui_tests.gd`：28 用例 / 496 断言 100% 全部通过。
  - `run_mobile_v5_qihai_ui_tests.gd`：13 用例 / 286 断言 100% 全部通过。
  - `run_mobile_layout_tests.gd`：12 用例 / 187 断言 100% 全部通过。
  - `run_honglian_tests.gd`：24 用例 / 1,547 断言 100% 全部通过。
  - `run_boqing_tests.gd`：17 用例 / 2,718 断言 100% 全部通过。
  - `run_wuyong_longgong_nullify_skip_tests.gd`：5 用例 / 39 断言 100% 全部通过。
  - `run_selection_sampling_tests.gd`：抽样验证全部通过。
  - `run_dev_hero_switch_ui_tests.gd`：6 用例 / 77 断言 100% 全部通过。
  - `run_harvest_nullify_layer_ui_tests.gd`：9 用例 / 171 断言 100% 全部通过。
  - `run_nullify_pass_trick_ui_tests.gd`：13 用例 / 725 断言 100% 全部通过。
- **静态包体核验**：
  - ZIP CRC 通过，APK 资源解包核验通过，sparsepck 包含 331 项资源，索引消费完整无缺失。
  - 核心脚本、数据文件、着色器与音画资源完整编入包内，无测试日志与外部文档混入。

## 源码与重建

[source-mobile-v1.1.zip](source-mobile-v1.1.zip) 包含移动版完整运行工程，附带 [桌面输入指纹](桌面输入指纹.json)、[移动布局补丁](移动布局相对桌面补丁.patch) 与 [版本信息](版本信息.json)。

在工作树根目录可通过标准脚本重建：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```
