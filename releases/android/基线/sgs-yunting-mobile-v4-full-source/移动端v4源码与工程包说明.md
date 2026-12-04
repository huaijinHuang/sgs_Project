# 三国杀 · 云庭 — 完整反编译源码与移动端重构工程包

本压缩包包含从 APK 完整还原的 **133 个 GDScript (`.gd`) 源码文件**、配置文件 (`project.godot`)、数据表 (`data/`)、场景文件 (`scenes/`) 以及移动端重构工具链，可直接供 Codex 或 Godot 4 编辑器使用，无需再次耗费 Token 反编译。

## 目录结构

1. **`project_mobile_v4/`（推荐直接供 Codex / Godot 4 使用的移动端重构版完整工程）**
   - `project.godot`：已配置好 `960 × 520` 逻辑画布、`canvas_items`、`expand`、`fractional` 的工程配置文件。
   - `src/`：全部 133 个 `.gd` 源码文件（包含 `src/presentation/ui/game_ui.gd`、`mobile_layout.gd`、`hero_art.gd`、`visual_theme.gd`、`ui_backdrop.gd`、`match_result.gd`、`hero_library.gd` 及 `src/rules/`、`src/ai/`、`src/core/`、`src/data/` 全套逻辑源码）。
   - `data/`：全部武将、卡牌、模式与文本 JSON 数据文件。
   - `scenes/`：主场景 `main.tscn`。
2. **`src_original_pc/`（原版 `1280 × 800` 未修改源码对照）**
   - 包含原版 APK 反编译出的全部 133 个 `.gd` 源码与原版 `project.godot`，方便用 `diff -u src_original_pc/src/ project_mobile_v4/src/` 直接查看每一处移动端重构改动。
3. **`AGENTS_MOBILE_UI_GUIDE.md`**
   - 专为 Codex 编写的移动端 UI 重构思路、四层分带模型、避坑指南与自动化碰撞检测规范。
4. **`tools_and_docs/`（GDSC v101 字节码编译/反编译与 APK 重打包工具链）**
   - `decompile_gdc.py` / `dump_all_presentation.py`：Godot 4.7 GDSC v101 字节码反编译器。
   - `gdc_compiler.py`：100% 字节级精确的 GDSC v101 编译器。
   - `optimize_ui_v3.py`：移动端 v4 布局重构补丁生成脚本。
   - `simulate_and_render_ui.py`：AABB 矩形零重叠数学校验与 Pillow 1:1 视觉预览渲染器。
   - `rebuild_sparsepck.py` & `build_and_sign_apk.py`：`assets.sparsepck` 索引更新与 APK V1/V2/V3 签名打包脚本。
