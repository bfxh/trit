#!/usr/bin/env python3
"""alignment-gate: 目标 -> 需求 -> 产物/证据/变更 的显式对齐门。

许多智能体只回答“做完了”，却不回答“这件事和那个目标/需求/产物是不是同一个东西”。
本门把这种关系写成可审计的 alignment/1（单目标，兼容旧清单）、alignment/2
（单根目标树 + 子目标）或 alignment/3（证据再绑定到本次实际成功的 run 命令）
清单，并在动手前拒绝：

  - 需求没有父目标，或父链断掉/成环；
  - 子目标没有父目标、父链断掉/成环，或出现多个根目标；
  - must 需求没有产物、没有证据；strict 下 should 也一样；
  - 引用了不存在的 artifact/evidence id；
  - 产物/证据文件不存在、哈希不符、locator 指不到内容；
  - alignment/3 的 must 证据没有声明会证明它的 run 命令，或该命令没有在本
    次 run 的成功记录里（post-run 复核）；
  - 变更文件没有挂到任何需求，或落进显式 non_goal 路径；
  - 实际变更集已知时，requirement 声明的 changes 没有实际兑现（空集也不是免检）；
  - 两条需求声明互相矛盾；
  - 路径绝对化、`..` 逃逸或符号链接逃出 root。

用法：
  python tools/alignment_gate.py --root . --manifest .agent/alignment.json \
      --changed src/a.rs,tests/a.rs --json
  python tools/alignment_gate.py --root . --manifest .agent/alignment.json \
      --changed-set --json          # actual changed set known, even if empty
  python tools/alignment_gate.py --root . --manifest .agent/alignment.json --lenient
  python tools/alignment_gate.py --root . --manifest .agent/alignment.json \
      --run-command "python -m pytest tests/test_a.py"
  python tools/alignment_gate.py scaffold --root . --manifest .agent/alignment.json \
      --goal "目标" --requirement "需求一" --requirement "需求二"
  python tools/alignment_gate.py self-test
  python tools/alignment_gate.py stress --cases 100

退出码：0 aligned；1 unaligned；2 坏调用；3 unknown（清单缺失/读不出）。
"""

from __future__ import annotations

import argparse
import importlib.util
import copy
import fnmatch
import hashlib
import json
import os
import random
import re
import sys
import tempfile

_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_sibling(name: str, filename: str):
    path = os.path.join(_SCRIPT_DIR, filename)
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_VALIDATE = _load_sibling("trit_alignment_gate_validate", "alignment_gate_validate.py")
for _name in (
    "ART_FIELDS",
    "AlignmentFailure",
    "CHANGE_BAD_RX",
    "EVIDENCE_KINDS",
    "EV_FIELDS",
    "EV_FIELDS_V3",
    "GOAL_FIELDS",
    "GOAL_V1_FIELDS",
    "GOAL_V2_FIELDS",
    "LOCATOR_RX",
    "NG_FIELDS",
    "PRIORITIES",
    "REQ_FIELDS",
    "SCHEMA",
    "SCHEMAS",
    "SCHEMA_V1",
    "SCHEMA_V2",
    "SCHEMA_V3",
    "SHA_RX",
    "TOP_FIELDS",
    "_as_list",
    "_build_report",
    "_check_locator",
    "_check_sha",
    "_display",
    "_fail",
    "_glob_match",
    "_has_glob",
    "_is_file",
    "_line_text",
    "_nonempty_str",
    "_norm_changed",
    "_norm_command",
    "_read_goals",
    "_safe_rel",
    "_scope_overlap",
    "_unknown_fields",
    "_warn",
    "load_manifest",
    "validate",
):
    globals()[_name] = getattr(_VALIDATE, _name)

_SELFTEST = _load_sibling("trit_alignment_gate_selftest", "alignment_gate_selftest.py")


def _selftest():
    return _SELFTEST.run_selftest(sys.modules[__name__])


def _stress(cases):
    return _SELFTEST.run_stress(sys.modules[__name__], cases)




