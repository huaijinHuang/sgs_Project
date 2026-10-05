# 当前版本两项已知失败修复：2026-10-05

两项失败均已修复。工作树分支为 `codex/project-development`，起点为 `f5a0de2`；修复仍为未提交改动。主项目 `D:\sgs_Project` 保持该合并提交，状态干净。本报告是 GPT/Codex 自验记录，不替代独立审查。

## 原因与修改

1. `test_rng_shuffle` 复现了 UI 自建随机数发生器与 `randi_range/randomize` 调用违背统一入口约束。`hero_pool.gd` 现在创建独立的 `RngService`，保留原种子异或常量与 Fisher–Yates 算法。选将不复用会话 RNG。规则随机服务与源码扫描测试均未修改，扫描仍覆盖全部 src。
2. `game_ui.gd` 的新种子只在界面输入边界用 Crypto 生成随机字节，再经独立 RngService 转为 1～999999999 的显式开局种子。生成失败时报告错误并保留当前种子；不会对已开始的会话重新播种。此输入随后沿原有开局与存档流程传入会话。API 依据：[Godot 官方随机数文档](https://docs.godotengine.org/en/4.3/tutorials/math/random_number_generation.html)。
3. `test_f3_resolution` 的 one_effect 契约仍硬编码旧版本 `content-f3-1`。当前版本声明已是 `content-f3-2`，`test_f4b_snapshot` 同时将旧版本作为必须拒绝的负面夹具。本次更新契约断言及过期说明，版本声明、牌定义、快照门禁和旧版本拒绝测试保持。

## 实际验证

| 检查 | 结果 |
|---|---|
| 修复前定向复现 | 2 套件 / 18 用例 / 223 断言，16 通过、2 失败，运行期错误 0 |
| 修复后相同定向检查 | 18/18、223 断言通过，运行期错误 0 |
| F4B 全量回归 | 28 套件 / 290 用例 / 6880 断言，全部通过，运行期错误 0 |
| AOE 回归 | 4 套件 / 56 用例 / 1008 断言，全部通过，运行期错误 0 |
| 五人八人实际 UI | 4 用例 / 6892 断言全部通过，运行期错误 0 |
| 结构 / GDScript API | 均退出 0，无问题 |
| 默认场景 | gl_compatibility 运行 10 帧退出 0，无引擎错误 |

原有 UI 用例中增加了 11 个断言，检查修复前录下的固定选将序列、新种子按钮实际信号、输入范围/显示值，以及活跃会话摘要和 RNG 快照不变。种子 2、3、20261004、20261005 的完整选将序列逐个比对，迁移前后完全一致。

`before.md` 与 `after.md` 为两项定向套件报告；`f4b.md`、`aoe.md`、`ui-results.md` 为本轮实际运行报告。`validation.json` 保留原命令与退出码，stdout/stderr 文件保留引擎输出。命令中的 .local 路径是实跑时的暂存位置；本目录是逐字节复制的归档。大型测试存档保留在 `.local/KnownFailures/20261005/ui/`，未重复纳入本归档。

## 修复后的复现基线

本轮固定239个运行文件。内容SHA-256：`a2b636ba66dc968052aba2866646bde7c01d8c705138f8d9d21753ffe0eb1b6b`；基线目录为 `基线/`，保存原始字节、逐文件哈希、引擎哈希及修复补丁。当前源码与新 manifest 完全匹配，ZIP 已在新的空目录恢复并通过逐字节验证。本轮测试运行在当前工作树；未声称已经重跑基线工具中的全部扩展检查。

验证当前工作树：

```powershell
python tools/debug_baseline.py verify "GPT交付/已知失败修复_2026-10-05/基线"
```

在新目录运行完整归档检查：

```powershell
python tools/debug_baseline.py run "GPT交付/已知失败修复_2026-10-05/基线" ".local/DebugBaseline/fixed-run-01"
```

输出目录必须不存在；命令读取 manifest 中固定的引擎及其哈希。运行 F4B 的工作目录仍需 `.local/F4-B` 父目录，基线工具会准备该目录。

修复前基线 `DBG-20261005-cd2f9f8bdf4b` 原样保留，全部101份归档证据哈希仍匹配。它保留原来的2个失败，应作为历史对照使用。本轮新归档的哈希见 `evidence_hashes.json`。
