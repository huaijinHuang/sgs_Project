# 移动端 正式版 1.0 · 2026-11-02

[下载安装包](sgs-android-mobile-v1.0.apk)：73,013,496 字节，版本 `1.0` / versionCode `7`，ARM64 / x86_64，最低 API 24，targetSdk 36。

## 本版定位与更新

本版本定位为**移动端正式版 1.0**（里程碑发布），完整融合当前桌面版本全部新特性、武将衣橱换装、动效渲染增强、高阶困难 AI 决策升级及底层规则健全化修复，同时保持专为移动端定制的 960×520 逻辑分辨率触控布局。

### 1. 正式版 1.0 里程碑规范
- **版本号升级**：正式升级至 `1.0`，Android Manifest `versionCode=7`，应用显示名称《三国杀·云庭》。
- **应用封面 Logo**：保持移动端高清应用主图标（`res://assets/logo.png`），自动生成 Android 多分辨率 mipmap 图标；引擎启动画面简洁无冗余。

### 2. 武将衣橱与动态皮肤系统
- **芳菲仙子专属衣橱**：新增多款高精度原画与动态立绘（月下紫藤仙姝阅卷、夜灯下的静谧书房少女等）。
- **动态着色器特效**：新增 `assets/effects/fangfei/fullscreen_blend.gdshader` 全屏动效混合，支持释放技能时的华丽动效展示。
- **对局席位菜单**：点击对局席位即可展开功能菜单，支持查看武将详情说明以及进入衣橱换装，且设置实时持久化保存。

### 3. 高阶 AI 决策模型与困难难度强化
- **困难难度评估链路重塑**：重构 `difficulty_ai_controller.gd`，全面增强高阶 AI 在进攻点杀、手牌蓄爆、防具利用以及濒死保核方面的权衡模型。
- **锦囊与无懈智能响应**：适配多轮无懈结算与自动跳过传递逻辑，使 AI 决策更加迅捷合理。

### 4. 底层规则与结算健全化修复
- **铁腕与三公无懈传导**：修复武庸【铁腕】与龙公【三公】在无懈可击窗口的跳过响应传递与自动响应机制。
- **慧剑锁定技目标免疫拦截**：完善柏青【慧剑】对「乐不思蜀」的免疫机制，在合法目标筛选与使用前置校验阶段精准排除。
- **五谷丰登多席位分配**：修正五谷结算流程中非响应状态与公共牌池选择的协同问题。

### 5. 底层数据与架构一致性
- 移动工程的 `src/rules/`、`src/ai/`、`src/data/` 和 `data/` 与当前桌面最新版本保持逐字节完全一致（0差异）。
- 维持 8 个核心展示层脚本（`mobile_overlay_files`）的移动端触控优化（960×520 逻辑视口、横向紧凑座位卡、横向技能操作带、中央响应区弹窗避让）。

## 安装与兼容性

- **签名证书**：`47014f950c9fc067f3c1f1c9152fbe9620d30ed610acef73f6c3261c6aea715b`（与 v5、v6 本地调试证书完全相同）。
- **覆盖升级**：与 v5、v6 共享包名 `org.sgsproject.yunting.mobile` 与相同签名证书，支持在 Android 真机/模拟器上直接覆盖升级安装，且已有存档与对局设置完整保留。
- **多版本并存**：与旧版 v4（`org.sgsproject.playtest`）保持包名隔离，互不干扰。

## 验证结论

- **单元与规则回归测试**：
  - `run_hero_wardrobe_ui_tests.gd`：6 用例 / 328 断言 100% 全部通过（席位浮层菜单、武将衣橱与换装系统）。
  - `run_fangfei_dynamic_ui_tests.gd`：5 用例 / 81 断言 100% 全部通过（芳菲仙子全屏着色器特效与视频粒子渲染）。
  - `run_mobile_wardrobe_dynamic_verify.gd`：2 用例 / 32 断言 100% 全部通过（960×520 移动端分辨率对局内换装与动效专项验证）。
  - `run_mobile_v5_ui_tests.gd`：28 用例 / 496 断言 100% 全部通过。
  - `run_mobile_v5_qihai_ui_tests.gd`：13 用例 / 286 断言 100% 全部通过。
  - `run_mobile_layout_tests.gd`：12 用例 / 187 断言 100% 全部通过。
  - `run_honglian_tests.gd`：24 用例 / 1,547 断言 100% 全部通过。
  - `run_boqing_tests.gd`：17 用例 / 2,718 断言 100% 全部通过。
  - `run_wuyong_longgong_nullify_skip_tests.gd`：5 用例 / 39 断言 100% 全部通过。
  - `run_ai_enhanced_tests.gd`：49 用例 / 345 断言 100% 全部通过。
- **静态包体核验**：
  - ZIP CRC 通过，APK 资源解包核验通过，sparsepck 包含 331 项资源，索引消费完整无缺失。
  - 核心脚本、数据文件、着色器与音画资源完整编入包内，无测试日志与外部文档混入。

## 源码与重建

[source-mobile-v1.0.zip](source-mobile-v1.0.zip) 包含移动版完整运行工程，附带 [桌面输入指纹](桌面输入指纹.json)、[移动布局补丁](移动布局相对桌面补丁.patch) 与 [版本信息](版本信息.json)。

在工作树根目录可通过标准脚本重建：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/build_mobile.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/preview_mobile.ps1 -Device WidePhone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/android/deploy_android.ps1 -Serial emulator-5556
```
