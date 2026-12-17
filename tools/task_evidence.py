#!/usr/bin/env python3
"""task-evidence: validate one S/S+ task evidence bundle.

    python tools/task_evidence.py --task docs/AGENT-TASKS/S-PLUS-X.md \
        --evidence docs/AGENT-TASKS/S-PLUS-X.evidence.json --json
    python tools/task_evidence.py --all --root .
    python tools/task_evidence.py --selftest

The task card says what must be proved; this tool checks the *evidence bundle*
that claims it was done.  It never executes the commands in the bundle: a
bundle is a declaration plus artifact hashes, not a sandbox.

Hard checks:
  * task id / level / task-card sha256 match the card
  * every recorded command exited 0
  * required test/docs/module/frontier gates passed
  * S+ has an independent oracle, a reproduction decision, and a negative result
  * S+ routing receipt matches the card's role / task id / prompt hash
  * Lean evidence has `sorry=false`, `build_exit=0`, and an explicit axiom list
  * benchmark raw samples >= 5 and regression <= 10%
  * artifact paths exist and their sha256 match

Exit codes: 0 pass; 1 evidence rejected; 2 bad invocation.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import tempfile
from pathlib import Path

FIELD_RX = re.compile(r"^\s*[-*]\s*([^:：]+)[:：]\s*(.*?)\s*$")
SHA_RX = re.compile(r"^[0-9a-f]{64}$")
LEVELS = {"S", "S+"}
REPRO_STATUS = {"reproduced", "lean-only", "not-applicable"}
REQUIRED = (
    "schema",
    "task_id",
    "level",
    "task_card",
    "task_card_sha256",
    "commands",
    "checks",
    "artifacts",
)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def task_metadata(path: Path) -> dict[str, str]:
    text = path.read_text(encoding="utf-8-sig")
    current = ""
    out: dict[str, str] = {}
    for line in text.splitlines():
        heading = re.match(r"^#+\s*(.*?)\s*$", line)
        if heading:
            current = heading.group(1).strip()
            continue
        if current != "元数据":
            continue
        match = FIELD_RX.match(line)
        if match:
            out[re.sub(r"\s+", " ", match.group(1).strip())] = match.group(2).strip()
    return out


def load_json(path: Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError) as exc:
        raise ValueError(f"evidence is not valid JSON: {exc}") from exc
    if not isinstance(value, dict):
        raise ValueError("evidence root must be an object")
    return value


def check_artifact(root: Path, item, problems: list[str], label: str) -> None:
    if not isinstance(item, dict):
        problems.append(f"{label}: artifact entry must be an object")
        return
    rel = item.get("path")
    digest = item.get("sha256")
    if not isinstance(rel, str) or not rel:
        problems.append(f"{label}: artifact.path missing")
        return
    if not isinstance(digest, str) or not SHA_RX.match(digest):
        problems.append(f"{label}: artifact.sha256 must be 64 hex chars")
        return
    path = (root / rel).resolve()
    if not path.is_file():
        problems.append(f"{label}: artifact missing: {rel}")
        return
    if sha256_file(path) != digest:
        problems.append(f"{label}: artifact sha256 mismatch: {rel}")


ROUTING_FIELDS = (
    "tool",
    "role",
    "model",
    "provider",
    "task_id",
    "task_card_sha256",
    "prompt_sha256",
    "output_sha256",
    "ok",
    "exit",
)


def check_routing(evidence: dict, meta: dict[str, str], card_hash: str, level, problems: list[str]) -> None:
    """Bind the model-router receipt to the task card, not to a model's prose.

    The card is the prompt: model_router.py --task-card hashes the exact bytes and
    routes by the card's role.  Here we re-check that chain.  This is still a
    declaration check; it does not call the model again.
    """
    routing = evidence.get("routing")
    if level == "S+" and not isinstance(routing, dict):
        problems.append("S+ requires routing receipt (model_router.py --task-card)")
        return
    if routing is None:
        return
    if not isinstance(routing, dict):
        problems.append("routing must be an object")
        return
    for key in ROUTING_FIELDS:
        if key not in routing:
            problems.append(f"routing missing field: {key}")
    if routing.get("tool") != "model-router":
        problems.append("routing.tool must be model-router")
    if routing.get("role") != meta.get("role"):
        problems.append(
            f"routing.role mismatch: receipt={routing.get('role')!r} card={meta.get('role')!r}"
        )
    if routing.get("task_id") != meta.get("task_id"):
        problems.append(
            f"routing.task_id mismatch: receipt={routing.get('task_id')!r} "
            f"card={meta.get('task_id')!r}"
        )
    if routing.get("task_card_sha256") != card_hash:
        problems.append("routing.task_card_sha256 does not match the task card")
    if routing.get("prompt_sha256") != card_hash:
        problems.append("routing.prompt_sha256 must equal the task-card sha256")
    for key in ("model", "provider"):
        if not isinstance(routing.get(key), str) or not routing[key].strip():
            problems.append(f"routing.{key} missing")
    for key in ("task_card_sha256", "prompt_sha256", "output_sha256"):
        if not isinstance(routing.get(key), str) or not SHA_RX.match(routing[key]):
            problems.append(f"routing.{key} must be 64 hex chars")
    if routing.get("ok") is not True:
        problems.append("routing.ok must be true")
    if routing.get("exit") != 0:
        problems.append("routing.exit must be 0")


def validate(root: Path, task_path: Path, evidence_path: Path) -> list[str]:
    problems: list[str] = []
    if not task_path.is_file():
        return [f"task card missing: {task_path}"]
    if not evidence_path.is_file():
        return [f"evidence missing: {evidence_path}"]
    try:
        evidence = load_json(evidence_path)
    except ValueError as exc:
        return [str(exc)]

    for key in REQUIRED:
        if key not in evidence:
            problems.append(f"evidence missing field: {key}")
    if evidence.get("schema") != "trit-task-evidence/1":
        problems.append("schema must be trit-task-evidence/1")

    meta = task_metadata(task_path)
    if evidence.get("task_id") != meta.get("task_id"):
        problems.append(
            f"task_id mismatch: evidence={evidence.get('task_id')!r} card={meta.get('task_id')!r}"
        )
    if evidence.get("level") not in LEVELS:
        problems.append("level must be S or S+")
    if meta.get("level") and evidence.get("level") != meta["level"]:
        problems.append(
            f"level mismatch: evidence={evidence.get('level')!r} card={meta.get('level')!r}"
        )

    card_field = evidence.get("task_card")
    if not isinstance(card_field, str) or not card_field:
        problems.append("task_card must be a repo-relative path")
    else:
        declared = (root / card_field).resolve()
        if declared != task_path.resolve():
            problems.append(f"task_card path does not match --task: {card_field}")
        if not declared.is_file():
            problems.append(f"task_card path missing: {card_field}")
    card_hash = evidence.get("task_card_sha256")
    if not isinstance(card_hash, str) or not SHA_RX.match(card_hash):
        problems.append("task_card_sha256 must be 64 hex chars")
    elif sha256_file(task_path) != card_hash:
        problems.append("task_card_sha256 does not match the task card")

    commands = evidence.get("commands")
    if not isinstance(commands, list) or not commands:
        problems.append("commands must be a non-empty list")
    else:
        for index, command in enumerate(commands):
            where = f"commands[{index}]"
            if not isinstance(command, dict):
                problems.append(f"{where}: must be an object")
                continue
            if not isinstance(command.get("command"), str) or not command["command"].strip():
                problems.append(f"{where}: command missing")
            exit_code = command.get("exit")
            if not isinstance(exit_code, int) or isinstance(exit_code, bool):
                problems.append(f"{where}: exit must be an integer")
            elif exit_code != 0:
                problems.append(f"{where}: recorded exit {exit_code}, expected 0")
            duration = command.get("duration_sec")
            if duration is not None and (
                not isinstance(duration, (int, float)) or isinstance(duration, bool) or duration < 0
            ):
                problems.append(f"{where}: duration_sec must be >= 0")

    checks = evidence.get("checks")
    if not isinstance(checks, dict):
        problems.append("checks must be an object")
    else:
        for key in ("tests_passed", "tests_total"):
            value = checks.get(key)
            if not isinstance(value, int) or isinstance(value, bool) or value < 0:
                problems.append(f"checks.{key} must be a non-negative integer")
        if isinstance(checks.get("tests_passed"), int) and isinstance(
            checks.get("tests_total"), int
        ):
            if checks["tests_passed"] < 1:
                problems.append("checks.tests_passed must be >= 1")
            if checks["tests_total"] < checks["tests_passed"]:
                problems.append("checks.tests_total must be >= tests_passed")
        for key in ("docs_hygiene", "module_budget", "frontier_design"):
            value = checks.get(key)
            if value is None:
                problems.append(f"checks.{key} missing")
            elif value != 0:
                problems.append(f"checks.{key} must be 0, got {value!r}")

    level = evidence.get("level")
    check_routing(
        evidence,
        meta,
        card_hash if isinstance(card_hash, str) else "",
        level,
        problems,
    )
    oracle = evidence.get("oracle")
    if level == "S+":
        if not isinstance(oracle, dict):
            problems.append("S+ requires oracle object")
        else:
            if oracle.get("independent") is not True:
                problems.append("S+ oracle.independent must be true")
            for key in ("kind", "coverage"):
                if not isinstance(oracle.get(key), str) or not oracle[key].strip():
                    problems.append(f"S+ oracle.{key} missing")
            artifact = oracle.get("artifact")
            if artifact is not None:
                check_artifact(root, artifact, problems, "oracle")

        reproduction = evidence.get("reproduction")
        if not isinstance(reproduction, dict):
            problems.append("S+ requires reproduction object")
        else:
            status = reproduction.get("status")
            if status not in REPRO_STATUS:
                problems.append(f"S+ reproduction.status must be one of {sorted(REPRO_STATUS)}")
            if status == "lean-only" and not str(reproduction.get("gap", "")).strip():
                problems.append("S+ lean-only reproduction requires a non-empty gap")

        negative = evidence.get("negative_results")
        if not isinstance(negative, list) or not negative:
            problems.append("S+ requires at least one negative result")
        else:
            for index, item in enumerate(negative):
                where = f"negative_results[{index}]"
                if not isinstance(item, dict):
                    problems.append(f"{where}: must be an object")
                    continue
                for key in ("what", "why", "reproduction"):
                    if not isinstance(item.get(key), str) or not item[key].strip():
                        problems.append(f"{where}: {key} missing")

    formal = evidence.get("formal")
    if formal is not None:
        if not isinstance(formal, dict):
            problems.append("formal must be an object")
        else:
            if not isinstance(formal.get("tool"), str) or not formal["tool"].strip():
                problems.append("formal.tool missing")
            if not isinstance(formal.get("theorem"), str) or not formal["theorem"].strip():
                problems.append("formal.theorem missing")
            if formal.get("build_exit") != 0:
                problems.append("formal.build_exit must be 0")
            if formal.get("sorry") is not False:
                problems.append("formal.sorry must be false")
            axioms = formal.get("axioms")
            if not isinstance(axioms, list) or not all(isinstance(x, str) for x in axioms):
                problems.append("formal.axioms must be a list of strings")

    benchmark = evidence.get("benchmark")
    if benchmark is not None:
        if not isinstance(benchmark, dict):
            problems.append("benchmark must be an object")
        else:
            for key in ("adapter", "backend"):
                if not isinstance(benchmark.get(key), str) or not benchmark[key].strip():
                    problems.append(f"benchmark.{key} missing")
            samples = benchmark.get("samples_ns_per_mac")
            if not isinstance(samples, list) or len(samples) < 5:
                problems.append("benchmark.samples_ns_per_mac must have >= 5 raw samples")
            elif not all(
                isinstance(x, (int, float)) and not isinstance(x, bool) and x > 0 for x in samples
            ):
                problems.append("benchmark samples must be positive numbers")
            for key in ("median_ns_per_mac", "baseline_ns_per_mac", "regression_percent"):
                value = benchmark.get(key)
                if not isinstance(value, (int, float)) or isinstance(value, bool):
                    problems.append(f"benchmark.{key} must be a number")
            regression = benchmark.get("regression_percent")
            if isinstance(regression, (int, float)) and regression > 10:
                problems.append("benchmark regression_percent > 10%")

    artifacts = evidence.get("artifacts")
    if not isinstance(artifacts, list):
        problems.append("artifacts must be a list")
    else:
        for index, item in enumerate(artifacts):
            check_artifact(root, item, problems, f"artifacts[{index}]")

    return problems


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        task = root / "docs/AGENT-TASKS/S-PLUS-DEMO.md"
        task.parent.mkdir(parents=True, exist_ok=True)
        task.write_text(
            """# 任务：demo
