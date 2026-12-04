import os, math
from PIL import Image, ImageDraw, ImageFont

# Find a CJK font on the system
FONT_PATH = None
for candidate in [
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf",
    "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
]:
    if os.path.exists(candidate):
        FONT_PATH = candidate
        break
print("Using CJK font:", FONT_PATH)

def get_font(sz):
    if FONT_PATH:
        return ImageFont.truetype(FONT_PATH, int(sz))
    return ImageFont.load_default()

class Rect:
    def __init__(self, x, y, w, h, name=""):
        self.x = float(x)
        self.y = float(y)
        self.w = float(w)
        self.h = float(h)
        self.name = name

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

    def __repr__(self):
        return f"Rect({self.name}: [{self.x:.1f}, {self.y:.1f}, {self.x2:.1f}, {self.y2:.1f}] ({self.w:.1f}x{self.h:.1f}))"

def compute_battle_layout(canvas_w, canvas_h, seats=8, side_visible=False, has_skill=True):
    aspect = canvas_w / max(1.0, canvas_h)
    side_pad = 24.0 if aspect >= 1.85 else 12.0
    sl = side_pad
    sr = side_pad
    st = 6.0
    sb = 6.0
    safe = Rect(sl, st, canvas_w - sl - sr, canvas_h - st - sb, "safe")

    top_h = 36.0
    hand_h = 148.0
    action_h = 36.0
    own_size = (182.0, 148.0)

    # 1. Top bar
    top_root = Rect(sl, st, safe.w, top_h, "top_root")
    top_actions = Rect(sl, st + 2, 248.0, 32.0, "TopActions")
    tools = Rect(safe.x2 - 186.0, st + 2, 186.0, 32.0, "Tools")
    center_x = top_actions.x2 + 8.0
    center_w = tools.x - center_x - 8.0
    phase_title = Rect(center_x, st, center_w * 0.52, 19.0, "PhaseTitle")
    phase_note = Rect(center_x + center_w * 0.52, st + 1, center_w * 0.48, 18.0, "PhaseNote")
    identities_label = Rect(center_x, st + 19, center_w, 16.0, "IdentitiesLabel")

    # 2. Bottom dock: hand_root & own_root
    own_root = Rect(safe.x2 - own_size[0], safe.y2 - own_size[1], own_size[0], own_size[1], "own_root")
    hand_root = Rect(sl, safe.y2 - hand_h, safe.w - own_size[0] - 8.0, hand_h, "hand_root")

    # 3. Action bar & SkillStrip band (just above hand_root & own_root)
    action_y = hand_root.y - action_h - 4.0
    action_root = Rect(sl + 4.0, action_y, 446.0, action_h, "action_root")
    skill_strip = Rect(own_root.x - 118.0, action_y, 112.0, 34.0, "SkillStrip") if has_skill else None

    # 4. Table root (between top_root and action_root)
    table_top = top_root.y2 + 4.0
    table_bottom = action_y - 4.0
    table_root = Rect(sl, table_top, safe.w, table_bottom - table_top, "table_root")

    # 5. AI Seat cards inside table_root
    seat_w, seat_h = (136.0, 108.0) if seats > 5 else (148.0, 114.0)
    if seats == 5:
        rel_centers = [(0.91, 0.72), (0.67, 0.21), (0.33, 0.21), (0.09, 0.72)]
    else:
        rel_centers = [
            (0.92, 0.73),
            (0.84, 0.20),
            (0.67, 0.20),
            (0.50, 0.20),
            (0.33, 0.20),
            (0.16, 0.20),
            (0.08, 0.73),
        ]
    seat_rects = []
    for idx, (cx_rel, cy_rel) in enumerate(rel_centers):
        cx = cx_rel * table_root.w
        cy = cy_rel * table_root.h
        cx = max(seat_w * 0.5 + 2.0, min(table_root.w - seat_w * 0.5 - 2.0, cx))
        cy = max(seat_h * 0.5 + 2.0, min(table_root.h - seat_h * 0.5 - 2.0, cy))
        sx = table_root.x + cx - seat_w * 0.5
        sy = table_root.y + cy - seat_h * 0.5
        seat_rects.append(Rect(sx, sy, seat_w, seat_h, f"Seat{idx+2}"))

    # 6. Center arena: side_root and recent_cards (public_anchor)
    arena_top = table_root.y + seat_h + 10.0
    arena_h = table_root.y2 - arena_top
    play_card_w, play_card_h = 86.0, 114.0
    recent_total_w = play_card_w + 2 * 52.0  # 3 cards fanned by 52px = 190px
    side_w, side_h = 248.0, 132.0

    if side_visible:
        total_center_w = side_w + 14.0 + recent_total_w
        start_x = table_root.x + (table_root.w - total_center_w) * 0.5
        side_root = Rect(start_x, arena_top + (arena_h - side_h) * 0.5, side_w, side_h, "side_root")
        pub_x = side_root.x2 + 14.0
    else:
        side_root = None
        pub_x = table_root.x + (table_root.w - recent_total_w) * 0.5

    pub_y = arena_top + max(16.0, (arena_h - play_card_h) * 0.5 + 6.0)
    public_label = Rect(pub_x, pub_y - 18.0, recent_total_w, 16.0, "PublicAreaLabel")
    recent_box = Rect(pub_x, pub_y, recent_total_w, play_card_h, "RecentCards")

    return {
        "safe": safe,
        "top_root": top_root,
        "top_children": [top_actions, phase_title, phase_note, identities_label, tools],
        "table_root": table_root,
        "seat_rects": seat_rects,
        "side_root": side_root,
        "public_label": public_label,
        "recent_box": recent_box,
        "action_root": action_root,
        "skill_strip": skill_strip,
        "hand_root": hand_root,
        "own_root": own_root,
    }

