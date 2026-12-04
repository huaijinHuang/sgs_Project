# Godot 4 桌面端卡牌/策略游戏转移动端 UI 重构指南（供 Codex 学习与执行）

本文档总结了将「三国杀 · 云庭」（Godot 4.x 桌面端卡牌游戏，原分辨率 `1280 × 800`）重构为移动端原生横屏体验的完整工程思路、踩坑复盘与验证方法。当 Codex 接手类似的 **PC 转移动端 UI 适配或重构任务**时，请严格遵循以下原则与工作流，切勿仅靠直觉盲目改坐标。

## 1. 核心认知：为什么「只改缩放」救不了桌面端移植 UI？

桌面端 UI（如 `1280 × 800`，16:10 比例）通常拥有充裕的纵向高度（`800px`），习惯采用**多层纵向堆叠**（高顶栏 + 多层高立绘座位卡 + 中央牌桌 + 悬浮按钮 + 高底栏）。直接移植到手机端时会遇到两个结构性矛盾：

1. **物理尺寸与长宽比失配**：主流手机横屏长宽比为 `18:9`、`19.5:9`、`20:9` 甚至 `21:9`，物理屏幕虽宽但**纵向极窄**。如果逻辑画布仍保持 `1280 × 800` 或仅微调至 `1244 × 700`（仅放大约 1.14 倍），在 6 英寸手机屏幕上所有文字、按钮和卡牌都会小得难以阅读和点击。
2. **纵向预算塌缩导致挤压**：一旦将逻辑画布下调至真正的移动端黄金尺寸 **`960 × 520`**（线性放大 **1.54 倍**、面积放大 **2.37 倍**），画布总高度从 `800px` 骤降至 `520px`。此时如果保留原有的 PC 纵向堆叠结构（`240px` 高的竖向座位卡、双层侧翼座位、高顶栏与高底栏），所有元素必然在屏幕中央撞车、挤成一团。

**核心结论**：移动端适配必须同时完成两件事——**① 大幅下调基准逻辑画布尺寸以获得足够的物理放大倍率**，以及 **② 将纵向堆叠的 PC 布局重构为「扁平横向分带 + 删繁化简」的手游原生布局**。

## 2. 视口缩放与刘海/挖孔安全区架构（`MobileLayout`）

### 2.1 Godot 项目窗口与拉伸设置（`project.godot` / `project.binary`）

严禁写死固定窗口覆盖尺寸（`window_width_override` / `window_height_override` 必须清零），统一采用 **`960 × 520` 基准画布 + `canvas_items` + `expand` + `fractional`**：

| 配置项 (`project.godot`) | 桌面端原值 | 移动端推荐值 | 作用说明 |
| :--- | :--- | :--- | :--- |
| `display/window/size/viewport_width` | `1280` | `960` | 基准逻辑宽度（16:9 下为 `960`，20:9 下自动横向扩展至 `~1155`） |
| `display/window/size/viewport_height` | `800` | `520` | 基准逻辑高度，锁定纵向视觉比例，相比 `800p` 线性放大 1.54 倍 |
| `display/window/size/window_width_override` | `1280` | `0` | 禁用固定窗口宽度覆盖，交由设备真实屏幕决定 |
| `display/window/size/window_height_override` | `800` | `0` | 禁用固定窗口高度覆盖 |
| `display/window/stretch/mode` | `"canvas_items"` | `"canvas_items"` | 矢量级 2D/UI 渲染缩放，保持字体与线条边缘锐利 |
| `display/window/stretch/aspect` | `"keep"` / `"fixed"` | `"expand"` | 自适应任意长宽比（18:9 / 19.5:9 / 20:9），绝不产生黑边或拉伸变形 |
| `display/window/stretch/scale_mode` | `"integer"` | `"fractional"` | 允许非整数倍平滑填满整块手机屏幕 |

### 2.2 挖孔屏、刘海屏与圆角安全区换算（`safe_rect`）

手机横屏时，左右两侧往往有前置摄像头挖孔、刘海或底部手势条。`DisplayServer.get_safe_area()` 和 `DisplayServer.get_display_cutouts()` 返回的是**物理屏幕像素坐标**，必须按当前逻辑画布尺寸（`canvas_size`）换算为逻辑坐标，并对全面屏（长宽比 `>= 1.85`）施加安全侧边距：

