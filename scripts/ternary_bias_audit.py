#!/usr/bin/env python3
"""三值公开面盘点 + 公开 API 证据 / 布尔外泄 / “第三态塌缩”变异门。

用法：
  python scripts/ternary_bias_audit.py                 # 审核（CI 跑这个）
  python scripts/ternary_bias_audit.py --inventory     # 按 crate 列出公开三值签名
  python scripts/ternary_bias_audit.py --self-test     # 夹具自测
  python scripts/ternary_bias_audit.py --update-api-baseline  # 更新 API 签名基线

职责边界：公开面扫描、API 基线、证据与外泄候选在 `ternary_bias_scan.py`；夹具自测在
`ternary_bias_audit_selftest.py`；本文件负责台账校验、锚点复核、CLI 编排与最终判红。
"""

from __future__ import annotations

import argparse
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from mutation_check_registry import load_mutants, preflight  # noqa: E402
from ternary_bias_scan import (  # noqa: E402
    DOMAINS,
    LEDGER,
    LEAK_CATEGORIES,
    MUTANT_DIR,
    REQUIRED_CATEGORIES,
    api_gate_problems,
    baseline_drift,
    leak_candidates,
    load_api_baseline,
    scan_api,
    scan_surfaces,
    validate_api_evidence,
    write_api_baseline,
)


def _fail(problems: list[str]) -> int:
    for problem in problems:
        print(f"FAIL {problem}", file=sys.stderr)
    return 1


def read_ledger(root: pathlib.Path) -> tuple[dict | None, list[str]]:
    path = root / LEDGER
    if not path.is_file():
        return None, [f"缺少台账：{LEDGER}"]
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return None, [f"{LEDGER} JSON 解析失败：{exc}"]
    if not isinstance(data, dict):
        return None, [f"{LEDGER} 顶层必须是对象"]
    problems: list[str] = []
    if data.get("schema") != 1:
        problems.append("台账 schema 必须是 1")
    surfaces = data.get("surfaces")
    if not isinstance(surfaces, dict):
        problems.append("台账缺少 surfaces 对象")
        surfaces = {}
    for crate, entry in sorted(surfaces.items()):
        if not isinstance(entry, dict):
            problems.append(f"{crate}: 登记必须是对象")
            continue
        domain = entry.get("domain")
        if domain not in DOMAINS:
            problems.append(f"{crate}: domain={domain!r} 不在 {sorted(DOMAINS)}")
        basis = entry.get("basis")
        if not isinstance(basis, str) or len(basis.strip()) < 8:
            problems.append(f"{crate}: basis 必须写明归属依据（至少 8 个字）")
    collapse = data.get("collapse_mutants")
    if not isinstance(collapse, list) or not collapse:
        problems.append("台账缺少非空 collapse_mutants 数组")
        collapse = []
    seen_names: set[str] = set()
    seen_categories: set[str] = set()
    for i, spec in enumerate(collapse):
        if not isinstance(spec, dict):
            problems.append(f"collapse_mutants[{i}] 必须是对象")
            continue
        name = spec.get("name")
        category = spec.get("category")
        if not isinstance(name, str) or not name.strip():
            problems.append(f"collapse_mutants[{i}] 缺少 name")
            continue
        if name in seen_names:
            problems.append(f"塌缩变异重复登记：{name}")
        seen_names.add(name)
        if category not in REQUIRED_CATEGORIES:
            problems.append(f"{name}: category={category!r} 不在固定类别集合")
        else:
            seen_categories.add(category)
    missing_categories = sorted(REQUIRED_CATEGORIES - seen_categories)
    if missing_categories:
        problems.append("塌缩变异缺少类别：" + "、".join(missing_categories))
    if not isinstance(data.get("api_evidence"), dict):
        problems.append("台账缺少 api_evidence 对象")
    leaks = data.get("leak_allowlist")
    if not isinstance(leaks, dict):
        problems.append("台账缺少 leak_allowlist 对象")
    else:
        for key, entry in sorted(leaks.items()):
            if not isinstance(entry, dict):
                problems.append(f"leak_allowlist[{key}] 必须是对象")
                continue
            category = entry.get("category")
            if category not in LEAK_CATEGORIES:
                problems.append(
                    f"leak_allowlist[{key}]: category={category!r} 不在 {sorted(LEAK_CATEGORIES)}"
                )
            reason = entry.get("reason")
            if not isinstance(reason, str) or len(reason.strip()) < 8:
                problems.append(f"leak_allowlist[{key}]: reason 必须写明理由（至少 8 个字）")
    return data, problems


