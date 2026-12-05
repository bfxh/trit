#!/usr/bin/env python3
"""语义漂移门：把 K3/Ł3/B3 的**行为**钉在某个历史提交上，漂了就判红。

为什么需要它（和已有的 `crates/trit-eval/tests/eval_semantics.rs` 不重复）：
  - `eval_semantics.rs` 验的是**同一版本内部自洽**（位并行 = 逐点求值、真值表第 i 行 =
    decode_assignment(i)、化简保语义）。它答不了"这个版本的行为和三个月前是不是同一个"。
  - 本门只跑**黑盒接口**（`trit -a <alg> eval <expr> -s <assign>` → stdout 恰好 0/X/1），
    对着一份绑定到历史提交的 golden 比对。它答的是**跨时间的连续性**。

为什么用黑盒而不是直接调库：
  同一性判据必须是"对外承诺的行为"，不是"内部实现"。直接调库会在重构时被内部改名打断，
  于是门红了却什么都没漂——那正好把"判据"变成"修辞"。

判定口径：
  S = SHA-256(规范转录)。转录 = 每个 suite 每个 case 一行 `<algebra>\\t<expr>\\t<assign>\\t<result>`。
  S 不变 ⇒ 行为连续；S 变 ⇒ 要么是回归（改回去），要么是**有意的语义变更**（显式改锚点）。

用法：
  python scripts/semantics_drift.py --bin target/release/trit          # 判定（CI 用）
  python scripts/semantics_drift.py --bin ... --json report.json       # 另存报告
  python scripts/semantics_drift.py --bin ... --update --anchor <sha> --anchor-version "trit 0.2.0"
  python scripts/semantics_drift.py --self-test

锚点说明：
  golden 里的 anchor.commit 是**行为取样的来源版本**，不是"最后一个正确版本"。
  更新锚点等于宣布"语义从这里改了"，必须出现在 PR 描述里，不能顺手改。
"""

from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
DEFAULT_GOLDEN = ROOT / "scripts" / "semantics_drift_golden.json"

SPEC = "trit-semantics-drift/v1"
BATTERY_VERSION = 1

ALGEBRAS = ["kleene", "lukasiewicz", "bochvar"]
VALUES = ["0", "X", "1"]
VALID = {"0", "X", "1"}

# 两套 battery 分工明确，缺一不可：
#   semantics —— 语义。全部一元/二元算子 × 全部输入组合；三元结合/分配；K3/Ł3/B3 分野的经典律。
#   syntax    —— 解析契约。完全不写括号，只留优先级与结合性。语义没变但解析漂了也算断。
BATTERY = {
    "semantics": [
        "a",
        "!a",
        "a & b",
        "a | b",
        "a => b",
        "a <=> b",
        "!(a & b)",
        "!a | !b",
        "(a => b) & (b => a)",
        "a | !a",
        "a & !a",
        "a & (b | c)",
        "(a & b) | (a & c)",
        "a => (b => c)",
        "(a => b) => c",
    ],
    "syntax": [
        "a & b | c",
        "a | b & c",
        "!a & b",
        "!a => b",
        "a => !b",
        "a & b & c",
        "a | b | c",
        "a => b => c",
        "a <=> b <=> c",
        "!a | !b & c",
    ],
}
SUITE_ORDER = ["semantics", "syntax"]


def vars_of(expr: str) -> list[str]:
    return sorted({ch for ch in expr if ch in "abc"})


def iter_cases():
    """确定性地枚举 (suite, algebra, expr, assign)。顺序即指纹的一部分。"""
    for suite in SUITE_ORDER:
        for alg in ALGEBRAS:
            for expr in BATTERY[suite]:
                vs = vars_of(expr)
                for combo in itertools.product(VALUES, repeat=len(vs)):
                    assign = ",".join(f"{v}={val}" for v, val in zip(vs, combo))
                    yield suite, alg, expr, assign


def case_key(alg: str, expr: str, assign: str) -> str:
    return f"{alg}\t{expr}\t{assign}"


def run_case(binary: str, alg: str, expr: str, assign: str) -> tuple[str, int, str]:
    cmd = [binary, "-a", alg, "eval", expr, "-s", assign]
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    except subprocess.TimeoutExpired:
        return "TIMEOUT", 124, ""
    except OSError as exc:
        return f"<OSERROR:{exc}>", 127, ""
    out = proc.stdout.strip()
    return (out if out else "<EMPTY>"), proc.returncode, proc.stderr.strip()[:200]