```gdscript
extends RefCounted

const DESIGN_SIZE := Vector2i(960, 520)

static func enabled() -> bool:
	return OS.has_feature("android") or OS.get_cmdline_user_args().has("--mobile-preview")

static func configure(window: Window) -> void:
	window.content_scale_size = DESIGN_SIZE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

static func get_safe_area() -> Rect2i:
	if DisplayServer.has_method("get_safe_area"):
		return DisplayServer.call("get_safe_area")
	return DisplayServer.get_display_safe_area()

static func safe_rect(canvas_size: Vector2) -> Rect2:
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(get_safe_area())
	var left: float = 12.0
	var top: float = 6.0
	var right: float = 12.0
	var bottom: float = 6.0
	if screen.x > 0.0 and screen.y > 0.0 and safe.size.x > 0.0 and safe.size.y > 0.0:
		left = maxf(left, safe.position.x / screen.x * canvas_size.x)
		top = maxf(top, safe.position.y / screen.y * canvas_size.y)
		right = maxf(right, (screen.x - safe.end.x) / screen.x * canvas_size.x)
		bottom = maxf(bottom, (screen.y - safe.end.y) / screen.y * canvas_size.y)
		for cutout in DisplayServer.get_display_cutouts():
			var rect: Rect2 = Rect2(cutout)
			if rect.position.x <= 8.0 and rect.end.x < screen.x * 0.25:
				left = maxf(left, rect.end.x / screen.x * canvas_size.x + 6.0)
			if rect.end.x >= screen.x - 8.0 and rect.position.x > screen.x * 0.75:
				right = maxf(right, (screen.x - rect.position.x) / screen.x * canvas_size.x + 6.0)
			if rect.position.y <= 8.0 and rect.end.y < screen.y * 0.2:
				top = maxf(top, rect.end.y / screen.y * canvas_size.y + 4.0)
	if enabled():
		var aspect: float = canvas_size.x / maxf(1.0, canvas_size.y)
		var side_pad: float = 24.0 if aspect >= 1.85 else 12.0
		left = maxf(left, side_pad)
		right = maxf(right, side_pad)
		top = maxf(top, 6.0)
		bottom = maxf(bottom, 6.0)
	return Rect2(
		left,
		top,
		maxf(320.0, canvas_size.x - left - right),
		maxf(240.0, canvas_size.y - top - bottom)
	)
```

### 2.3 响应式布局陷阱：为什么在代码生成式 UI 中优先用「`resized` 信号 + 显式同步 `.position`/`.size`」？

当根 `Control` 已经设置了 `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)` 并连接了 `resized.connect(_layout)` 时：
- 如果在 `_layout()` 中对子容器动态修改 `anchor_left / anchor_right / offset_*` 并设置 `GROW_DIRECTION_BOTH`，Godot 的容器与锚点重算可能存在帧内延迟，或者当 `HBoxContainer` 的最小尺寸超出设定偏移时会向两侧双向膨胀，导致紧接着下一行读取 `table_root.size` 计算座位坐标时拿到旧尺寸或发生偏移。
- **最佳实践**：在 `resized` 触发的 `_layout()` 中，直接基于实时 `var safe := _safe_rect()` **同步计算并赋值每个核心区域（`top_root`、`table_root`、`hand_root`、`own_root`、`action_root`）的 `.position` 与 `.size`**。这样不仅 100% 适配任意屏幕长宽比和旋转/折叠屏变化，而且所有下游函数（如 `_place_center_regions()`、`_render_table()`）在同一帧内读取到的 `.size` 绝对精确同步。

## 3. 字体与控件尺寸纪律：避开两大隐蔽陷阱

在本次实战中，曾出现过两次典型的「好心办坏事」导致的界面崩坏，Codex 必须引以为戒：