def verify_no_overlaps(layout, label=""):
    # Check top children
    tc = layout["top_children"]
    for i in range(len(tc)):
        for j in range(i + 1, len(tc)):
            assert not tc[i].intersects(tc[j]), f"[{label}] Top overlap: {tc[i]} vs {tc[j]}"

    # Check all main battle elements
    elems = (
        [layout["top_root"], layout["hand_root"], layout["own_root"], layout["action_root"]]
        + layout["seat_rects"]
        + [layout["public_label"], layout["recent_box"]]
    )
    if layout["side_root"]:
        elems.append(layout["side_root"])
    if layout["skill_strip"]:
        elems.append(layout["skill_strip"])

    for i in range(len(elems)):
        for j in range(i + 1, len(elems)):
            assert not elems[i].intersects(elems[j]), f"[{label}] Battle overlap: {elems[i]} vs {elems[j]}"
    print(f"PASS [{label}]: 0 overlaps across {len(elems)} battle UI regions and {len(tc)} top HUD elements!")

for cw, ch in [(960, 520), (1144, 520)]:
    for seats in [5, 8]:
        for side_vis in [False, True]:
            lay = compute_battle_layout(cw, ch, seats=seats, side_visible=side_vis, has_skill=True)
            verify_no_overlaps(lay, f"{cw}x{ch}_{seats}p_side={side_vis}")