def update_api_baseline(root: pathlib.Path) -> int:
    baseline, problems = load_api_baseline(root)
    if baseline is None:
        return _fail(problems)
    records = scan_api(root)
    data, ledger_problems = read_ledger(root)
    if data is None:
        return _fail(ledger_problems)
    _, evidence_problems = validate_api_evidence(root, data, records)
    if evidence_problems:
        return _fail(evidence_problems)
    added, changed, removed = baseline_drift(records, baseline)
    evidence = data.get("api_evidence") if isinstance(data.get("api_evidence"), dict) else {}
    missing = [key for key in added + changed if key not in evidence]
    if missing:
        return _fail(
            [
                f"新增/变更公开三值 API 缺证据：{key}；"
                f"先在 {LEDGER} 的 api_evidence 登记 witness/truth_table/oracle 证据"
                for key in missing
            ]
        )
    write_api_baseline(root, records)
    print(f"API 基线已更新：{len(records)} 项（新增 {len(added)}、签名变更 {len(changed)}、删除 {len(removed)}）")
    return 0


def audit(root: pathlib.Path, *, check_anchors: bool = True) -> list[str]:
    data, problems = read_ledger(root)
    if data is None:
        return problems

    records = scan_api(root)
    scanned: dict[str, list[tuple[str, int, str]]] = {}
    for rec in sorted(records.values(), key=lambda r: (r["file"], r["line"])):
        scanned.setdefault(rec["crate"], []).append((rec["file"], rec["line"], rec["sig"]))
    registered = data.get("surfaces", {}) if isinstance(data.get("surfaces"), dict) else {}
    for crate in sorted(set(scanned) - set(registered)):
        count = len(scanned[crate])
        problems.append(f"未登记公开三值面：{crate}（{count} 项公开声明），请补进 {LEDGER}")
    for crate in sorted(set(registered) - set(scanned)):
        problems.append(f"台账过期：{crate} 已扫不到公开三值声明，删除该条或补回扫描口径")

    collapse = data.get("collapse_mutants", [])
    if isinstance(collapse, list) and check_anchors:
        try:
            all_mutants = load_mutants(root / MUTANT_DIR)
        except SystemExit as exc:
            problems.append(str(exc))
            all_mutants = []
        by_name: dict[str, list[dict]] = {}
        for mutant in all_mutants:
            by_name.setdefault(str(mutant.get("name", "")), []).append(mutant)
        selected: list[dict] = []
        for spec in collapse:
            if not isinstance(spec, dict) or not isinstance(spec.get("name"), str):
                continue
            name = spec["name"]
            matches = by_name.get(name, [])
            if not matches:
                problems.append(f"固定塌缩变异不存在：{name}")
            elif len(matches) > 1:
                problems.append(f"固定塌缩变异重名（{len(matches)} 条）：{name}")
            else:
                entry = matches[0]
                if not isinstance(entry.get("filter"), str) or not entry["filter"].strip():
                    problems.append(f"固定塌缩变异缺测试 filter：{name}")
                selected.append(entry)
        if selected:
            problems.extend(preflight(selected, root=root))
            logic = {c for c, s in registered.items() if isinstance(s, dict) and s.get("domain") == "logic"}
            missing_logic = sorted(logic - {str(e.get("pkg")) for e in selected})
            if missing_logic:
                problems.append("logic 域 crate 缺固定塌缩变异：" + "、".join(missing_logic))

    problems.extend(api_gate_problems(root, data, records))
    return problems


def render_inventory(root: pathlib.Path) -> str:
    scanned = scan_surfaces(root)
    lines = [f"{'crate':<16} {'公开声明':>6}  {'文件数':>4}"]
    for crate in sorted(scanned, key=lambda c: (-len(scanned[c]), c)):
        entries = scanned[crate]
        files = len({path for path, _, _ in entries})
        lines.append(f"{crate:<16} {len(entries):>6}  {files:>4}")
    total = sum(len(v) for v in scanned.values())
    lines.append(f"合计：{len(scanned)} 个 crate / {total} 项公开声明")
    return "\n".join(lines)


def self_test() -> int:
    from ternary_bias_audit_selftest import run_self_test
    result = run_self_test(audit=audit, update_api_baseline=update_api_baseline)
    assert result in (0, 1), f"自测返回非法退出码：{result}"
    return result


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--inventory", action="store_true", help="按 crate 列出公开三值声明")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument(
        "--update-api-baseline", action="store_true", help="更新 API 签名基线（需先补证据）"
    )
    parser.add_argument("--root", default=str(ROOT))
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()

    root = pathlib.Path(args.root)
    if args.inventory:
        print(render_inventory(root))
        return 0
    if args.update_api_baseline:
        return update_api_baseline(root)

    problems = audit(root)
    if problems:
        return _fail(problems)
    data = json.loads((root / LEDGER).read_text(encoding="utf-8"))
    records = scan_api(root)
    baseline, _ = load_api_baseline(root)
    leaks = leak_candidates(records)
    print(
        f"三值公开面审计通过：{len(data.get('surfaces', {}))} 个 crate / "
        f"{len(records)} 项公开声明已登记；"
        f"API 基线 {len(baseline or {})} 项 / 证据 {len(data.get('api_evidence', {}))} 条；"
        f"布尔/选项外泄 allowlist {len(leaks)} 项；"
        f"固定塌缩变异 {len(data.get('collapse_mutants', []))} 条 / "
        f"{len(REQUIRED_CATEGORIES)} 类，锚点有效。"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))