### 陷阱一：画布缩小与字号放大「双重叠加」导致文字溢出
- **错误做法**：将画布从 `1280 × 800` 缩小到 `960 × 520`（物理尺寸已放大 1.54 倍）的同时，又在 `MobileLayout.font_size()` 中把所有字号强行 `+4pt`（如 `12pt → 16pt`、`14pt → 18pt`）。
- **后果**：代码里大量 `_fixed_label` 的 `Rect2` 高度只有 `18px～20px`，而 `16pt～18pt` 的中文字体行高需要 `24px～26px`，导致所有卡片内部状态文字上下溢出、互相遮盖。
- **正确法则**：当逻辑画布高度已经下调至 `520p` 时，`12pt` 在手机屏幕上的实际物理大小已相当于 `800p` 下的 `18.5pt`。此时 `font_size()` **只需对极小字号做保底兜底**（`<= 11 → 12`，`12 → 13`，其余保持原字号），切勿全局暴涨字号：

```gdscript
static func font_size(requested: int) -> int:
	if requested <= 11: return 12
	if requested <= 12: return 13
	return mini(64, requested)
```

### 陷阱二：在通用 `_button()` 封装中按文本长度强行扩大 `min_size.x`
- **错误做法**：为了防止普通文字按钮被截断，在 `_button(parent, value, callback, min_size)` 中写了：
  `if min_size.x > 0 and min_size.x < 220: min_size.x = maxf(min_size.x, value.length() * 18.0 + 20.0)`
- **后果**：游戏中的手牌（`HandCard`）、五谷丰登牌（`HarvestCard`）、芳华牌（`PrivateCard`）在创建按钮时，把整段卡牌描述传给了 `value`（随后将按钮自身文字设为透明 `Color(0,0,0,0)`，并在 `96px` 宽的范围内自绘子标签）。上述启发式规则把每张手牌按钮的 `custom_minimum_size.x` 强行撑到了 `200px+`，而牌面文字仍画在左上角 `96px` 区域内，导致整个手牌栏和弹窗卡牌严重错位。
- **正确法则**：**通用组件构造函数绝不能篡改调用方显式传入的非零 `min_size`！** 只有当 `min_size.x == 0`（调用方未指定宽度）时，才根据文字长度计算默认宽度。

## 4. 对局界面空间重构：520p 纵向四层零重叠分带模型

针对 `960 × 520`（安全区高约 `508px`）的移动端横屏对局界面，必须彻底抛弃 PC 端的自由散落布局，将屏幕纵向严格划分为 **4 条互不侵入的水平功能带（Horizontal Bands）**：

| 纵向分带 | Y 轴坐标范围 (`520p`) | 高度预算 | 承载组件与空间分配规则 |
| :--- | :--- | :--- | :--- |
| **Band 1：极简顶栏 (`top_root`)** | `y = 6 ～ 42` | `36px` | • **左区 (`x = 0～248`)**：`[返回][托管][存档][读档]`（紧凑按钮 `56×32` / `68×32`）<br>• **中区 (`x = 256～safe.w-194`)**：第 1 行左对齐回合阶段、右对齐轮数与牌堆；第 2 行居中显示存活身份统计<br>• **右区 (`w = 186`)**：`[记牌][战况][设置]`（`58×32` × 3）<br>• **删繁化简**：隐藏顶栏冗余的 `status_label`（操作提示已由底栏 `HandHint` 承担） |
| **Band 2：环绕座位与中央牌桌 (`table_root`)** | `y = 46 ～ 318` | `272px` | • **顶排 AI 座位 (`y = 48 ～ 160`)**：5 人局放 2 座，**8 人局放 5 座**（高 `108～114px`）<br>• **左右侧翼 AI 座位 (`y = 184 ～ 296`)**：无论 5 人局还是 8 人局，**左右两侧各只放 1 座**，与顶排座位保留 `24px+` 垂直间距，绝不纵向叠放两层座位<br>• **中央出牌与响应区 (`x = 160～safe.w-160, y = 168～316`)**：宽达 `616px+`，并排容纳左侧 `side_root`（响应选框 `248×132`）与右侧 `recent_cards`（最近出牌 `182×114`） |
| **Band 3：独立操作与技能带 (`action_root` + `SkillStrip`)** | `y = 322 ～ 358` | `36px` | • **左半区 (`x = sl+4 ～ 440`)**：`[确认出牌][结束阶段][取消][重铸]`（高 `34px`）<br>• **右半区 (`x = safe.end.x-520 ～ safe.end.x`)**：将原 PC 端竖向排列的 `SkillStrip` 重构为**右对齐横向 `HBoxContainer`**，并排显示武将专属资源（如 `仙气 3/5 · 仙灵一级`）与主动技能按钮（如 `[丈八蛇矛][无中·1气]`） |
| **Band 4：底部手牌与主视角扩展坞 (`hand_root` + `own_root`)** | `y = 362 ～ 510` | `148px` | • **左侧手牌坞 (`hand_root`, `w = safe.w - 190`)**：内部顶栏（`y = 2～22`）内嵌 `手牌 · N`、`HandHint` 与翻页按钮 `‹ ›`；下方（`y = 24～144`）平铺 `96 × 114` 手牌，单屏可同时完整展示 **7～9 张手牌**<br>• **右下主视角武将卡 (`own_root`, `182 × 148`)**：与手牌坞等高齐平，顶部（`y = 362`）距离右翼 AI 座位底部（`y = 296`）留有 `66px` 缓冲带 |
| **浮动结算弹窗层 (`judgment` / `harvest` / `fairy`)** | `y = 46 ～ 318` | `≤ 272px` | • 所有对局内弹窗（判定、无懈可击、五谷丰登、芳华、三气归来）高度全部压缩至 `264～272px` 并定位于 `y = 46`，**严格停留在 Band 3 操作带（`y = 322`）与 Band 4 手牌坞（`y = 362`）上方**，选牌响应时绝不遮挡手牌与确认按钮 |

