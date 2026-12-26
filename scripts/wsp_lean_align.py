#!/usr/bin/env python3
"""把 `trit-wspace` 的编辑/网络读数/修补语义镜像到 Lean，阻止两侧手工漂移。

用法：
- `python3 scripts/wsp_lean_align.py`：核对
  1. `lean/TritFormal/WspVectors.lean` 及其并行分段
     `WspVectorsPlan*.lean` / `WspVectorsRuntime*.lean`（Patch / Journal / Net 前向 / Plan 等）；
  2. `lean/TritFormal/WSPNetRepairVectors.lean`（Net f32 读数 / 无损状态键 / 小网络 BFS repair）
  是否与当前 Rust 实跑结果逐字一致；不一致退出 1。
- `python3 scripts/wsp_lean_align.py --write`：重新生成上述文件（改语义后使用）。

`WspVectors` 由同一个 Rust 生成器产出，再按互不依赖的顶层 `section` 分到多个并行编译的
Lean 模块；`WspVectorsPlan.lean` 同时承接原有顶层定义与收尾定理，其余分段分别导入对应
基础分段，`WspVectors.lean` 只做兼容性导入（窄门 `lake build TritFormal.WspVectors`
仍可用，全量根模块直接导入各分段模块以省去伞模块的重复导入/序列化开销）。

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

WSP_VECTOR_PARTS = {
    "WspVectorsPlan": [],
    "WspVectorsPlanVerify": "PlanVerify GaugeAlign PlanRow PlanLift".split(),
    "WspVectorsPlanIndex": "Wsp2IndexJsonVectors Wsp2WireVectors RepairCoreVectors GaugeChoices".split(),
    "WspVectorsPlanDeep": "PlanCandidates PlanSearch PlanSearchDeep PlanLiftDeep PlanErrors PlanTypesVectors PlanRowSearchVectors".split(),
    "WspVectorsRuntime": "Wsp2GeomVectors Wsp2ScanVectors Wsp2IndexReadVectors Wsp2IndexIOVectors ProgramVectors".split(),
    "WspVectorsRuntimeNet": "NetF32Vectors NetRestVectors RepairSearchVectors".split(),
    "WspVectorsRuntimeWeight": "WeightProgramVectors WeightProgramTxVectors WeightProgramCertVectors WeightProgramEditVectors".split(),
}

# 续篇分段依赖承接顶层定义或基础 section 的分段；基础分段不反向导入，避免环。
WSP_VECTOR_BASES = {
    "WspVectorsPlanVerify": ("WspVectorsPlan",),
    "WspVectorsPlanIndex": ("WspVectorsPlan",),
    "WspVectorsPlanDeep": ("WspVectorsPlanVerify", "WspVectorsPlanIndex"),
    "WspVectorsRuntimeNet": ("WspVectorsRuntime",),
    "WspVectorsRuntimeWeight": ("WspVectorsRuntimeNet",),
}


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


def split_wsp_vectors(text: str) -> dict[Path, str]:
    """把单份 Rust 生成结果拆成伞模块 + 多个可并行编译的 section 模块。"""
    import re

    marker = "namespace WspVectors\n\nopen WTrit\n\n"
    if marker not in text:
        raise SystemExit("WspVectors 生成结果缺少 namespace/open 抬头，无法拆分")
    header, body = text.split(marker, 1)
    comment = header.split("import ", 1)[0]
    imports = "".join(
        line + "\n" for line in header.splitlines() if line.startswith("import ")
    )
    sections = list(
        re.finditer(r"^section (\w+)\n.*?^end \1$", body, re.M | re.S)
    )
    if not sections:
        raise SystemExit("WspVectors 生成结果没有可拆分的 section")
    by_name = {m.group(1): m.group(0) for m in sections}
    assigned: dict[str, str] = {}
    for part, names in WSP_VECTOR_PARTS.items():
        for name in names:
            if name not in by_name:
                raise SystemExit(f"WspVectors 缺少 section {name}（parts={part}）")
            if name in assigned:
                raise SystemExit(f"WspVectors section {name} 被重复分配")
            assigned[name] = part
    missing = sorted(set(by_name) - set(assigned))
    if missing:
        raise SystemExit(f"WspVectors 有未分配的 section：{missing}")

    pre = body[: sections[0].start()].strip("\n")
    tail = body[sections[-1].end() :]
    if "end WspVectors" not in tail:
        raise SystemExit("WspVectors 生成结果缺少末尾 end WspVectors")
    tail = tail.rsplit("end WspVectors", 1)[0].strip("\n")

    out: dict[Path, str] = {}
    target_dir = ROOT / "lean" / "TritFormal"
    for part, names in WSP_VECTOR_PARTS.items():
        selected = [by_name[name] for name in names]
        payload = "\n\n".join(selected)
        if part == "WspVectorsPlan":
            payload = pre + "\n\n" + payload + "\n\n" + tail
        bases = WSP_VECTOR_BASES.get(part, ())
        part_import = "".join(f"import TritFormal.{base}\n" for base in bases)
        content = (
            comment
            + part_import
            + imports
            + "\nnamespace WspVectors\n\nopen WTrit\n\n"
            + payload
            + "\n\nend WspVectors\n"
        )
        out[target_dir / f"{part}.lean"] = content

    umbrella_imports = "".join(
        f"import TritFormal.{part}\n" for part in WSP_VECTOR_PARTS
    )
    umbrella = comment + umbrella_imports
    out[target_dir / "WspVectors.lean"] = umbrella
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="把生成内容写回 WspVectors.lean 与 WSPNetRepairVectors.lean（默认只核对）",
    )
    args = parser.parse_args()

    for cmd, target, label in TARGETS:
        rendered = render(cmd)
        expected_map = (
            split_wsp_vectors(rendered)
            if target.name == "WspVectors.lean"
            else {target: rendered}
        )
        for path, expected in expected_map.items():
            rel = path.relative_to(ROOT)
            if args.write:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(expected, encoding="utf-8", newline="\n")
                print(f"已写入 {rel}")
                continue

            if not path.exists():
                print(f"缺少 {rel}；先运行 --write", file=sys.stderr)
                return 1
            actual = path.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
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