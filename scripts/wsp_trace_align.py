#!/usr/bin/env python3
"""把 `trit-wspace` 的逐节点搜索 trace 与选中规则镜像到 Lean，阻止两侧手工漂移。

用法：
- `python3 scripts/wsp_trace_align.py`：核对
  `lean/TritFormal/WSPCanonicalTraceData.lean` 是否与当前 Rust canonical
  搜索的实跑事件、选中规则、原网 / 规范网逐条一致；不一致退出 1。
- `python3 scripts/wsp_trace_align.py --write`：重新生成该文件（改搜索后使用）。

生成器是 `crates/trit-wspace/examples/lean_canonical_trace.rs`，输出格式固定；
本脚本只负责调用、比对和写文件。Lean 侧 `traceTreeOk` 校验节点进出栈与
`branch → visit` 相邻层，七个 `fixture_trace_folds_*` 定理用 `decide` 把事件
列表经模型自己的 `addStatsLayer` 折成 `fixtureStats` 七个计数。规则部分把
Rust `Canonicalization.rule` 压平成 `RuleTrace.RuleAtom`，`fixtureBase` /
`fixtureFinal` 是同一小网的原网与规范网；`fixture_selected_rules_apply` 用
`native_decide` 证 `applyRules (decodeRules fixtureSelectedRules) fixtureBase`
逐层等于 `fixtureFinal`。Rust 改了事件 / 规则语义而没人重生成，这里红；
重生成后 Lean 不认新事件或规则，`lake build` 红。两边都不红才算对齐。
"""

from __future__ import annotations

import argparse
import difflib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "lean" / "TritFormal" / "WSPCanonicalTraceData.lean"

CMD = [
    "cargo",
    "run",
    "--quiet",
    "--locked",
    "-p",
    "trit-wspace",
    "--features",
    "lean-trace",
    "--example",
    "lean_canonical_trace",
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


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="把生成内容写回 WSPCanonicalTraceData.lean（默认只核对）",
    )
    args = parser.parse_args()

    expected = render()
    rel = TARGET.relative_to(ROOT)
    if args.write:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_text(expected, encoding="utf-8", newline="\n")
        print(f"已写入 {rel}")
        return 0

    if not TARGET.exists():
        print(f"缺少 {rel}；先运行 --write", file=sys.stderr)
        return 1
    actual = TARGET.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    if actual == expected:
        print(f"canonical trace / 选中规则与 Rust 一致：{rel}")
        return 0

    diff = list(
        difflib.unified_diff(
            actual.splitlines(keepends=True),
            expected.splitlines(keepends=True),
            fromfile=f"{rel}（当前提交）",
            tofile=f"{rel}（Rust 生成）",
            n=2,
        )
    )
    sys.stderr.writelines(diff[:120])
    print(
        "\ncanonical trace / 选中规则漂移：Rust 侧逐节点事件、规则或网与 Lean 模型不再逐条一致。"
        "若 Rust 侧是权威来源，运行 `python3 scripts/wsp_trace_align.py --write` 后重跑 `lake build`。",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