## 5. 组件级「删繁化简，保持功能」重构法则

在手机小尺寸控件内，不能把 PC 端的复杂子结构原封不动地等比缩小，而要**重新组织信息层级，砍掉无意义的占位噪音，同时 100% 保留功能与核心状态**：

### 5.1 座位卡（`_render_seat`）重构：从 `172×244` 竖向高卡变为 `136×108` / `148×114` 紧凑横卡
1. **废除易溢出的左侧竖排武将名，改为顶部横排标题栏**：
   - 原版在左侧 `44px` 窄栏内垂直堆叠了「座位号 + 体力数字 + 勾玉条 + 4 字竖排武将名 + 身份标记按钮」，在 `110px～150px` 高度下竖排文字必然覆盖上下元素。
   - **重构方案**：顶部第一行（`y = 3..20`）横向排列 **`[座位号]` + `[横排武将名]` + `[手牌数]`**（如 `3号  龙宫公主  3张`）。左侧窄栏（`y = 24..bottom`）只放 **体力数字（`3/4`）+ 勾玉条 + 底部身份标记按钮**，彻底根除纵向文字挤压。
2. **合并立绘底纹区与装备区，消除分段挤压**：
   - 原版将立绘区（`portrait_rect`）与装备列表（`Equipment`）上下切分，一旦装了 2 件装备，立绘区就被压扁成一条缝；或者龙宫公主强制保留立绘高度后，装备区只剩 `30px`。
   - **重构方案**：让 `portrait_rect` 与 `Equipment` 共享同一块右侧主体矩形（`Rect2(body_x, 22, body_width, dimensions.y - 43)`）。未装备时隐藏 `'未装备'` 占位字，完整展示武将底纹与国风大字徽章；有装备时自动隐藏背景大字徽章，在整块区域内清晰排列紧凑装备条（`11pt`）。
3. **剔除无意义的默认状态文字**：
   - 原版在角色闲置时底部常驻显示 `'无技能测试将'`，既占空间又制造视觉噪音。重构后仅在真正需要提示时（`'当前回合'`、`'已选目标'`、`'横置'`、`'濒死'`、`'阵亡'` 或武将专属资源）才显示文字，平时保持留白。

### 5.2 核心武将资源（如芳菲仙子「仙气」、龙宫公主「殇」、吴用「忍」）的三重防丢保障
删繁化简时**绝不能误删角色的专属资源数值**，更要注意原代码中的**状态覆盖陷阱**：
- **修复原版覆盖 Bug**：原版代码在 `round == 1` 或触发「尊雅」时，用 `state_text = '清贵光环 · 首轮'` 直接覆盖了 `'仙气%d/%d · 仙灵%d'`，导致玩家首轮看不到仙气值。重构时应改为**追加模式**（`state_text += ' · 首轮'` / `state_text += ' · 尊雅'`）。
- **三重可视化锚点**：
  1. **立绘右下角专属角标（`ShangMark`）**：统一为龙宫公主（`殇 X`）、芳菲仙子（`仙气 X/5`）、吴用（`忍 X`）绘制带边框的高对比度角标，无论自己还是 AI 座位都能一眼识别。
  2. **座位卡底部状态栏（`SeatState`）**：常驻显示 `仙气3/5 · 仙灵一 · 首轮` 等完整状态。
  3. **主视角技能栏左侧（`SkillStrip`）**：在右下角主视角武将卡正上方常驻显示翠绿色 `仙气 X/5 · 仙灵一/二级` 标签，与主动技能按钮并排展示。

