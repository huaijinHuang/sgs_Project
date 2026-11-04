# 移动端 正式版 1.2 · 2026-11-04

[下载安装包](sgs-android-mobile-v1.2.apk)：64,415,921 字节，版本 `1.2` / versionCode `9`，ARM64 / x86_64，最低 API 24，targetSdk 36。

## 本版定位与更新

本版本定位为**移动端正式版 1.2**（2v2 组队对抗模式与大厅交互升级版），在正式版 1.1 的防具AOE豁免、痛风翻面协同、弃牌上限规整与顺手日志公开等健全化结算基础之上，正式合入全新 **2v2 龙争虎斗对抗模式**、专属团队 AI 决策策略、队伍胜利结算体系，并在 960×520 移动触控视口下全面适配大厅三模式选位交互与 4 人紧凑牌桌布局。

### 1. 正式版 1.2 规范与版本号升级
- **版本号升级**：正式升级至 `1.2`，Android Manifest `versionCode=9`，应用显示名称《三国杀·云庭》。
- **同签名平滑覆盖**：保持与 v1.1、v1.0、v6、v5 完全相同的调试签名证书，支持 Android 真机与模拟器无缝覆盖升级安装，对局存档与配置持久化 100% 兼容。

### 2. 全新 2v2 龙争虎斗对抗模式合入
- **对称阵营规则与队伍终局**：
  - 新增 `team_2v2` 模式，1/4 号位组成「龙队」，2/3 号位组成「虎队」，全员明置阵营；
  - 接入 `Team2v2Victory` 胜利判定策略，一方席位全员阵亡则另一方立即胜出，并触发对应阵营胜负结算；
  - 战况结算屏支持龙队/虎队胜负展现与 2v2 对抗专属场次轮数信息。
- **2v2 团队协同 AI 决策模型**：
  - 集火突破原则：高阶 AI 准确识别敌方突破口（低体力、少手牌、无防具），集中火力压制；
  - 顺位压制策略：1 号位行动时优先使用延时锦囊贴防 2 号位敌方，破坏对方双联动节奏；
  - 绝对防友伤与团队救急：严禁攻击牌（杀、决斗、过河、顺手）指向己方队友；队友濒死时桃/酒 100% 优先救援；队友残血时审慎克制 AOE 锦囊。

### 3. 移动端 UI 适配与 960×520 交互重构
- **大厅三模式选位入口**：
  - 大厅重构为 2v2 对抗（04 龙争虎斗）、五人局（05 快意交锋）、八人局（08 群雄逐鹿）三张精美卡片；
  - 自动根据移动安全视口计算卡片尺寸与紧凑间距，触控按钮与文字排版自适应。
- **4 人 2v2 移动牌桌布局适配**：
  - 针对 4 人对局定制三角环绕中心点（左翼、正上方、右翼），主视角武将与手牌坞维持黄金下部；
  - 顶栏身份计数器准确显示龙队/虎队存活人数；
  - 席位标签与出牌动画完整支持自适应 `observer_seat_id` 观察视角。

### 4. 底层数据与架构一致性
- 移动工程的 `src/rules/`、`src/ai/`、`src/data/` 和 `data/` 与当前桌面最新版本保持逐字节完全一致（0 差异）。
- 维持 8 个核心展示层脚本（`mobile_overlay_files`）专为 960×520 移动触控视口定制的布局优化。

## 安装与兼容性

- **签名证书**：`47014f950c9fc067f3c1f1c9152fbe9620d30ed610acef73f6c3261c6aea715b`（与 v1.1、v1.0、v5、v6 本地调试证书完全相同）。
- **覆盖升级**：与 v1.1、v1.0 共享包名 `org.sgsproject.yunting.mobile` 与相同签名证书，支持直接覆盖升级安装，且已有存档与对局设置完整保留。
- **多版本并存**：与旧版 v4（`org.sgsproject.playtest`）保持包名隔离，互不干扰。

## 验证结论

- **单元与规则回归测试**：
  - `run_2v2_tests.gd`：3 套件 / 22 用例 / 569 断言 100% 全部通过（2v2 模式建立、规则推进、阵营判定、AI 决策配合度与随机选座分发）。
  - `run_five_fixes_tests.gd`：1 套件 / 7 用例 / 35 断言 100% 全部通过（藤甲免伤、八卦阵万箭齐发、痛风翻面、龙公崩坏手牌上限、剑遁中央展示、顺手牵羊公开战况）。
  - `run_official_heroes_ai_tests.gd`：1 套件 / 9 用例 / 112 断言 100% 全部通过（全部6名正式原创武将在各难度下的AI全对局覆盖）。
  - `run_hero_wardrobe_ui_tests.gd`：6 用例 / 328 断言 100% 全部通过（席位浮层菜单、武将衣橱与换装系统）。
  - `run_fangfei_dynamic_ui_tests.gd`：5 用例 / 81 断言 100% 全部通过（芳菲仙子全屏着色器特效与视频粒子渲染）。
  - `run_mobile_wardrobe_dynamic_verify.gd`：2 用例 / 32 断言 100% 全部通过（960×520 移动端分辨率对局内换装与动效专项验证）。
  - `run_mobile_layout_tests.gd`：12 用例 / 187 断言 100% 全部通过。
  - `run_boqing_tests.gd`：17 用例 / 4,422 断言 100% 全部通过。
  - `run_honglian_tests.gd`：24 用例 / 1,547 断言 100% 全部通过。
  - `run_wuyong_longgong_nullify_skip_tests.gd`：5 用例 / 39 断言 100% 全部通过。
  - `run_selection_sampling_tests.gd`：4 用例 / 1,920 断言 100% 全部通过。
  - `run_dev_hero_switch_ui_tests.gd`：6 用例 / 77 断言 100% 全部通过。
  - `run_harvest_nullify_layer_ui_tests.gd`：9 用例 / 171 断言 100% 全部通过。
  - `run_nullify_pass_trick_ui_tests.final.gd`：13 用例 / 725 断言 100% 全部通过。
- **静态包体核验**：
  - ZIP CRC 通过，APK 资源解包核验通过，sparsepck 包含 330 项资源，索引消费完整无缺失。
  - 核心脚本、数据文件、着色器与音画资源完整编入包内，无测试日志与外部文档混入。

## 源码与重建

[source-mobile-v1.2.zip](source-mobile-v1.2.zip) 包含移动版完整运行工程，附带 [桌面输入指纹](桌面输入指纹.json)、[移动布局补丁](移动布局相对桌面补丁.patch) 与 [版本信息](版本信息.json)。

在工作树根目录可通过标准脚本重建：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```
