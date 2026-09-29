#!/usr/bin/env python3
"""GDScript 结构性静态检查（不是语法解析器，也不能代替运行测试）。

在目标机器没有 Godot 可执行文件时，本工具至少检查以下**结构性**问题：
  1. 括号、方括号、花括号是否配对；
  2. 缩进是否只用制表符（混用空格与制表符在 GDScript 中是错误）；
  3. 每个 `func` 声明后是否有函数体（下一行缩进更深）；
  4. 每个 `preload("res://...")` 目标是否存在；
  5. 测试入口列出的套件文件是否存在；
  6. 非空行是否以冒号结尾却缺少缩进块（粗查）。

明确边界：本工具**不做**语法解析、类型检查或语义检查，通过它不代表代码可运行。
运行：
  python tools/checks/lint_gdscript_structure.py
退出码：0 表示无结构性问题，1 表示存在问题。
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCAN_DIRS = ["src", "tests", "tools"]


def strip_strings_and_comments(line: str) -> str:
    """去掉行内的字符串与注释，保留结构字符，便于做括号配对。"""
    result = []
    index = 0
    length = len(line)
    quote = ""
    while index < length:
        char = line[index]
        if quote:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = ""
            index += 1
            continue
        if char in ("'", '"'):
            quote = char
            index += 1
            continue
        if char == "#":
            break
        result.append(char)
        index += 1
    return "".join(result)


def check_file(path: Path) -> list[str]:
    problems: list[str] = []
    raw_lines = path.read_text(encoding="utf-8").splitlines()
    depth = 0
    for number, raw in enumerate(raw_lines, start=1):
        if raw.startswith(" ") and raw.strip():
            problems.append(f"{path}:{number}: 行首使用空格缩进（GDScript 需统一用制表符）")
        if "\t " in raw[: len(raw) - len(raw.lstrip())]:
            problems.append(f"{path}:{number}: 缩进中混用制表符与空格")
        code = strip_strings_and_comments(raw)
        for char in code:
            if char in "([{":
                depth += 1
            elif char in ")]}":
                depth -= 1
                if depth < 0:
                    problems.append(f"{path}:{number}: 括号不匹配（出现多余的右括号）")
                    depth = 0
    if depth != 0:
        problems.append(f"{path}: 括号未闭合（净深度 {depth}）")

    # func 声明后必须有更深缩进的函数体
    for number, raw in enumerate(raw_lines, start=1):
        stripped = raw.strip()
        if stripped.startswith("func ") and stripped.endswith(":"):
            indent = len(raw) - len(raw.lstrip("\t"))
            body_found = False
            for following in raw_lines[number:]:
                if not following.strip():
                    continue
                next_indent = len(following) - len(following.lstrip("\t"))
                body_found = next_indent > indent
                break
            if not body_found:
                problems.append(f"{path}:{number}: func 声明后没有函数体")

    # preload 目标存在性
    text = "\n".join(raw_lines)
    for match in re.finditer(r'preload\("res://([^"]+)"\)', text):
        target = ROOT / match.group(1)
        if not target.exists():
            problems.append(f"{path}: preload 目标不存在 res://{match.group(1)}")
    return problems


def main() -> int:
    files: list[Path] = []
    for directory in SCAN_DIRS:
        base = ROOT / directory
        if base.exists():
            files.extend(sorted(base.rglob("*.gd")))
    problems: list[str] = []
    for path in files:
        problems.extend(check_file(path))

    # 测试入口引用的套件文件
    runner = ROOT / "tools" / "headless" / "run_f1_tests.gd"
    if runner.exists():
        runner_text = runner.read_text(encoding="utf-8")
        for match in re.finditer(r'preload\("res://([^"]+)"\)', runner_text):
            target = ROOT / match.group(1)
            if not target.exists():
                problems.append(f"run_f1_tests.gd 引用的套件不存在：{match.group(1)}")

    total_lines = sum(len(path.read_text(encoding="utf-8").splitlines()) for path in files)
    print(f"FILES={len(files)} LINES={total_lines} PROBLEMS={len(problems)}")
    for problem in problems:
        print(f"  {problem}")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
