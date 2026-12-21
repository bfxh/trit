#!/usr/bin/env python3
"""把 NTVM-1 的 Rust 黄金向量镜像到 Lean，阻止两侧手工漂移。

用法：
- `python3 scripts/native_lean_align.py`：核对
  `lean/TritFormal/NativeVectors.lean` 是否与当前 Rust 生成器逐字一致；
  不一致时退出 1。
- `python3 scripts/native_lean_align.py --write`：重新生成该文件。
- `python3 scripts/native_lean_align.py --self-test`：只跑比对器自测。

生成器是 `crates/trit-machines/examples/native_vectors.rs`；Lean 侧用
`decide` 重算全部字节向量、编解码往返与代表性运行结果。Rust 改了语义
而没人重生成，这里红；重生成后模型不认新语义，`lake build` 红。
"""

from __future__ import annotations

import argparse
import difflib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "lean" / "TritFormal" / "NativeVectors.lean"
CMD = [
    "cargo",
    "run",
    "--quiet",
    "--locked",
    "-p",
    "trit-machines",
    "--example",
    "native_vectors",
]


def render() -> str:
    """调用 Rust 生成器并返回 UTF-8/LF 的 Lean 文件内容。"""
    proc = subprocess.run(
        CMD,
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        capture_output=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit(f"生成器失败（退出码 {proc.returncode}）：{' '.join(CMD)}")
    return proc.stdout.replace("\r\n", "\n").replace("\r", "\n").rstrip() + "\n"


def same_vector(actual: str, expected: str) -> bool:
    """逐字比较两份已规范换行的 Lean 向量文件。"""
    return actual == expected


def self_test() -> int:
    """比对器自身的最小反证：相等必须判同，任何字节漂移必须判异。"""
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, bool(cond)))

    check("相同文本判同", same_vector("abc\n", "abc\n"))
    check("单字节漂移判异", not same_vector("abc\n", "abd\n"))
    check("换行差异判异", not same_vector("abc\n", "abc"))
    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    print(f"self-test: {len(checks) - len(bad)}/{len(checks)} passed")
    return 1 if bad else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="把生成内容写回 NativeVectors.lean（默认只核对）",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="只跑比对器自测",
    )
    args = parser.parse_args()
    if args.self_test:
        return self_test()

    expected = render()
    if args.write:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_text(expected, encoding="utf-8", newline="\n")
        print(f"已写入 {TARGET.relative_to(ROOT)}")
        return 0

    if not TARGET.exists():
        print(f"缺少 {TARGET.relative_to(ROOT)}；先运行 --write", file=sys.stderr)
        return 1
    actual = TARGET.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    if same_vector(actual, expected):
        print(f"NTVM 黄金向量与 Rust 一致：{TARGET.relative_to(ROOT)}")
        return 0

    diff = list(
        difflib.unified_diff(
            actual.splitlines(keepends=True),
            expected.splitlines(keepends=True),
            fromfile=f"{TARGET.relative_to(ROOT)}（当前提交）",
            tofile=f"{TARGET.relative_to(ROOT)}（Rust 生成）",
            n=2,
        )
    )
    sys.stderr.writelines(diff[:120])
    print(
        "\nNTVM 向量漂移：Rust 与 Lean 不再逐字一致。"
        "运行 `python3 scripts/native_lean_align.py --write` 后重跑 Lean 构建。",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
