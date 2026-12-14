#!/usr/bin/env python3
"""Blowfish 初始表 = π 的十六进制展开。本脚本重新算一遍，和入库的表逐字对账。

用法：
  python scripts/pwaudit_pi_tables.py             # 对账（不一致退出 1）
  python scripts/pwaudit_pi_tables.py --print     # 打印 1042 个 u32（P 18 + S 4×256）
  python scripts/pwaudit_pi_tables.py --self-test # 自证：算得出已知字 + 改一位必须被发现

为什么要脚本而不是手抄：表有 1042 个 32 位常量，手抄必错且错得安静。
用 Machin 公式 π = 16·atan(1/5) − 4·atan(1/239) 做**整数定点**运算
（定点基 16，位数 1042×8+32），不碰浮点，任何机器上都算出同一串位。

表在 `crates/pwaudit/src/kdf/blowfish_tables.rs`，被 bcrypt 的 key schedule 使用。
"""

from __future__ import annotations

import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TABLE_FILE = ROOT / "crates" / "pwaudit" / "src" / "kdf" / "blowfish_tables.rs"

WORDS = 1042  # 18 (P) + 4×256 (S)
HEX_DIGITS = WORDS * 8
GUARD = 32  # 多算 32 位十六进制，抵掉截断误差


def arctan_inv(x: int, one: int) -> int:
    """atan(1/x) 的定点值：Σ (-1)^k / ((2k+1)·x^(2k+1))，`one` 是 1.0 的定点表示。"""
    term = one // x
    total = term
    x2 = x * x
    k = 1
    sign = -1
    while term:
        term //= x2
        part = term // (2 * k + 1)
        if part == 0:
            break
        total += sign * part
        sign = -sign
        k += 1
    return total


def pi_words(count: int = WORDS) -> list[int]:
    digits = count * 8 + GUARD
    one = 16**digits
    pi = 16 * arctan_inv(5, one) - 4 * arctan_inv(239, one)
    frac = pi - 3 * one
    hex_str = format(frac, "x").rjust(digits, "0")
    return [int(hex_str[i * 8 : i * 8 + 8], 16) for i in range(count)]


def parse_table(text: str) -> list[int]:
    out: list[int] = []
    for name in ("P", "S0", "S1", "S2", "S3"):
        m = re.search(rf"{name}: \[u32; \d+\] = \[(.*?)\];", text, re.S)
        if not m:
            raise SystemExit(f"表文件里找不到 {name}")
        out += [int(v, 16) for v in re.findall(r"0x[0-9a-fA-F]+", m.group(1))]
    return out


def mismatch(table: list[int], expect: list[int]) -> list[int]:
    """返回与 π 展开不符的下标；长度不同也算不符（用超出的那些下标表示）。"""
    if len(table) != len(expect):
        return list(range(len(table)))
    return [i for i, (a, b) in enumerate(zip(table, expect)) if a != b]


def check(table: list[int], expect: list[int]) -> int:
    if len(table) != len(expect):
        print(f"[FAIL] 表长度 {len(table)} != {len(expect)}")
        return 1
    bad = mismatch(table, expect)
    if bad:
        print(f"[FAIL] {len(bad)} 个字与 π 展开不符，首个在 #{bad[0]}：表 {table[bad[0]]:#010x} / π {expect[bad[0]]:#010x}")
        return 1
    print(f"OK {len(table)} 个字与 π 的十六进制展开逐字相同")
    return 0


def self_test() -> int:
    words = pi_words()
    fails: list[str] = []
    # 已知锚点：Blowfish P[0..3] 是 π 小数部分的前 4 个字。
    for idx, want in ((0, 0x243F6A88), (1, 0x85A308D3), (2, 0x13198A2E), (17, 0x8979FB1B)):
        if words[idx] != want:
            fails.append(f"P[{idx}] = {words[idx]:#010x}，应为 {want:#010x}")
    # 对账器必须能发现一位改动。
    broken = words[:]
    broken[100] ^= 1
    if not mismatch(broken, words):
        fails.append("改一位却没被发现")
    # 表文件必须存在且与 π 一致。
    table = parse_table(TABLE_FILE.read_text(encoding="utf-8"))
    if len(table) != len(words):
        fails.append(f"表长度 {len(table)} != {len(words)}")
    else:
        bad = mismatch(table, words)
        if bad:
            fails.append(f"表与 π 不符：{len(bad)} 个字，首个 #{bad[0]}")
    if fails:
        for f in fails:
            print(f"FAIL {f}")
        return 1
    print(f"OK {len(words)} 个字与 π 的十六进制展开逐字相同")
    print("self-test OK")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--print", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        return self_test()
    words = pi_words()
    if args.print:
        print("\n".join(f"{w:08x}" for w in words))
        return 0
    return check(parse_table(TABLE_FILE.read_text(encoding="utf-8")), words)


if __name__ == "__main__":
    sys.exit(main())