def draw_seat_card(draw, r, seat_num, name, hp, max_hp, hand_cnt, identity, equips, state_text, is_own=False, is_active=False):
    # Background
    bg = (43, 47, 45)
    edge = (212, 175, 106) if is_active else ((104, 168, 144) if is_own else (82, 88, 84))
    draw.rounded_rectangle([r.x, r.y, r.x2, r.y2], radius=8, fill=bg, outline=edge, width=2 if is_active else 1)

    col = 40.0 if not is_own else 46.0
    body_x = r.x + col + 4.0
    body_w = r.w - col - 8.0

    # Left sidebar divider
    draw.line([r.x + col, r.y + 4, r.x + col, r.y2 - 4], fill=(68, 74, 70), width=1)

    # Seat number
    draw.text((r.x + 5, r.y + 3), f"{seat_num}号" + ("·你" if is_own else ""), font=get_font(12), fill=(104, 168, 144) if is_own else (232, 226, 213))
    # HP
    draw.text((r.x + 6, r.y + 20), f"{hp}/{max_hp}", font=get_font(13), fill=(104, 168, 144) if hp > 1 else (214, 96, 88))
    # Vertical HeroName
    name_y = r.y + 38
    name_h = r.h - 62
    step = min(15, max(11, int(name_h / max(1, len(name)))))
    for idx, ch in enumerate(name):
        draw.text((r.x + 12, name_y + idx * step), ch, font=get_font(step - 1), fill=(232, 226, 213))

    # Identity / Note at bottom-left
    draw.rounded_rectangle([r.x + 3, r.y2 - 22, r.x + col - 2, r.y2 - 3], radius=3, fill=(54, 58, 56), outline=(120, 126, 122))
    draw.text((r.x + 7, r.y2 - 20), identity, font=get_font(11), fill=(212, 175, 106) if identity == "主公" else (164, 168, 162))

    # Top-right: hand count
    draw.text((r.x2 - 42, r.y + 3), f"{hand_cnt}张", font=get_font(12), fill=(164, 168, 162))

    # Portrait / Equipment area
    port_y = r.y + 21
    port_h = r.h - 41
    draw.rounded_rectangle([body_x, port_y, body_x + body_w, port_y + port_h], radius=4, fill=(34, 38, 36), outline=(58, 64, 60))
    # Watermark emblem
    draw.text((body_x + body_w * 0.35, port_y + port_h * 0.2), name[0], font=get_font(24 if not is_own else 30), fill=(64, 88, 82))

    # Equipments
    for e_idx, eq in enumerate(equips[:2 if not is_own else 3]):
        ey = port_y + 3 + e_idx * 20
        if ey + 18 <= port_y + port_h + 2:
            draw.rounded_rectangle([body_x + 2, ey, body_x + body_w - 2, ey + 18], radius=3, fill=(46, 52, 49), outline=(104, 168, 144))
            draw.text((body_x + 5, ey + 1), eq, font=get_font(11), fill=(212, 175, 106))

    # Bottom-right state text
    if state_text:
        draw.text((body_x + 2, r.y2 - 18), state_text, font=get_font(11), fill=(212, 175, 106) if is_active else (164, 168, 162))