## 元数据
- task_id: demo-task
- level: S+
- role: theory
- start_sha: 5b258ee1
- oracle: lean
- formal_scope: w=8 到 32 参数化
- reproduction_gap: Lean-only
""",
            encoding="utf-8",
        )
        artifact = root / "out/proof.txt"
        artifact.parent.mkdir(parents=True, exist_ok=True)
        artifact.write_text("proof\n", encoding="utf-8")
        card_hash = sha256_file(task)
        artifact_hash = sha256_file(artifact)
        evidence = {
            "schema": "trit-task-evidence/1",
            "task_id": "demo-task",
            "level": "S+",
            "task_card": "docs/AGENT-TASKS/S-PLUS-DEMO.md",
            "task_card_sha256": card_hash,
            "commands": [{"command": "cd lean && lake build", "exit": 0, "duration_sec": 1.0}],
            "checks": {
                "tests_passed": 4,
                "tests_total": 4,
                "docs_hygiene": 0,
                "module_budget": 0,
                "frontier_design": 0,
            },
            "oracle": {
                "kind": "lean",
                "coverage": "all valid 32-trit words",
                "independent": True,
            },
            "formal": {
                "tool": "lean",
                "theorem": "demo_sound",
                "build_exit": 0,
                "sorry": False,
                "axioms": [],
            },
            "reproduction": {"status": "lean-only", "gap": "WGSL 无 i64，未复现"},
            "negative_results": [
                {"what": "1-popc", "why": "bounded search found none", "reproduction": "lake build"}
            ],
            "routing": {
                "tool": "model-router",
                "role": "theory",
                "model": "local-echo",
                "provider": "command",
                "task_id": "demo-task",
                "task_card_sha256": card_hash,
                "prompt_sha256": card_hash,
                "output_sha256": "0" * 64,
                "ok": True,
                "exit": 0,
            },
            "artifacts": [{"path": "out/proof.txt", "sha256": artifact_hash}],
        }
        evidence_path = root / "docs/AGENT-TASKS/S-PLUS-DEMO.evidence.json"
        evidence_path.write_text(json.dumps(evidence, ensure_ascii=False, indent=2), encoding="utf-8")
        problems = validate(root, task, evidence_path)
        if problems:
            print("FAIL selftest valid bundle rejected:", problems)
            return 1

        evidence["routing"]["role"] = "docs"
        evidence_path.write_text(json.dumps(evidence, ensure_ascii=False, indent=2), encoding="utf-8")
        problems = validate(root, task, evidence_path)
        if not any("routing.role mismatch" in problem for problem in problems):
            print("FAIL selftest routing role mismatch accepted")
            return 1

        del evidence["routing"]
        evidence_path.write_text(json.dumps(evidence, ensure_ascii=False, indent=2), encoding="utf-8")
        problems = validate(root, task, evidence_path)
        if not any("S+ requires routing receipt" in problem for problem in problems):
            print("FAIL selftest S+ without routing accepted")
            return 1

        evidence["routing"] = {
            "tool": "model-router",
            "role": "theory",
            "model": "local-echo",
            "provider": "command",
            "task_id": "demo-task",
            "task_card_sha256": card_hash,
            "prompt_sha256": card_hash,
            "output_sha256": "0" * 64,
            "ok": True,
            "exit": 0,
        }
        evidence["artifacts"][0]["sha256"] = "0" * 64
        evidence_path.write_text(json.dumps(evidence, ensure_ascii=False, indent=2), encoding="utf-8")
        problems = validate(root, task, evidence_path)
        if not problems:
            print("FAIL selftest tampered artifact accepted")
            return 1
    print("task-evidence selftest: OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--task")
    parser.add_argument("--evidence")
    parser.add_argument("--root", default=".")
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        return selftest()
    root = Path(args.root).resolve()
    if args.all:
        paths = []
        for base in ("docs/AGENT-TASKS", "docs/specs"):
            directory = root / base
            if directory.is_dir():
                paths.extend(sorted(directory.glob("*.evidence.json")))
        paths = sorted(set(paths))
        if not paths:
            report = {"ok": True, "checked": 0, "problems": []}
        else:
            report = {"ok": True, "checked": len(paths), "problems": []}
            for evidence_path in paths:
                task_path = evidence_path.with_name(evidence_path.name.replace(".evidence.json", ".md"))
                for problem in validate(root, task_path, evidence_path):
                    report["ok"] = False
                    report["problems"].append({"evidence": str(evidence_path), "error": problem})
        if args.json:
            print(json.dumps(report, ensure_ascii=False, indent=2))
        else:
            print(f"task-evidence: checked={report['checked']} ok={report['ok']}")
            for item in report["problems"]:
                print(f"  {item['evidence']}: {item['error']}")
        return 0 if report["ok"] else 1
    if not args.task or not args.evidence:
        parser.error("--task and --evidence are required unless --all/--selftest")
    problems = validate(root, (root / args.task).resolve(), (root / args.evidence).resolve())
    report = {"ok": not problems, "task": args.task, "evidence": args.evidence, "problems": problems}
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(f"task-evidence: ok={report['ok']} problems={len(problems)}")
        for problem in problems:
            print(f"  {problem}")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