def check(root, manifest, changed=None, strict=True, executed=None, changed_known=False):
    root = os.path.abspath(root)
    manifest_abs = manifest if os.path.isabs(manifest) else os.path.join(root, manifest)
    root_real = os.path.realpath(root)
    manifest_real = os.path.realpath(os.path.abspath(manifest_abs))
    try:
        common = os.path.commonpath([root_real, manifest_real])
    except ValueError:
        common = ""
    if os.path.normcase(common) != os.path.normcase(root_real):
        report = _build_report(root, manifest_real)
        _fail(report, "manifest-outside-root",
              f"对齐清单路径必须留在项目 root 内：{report['manifest']}")
        return report
    doc, report = load_manifest(root, manifest_real)
    if doc is None:
        return report
    got = validate(root, doc, changed, strict, executed=executed,
                   changed_known=changed_known)
    got["manifest"] = report["manifest"]
    if report["failures"]:
        # syntax-level failures (schema/bad JSON) are known-unreadable, not aligned
        got["status"] = "unknown"
        got["exit"] = 3
        got["failures"] = report["failures"] + got["failures"]
    return got


def _say(text):
    try:
        print(text)
    except UnicodeEncodeError:
        enc = getattr(sys.stdout, "encoding", None) or "utf-8"
        print(text.encode(enc, "replace").decode(enc, "replace"))


def _emit(report, as_json, out_path):
    if out_path:
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        with open(out_path, "w", encoding="ascii", newline="\n") as fh:
            json.dump(report, fh, ensure_ascii=True, sort_keys=True)
            fh.write("\n")
    if as_json:
        _say(json.dumps(report, ensure_ascii=True, sort_keys=True))
        return
    c = report["counts"]
    cov = report["coverage"]
    _say(f"alignment: {report['status']} (score={report['score']:.3f}, "
         f"must={report['must_score']:.3f}) goal={report.get('goal', '-')} "
         f"goals={c['goals']} req={c['requirements']} must={c['must']} artifacts={c['artifacts']} "
         f"evidence={c['evidence']} changed={c['changed']} linked={c['linked_changes']}")
    _say(f"  coverage: goals={cov['goals_covered']}/{c['goals']} "
         f"artifact={cov['requirements_with_artifact']}/{c['requirements']} "
         f"evidence={cov['requirements_with_evidence']}/{c['requirements']} "
         f"full={cov['requirements_full']}/{c['requirements']} "
         f"must_full={cov['must_full']}/{c['must']}")
    if report.get("schema") == SCHEMA_V3:
        _say(f"  provenance: declared={c['provenance']} verified={c['provenance_verified']} "
             f"req_declared={cov['requirements_with_provenance']}/{c['requirements']} "
             f"req_verified={cov['requirements_provenance_verified']}/{c['requirements']}")
    for f in report["failures"]:
        _say(f"  E {f['code']}: {f['message']}")
    for w in report["warnings"]:
        _say(f"  W {w['code']}: {w['message']}")


def run_check(args):
    root = os.path.abspath(args.root or os.getcwd())
    manifest = args.manifest or os.path.join(root, ".agent", "alignment.json")
    if not os.path.isabs(manifest):
        manifest = os.path.join(root, manifest)
    changed = []
    for item in args.changed:
        changed.extend([x.strip() for x in item.split(",") if x.strip()])
    known = bool(changed) or bool(getattr(args, "changed_set", False))
    report = check(root, manifest, changed if known else None, not args.lenient,
                   executed=args.run_command or None,
                   changed_known=bool(getattr(args, "changed_set", False)))
    _emit(report, args.json, args.out)
    return report["exit"]


