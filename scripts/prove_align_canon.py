#!/usr/bin/env python3
"""prove_align 的证书规范形/系数解码/行差异纯函数。

与 Lean 侧同形：指数字典序升序，零系数删掉；系数用 base64url 6 bit 变长编码，
旧证书继续接受十进制整数。原 `prove_align.py` 从此模块导入，避免双实现。
"""

from __future__ import annotations

ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"


def canonical(table: dict[str, str]) -> str:
    """把证书里的展开表压成 Lean 的规范形：指数字典序升序，`0,2,0:1`，零系数删掉。"""
    items: list[tuple[tuple[int, ...], int]] = []
    for key, coeff in table.items():
        slots = key.split(",")
        if len(slots) != 3:
            raise ValueError(f"展开表的键不是三个槽位：{key!r}")
        exps = tuple(int(slot) for slot in slots)
        value = int(coeff)
        if value == 0:
            continue
        items.append((exps, value))
    items.sort(key=lambda item: item[0])
    return ";".join(
        ",".join(str(e) for e in exps) + ":" + str(value) for exps, value in items
    )


def decode_coeff(text: str) -> int:
    """证书系数：base64url 6 bit 变长编码（大端），旧证书也接受十进制整数。"""
    if text.isdigit():
        return int(text)
    value = 0
    for ch in text:
        index = ALPHABET.find(ch)
        if index < 0:
            raise ValueError(f"系数编码含字母表之外的字符：{ch!r}")
        value = value * 64 + index
    return value


def canonical_rows(rows: list) -> str:
    """模 n 项表压成同一规范形：指数补 3 槽位、升序、零系数删掉。"""
    items: list[tuple[tuple[int, ...], int]] = []
    for row in rows:
        if not isinstance(row, list) or len(row) != 2:
            raise ValueError(f"项表元素不是二元组：{row!r}")
        exps = [int(e) for e in row[0]]
        if len(exps) > 3:
            raise ValueError(f"指数超过 3 个槽位：{exps!r}")
        exps = exps + [0] * (3 - len(exps))
        value = decode_coeff(str(row[1]))
        if value == 0:
            continue
        items.append((tuple(exps), value))
    items.sort(key=lambda item: item[0])
    return ";".join(
        ",".join(str(e) for e in exps) + ":" + str(value) for exps, value in items
    )


def diff(expected: list[str], actual: list[str]) -> list[str]:
    """逐行比对，返回人类可读的差异（最多前 5 条）。"""
    out: list[str] = []
    for index in range(max(len(expected), len(actual))):
        want = expected[index] if index < len(expected) else "<缺行>"
        got = actual[index] if index < len(actual) else "<缺行>"
        if want != got:
            out.append(f"第 {index + 1} 行\n  期望 {want}\n  实际 {got}")
            if len(out) >= 5:
                break
    return out


def _raises(fn) -> bool:
    try:
        fn()
    except ValueError:
        return True
    return False