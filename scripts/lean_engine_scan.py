#!/usr/bin/env python3
"""`lean_engine_matrix.py` 的基础读取/Lean 注释剥离工具（单一实现口）。"""

from __future__ import annotations

import json
import pathlib


def load_json(path: pathlib.Path) -> tuple[object | None, str]:
    try:
        return json.loads(path.read_text(encoding="utf-8")), ""
    except (OSError, ValueError) as exc:
        return None, f"{path}: 读不到/损坏（{exc}）"


def strip_lean_comments(text: str) -> str:
    """剥掉 Lean 行注释、块注释与字符串；保留换行用于定位。"""
    out: list[str] = []
    i, n = 0, len(text)
    depth = 0
    in_line = in_str = False
    while i < n:
        ch = text[i]
        pair = text[i:i + 2]
        if in_line:
            if ch == "\n":
                in_line = False
                out.append(ch)
            else:
                out.append(" ")
            i += 1
            continue
        if depth:
            if pair == "/-":
                depth += 1
                out.append("  ")
                i += 2
                continue
            if pair == "-/":
                depth -= 1
                out.append("  ")
                i += 2
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if in_str:
            if ch == "\\":
                out.append("  ")
                i += 2
                continue
            if ch == '"':
                in_str = False
                out.append('"')
                i += 1
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if pair == "--":
            in_line = True
            out.append("  ")
            i += 2
            continue
        if pair == "/-":
            depth = 1
            out.append("  ")
            i += 2
            continue
        if ch == '"':
            in_str = True
            out.append('"')
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)