def collect(binary: str) -> tuple[dict[str, str], dict[str, int], list[str]]:
    """跑完整 battery。返回 (cases, 每 suite 命中数, 非法输出说明)。"""
    cases: dict[str, str] = {}
    counts = {suite: 0 for suite in SUITE_ORDER}
    bad: list[str] = []
    for suite, alg, expr, assign in iter_cases():
        result, code, err = run_case(binary, alg, expr, assign)
        counts[suite] += 1
        if result not in VALID:
            bad.append(f"{suite}/{alg}/{expr}/{assign} rc={code} out={result!r} err={err!r}")
            result = f"<INVALID:{code}>"
        cases[case_key(alg, expr, assign)] = result
    return cases, counts, bad


def transcripts(cases: dict[str, str]) -> dict[str, str]:
    """按 suite 切出规范转录。case 键里没有 suite，所以靠 battery 重新枚举归属。"""
    out = {suite: [] for suite in SUITE_ORDER}
    for suite, alg, expr, assign in iter_cases():
        out[suite].append(f"{alg}\t{expr}\t{assign}\t{cases[case_key(alg, expr, assign)]}")
    return {suite: "\n".join(lines) + "\n" for suite, lines in out.items()}


def digest(suite_blobs: dict[str, str]) -> tuple[str, dict[str, str]]:
    per = {suite: hashlib.sha256(suite_blobs[suite].encode("utf-8")).hexdigest() for suite in SUITE_ORDER}
    combined = hashlib.sha256()
    for suite in SUITE_ORDER:
        combined.update(suite.encode("utf-8"))
        combined.update(b"\n")
        combined.update(suite_blobs[suite].encode("utf-8"))
    return combined.hexdigest(), per


def binary_version(binary: str) -> str:
    try:
        proc = subprocess.run([binary, "--version"], capture_output=True, text=True, timeout=30)
        return proc.stdout.strip() or "<no version>"
    except (OSError, subprocess.TimeoutExpired):
        return "<unavailable>"


def load_golden(path: pathlib.Path) -> dict:
    with path.open(encoding="utf-8") as fh:
        return json.load(fh)


def describe_drift(golden: dict, cases: dict[str, str], limit: int = 40) -> list[str]:
    old = golden["cases"]
    lines: list[str] = []
    diffs = [(k, old[k], cases.get(k)) for k in old if old[k] != cases.get(k)]
    missing = [k for k in cases if k not in old]
    if missing:
        lines.append(f"golden 里没有的新 case：{len(missing)} 个（battery 改过却没更新锚点？）")
    if not diffs:
        return lines
    agg: dict[tuple[str, str], int] = {}
    for key, _, _ in diffs:
        alg, expr, _ = key.split("\t")
        agg[(alg, expr)] = agg.get((alg, expr), 0) + 1
    lines.append(f"差异 {len(diffs)} 处（最多显示 {limit}）：")
    for key, before, after in diffs[:limit]:
        alg, expr, assign = key.split("\t")
        lines.append(f"  [{alg:12s}] {expr:22s} {assign:18s} {before} -> {after}")
    lines.append("按 (代数, 表达式) 汇总：")
    for (alg, expr), n in sorted(agg.items()):
        lines.append(f"  [{alg:12s}] {expr:22s} {n:3d} 处")
    return lines


def cmd_check(args) -> int:
    binary = args.bin
    if not pathlib.Path(binary).is_file() and not shutil.which(binary):
        print(f"找不到二进制：{binary}", file=sys.stderr)
        return 2
    golden_path = pathlib.Path(args.golden)
    if not golden_path.is_file():
        print(f"golden 不存在：{golden_path}", file=sys.stderr)
        print("首次接入用 --update 生成；之后每次语义变更都要显式改锚点。", file=sys.stderr)
        return 2

    golden = load_golden(golden_path)
    cases, _, bad = collect(binary)
    blobs = transcripts(cases)
    combined, per_suite = digest(blobs)
    version = binary_version(binary)

    print(f"锚点       = {golden['anchor']['short']} ({golden['anchor']['version']})")
    print(f"当前       = {version}")
    print(f"battery    = v{golden['battery_version']} / {golden['cases_total']} 例")
    for suite in SUITE_ORDER:
        mark = "=" if per_suite[suite] == golden["suite_sha256"][suite] else "≠"
        print(f"  {suite:10s} {mark} {per_suite[suite]}")
    print(f"综合 S     = {combined}")
    print(f"golden S   = {golden['sha256']}")

    report = {
        "spec": SPEC,
        "binary": binary,
        "version": version,
        "anchor": golden["anchor"],
        "combined_sha256": combined,
        "golden_sha256": golden["sha256"],
        "suite_sha256": per_suite,
        "golden_suite_sha256": golden["suite_sha256"],
        "invalid_outputs": bad,
        "identical": combined == golden["sha256"],
    }

    if bad:
        print(f"\n非法输出 {len(bad)} 处（fail-closed，先修好再看漂移）：")
        for line in bad[:20]:
            print(f"  {line}")

    if combined == golden["sha256"]:
        print("\n语义连续：S 与锚点一致。")
    else:
        print()
        for line in describe_drift(golden, cases):
            print(line)
        print(
            "\n判定：语义或解析契约**已漂移**。两种处理，二选一，不许沉默：\n"
            "  1) 是回归 → 改回去；\n"
            "  2) 是有意变更 → 在 PR 描述里写明，然后 --update 并把新锚点版本记进 CHANGELOG。"
        )

    if args.json:
        pathlib.Path(args.json).write_text(
            json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8"
        )
        print(f"\n报告已写入 {args.json}")

    return 0 if (combined == golden["sha256"] and not bad) else 1


