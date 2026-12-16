#!/usr/bin/env python3
"""`compile` 权重级差分检查：Rust 实现 vs Lean 模型。

这不是「源码级 refinement 定理」，而是可复算的权重级差分锚点：
- 语料 = 全部 1/2 状态 DFA × `max_len 0..=3`（有界穷举）
  + 固定种子的 3..8 状态随机 DFA × `max_len 0..=3`；
- Rust 侧调用**真实的** `compile.rs::compile`，Lean 侧调用
  `TritFormal.WSP.Logic.compile`；
- 两侧输出逐层 `rows, cols, 权重, 偏置` 的整数流，脚本逐 token 比较。

用法：
    python scripts/wsp_compile_refine.py
    python scripts/wsp_compile_refine.py --negative   # 自测：篡改一个整数必须报错

退出码 0 = 全部一致；1 = 有不一致/执行失败。
"""

from __future__ import annotations

import argparse
import hashlib
import itertools
import os
import random
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
BENCH_DIR = ROOT / "benchmarks" / "wsp-internal-logic"
LEAN_DIR = ROOT / "lean"


@dataclass(frozen=True)
class Case:
    k: int
    start: int
    accept: tuple[bool, ...]
    delta: tuple[tuple[int, int], ...]
    max_len: int


def all_cases() -> list[Case]:
    cases: list[Case] = []

    # 有界穷举：1/2 状态的全部 DFA（delta 的每个目标任意，accept 任意，start 任意）。
    for k in (1, 2):
        for flat in itertools.product(range(k), repeat=2 * k):
            delta = tuple(
                (flat[2 * q], flat[2 * q + 1]) for q in range(k)
            )
            for mask in range(1 << k):
                accept = tuple(bool(mask & (1 << q)) for q in range(k))
                for start in range(k):
                    for max_len in range(1, 4):
                        cases.append(Case(k, start, accept, delta, max_len))

    # 随机更大状态数；种子固定，保证可复算。
    rng = random.Random(20261209)
    for _ in range(160):
        k = rng.choice([3, 4, 5, 6, 7, 8])
        delta = tuple((rng.randrange(k), rng.randrange(k)) for _ in range(k))
        accept = tuple(rng.choice([False, True]) for _ in range(k))
        start = rng.randrange(k)
        max_len = rng.randrange(1, 4)
        cases.append(Case(k, start, accept, delta, max_len))

    return cases


def corpus_text(cases: list[Case]) -> str:
    lines = [str(len(cases))]
    for case in cases:
        lines.append(f"DFA {case.k} {case.start} {case.max_len}")
        lines.append("".join("1" if a else "0" for a in case.accept))
        for q, (a, b) in enumerate(case.delta):
            lines.append(f"{a} {b}")
    return "\n".join(lines) + "\n"


def check_zero_boundary(cargo: str, lake: str) -> None:
    """max_len=0 的行为差异：Rust 拒绝，Lean 模型接受。"""
    case = Case(2, 0, (True, False), ((0, 1), (1, 0)), 0)
    corpus = corpus_text([case])
    rust = run_process(
        [cargo, "run", "--release", "--quiet", "--bin", "compile_dump"],
        BENCH_DIR,
        corpus,
    )
    if rust.returncode == 0:
        sys.stderr.write("zero boundary 失败：Rust compile(max_len=0) 本应报错却成功\n")
        raise SystemExit(1)
    if "含零" not in rust.stderr:
        sys.stderr.write("zero boundary 失败：Rust 报错信息不是层形状含零\n")
        sys.stderr.write(rust.stderr[-2000:])
        raise SystemExit(1)

    lean = run_process(
        [lake, "env", "lean", "--run", "CompileDump.lean"],
        LEAN_DIR,
        corpus,
    )
    if lean.returncode != 0 or not lean.stdout.strip():
        sys.stderr.write("zero boundary 失败：Lean 侧未能构造 max_len=0 的层\n")
        sys.stderr.write(lean.stderr[-2000:])
        raise SystemExit(1)
    print("negative boundary OK：Rust compile(max_len=0) 报错，Lean 模型仍构造层")


def run_process(cmd: list[str], cwd: Path, stdin: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        cwd=str(cwd),
        input=stdin,
        text=True,
        capture_output=True,
        timeout=900,
        env=os.environ.copy(),
    )


def run(cmd: list[str], cwd: Path, stdin: str) -> str:
    proc = run_process(cmd, cwd, stdin)
    if proc.returncode != 0:
        sys.stderr.write(f"命令失败：{' '.join(cmd)}\n")
        sys.stderr.write(proc.stderr[-4000:])
        raise SystemExit(1)
    return proc.stdout


