#!/usr/bin/env python3
"""R38 trit-parity proof snapshot gate.
This gate protects the 859-unit `trit-parity` Lean proof tree that lives outside
the `lean/` Lake package.  It cannot replace a Lean compile; instead it pins the
exact proof snapshot and refuses silent drift:
  - every `.lean` file must match `compiler-research-r38-proof-manifest.json`
    (exact file set, line count, SHA-256, aggregate hash);
  - every local import resolves inside the 859 modules, external imports stay
    in the explicit allow-list, and the import graph is acyclic;
  - no `sorry` / `admit` / `axiom` / `unsafe` / `native_decide` / `partial` /
    `implemented_by` appears in code (comments and string literals stripped);
  - the final all-lengths interface declarations exist in the proof text;
  - the five result JSONs agree with the manifest and keep the honest status
    flags (`whole_function_evalfn_bridge_proved=false`,
    `hbr_premise_instantiated=false`).
Usage:
  python3 scripts/trit_parity_proof_gate.py                 # verify
  python3 scripts/trit_parity_proof_gate.py --self-test
  python3 scripts/trit_parity_proof_gate.py --compile-order # print topo order
  python3 scripts/trit_parity_proof_gate.py --write-manifest # refresh hashes
"""
from __future__ import annotations
import argparse
import hashlib
import json
import pathlib
import re
import sys
import tempfile
from collections import deque
ROOT = pathlib.Path(__file__).resolve().parents[1]
RESULT_REL = pathlib.Path("trit-parity-b4039a2d") / "trit-parity-results"
PROOF_REL = RESULT_REL / "compiler-aeneas-proof"
MANIFEST_REL = RESULT_REL / "compiler-research-r38-proof-manifest.json"
RESULT_FILES = {
    "clean_rebuild": "compiler-research-r38-clean-rebuild.json",
    "receipt": "compiler-research-r38-receipt.json",
    "summary": "compiler-research-r38-verification-summary.json",
    "module_map": "compiler-research-r38-module-map.json",
    "axiom_audit": "compiler-research-r38-sim-axiom-audit.json",
}
ALLOWED_EXTERNAL_IMPORTS = ("Aeneas", "Init")
FORBIDDEN = {
    "sorry/admit": re.compile(r"\b(?:sorry|admit)\b"),
    "axiom": re.compile(r"\baxiom\b"),
    "unsafe": re.compile(r"\bunsafe\b"),
    "native_decide": re.compile(r"\bnative_decide\b"),
    "partial": re.compile(r"\bpartial\b"),
    "implemented_by": re.compile(r"\bimplemented_by\b"),
}
IMPORT_RE = re.compile(r"(?m)^\s*import\s+([A-Za-z0-9_.]+)\s*$")
DECL_TEMPLATE = r"(?m)^\s*(?:@\[[^\]\r\n]*\]\s*)?(?:theorem|lemma|def)\s+{name}\b"


class GateError(Exception):
    pass


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _normalize_text_bytes(data: bytes) -> bytes:
    """Hash Git-canonical LF bytes regardless of checkout core.autocrlf."""
    return data.replace(b"\r\n", b"\n")


def _find_forbidden(code: str) -> tuple[str, int] | None:
    for kind, rx in FORBIDDEN.items():
        m = rx.search(code)
        if m:
            return kind, code[: m.start()].count("\n") + 1
    return None


def _file_entries(proof_dir: pathlib.Path) -> list[dict]:
    files = sorted(
        (p for p in proof_dir.rglob("*") if p.is_file() and p.suffix == ".lean"),
        key=lambda p: p.stem,
    )
    entries = []
    for path in files:
        data = _normalize_text_bytes(path.read_bytes())
        entries.append(
            {
                "module": path.stem,
                "sha256": sha256_bytes(data),
                "lines": len(data.decode("utf-8").splitlines()),
            }
        )
    return entries


def _aggregate_hash(entries: list[dict]) -> str:
    return sha256_bytes(
        "".join(
            f"{e['module']}\t{e['sha256']}\n"
            for e in sorted(entries, key=lambda e: e["module"])
        ).encode("utf-8")
    )


