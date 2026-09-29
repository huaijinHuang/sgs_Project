#!/usr/bin/env python3
"""GDScript 跨文件接口静态检查（不是语法解析器，也不能代替运行测试）。

背景：本机没有 Godot 可执行文件，无法编译或运行 GDScript。本工具在**不改动代码**的前提下，
用轻量解析核对工程内部最容易被忽略、也最容易致命的一类问题——跨文件接口错配：

  1. `const X = preload("res://...")` 的目标文件是否存在；
  2. `X.成员` 是否真的在目标文件里声明（函数、常量、枚举名）；
  3. `X.Enum.成员` 的枚举成员是否存在；
  4. `X.函数(实参...)` 的实参个数是否落在该函数形参允许的区间内（考虑带默认值的形参）；
  5. 同一文件内 `const NAME` / `func name` 是否重复声明。

明确边界：本工具**不做**完整语法解析、不做类型检查、不检查实例方法调用（例如 `session.zones.move_cards(...)`），
通过它不代表代码可编译或可运行。
运行：
  python tools/checks/check_gdscript_api.py
退出码：0 表示未发现接口错配，1 表示发现问题。
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCAN_DIRS = ["src", "tests", "tools"]
UNLIMITED = 10**6
BUILTIN_SCRIPT_MEMBERS = {"new", "get_script", "get_path", "can_instantiate", "reload"}
IDENT = r"[A-Za-z_][A-Za-z0-9_]*"
IDENT_RE = re.compile(IDENT)
PRELOAD_RE = re.compile(rf'^const\s+({IDENT})\s*=\s*preload\("res://([^"]+)"\)', re.MULTILINE)
CONST_RE = re.compile(rf'^const\s+({IDENT})\s*(?::=|=)', re.MULTILINE)
FUNC_RE = re.compile(rf'^(?:static\s+)?func\s+({IDENT})\s*\(', re.MULTILINE)
ENUM_RE = re.compile(rf'^enum\s+({IDENT})?\s*\{{', re.MULTILINE)


def strip_comments_and_strings(text: str) -> str:
    """把注释与字符串替换为等长空白，保留换行与结构字符。"""
    output: list[str] = []
    index = 0
    length = len(text)
    quote = ""
    while index < length:
        char = text[index]
        if quote:
            if char == "\\" and index + 1 < length:
                output.append(" ")
                output.append("\n" if text[index + 1] == "\n" else " ")
                index += 2
                continue
            if char == quote:
                quote = ""
            output.append("\n" if char == "\n" else " ")
            index += 1
            continue
        if char in ("'", '"'):
            quote = char
            output.append(" ")
            index += 1
            continue
        if char == "#":
            while index < length and text[index] != "\n":
                output.append(" ")
                index += 1
            continue
        output.append(char)
        index += 1
    return "".join(output)


def read_balanced(text: str, start: int, opener: str = "(", closer: str = ")") -> str:
    """text[start] 必须是 opener；返回与之配对的括号内内容。"""
    depth = 0
    index = start
    begin = start + 1
    while index < len(text):
        char = text[index]
        if char == opener:
            depth += 1
            if depth == 1:
                begin = index + 1
        elif char == closer:
            depth -= 1
            if depth == 0:
                return text[begin:index]
        index += 1
    return text[begin:]


def split_top_level(text: str) -> list[str]:
    parts: list[str] = []
    depth = 0
    current: list[str] = []
    for char in text:
        if char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
        if char == "," and depth == 0:
            parts.append("".join(current))
            current = []
            continue
        current.append(char)
    parts.append("".join(current))
    return [part.strip() for part in parts if part.strip()]


class ScriptInfo:
    def __init__(self, path: Path):
        self.path = path
        self.relative = str(path.relative_to(ROOT)).replace("\\", "/")
        self.preloads: dict[str, str] = {}
        self.functions: dict[str, tuple[int, int]] = {}
        self.constants: set[str] = set()
        self.enums: dict[str, set[str]] = {}
        self.problems: list[str] = []


def parse_script(path: Path) -> ScriptInfo:
    info = ScriptInfo(path)
    raw = path.read_text(encoding="utf-8")
    text = strip_comments_and_strings(raw)

    # preload 目标必须从原始文本读取：字符串内容在 strip 后已被抹平。
    for match in PRELOAD_RE.finditer(raw):
        info.preloads[match.group(1)] = match.group(2)

    for match in CONST_RE.finditer(text):
        name = match.group(1)
        if name in info.constants:
            info.problems.append(f"{info.relative}: 常量重复声明 {name}")
        info.constants.add(name)

    for match in FUNC_RE.finditer(text):
        name = match.group(1)
        if name in info.functions:
            info.problems.append(f"{info.relative}: 函数重复声明 {name}")
        params = split_top_level(read_balanced(text, match.end() - 1))
        minimum = 0
        maximum = 0
        for parameter in params:
            if parameter.startswith("*"):
                maximum = UNLIMITED
                continue
            maximum += 1
            if "=" not in parameter:
                minimum += 1
        info.functions[name] = (minimum, maximum)

    for match in ENUM_RE.finditer(text):
        enum_name = match.group(1) or ""
        body = read_balanced(text, match.end() - 1, "{", "}")
        members = set()
        for entry in split_top_level(body):
            member = entry.split("=")[0].strip()
            if re.fullmatch(IDENT, member):
                members.add(member)
        if enum_name:
            info.enums[enum_name] = members

    return info


def check_file(info: ScriptInfo, scripts: dict[str, ScriptInfo]) -> list[str]:
    problems: list[str] = []
    # raw 用于读取括号内容（保留字符串与逗号），text 用于定位调用（已抹平注释与字符串内容）。
    # 两者长度与偏移一一对应，因此定位到 text 的下标可以直接用于 raw。
    raw = info.path.read_text(encoding="utf-8")
    text = strip_comments_and_strings(raw)

    for local_name, target in info.preloads.items():
        target_info = scripts.get(target)
        if target_info is None:
            problems.append(f"{info.relative}: preload 目标不存在 res://{target}")
            continue

        for match in re.finditer(rf"\b{re.escape(local_name)}\.", text):
            position = match.end()
            chain: list[str] = []
            while True:
                member_match = IDENT_RE.match(text, position)
                if member_match is None:
                    break
                chain.append(member_match.group(0))
                position = member_match.end()
                if text[position:position + 1] == ".":
                    position += 1
                    continue
                break
            if not chain:
                continue
            rest = text[position:]
            call_offset = position + (len(rest) - len(rest.lstrip()))
            is_call = text[call_offset:call_offset + 1] == "("

            if len(chain) == 1:
                name = chain[0]
                if is_call:
                    if name in target_info.functions:
                        arguments = split_top_level(read_balanced(raw, call_offset))
                        count = len(arguments)
                        minimum, maximum = target_info.functions[name]
                        if not (minimum <= count <= maximum):
                            maximum_text = "不限" if maximum >= UNLIMITED else str(maximum)
                            problems.append(
                                f"{info.relative}: {local_name}.{name}() 传入 {count} 个实参，"
                                f"res://{target} 允许 {minimum}..{maximum_text}"
                            )
                    elif name not in BUILTIN_SCRIPT_MEMBERS:
                        problems.append(
                            f"{info.relative}: 调用 {local_name}.{name}()，但 res://{target} 没有声明该函数"
                        )
                    continue
                if name in target_info.constants or name in target_info.enums:
                    continue
                if name in target_info.functions or name in BUILTIN_SCRIPT_MEMBERS:
                    continue
                problems.append(
                    f"{info.relative}: 引用 {local_name}.{name}，但 res://{target} 没有声明该常量/枚举/函数"
                )
                continue

            enum_name, member = chain[0], chain[1]
            if enum_name in target_info.constants:
                # 形如 Const.SOME_ARRAY.has(x)：在常量值上调用内建方法，不检查。
                continue
            if enum_name not in target_info.enums:
                problems.append(
                    f"{info.relative}: {local_name}.{enum_name}.{member} —— res://{target} 没有枚举 {enum_name}"
                )
            elif member not in target_info.enums[enum_name]:
                problems.append(
                    f"{info.relative}: {local_name}.{enum_name}.{member} —— "
                    f"枚举 {enum_name} 没有成员 {member}"
                )
    return problems


def main() -> int:
    files: list[Path] = []
    for directory in SCAN_DIRS:
        base = ROOT / directory
        if base.exists():
            files.extend(sorted(base.rglob("*.gd")))

    scripts: dict[str, ScriptInfo] = {}
    for path in files:
        relative = str(path.relative_to(ROOT)).replace("\\", "/")
        scripts[relative] = parse_script(path)

    problems: list[str] = []
    for info in scripts.values():
        problems.extend(info.problems)
        problems.extend(check_file(info, scripts))

    preloads = sum(len(info.preloads) for info in scripts.values())
    print(f"FILES={len(scripts)} PRELOADS={preloads} PROBLEMS={len(problems)}")
    for problem in problems:
        print(f"  {problem}")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