def parse_dump(text: str, count: int) -> list[list[int]]:
    """把 dump 解析成每 case 的整数列表；同时校验层结构完整。"""
    toks = text.split()
    at = 0
    cases: list[list[int]] = []

    def take_int() -> int:
        nonlocal at
        if at >= len(toks):
            raise ValueError("输出提前结束")
        value = int(toks[at])
        at += 1
        return value

    for _ in range(count):
        layers = take_int()
        ints: list[int] = [layers]
        for _ in range(layers):
            rows = take_int()
            cols = take_int()
            ints.extend((rows, cols))
            for _ in range(rows * cols):
                ints.append(take_int())
            for _ in range(rows):
                ints.append(take_int())
        cases.append(ints)

    if at != len(toks):
        raise ValueError(f"输出尾部多出 {len(toks) - at} 个 token")
    return cases


def first_diff(a: list[int], b: list[int]) -> int | None:
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            return i
    if len(a) != len(b):
        return min(len(a), len(b))
    return None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--negative",
        action="store_true",
        help="自测：篡改 Rust 侧一个整数，必须被差异检查捕获",
    )
    parser.add_argument(
        "--corpus",
        type=Path,
        help="自定义语料文件（格式同脚本生成）；用于检查任意指定 DFA",
    )
    args = parser.parse_args()

    cargo = shutil.which("cargo")
    lake = shutil.which("lake")
    if not cargo:
        sys.stderr.write("找不到 cargo；请把 ~/.cargo/bin 加入 PATH\n")
        return 1
    if not lake:
        sys.stderr.write("找不到 lake；请把 ~/.elan/bin 加入 PATH\n")
        return 1

    check_zero_boundary(cargo, lake)

    if args.corpus:
        corpus = args.corpus.read_text()
        toks = corpus.split()
        if not toks:
            sys.stderr.write("自定义语料为空\n")
            return 1
        count = int(toks[0])
        cases: list[Case] | None = None
        corpus_label = f"自定义语料 {args.corpus}"
    else:
        cases = all_cases()
        corpus = corpus_text(cases)
        count = len(cases)
        corpus_label = (
            "全部 1/2 状态 DFA × max_len 1..=3（有界穷举）"
            "+ 固定种子 3..8 状态随机 DFA × max_len 1..=3"
        )

    rust_out = run(
        [cargo, "run", "--release", "--quiet", "--bin", "compile_dump"],
        BENCH_DIR,
        corpus,
    )
    lean_out = run(
        [lake, "env", "lean", "--run", "CompileDump.lean"],
        LEAN_DIR,
        corpus,
    )

    rust_cases = parse_dump(rust_out, count)
    lean_cases = parse_dump(lean_out, count)

    if args.negative:
        # 只改第一个 case 的层数后面那个整数（rows），保证一定改变。
        if len(rust_cases[0]) < 2:
            sys.stderr.write("negative control: case 太短\n")
            return 1
        rust_cases[0][1] += 1
        diff = first_diff(rust_cases[0], lean_cases[0])
        if diff is None:
            sys.stderr.write("negative control 失败：篡改未被检测\n")
            return 1
        print(f"negative control OK：在 case 0 的第 {diff} 个整数捕获差异")
        return 0

    total_ints = 0
    for i, (rust_case, lean_case) in enumerate(zip(rust_cases, lean_cases)):
        diff = first_diff(rust_case, lean_case)
        if diff is not None:
            case_desc = f"{cases[i]}" if cases is not None else f"case {i}"
            sys.stderr.write(
                f"case {i} 不一致：{case_desc}\n"
                f"  首个差异位置 {diff}\n"
                f"  rust={rust_case[max(0, diff - 3):diff + 4]}\n"
                f"  lean={lean_case[max(0, diff - 3):diff + 4]}\n"
            )
            return 1
        total_ints += len(rust_case)

    digest = hashlib.sha256(
        "\n".join(
            f"{len(c)}:" + ",".join(str(x) for x in c) for c in rust_cases
        ).encode()
    ).hexdigest()

    print(
        f"OK：{count} 个 DFA×max_len，{total_ints} 个整数逐位一致；"
        f"sha256={digest}"
    )
    print(f"覆盖：{corpus_label}")
    print(
        "负结果：max_len=0 时 Rust compile 因 Layer::new 拒绝零列而报错，"
        "Lean 模型仍构造层；差分覆盖从 max_len=1 起。"
    )
    print("边界：这是逐实例差分锚点，不是「任意 DFA 的源码级 refinement 定理」。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