## 6. 实测验证工作流：严禁凭直觉盲改 UI

Codex 在修改任何 UI 布局代码时，**严禁只改完代码就交付**，必须执行以下「数学碰撞校验 + 离线视觉渲染自检」闭环：

### 第一步：编写 AABB 边界框碰撞检测脚本（数学实测）
将 `_layout()`、`_render_table()`、`_public_anchor()` 的坐标公式写成独立的 Python 验证脚本，针对 `960 × 520`（16:9 最窄横屏）与 `1144 × 520`（19.8:9 全面屏）、5 人局与 8 人局、有无响应面板（`side_root`）等全部组合，构造所有平级 UI 面板的 `Rect(x, y, w, h)` 并运行两两相交断言：

```python
class Rect:
    def __init__(self, x, y, w, h, name=""):
        self.x, self.y, self.w, self.h, self.name = float(x), float(y), float(w), float(h), name

    @property
    def x2(self): return self.x + self.w
    @property
    def y2(self): return self.y + self.h

    def intersects(self, other, tol=0.5):
        return not (
            self.x2 <= other.x + tol or
            other.x2 <= self.x + tol or
            self.y2 <= other.y + tol or
            other.y2 <= self.y + tol
        )

def assert_zero_overlaps(rects, scenario_name):
    for i in range(len(rects)):
        for j in range(i + 1, len(rects)):
            assert not rects[i].intersects(rects[j]), (
                f"[{scenario_name}] UI 碰撞: {rects[i].name} ({rects[i].x},{rects[i].y},{rects[i].w},{rects[i].h}) "
                f"与 {rects[j].name} ({rects[j].x},{rects[j].y},{rects[j].w},{rects[j].h}) 重叠!"
            )
```

### 第二步：使用 Pillow 渲染真实字号与中文文本的 1:1 视觉预览图
仅检查外框不重叠还不够，还必须用 `PIL.ImageDraw` 加载真实中文字体（如 `NotoSansCJK`），按代码中的精确 `Rect2` 坐标和 `font_size` 将顶栏、8 个座位卡内部子元素、中央出牌、技能条、手牌栏及无懈可击弹窗绘制成 PNG 图像并实际查看：
- 检查每个标签文字是否超出其父级卡片边框；
- 检查按钮宽度是否足以容纳中文字符而不断行或变成 `...`；
- 检查在最拥挤状态（8 人局 + 3 张最近出牌 + 左侧技能响应框 + 底部 4 个操作按钮 + 3 个主动技能按钮 + 无懈可击弹窗）下是否依然层次分明。

### 第三步：打包与字节码完整性自检（针对 Godot 预编译包）
如果项目包含预编译 `.gdc` 字节码与 `assets.sparsepck` 索引：
1. **标识符与字面量校验**：确保标识符表 UTF-32 编码不含多余的 `\x00` 结尾，负数字面量（如 `-1`、`-40`、`-999`）被正确归入 `LITERAL` 常量池而非 `IDENTIFIER`，浮点数严格区分精确 `float32`（`f32 == val`）与 `float64`。
2. **`sparsepck` 索引同步**：任何 `.gdc` 或 `project.binary` 文件修改后，必须同步更新 `assets.sparsepck`（从偏移量 `104` 的 `file_count` 开始遍历）中对应条目的文件大小（`uint64`）与 16 字节 `MD5` 摘要，并校验全部条目无一遗漏。
3. **全量回读验证**：对打包后的 APK 执行反编译回读测试，确认所有 `.gdc` 文件均可无报错还原、所有 `sparsepck` 条目的大小与 MD5 均与 APK 内实际文件 100% 吻合。
