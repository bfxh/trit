#!/usr/bin/env python3
"""把 `trit-wspace` 的编辑/网络读数/修补语义镜像到 Lean，阻止两侧手工漂移。

用法：
- `python3 scripts/wsp_lean_align.py`：核对
  1. `lean/TritFormal/WspVectors.lean`（Patch / Journal / Net 前向 / Plan 等）；
  2. `lean/TritFormal/WSPNetRepairVectors.lean`（Net f32 读数 / 无损状态键 / 小网络 BFS repair）
  是否与当前 Rust 实跑结果逐字一致；不一致退出 1。
- `python3 scripts/wsp_lean_align.py --write`：重新生成两份文件（改语义后使用）。

生成器分别是 `crates/trit-wspace/examples/lean_vectors.rs` 与
`crates/trit-wspace/examples/net_repair_vectors.rs`，输出格式固定；
本脚本只负责调用、比对和写文件。Lean 侧由 `WspVectors` 的 `vectors_agree` /
`patch_agree` / `journal_agree` / `net_journal_agree` / `net_agree` / `plan_verify_agree` /
`gauge_align_agree` / `row_probe_agree` / `row_solve_agree` /
`lift_solved_agree` / `lift_step_agree` / `lift_row_infeasible_agree` /
`candidate_agree` / `search_agree` / `plan_options_agree` / `plan_failure_agree` /
`row_search_agree` / `level_satisfies_agree` / `program_level_agree` /
`policy_default_agree` / `acceptance_agree` / `report_agree` /
`certificate_verify_agree` / `readout_edit_agree` / `gate_edit_agree` /
`program_run_agree` / `script_run_agree` / `geom_accept_agree` / `scan_agree` /
`index_read_agree` / `index_json_parse_agree` / `index_json_render_agree` /
`index_io_agree` / `wire_encode_agree` / `wire_decode_agree`，以及
`WspNetRepairVectors` 的 `readout_agree` / `state_key_agree` / `repair_agree`
用 `decide` 逐条重算——Rust 改了语义而没人重生成，这里红；重生成后模型不认新语义，
`lake build` 红。两边都不红才算对齐。
"""

from __future__ import annotations

import argparse
import difflib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

CMD = [
    "cargo",
    "run",
    "--quiet",
    "--locked",
    "-p",
    "trit-wspace",
    "--example",
    "lean_vectors",
]
NET_REPAIR_CMD = [
    "cargo",
    "run",
    "--quiet",
    "--locked",
    "-p",
    "trit-wspace",
    "--example",
    "net_repair_vectors",
]

TARGETS = [
    (
        CMD,
        ROOT / "lean" / "TritFormal" / "WspVectors.lean",
        "WSP 编辑语义与 Rust 一致",
    ),
    (
        NET_REPAIR_CMD,
        ROOT / "lean" / "TritFormal" / "WSPNetRepairVectors.lean",
        "Net 读数/状态键/repair 向量与 Rust 一致",
    ),
]


def render(cmd: list[str]) -> str:
    """调用 Rust 生成器并返回 UTF-8/LF 的 Lean 文件内容。"""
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
        help="把生成内容写回 WspVectors.lean 与 WSPNetRepairVectors.lean（默认只核对）",
    )
    args = parser.parse_args()

    for cmd, target, label in TARGETS:
        expected = render(cmd)
        rel = target.relative_to(ROOT)
        if args.write:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(expected, encoding="utf-8", newline="\n")
            print(f"已写入 {rel}")
            continue

        if not target.exists():
            print(f"缺少 {rel}；先运行 --write", file=sys.stderr)
            return 1
        actual = target.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
        if actual != expected:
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
                f"\n向量漂移：{rel} 与 Rust 语义不再逐条一致。"
                "若 Rust 侧是权威来源，运行 `python3 scripts/wsp_lean_align.py --write` 后重跑 `lake build`。",
                file=sys.stderr,
            )
            return 1
        print(f"{label}：{rel}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())