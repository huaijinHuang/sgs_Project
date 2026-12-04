#!/usr/bin/env python3
"""F1 数据层交叉校验（不依赖 Godot）。

用途
----
本工具只做**数据层**校验：把 data/ 下的实际牌表与两条独立来源逐张核对——
  1. tests/fixtures/deck_expectation_from_a.json（按 A v1.6 3.2–3.5 与 3.7 独立录入的期望值）；
  2. 需求方原始《三国杀军争160张牌堆完整花色点数表.xlsx》（A v1.6 附录 C.1 记载的核对来源）。

边界声明（必须随结果一起引用）
----------------------------
本工具**不是** GDScript 工程的运行测试，也不能代替 tools/headless/run_f1_tests.gd。
它不执行任何规则逻辑，不验证区域移动、随机与摸牌行为。工程侧的运行验证状态以
archive/阶段实施与测试证据/F1_交付报告_v1.0.md 与 F1_实施记录.md 的记录为准。

用法
----
python tools/checks/verify_deck_data.py [--out <证据文件路径>]
默认证据路径：archive/阶段实施与测试证据/F1_证据_牌表数据交叉校验.md
退出码：0 表示全部通过，1 表示存在失败。
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_EVIDENCE_PATH = ROOT / "archive/阶段实施与测试证据" / "F1_证据_牌表数据交叉校验.md"
EVIDENCE_PATH = DEFAULT_EVIDENCE_PATH
SOURCE_XLSX = Path(r"D:\三国杀军争160张牌堆完整花色点数表.xlsx")

SUITS = ["黑桃", "红桃", "梅花", "方块"]
RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
CLASS_BY_DEFINITION_CLASS = {
    "basic": "basic",
    "trick": "trick",
    "equipment": "equipment",
    "treasure": "treasure",
}


class Check:
    def __init__(self, check_id: str, spec: str, description: str, expected: str, actual: str, passed: bool, details=None):
        self.check_id = check_id
        self.spec = spec
        self.description = description
        self.expected = expected
        self.actual = actual
        self.passed = passed
        self.details = list(details or [])


def read_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def normalize_name(name: str) -> str:
    """去掉名称尾部的括号注释，例如 杀（普通）→杀、绝影（+1马）→绝影、寒冰剑(EX)→寒冰剑。"""
    text = str(name).strip()
    while text.endswith("）") and "（" in text:
        text = text[: text.rindex("（")].strip()
    while text.endswith(")") and "(" in text:
        text = text[: text.rindex("(")].strip()
    return text


def normalize_suit(suit: str) -> str:
    return str(suit).strip().rstrip("♠♥♣♦").strip()


def main() -> int:
    global EVIDENCE_PATH
    parser = argparse.ArgumentParser(description="F1 牌表数据层交叉校验")
    parser.add_argument("--out", default=str(DEFAULT_EVIDENCE_PATH), help="证据文件输出路径")
    arguments = parser.parse_args()
    EVIDENCE_PATH = Path(arguments.out)

    checks: list[Check] = []

    # ---------- 读取实际数据 ----------
    definitions_doc = read_json(ROOT / "data" / "cards" / "card_definitions.json")
    deck_doc = read_json(ROOT / "data" / "cards" / "basic_deck_160.json")
    text_doc = read_json(ROOT / "data" / "text" / "card_text_zh.json")
    expectation = read_json(ROOT / "tests" / "fixtures" / "deck_expectation_from_a.json")
    treasure_doc = read_json(ROOT / "tests" / "fixtures" / "treasure_test_cards.json")

    definitions = {item["definition_id"]: item for item in definitions_doc["definitions"]}
    texts = text_doc["texts"]
    cards = deck_doc["cards"]

    name_of = {key: texts.get(item["text_key"], key) for key, item in definitions.items()}

    # ---------- D：定义与文案 ----------
    missing_text = [key for key, item in definitions.items() if item["text_key"] not in texts]
    checks.append(Check("D2", "A v1.6 TC-12", "每个定义的文案键都在文案表中", "0 条缺失",
                        f"{len(missing_text)} 条缺失", not missing_text, missing_text))
    checks.append(Check("D0", "A v1.6 3.2-3.5", "基础牌名定义数量（43 个牌名）", "43",
                        str(len(definitions)), len(definitions) == 43))
    treasure_defs = [key for key, item in definitions.items() if item["card_class"] == "treasure"]
    checks.append(Check("D9", "A v1.6 3.6.1", "正式定义中不含宝物牌（宝物牌不属于基础牌堆）", "0",
                        str(len(treasure_defs)), not treasure_defs, treasure_defs))

    # ---------- 实际统计 ----------
    face_counter: Counter = Counter()
    definition_counter: Counter = Counter()
    definition_suit_counter: Counter = Counter()
    suit_counter: Counter = Counter()
    class_counter: Counter = Counter()
    slot_counter: Counter = Counter()
    id_list = []
    unknown_definitions = []
    invalid_faces = []
    source_set_counter: Counter = Counter()

    for card in cards:
        instance_id = card["instance_id"]
        definition_id = card["definition_id"]
        suit = card["suit"]
        rank = card["rank"]
        id_list.append(instance_id)
        source_set_counter[str(card.get("source_set", ""))] += 1
        definition = definitions.get(definition_id)
        if definition is None:
            unknown_definitions.append(f"{instance_id}:{definition_id}")
            continue
        if suit not in SUITS or rank not in RANKS:
            invalid_faces.append(f"{instance_id}:{suit}{rank}")
            continue
        face_counter[(name_of[definition_id], suit, rank)] += 1
        definition_counter[definition_id] += 1
        definition_suit_counter[(definition_id, suit)] += 1
        suit_counter[suit] += 1
        card_class = definition["card_class"]
        class_counter[card_class] += 1
        if card_class == "trick":
            class_counter["trick_" + str(definition.get("trick_timing"))] += 1
        if card_class == "equipment":
            slot_counter[str(definition.get("equip_slot"))] += 1

    # ---------- C1–C9：张数与小计 ----------
    totals = expectation["totals"]
    actual_totals = {
        "total": len(cards),
        "basic": class_counter["basic"],
        "instant_trick": class_counter["trick_instant"],
        "delayed_trick": class_counter["trick_delayed"],
        "trick": class_counter["trick"],
        "weapon": slot_counter["weapon"],
        "armor": slot_counter["armor"],
        "mount": slot_counter["mount_plus"] + slot_counter["mount_minus"],
        "equipment": class_counter["equipment"],
    }
    id_to_check = {
        "total": "C1", "basic": "C2", "instant_trick": "C3", "delayed_trick": "C4",
        "trick": "C5", "weapon": "C6", "armor": "C7", "mount": "C8", "equipment": "C9",
    }
    labels = {
        "total": "总张数", "basic": "基本牌小计", "instant_trick": "普通锦囊小计",
        "delayed_trick": "延时锦囊小计", "trick": "锦囊牌合计", "weapon": "武器小计",
        "armor": "防具小计", "mount": "坐骑小计", "equipment": "装备牌合计",
    }
    for key, check_id in id_to_check.items():
        expected_value = int(totals[key])
        actual_value = int(actual_totals[key])
        checks.append(Check(check_id, "A v1.6 3.8", labels[key], str(expected_value),
                            str(actual_value), expected_value == actual_value))

    # ---------- C10：每种花色各 40 ----------
    per_suit = int(totals["per_suit"])
    suit_details = [f"{suit}：期望 {per_suit}，实际 {suit_counter[suit]}" for suit in SUITS]
    checks.append(Check("C10", "A v1.6 3.8", "每种花色张数", f"各 {per_suit}",
                        " / ".join(f"{suit} {suit_counter[suit]}" for suit in SUITS),
                        all(suit_counter[suit] == per_suit for suit in SUITS), suit_details))

    # ---------- C11：各牌名数量 ----------
    count_diff = []
    for definition_id, expected_value in expectation["per_definition_counts"].items():
        actual_value = definition_counter[definition_id]
        if actual_value != expected_value:
            count_diff.append(f"{name_of.get(definition_id, definition_id)}：期望 {expected_value}，实际 {actual_value}")
    for definition_id in definition_counter:
        if definition_id not in expectation["per_definition_counts"]:
            count_diff.append(f"{definition_id}：期望 0，实际 {definition_counter[definition_id]}")
    checks.append(Check("C11", "A v1.6 3.2-3.5", "各牌名实体牌数量", "与 3.2-3.5 各表一致",
                        f"{len(count_diff)} 个牌名不一致", not count_diff, count_diff))

    # ---------- C12a：实体 ID 唯一 ----------
    duplicate_ids = [str(value) for value, count in Counter(id_list).items() if count > 1]
    checks.append(Check("C12a", "A v1.6 3.8 C12", "每张实体牌 ID 唯一",
                        f"{len(cards)} 个互不相同的 ID",
                        f"{len(id_list)} 张 / {len(set(id_list))} 个唯一 ID",
                        not duplicate_ids, duplicate_ids))

    # ---------- C12b：逐格牌面与 3.7 一致 ----------
    expected_faces: Counter = Counter()
    grid_problems = []
    for suit, column in expectation["per_face_grid"].items():
        for rank, cells in column.items():
            for raw in cells:
                name = normalize_name(raw)
                if name not in set(name_of.values()):
                    grid_problems.append(f"期望值牌名找不到定义：{raw}")
                    continue
                expected_faces[(name, suit, rank)] += 1
    face_diff = []
    for key in sorted(set(expected_faces) | set(face_counter)):
        want = expected_faces[key]
        got = face_counter[key]
        if want != got:
            face_diff.append(f"{key[1]}{key[2]} {key[0]}：期望 {want} 张，实际 {got} 张")
    checks.append(Check("C12b", "A v1.6 3.7", "逐张牌面（牌名+花色+点数）与 3.7 一览表一致",
                        f"期望牌面种类 {len(expected_faces)}",
                        f"实际牌面种类 {len(face_counter)}，差异 {len(face_diff)} 条",
                        not face_diff and not grid_problems, face_diff + grid_problems))

    # ---------- C13 / C14 ----------
    treasure_in_deck = [str(card["instance_id"]) for card in cards if card["definition_id"] in treasure_defs]
    checks.append(Check("C13", "A v1.6 3.6.1", "基础牌堆不含宝物牌", "0", str(len(treasure_in_deck)),
                        not treasure_in_deck, treasure_in_deck))
    integrity = unknown_definitions + invalid_faces
    checks.append(Check("C14", "A v1.6 3.8", "牌名引用存在且花色点数合法", "0 条问题",
                        f"{len(integrity)} 条问题", not integrity, integrity))

    # ---------- C15：各牌名花色分布 ----------
    suit_dist_diff = []
    for definition_id, per_suit_expected in expectation["per_definition_suit_counts"].items():
        for suit, expected_value in per_suit_expected.items():
            actual_value = definition_suit_counter[(definition_id, suit)]
            if actual_value != expected_value:
                suit_dist_diff.append(
                    f"{name_of.get(definition_id, definition_id)}/{suit}：期望 {expected_value}，实际 {actual_value}"
                )
    checks.append(Check("C15", "A v1.6 3.2-3.5", "各牌名在各花色上的张数", "与各表花色分布一致",
                        f"{len(suit_dist_diff)} 条不一致", not suit_dist_diff, suit_dist_diff))

    # ---------- C16：EX 4 张与附录 C.5 ----------
    ex_marked = {
        (name_of[card["definition_id"]], card["suit"], card["rank"])
        for card in cards
        if str(card.get("source_set", "")) == "ex"
    }
    ex_expected = {
        (normalize_name(item["name"]), item["suit"], item["rank"])
        for item in expectation["ex_faces"]
    }
    ex_diff = []
    for item in sorted(ex_marked - ex_expected):
        ex_diff.append(f"被标记为 ex 但不在附录 C.5 中：{item[1]}{item[2]} {item[0]}")
    for item in sorted(ex_expected - ex_marked):
        ex_diff.append(f"附录 C.5 的牌面未被标记为 ex：{item[1]}{item[2]} {item[0]}")
    checks.append(Check("C16", "A v1.6 附录 C.5", "4 张 EX 牌面与来源标记一致",
                        "4 张", f"{len(ex_marked)} 张", len(ex_marked) == 4 and not ex_diff, ex_diff))

    # ---------- T：测试宝物数据 ----------
    test_instances = treasure_doc["instances"]
    test_definitions = {item["definition_id"]: item for item in treasure_doc["definitions"]}
    treasure_problems = []
    for instance in test_instances:
        definition = test_definitions.get(instance["definition_id"])
        if definition is None:
            treasure_problems.append(f"未定义：{instance['definition_id']}")
            continue
        if definition["card_class"] != "treasure":
            treasure_problems.append(f"{instance['definition_id']} 不是宝物牌")
        if definition.get("default_destination") != "treasure":
            treasure_problems.append(f"{instance['definition_id']} 默认置入目的地不是宝物区")
        if instance.get("suit") is not None or instance.get("rank") is not None:
            treasure_problems.append(f"{instance['definition_id']} 不应有花色或点数")
    checks.append(Check("T1-T5", "A v1.6 3.6.1/TR-10/TR-13；GAP-008", "测试宝物数据合法且带测试标记",
                        "0 条问题", f"{len(treasure_problems)} 条问题",
                        not treasure_problems and bool(treasure_doc.get("test_only")), treasure_problems))

    # ---------- X：与需求方原始 Excel 交叉核对 ----------
    excel_checks, excel_note = cross_check_source_xlsx(face_counter)
    checks.extend(excel_checks)

    # ---------- 输出 ----------
    passed = all(check.passed for check in checks)
    for check in checks:
        print(f"[{'PASS' if check.passed else 'FAIL'}] {check.check_id} {check.description} "
              f"(expected={check.expected}, actual={check.actual})")
        for detail in check.details[:20]:
            print(f"       - {detail}")
    print(f"TOTAL={len(checks)} PASS={sum(1 for c in checks if c.passed)} "
          f"FAIL={sum(1 for c in checks if not c.passed)}")
    write_evidence(checks, len(cards), excel_note)
    return 0 if passed else 1


def cross_check_source_xlsx(face_counter: Counter):
    """与需求方原始 Excel 两个工作表交叉核对。"""
    checks: list[Check] = []
    try:
        import openpyxl  # noqa: PLC0415
    except Exception as error:  # pragma: no cover
        return [Check("X0", "A v1.6 附录 C.1", "读取需求方原始牌表", "可读取",
                      f"未运行（缺少 openpyxl：{error}）", False)], "未运行：缺少 openpyxl"

    if not SOURCE_XLSX.exists():
        return [Check("X0", "A v1.6 附录 C.1", "读取需求方原始牌表", "文件存在",
                      f"未运行（找不到 {SOURCE_XLSX}）", False)], "未运行：源文件缺失"

    workbook = openpyxl.load_workbook(SOURCE_XLSX, data_only=True)
    note = f"源文件：{SOURCE_XLSX}；工作表：{workbook.sheetnames}"

    # 表一：按卡牌明细（分类 | 卡牌名称 | 花色 | 点数 | 数量）
    detail_counter: Counter = Counter()
    detail_rows = 0
    detail_problems = []
    sheet = workbook.worksheets[0]
    for row in sheet.iter_rows(min_row=3, values_only=True):
        category = "" if row[0] is None else str(row[0]).strip()
        name = "" if row[1] is None else str(row[1]).strip()
        suit = "" if row[2] is None else str(row[2]).strip()
        ranks = "" if row[3] is None else str(row[3]).strip()
        quantity = row[4]
        if not name or not ranks:
            continue
        detail_rows += 1
        rank_tokens = [token.strip() for token in ranks.replace("，", "、").split("、") if token.strip()]
        if quantity is not None and int(quantity) != len(rank_tokens):
            detail_problems.append(f"{name}/{suit}：数量列 {quantity} 与点数个数 {len(rank_tokens)} 不符")
        for rank in rank_tokens:
            detail_counter[(normalize_name(name), normalize_suit(suit), rank)] += 1
    detail_diff = diff_text(detail_counter, face_counter)
    checks.append(Check(
        "X1", "A v1.6 附录 C.1（需求方原始牌表 · 明细表）",
        "原始明细表与工程牌表逐张一致", f"{sum(detail_counter.values())} 张",
        f"差异 {len(detail_diff)} 条（行数 {detail_rows}）",
        not detail_diff and not detail_problems, detail_diff + detail_problems,
    ))

    # 表二：按花色点数一览（点数 | 黑桃 | 红桃 | 梅花 | 方块）
    grid_counter: Counter = Counter()
    grid_problems = []
    grid_sheet = workbook.worksheets[1]
    header = None
    for row in grid_sheet.iter_rows(min_row=1, values_only=True):
        cells = ["" if value is None else str(value).strip() for value in row]
        if cells and normalize_suit(cells[1] if len(cells) > 1 else "") in SUITS:
            header = [normalize_suit(cell) for cell in cells]
            continue
        if header is None or not cells or cells[0] not in RANKS:
            continue
        rank = cells[0]
        for column_index in range(1, min(len(header), len(cells))):
            suit = header[column_index]
            if suit not in SUITS:
                continue
            for raw in cells[column_index].replace("，", "、").split("、"):
                name = normalize_name(raw)
                if not name:
                    continue
                grid_counter[(name, suit, rank)] += 1
    grid_diff = diff_text(grid_counter, face_counter)
    checks.append(Check(
        "X2", "A v1.6 附录 C.1（需求方原始牌表 · 花色点数一览）",
        "原始一览表与工程牌表逐格一致", f"{sum(grid_counter.values())} 张",
        f"差异 {len(grid_diff)} 条",
        not grid_diff and not grid_problems, grid_diff + grid_problems,
    ))
    return checks, note


def diff_text(expected: Counter, actual: Counter) -> list[str]:
    problems = []
    for key in sorted(set(expected) | set(actual)):
        want = expected[key]
        got = actual[key]
        if want != got:
            problems.append(f"{key[1]}{key[2]} {key[0]}：期望 {want}，实际 {got}")
    return problems


def write_evidence(checks: list[Check], deck_size: int, excel_note: str) -> None:
    lines = [
        "# F1「状态与区域」牌表数据交叉校验证据（数据层）",
        "",
        "> 本文件由 `tools/checks/verify_deck_data.py` 生成，只做**数据层**校验：",
        "> 把 data/ 下的实际牌表与两条独立来源逐张核对。它不执行 GDScript 规则逻辑，",
        "> 不能代替 `tools/headless/run_f1_tests.gd`。工程运行验证状态见 F1 交付报告与实施记录。",
        "",
        "- 基础牌堆张数：%d" % deck_size,
        "- 核对来源 1：tests/fixtures/deck_expectation_from_a.json（A v1.6 3.2–3.5 / 3.7 / 附录 C.5）",
        "- 核对来源 2：%s" % excel_note,
        "",
        "- 校验项：%d" % len(checks),
        "- 通过：%d" % sum(1 for check in checks if check.passed),
        "- 失败：%d" % sum(1 for check in checks if not check.passed),
        "- 结论：%s" % ("全部通过" if all(check.passed for check in checks) else "存在失败"),
        "",
        "| 编号 | 依据 | 校验项 | 期望 | 实际 | 结果 |",
        "|---|---|---|---|---|---|",
    ]
    for check in checks:
        lines.append("| %s | %s | %s | %s | %s | %s |" % (
            check.check_id, check.spec, check.description, check.expected, check.actual,
            "通过" if check.passed else "**失败**",
        ))
    detail_checks = [check for check in checks if check.details]
    if detail_checks:
        lines.append("")
        lines.append("## 明细")
        for check in detail_checks:
            lines.append("")
            lines.append("### %s %s" % (check.check_id, check.description))
            lines.append("")
            for detail in check.details:
                lines.append("- %s" % detail)
    try:
        EVIDENCE_PATH.parent.mkdir(parents=True, exist_ok=True)
        EVIDENCE_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"EVIDENCE={EVIDENCE_PATH}")
    except OSError as error:
        fallback = Path(__file__).resolve().parent / "F1_证据_牌表数据交叉校验.md"
        fallback.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"WARN 无法写入 {EVIDENCE_PATH}（{error}）")
        print(f"EVIDENCE_FALLBACK={fallback}")


if __name__ == "__main__":
    sys.exit(main())
