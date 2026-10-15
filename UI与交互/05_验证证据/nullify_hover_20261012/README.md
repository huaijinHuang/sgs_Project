# 无懈窗口悬停半透明优化

日期：2026-10-12。工作区：`C:\Users\junxu\.codex\worktrees\b820\sgs_Project`。

用户采纳 Gemini 的悬停半透明建议，本轮在现有工作区实施。展开的活动无懈窗口在鼠标悬停时，以 0.16 秒 SINE 过渡将底板不透明度降至 85%；移出后恢复。使用 `self_modulate.a`，文字、结算记录、标题拖拽条与响应按钮保持原有不透明度，不穿透点击。

收起、开始拖拽、失焦、打开其他面板、切换至判定或结果展示、回大厅、新局及读档清理时恢复底板。悬停判断读取经过视口转换的输入坐标，按当前窗口几何检查，不重建控件、不改动规则状态或读取额外隐藏信息。

## 本轮验证

- 现有 `run_nullify_drag_ui_tests.gd` 图形运行回归：10 用例、561 断言全部通过，20 张 GPU 截图。涵盖五人/八人、1440×900/1100×800、拖拽、收起、手牌响应、反无懈、滚动历史、缩放、插入结算、存读档与大厅清理。最终证据：`drag_verified/` 及 `drag_verified_execution.json`。
- 本轮定向抓图：`capture_hover.gd` 复用合法无懈测试场景，用 `root.push_input` 注入经 `root.get_final_transform()` 转换的鼠标移动、点击和连续拖拽。不是直接调用规则提交来替代响应操作。最终输出 `hover_v2/`：4 种布局、24 张原始截图、40 份状态采样。
- 四种布局的悬停和选牌悬停底板均为约 0.85；移出、收起、拖拽、面板遮盖、失焦即时清理、结算及大厅均恢复 1.0。标题、子控件和响应按钮 alpha 保持 1.0。`hover_samples.json` 中四种布局均记录规则/RNG 未改变、草稿保留、实际使用后的指定无懈牌进入弃牌区。
- 已打开检查八人紧凑布局不透明/悬停原图及五人常规布局选牌悬停原图，文字与按钮保持清晰，底板可透出背景和被遮挡的公开盘面。
- 最终两次运行退出码均为 0、无 SCRIPT ERROR/Parse Error/Compile Error。存在本机环境的 shader cache 目录创建告警，未声称引擎日志完全无错误；图形渲染、截图及交互仍成功。

`drag_headless_*` 保留了初次编译类型推断失败诊断；该问题已修正。`hover_v1/` 是输入采样修正前的调试材料，不作为最终通过证据。

本轮是实现者定向自验，没有重新开展完整自然对局或 Gemini 独立复审，也不替代用户最终验收。

## 最终源码

`src/presentation/ui/game_ui.gd` SHA-256：`993D89FFBE446CC06503E544AB2935B6E9856670762FD2849EA23E51390D2F15`。

## 复现

Python 请使用真实可执行文件（本机 PATH 的 python.exe 是不可用的 WindowsApps 别名）。在工程根运行：

```powershell
& 'C:\Users\junxu\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe' tools/run_ui_capture.py 'UI与交互/05_验证证据/nullify_hover_20261012' drag_next nullify_drag
& 'C:\Users\junxu\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe' 'UI与交互/05_验证证据/nullify_hover_20261012/capture_process.py' hover_next
```

每次使用新的输出名称，保留原有证据。