def _scaffold(args):
    """Write a deliberately incomplete alignment/2 skeleton.

    The skeleton names one root goal and the requirement texts, but leaves
    artifacts/evidence/changes empty on purpose: the gate must still refuse
    until the caller does the thinking and fills the graph.  This is a
    checklist generator, not an auto-alignment claim.
    """
    root = os.path.abspath(args.root or os.getcwd())
    goal = str(getattr(args, "goal", "") or "").strip()
    requirements = [str(x).strip() for x in (getattr(args, "requirement", []) or []) if str(x).strip()]
    if not goal:
        _say("alignment_gate scaffold: --goal 不能为空")
        return 2
    if not requirements:
        _say("alignment_gate scaffold: 至少给一个 --requirement（重复传参）")
        return 2
    out = str(getattr(args, "manifest", "") or ".agent/alignment.json")
    try:
        rel = os.path.relpath(out, root) if os.path.isabs(out) else out
        _norm, full = _safe_rel(root, rel, None, "manifest")
    except (AlignmentFailure, ValueError) as e:
        _say(f"alignment_gate scaffold: {getattr(e, 'message', str(e))}")
        return 2
    if os.path.isdir(full):
        _say(f"alignment_gate scaffold: 目标是目录而不是文件：{_display(root, full)}")
        return 2
    if os.path.exists(full) and not getattr(args, "force", False):
        _say(f"alignment_gate scaffold: 已存在，未覆盖（要覆盖加 --force）：{_display(root, full)}")
        return 2
    doc = {
        "schema": SCHEMA_V2,
        "goals": [{"id": "G1", "text": goal}],
        "requirements": [
            {"id": f"R{i + 1}", "text": text, "priority": "must", "parent": "G1",
             "artifacts": [], "evidence": [], "changes": []}
            for i, text in enumerate(requirements)
        ],
        "artifacts": [],
        "evidence": [],
        "non_goals": [],
        "allow_unlinked": [],
        "notes": "scaffold: artifacts/evidence/changes 故意留空；补齐前 gate 不会 aligned",
    }
    try:
        os.makedirs(os.path.dirname(full), exist_ok=True)
        tmp = full + ".tmp"
        with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
            json.dump(doc, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp, full)
    except OSError as e:
        _say(f"alignment_gate scaffold: 写不出 {_display(root, full)}：{e}")
        return 2
    _say(f"scaffold: wrote {_display(root, full)} (goal=1, requirements={len(requirements)}, "
         "artifacts/evidence/changes=empty -> gate will refuse until filled)")
    return 0


# ---------------------------------------------------------------------------
# self-test: every assertion is a contract the gate must not lose
# ---------------------------------------------------------------------------

def _write(root, rel, text):
    full = os.path.join(root, rel.replace("/", os.sep))
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    return full


def _base_doc():
    return {
        "schema": SCHEMA,
        "goal": {"id": "G1", "text": "把输入整理成可验收的产物"},
        "requirements": [
            {"id": "R1", "text": "产物包含目标字段", "priority": "must",
             "parent": "G1", "artifacts": ["A1"], "evidence": ["E1"],
             "changes": ["src/a.py"]},
            {"id": "R2", "text": "证据能定位到测试", "priority": "should",
             "parent": "G1", "artifacts": ["A1"], "evidence": ["E1"]},
        ],
        "artifacts": [{"id": "A1", "path": "src/a.py"}],
        "evidence": [{"id": "E1", "path": "tests/test_a.py", "locator": "text:test_a"}],
        "non_goals": [{"id": "N1", "text": "不碰 vendor", "paths": ["vendor/**"]}],
        "allow_unlinked": ["Cargo.lock"],
    }


def _base_v2_doc():
    doc = _base_doc()
    doc["schema"] = SCHEMA_V2
    del doc["goal"]
    doc["goals"] = [{"id": "G1", "text": "把输入整理成可验收的产物", "parent": None}]
    return doc


def _base_v3_doc():
    doc = _base_v2_doc()
    doc["schema"] = SCHEMA_V3
    doc["evidence"] = [{"id": "E1", "path": "tests/test_a.py", "locator": "text:test_a",
                        "kind": "run", "command": "python -m pytest tests/test_a.py"}]
    return doc


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    parser = argparse.ArgumentParser(prog="alignment_gate")
    parser.add_argument("cmd", nargs="?", default="check",
                        choices=("check", "self-test", "stress", "scaffold"))
    parser.add_argument("--root", default="")
    parser.add_argument("--manifest", default="")
    parser.add_argument("--changed", action="append", default=[])
    parser.add_argument("--changed-set", action="store_true",
                        help="actual changed set is known, even when it is empty")
    parser.add_argument("--run-command", action="append", default=[])
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--lenient", action="store_true")
    parser.add_argument("--out", default="")
    parser.add_argument("--cases", type=int, default=100)
    parser.add_argument("--goal", default="")
    parser.add_argument("--requirement", action="append", default=[])
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)
    if args.cmd == "self-test":
        return _selftest()
    if args.cmd == "stress":
        if args.cases <= 0:
            _say("alignment_gate: --cases must be > 0")
            return 2
        return _stress(args.cases)
    if args.cmd == "scaffold":
        return _scaffold(args)
    return run_check(args)


if __name__ == "__main__":
    raise SystemExit(main())