def cmd_update(args) -> int:
    if not args.anchor or not args.anchor_version:
        print("--update 必须同时给 --anchor 与 --anchor-version（改写同一性锚点是显式动作）", file=sys.stderr)
        return 2
    binary = args.bin
    if not pathlib.Path(binary).is_file() and not shutil.which(binary):
        print(f"找不到二进制：{binary}", file=sys.stderr)
        return 2

    cases, counts, bad = collect(binary)
    if bad:
        print(f"拒绝写入 golden：有 {len(bad)} 处非法输出。", file=sys.stderr)
        for line in bad[:10]:
            print(f"  {line}", file=sys.stderr)
        return 2

    blobs = transcripts(cases)
    combined, per_suite = digest(blobs)
    golden = {
        "spec": SPEC,
        "battery_version": BATTERY_VERSION,
        "anchor": {
            "commit": args.anchor,
            "short": args.anchor[:8],
            "version": args.anchor_version,
            "captured_from": binary_version(binary),
            "captured_at": args.date,
        },
        "cases_total": len(cases),
        "suite_sha256": per_suite,
        "sha256": combined,
        "cases": cases,
    }
    pathlib.Path(args.golden).write_text(
        json.dumps(golden, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8"
    )
    print(f"golden 已重写：{args.golden}")
    print(f"  锚点  = {args.anchor[:8]} ({args.anchor_version})")
    print(f"  取样  = {golden['anchor']['captured_from']}")
    print(f"  规模  = {len(cases)} 例 {counts}")
    print(f"  S     = {combined}")
    print("提醒：改锚点等于宣布「语义从这里变了」。PR 描述与 CHANGELOG 都要写。")
    return 0


def cmd_self_test() -> int:
    # 1) battery 生成必须确定性：两次枚举完全一致
    a = list(iter_cases())
    b = list(iter_cases())
    assert a == b, "battery 枚举不确定"
    assert len(a) == 1197, f"battery 规模变了：{len(a)}"

    # 2) 每个 case 键唯一（否则转录会丢行）
    keys = [case_key(alg, expr, assign) for _, alg, expr, assign in a]
    assert len(keys) == len(set(keys)), "case 键重复"

    # 3) 比较器：同输入判等，单点变更必须被抓到
    cases = {k: "1" for k in keys}
    blobs = transcripts(cases)
    combined, _ = digest(blobs)
    golden = {"cases": dict(cases), "sha256": combined}
    assert describe_drift(golden, cases) == [], "同输入被误判为漂移"
    cases[keys[0]] = "0"
    after, _ = digest(transcripts(cases))
    assert after != combined, "单点变更没改变 S"
    assert describe_drift(golden, cases), "单点变更没被描述出来"

    # 4) 非法输出不得进入 S（fail-closed）
    with tempfile.TemporaryDirectory() as tmp:
        fake = pathlib.Path(tmp) / "trit.exe"
        fake.write_text("#!/bin/sh\nexit 9\n", encoding="utf-8")
        fake.chmod(0o755)
        if sys.platform != "win32":
            _, _, bad = collect(str(fake))
            assert bad, "非零退出且无输出没有被判为非法"

    print("self-test 通过：枚举确定 / 键唯一 / 单点漂移可捕获 / 非法输出 fail-closed")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="trit 语义漂移门")
    ap.add_argument("--bin", help="trit 可执行文件路径")
    ap.add_argument("--golden", default=str(DEFAULT_GOLDEN))
    ap.add_argument("--json", help="把判定报告写到这个路径")
    ap.add_argument("--update", action="store_true", help="重写 golden（显式改锚点）")
    ap.add_argument("--anchor", help="锚点提交全 SHA（--update 必填）")
    ap.add_argument("--anchor-version", help="锚点版本串，如 `trit 0.2.0`（--update 必填）")
    ap.add_argument("--date", default="", help="取样日期（--update 用，默认空）")
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()

    if args.self_test:
        return cmd_self_test()
    if args.update:
        return cmd_update(args)
    if not args.bin:
        ap.error("--bin 必填（或改用 --self-test / --update）")
    return cmd_check(args)


if __name__ == "__main__":
    sys.exit(main())
