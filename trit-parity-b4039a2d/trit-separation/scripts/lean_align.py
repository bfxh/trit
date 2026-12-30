#!/usr/bin/env python3
"""把 `trit-core` 的真值表自动镜像到 Lean，阻止两侧手工漂移。

用法：
- `python3 scripts/lean_align.py`：核对 `lean/TritFormal/GeneratedTables.lean`
  是否与当前 Rust `Algebra` 表逐格一致；不一致时退出 1。
- `python3 scripts/lean_align.py --write`：重新生成该文件（供改表后使用）。

生成器本身是 `crates/trit-core/examples/lean_tables.rs`，输出格式固定；
本脚本只负责调用、比对和写文件，避免在 Python 里复制任何三值表。
"""

from __future__ import annotations

import argparse
import difflib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "lean" / "TritFormal" / "GeneratedTables.lean"


def render() -> str:
    """调用 Rust 生成器并返回 UTF-8/LF 的 Lean 文件内容。"""
    cmd = [
        "cargo",
        "run",
        "--quiet",
        "--locked",
        "-p",
        "trit-core",
        "--example",
        "lean_tables",
    ]
    proc = subprocess.run(
        cmd,
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        capture_output=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit(f"生成器失败（退出码 {proc.returncode}）：{' '.join(cmd)}")
    return proc.stdout.replace("\r\n", "\n").replace("\r", "\n").rstrip() + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="把生成内容写回 GeneratedTables.lean（默认只核对）",
    )
    args = parser.parse_args()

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
    if actual == expected:
        print(f"Lean 真值表与 Rust 一致：{TARGET.relative_to(ROOT)}")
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
        "\n真值表漂移：Rust 与 Lean 不再逐格一致。"
        "若 Rust 侧是权威来源，运行 `python3 scripts/lean_align.py --write` 后重跑 Lean 构建。",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