def strip_lean_comments_and_strings(text: str) -> str:
    """Remove Lean line/block comments (nested) and string literals, keeping newlines."""
    out: list[str] = []
    i = 0
    line = False
    depth = 0
    in_str = False
    n = len(text)
    while i < n:
        ch = text[i]
        pair = text[i : i + 2]
        if line:
            if ch == "\n":
                line = False
                out.append(ch)
            else:
                out.append(" ")
            i += 1
            continue
        if depth:
            if pair == "/-":
                depth += 1
                out.append("  ")
                i += 2
                continue
            if pair == "-/":
                depth -= 1
                out.append("  ")
                i += 2
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if in_str:
            if ch == "\\":
                out.append("  ")
                i += 2
                continue
            if ch == '"':
                in_str = False
                out.append('"')
                i += 1
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if pair == "--":
            line = True
            out.append("  ")
            i += 2
            continue
        if pair == "/-":
            depth = 1
            out.append("  ")
            i += 2
            continue
        if ch == '"':
            in_str = True
            out.append('"')
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def read_json(path: pathlib.Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        raise GateError(f"{path}: invalid JSON: {exc}") from exc
    if not isinstance(data, dict):
        raise GateError(f"{path}: top-level JSON must be an object")
    return data


def load_manifest(root: pathlib.Path) -> dict:
    path = root / MANIFEST_REL
    if not path.is_file():
        raise GateError(f"missing proof manifest: {MANIFEST_REL.as_posix()}")
    manifest = read_json(path)
    if manifest.get("schema") != "trit-parity-proof-manifest/v1":
        raise GateError("manifest schema mismatch")
    return manifest


def build_manifest(root: pathlib.Path) -> dict:
    proof_dir = root / PROOF_REL
    if not proof_dir.is_dir():
        raise GateError(f"missing proof dir: {PROOF_REL.as_posix()}")
    entries = _file_entries(proof_dir)
    total_lines = sum(e["lines"] for e in entries)
    aggregate = _aggregate_hash(entries)
    receipt = read_json(root / RESULT_REL / RESULT_FILES["receipt"])
    return {
        "schema": "trit-parity-proof-manifest/v1",
        "round": 38,
        "date": "2026-12-31",
        "proof_dir": PROOF_REL.as_posix(),
        "module_count": len(entries),
        "total_lines": total_lines,
        "aggregate_sha256": aggregate,
        "allowed_external_imports": list(ALLOWED_EXTERNAL_IMPORTS),
        "final_interface": {
            "module": "MirCharonSimHbrFinalAllLengths",
            "theorems": list(receipt.get("final_interface_all_lengths_theorems", [])),
        },
        "required_status": {
            "whole_function_evalfn_bridge_proved": False,
            "hbr_premise_instantiated": False,
            "final_interface_all_lengths_proved": True,
        },
        "files": entries,
    }


def parse_imports(module: str, code: str) -> list[str]:
    imports = IMPORT_RE.findall(code)
    for line in code.splitlines():
        stripped = line.strip()
        if stripped.startswith("import "):
            if not IMPORT_RE.fullmatch(line):
                raise GateError(
                    f"{module}.lean: unsupported import line: {line.strip()!r}"
                )
    return imports


def topo_order(graph: dict[str, list[str]]) -> list[str]:
    indegree = {m: 0 for m in graph}
    dependents: dict[str, list[str]] = {m: [] for m in graph}
    for mod, imports in graph.items():
        for imp in imports:
            if imp in graph:
                indegree[mod] += 1
                dependents[imp].append(mod)
    ready = sorted(m for m, d in indegree.items() if d == 0)
    order: list[str] = []
    while ready:
        mod = ready.pop(0)
        order.append(mod)
        for dep in dependents[mod]:
            indegree[dep] -= 1
            if indegree[dep] == 0:
                ready.append(dep)
                ready.sort()
    if len(order) != len(graph):
        cyclic = sorted(m for m, d in indegree.items() if d > 0)
        raise GateError(f"import cycle involving: {', '.join(cyclic[:8])}")
    return order


def verify_snapshot(root: pathlib.Path, manifest: dict) -> tuple[list[str], int]:
    proof_dir = root / PROOF_REL
    if not proof_dir.is_dir():
        raise GateError(f"missing proof dir: {PROOF_REL.as_posix()}")
    actual_files = sorted(
        p for p in proof_dir.rglob("*") if p.is_file() and p.suffix == ".lean"
    )
    nested = [p for p in actual_files if p.parent != proof_dir]
    if nested:
        raise GateError(f"unexpected nested Lean file: {nested[0].relative_to(root)}")
    entries = manifest.get("files")
    if not isinstance(entries, list):
        raise GateError("manifest.files must be a list")
    by_module: dict[str, dict] = {}
    for entry in entries:
        if not isinstance(entry, dict):
            raise GateError("manifest file entry must be an object")
        mod = entry.get("module")
        if not isinstance(mod, str) or not mod:
            raise GateError("manifest entry missing module")
        if mod in by_module:
            raise GateError(f"duplicate module in manifest: {mod}")
        by_module[mod] = entry
    actual_names = {p.stem for p in actual_files}
    expected_names = set(by_module)
    if actual_names != expected_names:
        missing = sorted(expected_names - actual_names)
        extra = sorted(actual_names - expected_names)
        raise GateError(
            f"proof file set drift: missing={missing[:5]} extra={extra[:5]}"
        )
    if len(entries) != manifest.get("module_count"):
        raise GateError("manifest module_count mismatch")
    total_lines = 0
    for path in actual_files:
        mod = path.stem
        data = _normalize_text_bytes(path.read_bytes())
        entry = by_module[mod]
        if sha256_bytes(data) != entry.get("sha256"):
            raise GateError(f"{mod}.lean: sha256 drift from manifest")
        lines = len(data.decode("utf-8").splitlines())
        if lines != entry.get("lines"):
            raise GateError(f"{mod}.lean: line count drift from manifest")
        total_lines += lines
    if total_lines != manifest.get("total_lines"):
        raise GateError("manifest total_lines mismatch")
    if _aggregate_hash(entries) != manifest.get("aggregate_sha256"):
        raise GateError("manifest aggregate_sha256 mismatch")
    allowed_ext = set(manifest.get("allowed_external_imports", []))
    if allowed_ext != set(ALLOWED_EXTERNAL_IMPORTS):
        raise GateError("manifest external import allow-list drifted")
    graph: dict[str, list[str]] = {}
    for path in actual_files:
        mod = path.stem
        code = strip_lean_comments_and_strings(
            _normalize_text_bytes(path.read_bytes()).decode("utf-8")
        )
        hit = _find_forbidden(code)
        if hit:
            kind, line_no = hit
            raise GateError(f"{mod}.lean:{line_no}: forbidden {kind}")
        imports = parse_imports(mod, code)
        for imp in imports:
            if imp == mod:
                raise GateError(f"{mod}.lean: imports itself")
            if imp not in by_module and imp not in allowed_ext:
                raise GateError(f"{mod}.lean: unknown import {imp}")
        graph[mod] = imports
    order = topo_order(graph)
    final_iface = manifest.get("final_interface", {})
    final_module = final_iface.get("module")
    theorems = final_iface.get("theorems", [])
    if final_module not in by_module or not theorems:
        raise GateError("manifest final_interface is incomplete")
    for qualified in theorems:
        mod, sep, name = qualified.rpartition(".")
        if not sep or mod not in by_module:
            raise GateError(f"bad final theorem name: {qualified}")
        code = strip_lean_comments_and_strings(
            (proof_dir / f"{mod}.lean").read_text(encoding="utf-8")
        )
        decl = re.compile(DECL_TEMPLATE.format(name=re.escape(name)))
        if not decl.search(code):
            raise GateError(f"{mod}.lean: missing final declaration {name}")
    return order, total_lines


def verify_results(root: pathlib.Path, manifest: dict, order: list[str]) -> None:
    result_dir = root / RESULT_REL
    data = {key: read_json(result_dir / fn) for key, fn in RESULT_FILES.items()}
    modules = sorted(e["module"] for e in manifest["files"])
    module_set = set(modules)
    if len(modules) != 859 or manifest.get("module_count") != 859:
        raise GateError("expected exactly 859 proof modules")
    if len(order) != 859:
        raise GateError("topological order does not cover 859 modules")
    for key in ("clean_rebuild", "receipt", "summary", "module_map", "axiom_audit"):
        if data[key].get("round") != 38:
            raise GateError(f"{RESULT_FILES[key]}: round != 38")
    cr = data["clean_rebuild"]
    if cr.get("module_count") != 859:
        raise GateError("clean-rebuild module_count != 859")
    if sorted(cr.get("modules", [])) != modules:
        raise GateError("clean-rebuild modules list != manifest")
    rc = cr.get("per_module_rc", {})
    warnings = cr.get("per_module_warnings", {})
    if set(rc) != module_set or any(v != 0 for v in rc.values()):
        raise GateError("clean-rebuild per_module_rc missing/nonzero")
    if cr.get("all_rc0") is not True:
        raise GateError("clean-rebuild all_rc0 must be true")
    if set(warnings) != module_set:
        raise GateError("clean-rebuild per_module_warnings key mismatch")
    warn_sum = sum(int(v) for v in warnings.values())
    if cr.get("all_warns0") is not (warn_sum == 0):
        raise GateError("clean-rebuild all_warns0 inconsistent with warnings")
    note = str(cr.get("note", ""))
    m = re.search(r"total warnings=(\d+)", note)
    if not m or int(m.group(1)) != warn_sum:
        raise GateError("clean-rebuild note total warnings mismatch")
    summary = data["summary"]
    new_files = summary.get("new_lean_files", {})
    if new_files.get("count") != 859:
        raise GateError("verification-summary new_lean_files.count != 859")
    expected_rel = {
        f"trit-parity-results/compiler-aeneas-proof/{m}.lean" for m in modules
    }
    if set(new_files.get("files", [])) != expected_rel:
        raise GateError("verification-summary new_lean_files.files != manifest")
    s_cr = summary.get("clean_rebuild", {})
    if s_cr.get("module_count") != 859 or s_cr.get("all_rc0") is not True:
        raise GateError("verification-summary clean_rebuild inconsistent")
    receipt = data["receipt"]
    required = manifest["required_status"]
    for flag, expected in required.items():
        if receipt.get(flag) is not expected:
            raise GateError(f"receipt {flag} must be {expected!r}")
    if receipt.get("new_lean_modules") != 859:
        raise GateError("receipt new_lean_modules != 859")
    if receipt.get("new_lean_files_manifest_entry_count") != 859:
        raise GateError("receipt new_lean_files_manifest_entry_count != 859")
    if receipt.get("new_theorem_declarations") != 351:
        raise GateError("receipt new_theorem_declarations != 351")
    if receipt.get("distinct_theorem_names") != 350:
        raise GateError("receipt distinct_theorem_names != 350")
    if receipt.get("final_interface_all_lengths_theorems") != manifest["final_interface"]["theorems"]:
        raise GateError("receipt final_interface_all_lengths_theorems != manifest")
    r_cr = receipt.get("clean_rebuild", {})
    if r_cr.get("ok") is not True or r_cr.get("module_count") != 859:
        raise GateError("receipt clean_rebuild inconsistent")
    audit = data["axiom_audit"]
    if audit.get("distinct_theorem_names") != 350:
        raise GateError("axiom-audit distinct_theorem_names != 350")
    if audit.get("new_theorem_declarations") != 351:
        raise GateError("axiom-audit new_theorem_declarations != 351")
    if audit.get("audited") != 350:
        raise GateError("axiom-audit audited != 350")
    if audit.get("all_std3_only") is not True:
        raise GateError("axiom-audit all_std3_only must be true")
    if audit.get("sorryAx_present") is not False:
        raise GateError("axiom-audit sorryAx_present must be false")
    if audit.get("non_std3_axioms") != [] or audit.get("missing") != []:
        raise GateError("axiom-audit has non-std3 or missing entries")
    mm = data["module_map"]
    if mm.get("compile_units_count") != 859:
        raise GateError("module-map compile_units_count != 859")
    if mm.get("formal_root") != "trit-parity-results/compiler-aeneas-proof":
        raise GateError("module-map formal_root mismatch")


def self_test() -> None:
    sample = '-- sorry\ntheorem ok : True := trivial\n/- nested /- axiom -/ admit -/\n'
    stripped = strip_lean_comments_and_strings(sample)
    if _find_forbidden(stripped) is not None:
        raise GateError("self-test: comment stripping failed")
    if "theorem ok" not in stripped:
        raise GateError("self-test: stripping removed code")
    if _find_forbidden("theorem bad : False := by sorry") != ("sorry/admit", 1):
        raise GateError("self-test: sorry not detected")
    if _find_forbidden("theorem ok : True := trivial") is not None:
        raise GateError("self-test: clean code flagged")
    graph = {"A": ["B"], "B": [], "C": ["A"]}
    if topo_order(graph) != ["B", "A", "C"]:
        raise GateError("self-test: topo order wrong")
    try:
        topo_order({"A": ["B"], "B": ["A"]})
    except GateError:
        pass
    else:
        raise GateError("self-test: cycle not detected")
    with tempfile.TemporaryDirectory() as td:
        root = pathlib.Path(td)
        proof = root / PROOF_REL
        proof.mkdir(parents=True)
        result_dir = root / RESULT_REL
        result_dir.mkdir(parents=True, exist_ok=True)
        def fixture_manifest() -> dict:
            entries = _file_entries(proof)
            return {
                "schema": "trit-parity-proof-manifest/v1",
                "proof_dir": PROOF_REL.as_posix(),
                "module_count": len(entries),
                "total_lines": sum(e["lines"] for e in entries),
                "aggregate_sha256": _aggregate_hash(entries),
                "allowed_external_imports": list(ALLOWED_EXTERNAL_IMPORTS),
                "final_interface": {"module": "Final", "theorems": ["Final.done"]},
                "files": entries,
            }
        def expect_fail(label: str, manifest: dict) -> None:
            try:
                verify_snapshot(root, manifest)
            except GateError:
                return
            raise GateError(f"self-test: {label} not detected")
        (proof / "Base.lean").write_text("theorem base : True := trivial\n", encoding="utf-8")
        (proof / "Final.lean").write_text("import Base\ntheorem done : True := trivial\n", encoding="utf-8")
        manifest = fixture_manifest()
        order, lines = verify_snapshot(root, manifest)
        if order != ["Base", "Final"] or lines != 3:
            raise GateError("self-test: snapshot verify wrong")
        # 1) hash drift: same line count, edit without refreshing manifest.
        (proof / "Final.lean").write_text("import Base\ntheorem done : True := by trivial\n", encoding="utf-8")
        expect_fail("hash drift", manifest)
        # 1b) aggregate drift: per-file entries untouched, aggregate corrupt.
        bad_aggregate = fixture_manifest()
        bad_aggregate["aggregate_sha256"] = "0" * 64
        expect_fail("aggregate drift", bad_aggregate)
        # 2) forbidden token: refresh manifest so only the integrity scan can catch it.
        (proof / "Final.lean").write_text("import Base\ntheorem done : True := by sorry\n", encoding="utf-8")
        expect_fail("forbidden sorry", fixture_manifest())
        # 3) unknown import: refresh manifest so only import validation can catch it.
        (proof / "Final.lean").write_text("import Base\nimport Zombie\ntheorem done : True := trivial\n", encoding="utf-8")
        expect_fail("unknown import", fixture_manifest())
        # 4) missing final declaration: refresh manifest so only declaration check catches it.
        (proof / "Final.lean").write_text("import Base\ntheorem other : True := trivial\n", encoding="utf-8")
        expect_fail("missing final declaration", fixture_manifest())
    print("OK trit_parity_proof_gate self-test")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="R38 trit-parity proof snapshot gate")
    parser.add_argument("--root", type=pathlib.Path, default=ROOT)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--compile-order", action="store_true")
    parser.add_argument("--write-manifest", action="store_true")
    args = parser.parse_args(argv)
    root = args.root.resolve()
    try:
        if args.self_test:
            self_test()
            return 0
        if args.write_manifest:
            manifest = build_manifest(root)
            path = root / MANIFEST_REL
            path.write_bytes((json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))
            print(f"wrote {MANIFEST_REL.as_posix()} ({manifest['module_count']} modules)")
            return 0
        manifest = load_manifest(root)
        order, lines = verify_snapshot(root, manifest)
        if args.compile_order:
            print("\n".join(order))
            return 0
        if manifest.get("module_count") == 859:
            verify_results(root, manifest, order)
        elif root == ROOT:
            raise GateError("manifest module_count != 859")
        print(
            f"OK trit_parity_proof_gate: {manifest['module_count']} modules, "
            f"{lines} lines, aggregate_sha256={manifest['aggregate_sha256'][:16]}..."
        )
        return 0
    except GateError as exc:
        print(f"FAIL trit_parity_proof_gate: {exc}", file=sys.stderr)
        return 1
if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