def render_mockup(canvas_w, canvas_h, seats, side_visible, out_path):
    lay = compute_battle_layout(canvas_w, canvas_h, seats=seats, side_visible=side_visible, has_skill=True)
    img = Image.new("RGB", (canvas_w, canvas_h), (28, 32, 30))
    draw = ImageDraw.Draw(img)

    # Backdrop top & dock
    draw.rectangle([0, 0, canvas_w, 44], fill=(22, 26, 24))
    draw.line([12, 43, canvas_w - 12, 43], fill=(120, 102, 68), width=1)
    dock_top = canvas_h - 154
    draw.rectangle([0, dock_top, canvas_w, canvas_h], fill=(22, 26, 24))
    draw.line([12, dock_top, canvas_w - 12, dock_top], fill=(70, 76, 72), width=1)

    # Top bar buttons
    ta = lay["top_children"][0]
    bx = ta.x
    for btxt, bw in [("返回", 56), ("托管", 68), ("存档", 56), ("读档", 56)]:
        draw.rounded_rectangle([bx, ta.y, bx + bw, ta.y2], radius=6, fill=(45, 50, 48), outline=(92, 98, 94))
        draw.text((bx + 12, ta.y + 6), btxt, font=get_font(14), fill=(232, 226, 213))
        bx += bw + 4

    pt, pn, idl = lay["top_children"][1:4]
    draw.text((pt.x + 8, pt.y + 1), "1号位 · 出牌阶段", font=get_font(16), fill=(212, 175, 106))
    draw.text((pn.x + 4, pn.y + 2), "第 2 轮 · 牌堆 64 · 弃牌 18", font=get_font(13), fill=(164, 168, 162))
    draw.text((idl.x + 24, idl.y + 1), "主公 1 · 忠臣 2 · 反贼 4 · 内奸 1", font=get_font(12), fill=(212, 175, 106))

    tl = lay["top_children"][4]
    bx = tl.x
    for btxt, bw in [("记牌", 58), ("战况", 58), ("设置", 58)]:
        draw.rounded_rectangle([bx, tl.y, bx + bw, tl.y2], radius=6, fill=(45, 50, 48), outline=(92, 98, 94))
        draw.text((bx + 13, tl.y + 6), btxt, font=get_font(14), fill=(232, 226, 213))
        bx += bw + 6

    # AI Seats
    sample_names = ["秦百胜", "龙宫公主", "吴用", "白衣仙子", "博青", "监天司主", "云庭剑客"]
    sample_equips = [["诸葛连弩", "八卦阵"], ["寒冰剑"], ["仁王盾", "+1马"], [], ["青釭剑"], ["白银狮子"], ["贯石斧"]]
    sample_states = ["魂压1 · 拳剑可用", "殇3/13 · 龙祖可用", "忍2 · 隐忍", "仙气3/5 · 仙灵1", "拳剑 · 用杀1/5", "", "横置"]
    for idx, sr in enumerate(lay["seat_rects"]):
        draw_seat_card(
            draw, sr, idx + 2, sample_names[idx % len(sample_names)],
            3, 4, 4 - (idx % 3), "主公" if idx == 1 else "标记",
            sample_equips[idx % len(sample_equips)],
            sample_states[idx % len(sample_states)],
            is_own=False, is_active=(idx == 1)
        )

    # Side decision box if visible
    if lay["side_root"]:
        sr = lay["side_root"]
        draw.rounded_rectangle([sr.x, sr.y, sr.x2, sr.y2], radius=8, fill=(43, 47, 45), outline=(104, 168, 144), width=2)
        draw.text((sr.x + 10, sr.y + 6), "请选择一项技能效果发动：", font=get_font(13), fill=(104, 168, 144))
        for o_i, o_txt in enumerate(["选项一：摸两张牌", "选项二：令目标弃置一张牌", "暂不发动"]):
            oy = sr.y + 28 + o_i * 32
            draw.rounded_rectangle([sr.x + 10, oy, sr.x2 - 10, oy + 28], radius=5, fill=(54, 60, 58), outline=(92, 98, 94))
            draw.text((sr.x + 18, oy + 5), o_txt, font=get_font(13), fill=(232, 226, 213))

    # Recent cards in center
    pl = lay["public_label"]
    draw.rounded_rectangle([pl.x, pl.y, pl.x2, pl.y2], radius=3, fill=(32, 36, 34), outline=(64, 70, 66))
    draw.text((pl.x + 36, pl.y + 1), "公共牌区 · 最近出牌", font=get_font(11), fill=(164, 168, 162))
    rb = lay["recent_box"]
    for c_i, (suit_r, cname, u_txt) in enumerate([("♠ 9", "杀", "1号\n对2号"), ("♥ K", "闪", "2号\n响应"), ("♣ Q", "无懈可击", "3号\n抵消")]):
        cx = rb.x + c_i * 52
        cy = rb.y + (2 - c_i) * 4
        draw.rounded_rectangle([cx, cy, cx + 86, cy + 114], radius=6, fill=(235, 229, 216), outline=(212, 175, 106), width=1)
        ink = (184, 52, 48) if "♥" in suit_r else (38, 36, 34)
        draw.text((cx + 6, cy + 4), suit_r, font=get_font(13), fill=ink)
        draw.text((cx + 10, cy + 28), cname, font=get_font(16 if len(cname) <= 2 else 14), fill=ink)
        draw.line([cx + 6, cy + 72, cx + 80, cy + 72], fill=(180, 174, 164), width=1)
        draw.text((cx + 6, cy + 76), u_txt, font=get_font(11), fill=(96, 92, 86))

    # Action bar
    ar = lay["action_root"]
    ax = ar.x
    for btxt, bw, gold in [("确认出牌", 104, True), ("结束阶段", 104, False), ("取消", 76, False), ("重铸", 76, False)]:
        draw.rounded_rectangle([ax, ar.y, ax + bw, ar.y2], radius=6, fill=(76, 64, 42) if gold else (45, 50, 48), outline=(212, 175, 106) if gold else (92, 98, 94))
        draw.text((ax + 14, ar.y + 7), btxt, font=get_font(14), fill=(246, 224, 176) if gold else (232, 226, 213))
        ax += bw + 6

    # Skill strip (horizontal bar on right side of action band)
    ss = lay["skill_strip"]
    if ss:
        sx = lay["own_root"].x2 - 336
        for stxt in ["丈八蛇矛", "无中·1气", "桃园·2气"]:
            draw.rounded_rectangle([sx, ar.y, sx + 106, ar.y2], radius=6, fill=(42, 62, 56), outline=(104, 168, 144))
            draw.text((sx + 14, ar.y + 7), stxt, font=get_font(13), fill=(232, 226, 213))
            sx += 112

    # Hand dock
    hr = lay["hand_root"]
    draw.rounded_rectangle([hr.x, hr.y, hr.x2, hr.y2], radius=10, fill=(32, 36, 34), outline=(82, 88, 84))
    draw.text((hr.x + 12, hr.y + 3), "手牌 · 7", font=get_font(13), fill=(104, 168, 144))
    draw.text((hr.x + 88, hr.y + 4), "选牌 → 选目标 → 确认", font=get_font(12), fill=(164, 168, 162))
    # Scroll buttons
    draw.rounded_rectangle([hr.x2 - 74, hr.y + 2, hr.x2 - 42, hr.y + 22], radius=4, fill=(45, 50, 48), outline=(82, 88, 84))
    draw.text((hr.x2 - 62, hr.y + 2), "‹", font=get_font(14), fill=(232, 226, 213))
    draw.rounded_rectangle([hr.x2 - 38, hr.y + 2, hr.x2 - 6, hr.y + 22], radius=4, fill=(45, 50, 48), outline=(82, 88, 84))
    draw.text((hr.x2 - 26, hr.y + 2), "›", font=get_font(14), fill=(232, 226, 213))

    hand_cards = [("♠ A", "决斗", "可选择", False), ("♥ 7", "无中生有", "✓ 已选择", True), ("♣ 8", "杀", "可选择", False), ("♦ Q", "顺手牵羊", "可选择", False), ("♠ K", "过河拆桥", "可选择", False), ("♥ 3", "桃", "待时机", False), ("♣ 2", "八卦阵", "可选择", False)]
    hx = hr.x + 8
    hy = hr.y + 24
    for suit_r, cname, cstate, sel in hand_cards:
        if hx + 96 > hr.x2 - 6:
            break
        draw.rounded_rectangle([hx, hy, hx + 96, hy + 118], radius=7, fill=(244, 240, 226) if sel else (235, 229, 216), outline=(64, 156, 112) if sel else (168, 158, 142), width=3 if sel else 1)
        ink = (184, 52, 48) if ("♥" in suit_r or "♦" in suit_r) else (38, 36, 34)
        draw.text((hx + 8, hy + 4), suit_r, font=get_font(14), fill=ink)
        draw.text((hx + 12, hy + 38), cname, font=get_font(19 if len(cname) <= 2 else 15), fill=ink)
        draw.text((hx + 16, hy + 94), cstate, font=get_font(11), fill=(48, 136, 92) if sel else (112, 108, 100))
        hx += 96 + 6

    # Own root
    draw_seat_card(
        draw, lay["own_root"], 1, "白衣仙子",
        4, 4, 7, "忠臣",
        ["丈八蛇矛", "仁王盾", "-1马"],
        "仙气3/5 · 仙灵1",
        is_own=True, is_active=True
    )

    img.save(out_path)
    print("Saved mockup:", out_path)

render_mockup(960, 520, 5, False, "/tmp/mockup_5p_960x520.png")
render_mockup(960, 520, 8, True, "/tmp/mockup_8p_side_960x520.png")
render_mockup(1144, 520, 8, True, "/tmp/mockup_8p_side_1144x520.png")
