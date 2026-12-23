#!/usr/bin/env python3
"""引擎语义安全包：证明覆盖矩阵 + 棘轮门禁。

矩阵（`scripts/lean_engine_matrix.json`）把引擎热路径逐项绑定到：

  - 纯规格 Spec（登记在 `.github/lean-spec-files.txt`，由 `lean_proof_triple.py` 隔离）；
  - 非伞证明模块里的 refinement 主定理；
  - 该模块的 `@proof-triple` 正向 / 反例 / 加固三件套；
  - `scripts/lean_spec_mutants.json` 中至少一条 expect=reject 的规格反向变异；
  - `scripts/lean_choice_free.py` 的公理审计目标与策略（strict / classical-choice）；
  - 可选的 `rust_anchors`：把矩阵条目接到真实 Rust 代码上的有界代码级锚点
    （Kani harness 或 `#[test]`，格式 `{kind, path, name}`；Kani 锚点必须登记在
    `scripts/verify.py` 的 `KANI_HARNESSES` 里）。

门禁做四件事：

  1. **矩阵完整**：每个条目的 source/spec/proof/定理/标记/变异/公理目标都真实存在且互相对得上；
     manifest 里的每个纯规格都必须至少被一个矩阵条目覆盖；
  2. **反向棘轮**：`scripts/lean_engine_matrix_baseline.json` 记录基线。删条目、改弱定理名、
     删变异、删 source path、把公理策略放宽、往 pending 里塞新缺口，默认一律判红；
     只有显式 `--update-baseline` 才能在 PR 里留下可见的基线改动；
  3. **文档同步**：`docs/engineering/ENGINE-PROOF-MATRIX.md` 必须等于由矩阵渲染出的表；
  4. **自测**：`--self-test` 用临时夹具验证上述每条规则的正例与反证。

用法：
  python3 scripts/lean_engine_matrix.py --verify
  python3 scripts/lean_engine_matrix.py --write-doc
  python3 scripts/lean_engine_matrix.py --update-baseline
  python3 scripts/lean_engine_matrix.py --self-test
"""

from __future__ import annotations

import argparse
import copy
import json
import pathlib
import re
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
MATRIX = pathlib.Path("scripts") / "lean_engine_matrix.json"
BASELINE = pathlib.Path("scripts") / "lean_engine_matrix_baseline.json"
DOC = pathlib.Path("docs") / "engineering" / "ENGINE-PROOF-MATRIX.md"
SPEC_MANIFEST = pathlib.Path(".github") / "lean-spec-files.txt"
SPEC_MUTANTS = pathlib.Path("scripts") / "lean_spec_mutants.json"
CHOICE_FREE = pathlib.Path("scripts") / "lean_choice_free.py"
SPEC_PREFIX = "lean/TritFormal/Spec/"

DECL = re.compile(
    r"(?m)^[ \t]*(?:@\[[^\]]*\][ \t]*)*"
    r"(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:theorem|lemma)[ \t]+([^\s:({\[]+)"
)
MARKER = re.compile(
    r"(?m)^[ \t]*--[ \t]*@proof-triple[ \t]+(positive|negative|hardened)[ \t]*:[ \t]*"
    r"([A-Za-z_][A-Za-z0-9_'.]*)[ \t]*$"
)
NEGATIVE_SHAPES = ("¬", "∃", "False", "≠")
REQUIRED_ENTRY_KEYS = (
    "id", "component", "source_paths", "spec", "proof",
    "refinement", "triple", "mutants", "axiom_policy",
)
POLICIES = ("strict", "classical-choice")
ANCHOR_KINDS = ("test", "kani")


def load_json(path: pathlib.Path) -> tuple[object | None, str]:
    try:
        return json.loads(path.read_text(encoding="utf-8")), ""
    except (OSError, ValueError) as exc:
        return None, f"{path}: 读不到/损坏（{exc}）"


def strip_lean_comments(text: str) -> str:
    """剥掉 Lean 行注释、块注释与字符串；保留换行用于定位。"""
    out: list[str] = []
    i, n = 0, len(text)
    depth = 0
    in_line = in_str = False
    while i < n:
        ch = text[i]
        pair = text[i:i + 2]
        if in_line:
            if ch == "\n":
                in_line = False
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
            in_line = True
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


def load_manifest(root: pathlib.Path) -> set[str]:
    path = root / SPEC_MANIFEST
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError:
        return set()
    out: set[str] = set()
    for line in lines:
        item = line.split("#", 1)[0].strip()
        if item:
            out.add(item.replace("\\", "/"))
    return out


def load_mutants(root: pathlib.Path) -> tuple[dict[str, dict], list[str]]:
    raw, err = load_json(root / SPEC_MUTANTS)
    if err:
        return {}, [err]
    items = raw.get("mutants") if isinstance(raw, dict) else None
    if not isinstance(items, list):
        return {}, [f"{SPEC_MUTANTS}: `mutants` 必须是数组"]
    out: dict[str, dict] = {}
    errs: list[str] = []
    for idx, item in enumerate(items):
        if not isinstance(item, dict) or not isinstance(item.get("name"), str):
            errs.append(f"{SPEC_MUTANTS}[{idx}]: 缺少字符串 name")
            continue
        name = item["name"]
        if name in out:
            errs.append(f"{SPEC_MUTANTS}: 变异名 `{name}` 重复")
        out[name] = item
    return out, errs


def choice_free_targets(root: pathlib.Path) -> tuple[dict[str, str], list[str]]:
    """从 lean_choice_free.py 的 TARGETS 块里抽出 路径 → 目标行文本。"""
    path = root / CHOICE_FREE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        return {}, [f"{CHOICE_FREE}: 读不到（{exc}）"]
    m = re.search(r"(?ms)^TARGETS\s*=\s*\{(.*?)^\}", text)
    if not m:
        return {}, [f"{CHOICE_FREE}: 找不到 TARGETS 块"]
    out: dict[str, str] = {}
    for line in m.group(1).splitlines():
        lm = re.match(r'\s*"(lean/[^"]+\.lean)"\s*:(.*)$', line)
        if lm:
            out[lm.group(1)] = lm.group(2).strip()
    return out, []


def theorem_statement(code: str, name: str) -> str | None:
    m = re.search(
        rf"(?m)^[ \t]*(?:theorem|lemma)[ \t]+{re.escape(name)}\b(.*?)(?::=|:=|\bby\b)",
        code,
        flags=re.S,
    )
    return m.group(1) if m else None


def rust_anchor_errors(
    root: pathlib.Path, eid: str, anchors: object, verify_text: str
) -> list[str]:
    """校验可选的 `rust_anchors`：真实文件 + 真实符号 + Kani 已接入 verify.py。"""
    if not isinstance(anchors, list) or not anchors:
        return [f"[{eid}] rust_anchors 必须是非空数组"]
    errs: list[str] = []
    seen: set[tuple[str, str, str]] = set()
    for idx, anchor in enumerate(anchors):
        if not isinstance(anchor, dict):
            errs.append(f"[{eid}] rust_anchors[{idx}] 必须是对象")
            continue
        kind = anchor.get("kind")
        path = anchor.get("path")
        name = anchor.get("name")
        if kind not in ANCHOR_KINDS:
            errs.append(f"[{eid}] rust_anchors[{idx}].kind 只能是 {ANCHOR_KINDS}")
            continue
        if not isinstance(path, str) or not path or path.startswith("/") or ".." in pathlib.PurePosixPath(path).parts:
            errs.append(f"[{eid}] rust_anchors[{idx}].path 必须是仓内相对 .rs 路径")
            continue
        if not path.endswith(".rs"):
            errs.append(f"[{eid}] rust_anchors[{idx}].path 必须是 .rs 文件：{path}")
            continue
        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name):
            errs.append(f"[{eid}] rust_anchors[{idx}].name 必须是合法 Rust 标识符")
            continue
        key = (kind, path, name)
        if key in seen:
            errs.append(f"[{eid}] rust_anchors 重复：{kind} {path}::{name}")
            continue
        seen.add(key)
        target = root / path
        if not target.is_file():
            errs.append(f"[{eid}] rust_anchor 不存在：{path}")
            continue
        text = target.read_text(encoding="utf-8", errors="replace")
        attr = "test" if kind == "test" else "kani::proof"
        pattern = re.compile(
            rf"(?m)^[ \t]*#\[{re.escape(attr)}\][^\n]*\n"
            rf"(?:[ \t]*#\[[^\n]*\]\n)*"
            rf"[ \t]*(?:pub(?:\([^)]*\))?[ \t]+)?fn[ \t]+{re.escape(name)}\b"
        )
        if pattern.search(text) is None:
            errs.append(f"[{eid}] rust_anchor {kind} 符号 `{name}` 不在 {path} 的 #[{attr}] 下")
        if kind == "kani" and f'"{name}"' not in verify_text:
            errs.append(f"[{eid}] rust_anchor kani `{name}` 未登记到 scripts/verify.py")
    return errs


def proof_triple_errors(root: pathlib.Path, entry: dict, proof_code: str, proof_raw: str) -> list[str]:
    errs: list[str] = []
    eid = entry.get("id", "<no-id>")
    declared = set(DECL.findall(proof_code))
    refinement = entry.get("refinement")
    if not isinstance(refinement, str) or not refinement:
        errs.append(f"[{eid}] refinement 必须是非空字符串")
    elif refinement not in declared:
        errs.append(f"[{eid}] proof 里找不到 refinement 定理 `{refinement}`")
    markers = dict(MARKER.findall(proof_raw))
    missing = [k for k in ("positive", "negative", "hardened") if k not in markers]
    if missing:
        errs.append(f"[{eid}] proof 缺少 @proof-triple 标记：{missing}")
        return errs
    triple = entry.get("triple")
    if not isinstance(triple, dict):
        errs.append(f"[{eid}] triple 必须是对象")
        return errs
    names = [triple.get(k) for k in ("positive", "negative", "hardened")]
    if any(not isinstance(x, str) or not x for x in names):
        errs.append(f"[{eid}] triple 的 positive/negative/hardened 必须都是非空字符串")
        return errs
    if len(set(names)) != 3:
        errs.append(f"[{eid}] triple 三个定理名必须两两不同")
    for kind in ("positive", "negative", "hardened"):
        want = triple.get(kind)
        got = markers.get(kind)
        if want != got:
            errs.append(f"[{eid}] 标记 {kind}={got!r} 与矩阵 {want!r} 不一致")
        if want and want not in declared:
            errs.append(f"[{eid}] proof 里找不到 {kind} 定理 `{want}`")
    neg = triple.get("negative")
    if isinstance(neg, str) and neg:
        stmt = theorem_statement(proof_code, neg)
        if stmt is not None and not any(shape in stmt for shape in NEGATIVE_SHAPES):
            errs.append(f"[{eid}] negative 定理 `{neg}` 的命题缺少否定/反例形状（¬/∃/False/≠）")
    return errs


def audit_matrix(root: pathlib.Path, matrix: object | None = None) -> tuple[list[str], dict | None]:
    if matrix is None:
        loaded, err = load_json(root / MATRIX)
        if err:
            return [err], None
        matrix = loaded
    if not isinstance(matrix, dict):
        return [f"{MATRIX}: 顶层必须是对象"], None
    errs: list[str] = []
    if matrix.get("schema") != 1:
        errs.append(f"{MATRIX}: schema 必须是 1")
    entries = matrix.get("entries")
    if not isinstance(entries, list) or not entries:
        errs.append(f"{MATRIX}: entries 必须是非空数组")
        return errs, matrix
    manifest = load_manifest(root)
    if not manifest:
        errs.append(f"{SPEC_MANIFEST}: 读不到规格清单或清单为空")
    mutants, merrs = load_mutants(root)
    errs.extend(merrs)
    targets, terrs = choice_free_targets(root)
    errs.extend(terrs)
    try:
        verify_text = (root / "scripts" / "verify.py").read_text(encoding="utf-8")
    except OSError:
        verify_text = ""

    seen_ids: set[str] = set()
    covered_specs: set[str] = set()
    covered_sources: set[str] = set()
    mutant_reject_specs = {
        item.get("spec") for item in mutants.values()
        if item.get("expect") == "reject" and isinstance(item.get("spec"), str)
    }
    for idx, entry in enumerate(entries):
        if not isinstance(entry, dict):
            errs.append(f"[entries[{idx}]] 必须是对象")
            continue
        missing = [k for k in REQUIRED_ENTRY_KEYS if k not in entry]
        if missing:
            errs.append(f"[entries[{idx}]] 缺少字段：{missing}")
            continue
        eid = entry.get("id")
        if not isinstance(eid, str) or not eid:
            errs.append(f"[entries[{idx}]] id 必须是非空字符串")
            continue
        if eid in seen_ids:
            errs.append(f"[{eid}] id 重复")
        seen_ids.add(eid)
        component = entry.get("component")
        if not isinstance(component, str) or not component.strip():
            errs.append(f"[{eid}] component 必须是非空字符串")

        sources = entry.get("source_paths")
        if not isinstance(sources, list) or not sources or any(not isinstance(s, str) for s in sources):
            errs.append(f"[{eid}] source_paths 必须是非空字符串数组")
        else:
            for src in sources:
                if not (root / src).is_file():
                    errs.append(f"[{eid}] source_path 不存在：{src}")
                covered_sources.add(src)

        spec = entry.get("spec")
        proof = entry.get("proof")
        if not isinstance(spec, str) or not spec.startswith(SPEC_PREFIX) or not spec.endswith(".lean"):
            errs.append(f"[{eid}] spec 必须是 {SPEC_PREFIX} 下的 .lean 文件")
            spec = ""
        elif not (root / spec).is_file():
            errs.append(f"[{eid}] spec 不存在：{spec}")
        if spec:
            covered_specs.add(spec)
            if spec not in manifest:
                errs.append(f"[{eid}] spec 未登记到 {SPEC_MANIFEST}：{spec}")
        if not isinstance(proof, str) or not proof.endswith(".lean"):
            errs.append(f"[{eid}] proof 必须是 .lean 文件")
            proof = ""
        elif not (root / proof).is_file():
            errs.append(f"[{eid}] proof 不存在：{proof}")

        if spec and proof:
            proof_raw = (root / proof).read_text(encoding="utf-8", errors="replace")
            proof_code = strip_lean_comments(proof_raw)
            spec_mod = spec.removeprefix("lean/").removesuffix(".lean").replace("/", ".")
            imports = re.findall(r"(?m)^[ \t]*import[ \t]+(\S+)[ \t]*$", proof_raw)
            if spec_mod not in imports:
                errs.append(f"[{eid}] proof 没有 import {spec_mod}")
            errs.extend(proof_triple_errors(root, entry, proof_code, proof_raw))

        listed = entry.get("mutants")
        if not isinstance(listed, list) or not listed or any(not isinstance(m, str) for m in listed):
            errs.append(f"[{eid}] mutants 必须是非空字符串数组")
        else:
            for name in listed:
                item = mutants.get(name)
                if item is None:
                    errs.append(f"[{eid}] 变异 `{name}` 不在 {SPEC_MUTANTS}")
                    continue
                if item.get("spec") != spec:
                    errs.append(f"[{eid}] 变异 `{name}` 的 spec 与条目不一致")
                if item.get("proof") != proof:
                    errs.append(f"[{eid}] 变异 `{name}` 的 proof 与条目不一致")
                if item.get("expect") != "reject":
                    errs.append(f"[{eid}] 变异 `{name}` 不是 expect=reject")

        policy = entry.get("axiom_policy")
        if policy not in POLICIES:
            errs.append(f"[{eid}] axiom_policy 只能是 {POLICIES}")
        elif proof:
            line = targets.get(proof)
            if line is None:
                errs.append(f"[{eid}] {CHOICE_FREE} 的 TARGETS 未包含 {proof}")
            else:
                has_choice = "Classical.choice" in line
                if policy == "classical-choice" and not has_choice:
                    errs.append(f"[{eid}] axiom_policy=classical-choice 但 TARGETS 未允许 Classical.choice")
                if policy == "strict" and has_choice:
                    errs.append(f"[{eid}] axiom_policy=strict 但 TARGETS 允许了 Classical.choice")

        if "rust_anchors" in entry:
            errs.extend(rust_anchor_errors(root, eid, entry.get("rust_anchors"), verify_text))

    for spec in sorted(manifest):
        if spec not in covered_specs:
            errs.append(f"{SPEC_MANIFEST}: 规格 `{spec}` 未被任何矩阵条目覆盖")
        if spec not in mutant_reject_specs:
            errs.append(f"{SPEC_MUTANTS}: 规格 `{spec}` 至少需要一条 expect=reject 变异")

    required = matrix.get("required_source_paths", [])
    if not isinstance(required, list) or any(not isinstance(s, str) for s in required):
        errs.append(f"{MATRIX}: required_source_paths 必须是字符串数组")
    else:
        for src in required:
            if not (root / src).is_file():
                errs.append(f"{MATRIX}: required_source_path `{src}` 不存在")
            if src not in covered_sources:
                errs.append(f"{MATRIX}: required_source_path `{src}` 未被任何条目覆盖")

    pending = matrix.get("pending", [])
    if not isinstance(pending, list):
        errs.append(f"{MATRIX}: pending 必须是数组")
    else:
        seen_surface: set[str] = set()
        for idx, item in enumerate(pending):
            if not isinstance(item, dict):
                errs.append(f"[pending[{idx}]] 必须是对象")
                continue
            surface = item.get("surface")
            src = item.get("source")
            reason = item.get("reason")
            if not isinstance(surface, str) or not surface:
                errs.append(f"[pending[{idx}]] 缺少 surface")
            elif surface in seen_surface:
                errs.append(f"[pending[{idx}]] surface `{surface}` 重复")
            else:
                seen_surface.add(surface)
            if not isinstance(src, str) or not (root / src).is_file():
                errs.append(f"[pending[{idx}]] source 不存在：{src!r}")
            if not isinstance(reason, str) or not reason.strip():
                errs.append(f"[pending[{idx}]] 缺少 reason")
    return errs, matrix


def baseline_from_matrix(matrix: dict) -> dict:
    entries: dict[str, dict] = {}
    for entry in matrix.get("entries", []):
        if not isinstance(entry, dict) or not isinstance(entry.get("id"), str):
            continue
        entries[entry["id"]] = {
            "spec": entry.get("spec"),
            "proof": entry.get("proof"),
            "refinement": entry.get("refinement"),
            "triple": copy.deepcopy(entry.get("triple")),
            "mutants": list(entry.get("mutants", [])),
            "source_paths": list(entry.get("source_paths", [])),
            "axiom_policy": entry.get("axiom_policy"),
        }
        anchors = entry.get("rust_anchors")
        if anchors:
            entries[entry["id"]]["rust_anchors"] = copy.deepcopy(anchors)
    pending = sorted(
        item.get("surface") for item in matrix.get("pending", [])
        if isinstance(item, dict) and isinstance(item.get("surface"), str)
    )
    return {"schema": 1, "entries": entries, "pending": pending}


def ratchet_errors(matrix: dict, baseline: object | None) -> list[str]:
    if not isinstance(baseline, dict) or baseline.get("schema") != 1:
        return [f"{BASELINE}: 基线缺失或 schema 不是 1（读不到不等于没有，按红处理）"]
    base_entries = baseline.get("entries")
    if not isinstance(base_entries, dict) or not base_entries:
        return [f"{BASELINE}: 基线 entries 为空（覆盖不能从零开始）"]
    current = {e["id"]: e for e in matrix.get("entries", []) if isinstance(e, dict) and "id" in e}
    errs: list[str] = []
    for eid, old in base_entries.items():
        if eid not in current:
            errs.append(f"反向棘轮：条目 `{eid}` 被删除")
            continue
        new = current[eid]
        for key in ("spec", "proof", "refinement", "triple", "axiom_policy"):
            if new.get(key) != old.get(key):
                errs.append(f"反向棘轮：条目 `{eid}` 的 {key} 被改动/弱化")
        for key in ("mutants", "source_paths"):
            old_set = set(old.get(key, []))
            new_set = set(new.get(key, []))
            if not old_set <= new_set:
                errs.append(f"反向棘轮：条目 `{eid}` 的 {key} 缺少基线项 {sorted(old_set - new_set)}")
        old_anchors = {
            json.dumps(item, sort_keys=True, ensure_ascii=False)
            for item in old.get("rust_anchors", []) if isinstance(item, dict)
        }
        new_anchors = {
            json.dumps(item, sort_keys=True, ensure_ascii=False)
            for item in new.get("rust_anchors", []) if isinstance(item, dict)
        }
        if not old_anchors <= new_anchors:
            errs.append(
                f"反向棘轮：条目 `{eid}` 的 rust_anchors 缺少基线项 {sorted(old_anchors - new_anchors)}"
            )
    old_pending = set(baseline.get("pending", []))
    new_pending = {
        item.get("surface") for item in matrix.get("pending", [])
        if isinstance(item, dict) and isinstance(item.get("surface"), str)
    }
    extra = sorted(new_pending - old_pending)
    if extra:
        errs.append(f"反向棘轮：pending 新增了未证明缺口 {extra}（覆盖不许倒退）")
    return errs


def render_doc(matrix: dict) -> str:
    lines = [
        "# 引擎语义安全包：证明覆盖矩阵",
        "",
        "> 由 `python3 scripts/lean_engine_matrix.py --write-doc` 从",
        "> `scripts/lean_engine_matrix.json` 生成；CI 用 `--verify` 检查本文件与矩阵一致。",
        "> 覆盖口径：Lean 模型层 refinement + 纯规格隔离 + 规格反向变异 + 公理审计，",
        "> 以及可选 Rust 代码级锚点（Kani 有界证明 / 有界语法穷举差分测试）；",
        "> 改动受保护证明面时仍受 `scripts/proof_touch_guard.py` 的 `[lean]` / `[kani]` 域守卫。",
        "",
        "| 覆盖项 | 引擎路径 | 纯规格 Spec | 证明模块 / refinement | 规格反向变异 | 公理策略 | Rust 代码级锚点 |",
        "|---|---|---|---|---|---|---|",
    ]
    for entry in matrix.get("entries", []):
        sources = "<br>".join(f"`{p}`" for p in entry.get("source_paths", []))
        mutants = "<br>".join(f"`{m}`" for m in entry.get("mutants", []))
        anchors = "<br>".join(
            f"`{a.get('kind', '')}` `{a.get('name', '')}`<br>`{a.get('path', '')}`"
            for a in entry.get("rust_anchors", []) if isinstance(a, dict)
        ) or "—"
        lines.append(
            f"| **{entry.get('component', '')}**<br>`{entry.get('id', '')}` "
            f"| {sources} | `{entry.get('spec', '')}` "
            f"| `{entry.get('proof', '')}`<br>`{entry.get('refinement', '')}` "
            f"| {mutants} | `{entry.get('axiom_policy', '')}` | {anchors} |"
        )
    lines += [
        "",
        "三件套明细（正例 / 反例 / 加固）见 `scripts/lean_engine_matrix.json` 与各证明模块尾部标记；",
        "规格隔离与 `--spec-mutation` 由 `.github/workflows/lean.yml` 运行。",
        "",
        "## 尚未覆盖的引擎面（pending，只减不增）",
        "",
    ]
    pending = matrix.get("pending", [])
    if not pending:
        lines.append("- （无）")
    else:
        for item in pending:
            lines.append(f"- `{item.get('surface', '')}`（`{item.get('source', '')}`）：{item.get('reason', '')}")
    return "\n".join(lines) + "\n"


def doc_errors(root: pathlib.Path, matrix: dict) -> list[str]:
    path = root / DOC
    try:
        actual = path.read_text(encoding="utf-8")
    except OSError as exc:
        return [f"{DOC}: 读不到（{exc}）"]
    want = render_doc(matrix)
    if actual != want:
        return [f"{DOC}: 与矩阵渲染结果不一致，请运行 --write-doc 并提交"]
    return []


def verify(root: pathlib.Path) -> tuple[list[str], dict | None]:
    audit_errs, matrix = audit_matrix(root)
    errs = list(audit_errs)
    if matrix is not None:
        baseline, berr = load_json(root / BASELINE)
        if berr:
            errs.append(berr)
            errs.extend(ratchet_errors(matrix, None))
        else:
            errs.extend(ratchet_errors(matrix, baseline))
        errs.extend(doc_errors(root, matrix))
    return errs, matrix


def write_doc(root: pathlib.Path) -> int:
    errs, matrix = audit_matrix(root)
    if errs or matrix is None:
        for e in errs:
            print(f"FAIL {e}")
        return 1
    path = root / DOC
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(render_doc(matrix), encoding="utf-8")
    print(f"已写入 {DOC}")
    return 0


def update_baseline(root: pathlib.Path) -> int:
    errs, matrix = audit_matrix(root)
    if errs or matrix is None:
        for e in errs:
            print(f"FAIL {e}")
        return 1
    path = root / BASELINE
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(baseline_from_matrix(matrix), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"已更新 {BASELINE}（请在 PR 中显式说明为什么覆盖基线变化）")
    return 0


def _write(path: pathlib.Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _fixture(root: pathlib.Path) -> dict:
    _write(root / "crates/trit-core/src/bulk.rs", "// fixture\n")
    _write(root / "crates/trit-ir/tests/demo_anchor.rs", "#[test]\nfn demo_anchor_test() {}\n")
    _write(root / "crates/trit-ir/kani/proofs.rs", "#[kani::proof]\nfn demo_kani_anchor() {}\n")
    _write(root / "scripts/verify.py", 'KANI_HARNESSES = (("trit-ir", "demo_kani_anchor", ()),)\n')
    spec = "lean/TritFormal/Spec/DemoSpec.lean"
    proof = "lean/TritFormal/DemoRefines.lean"
    _write(root / spec, "import TritFormal.K3\nnamespace DemoSpec\ndef demo : Nat := 1\nend DemoSpec\n")
    _write(root / proof, """import TritFormal.Spec.DemoSpec

namespace DemoRefines
theorem demo_positive : (1 : Nat) = 1 := by rfl
theorem demo_negative : (1 : Nat) ≠ 2 := by decide
theorem demo_hardened : (1 : Nat) + 1 = 2 := by rfl
end DemoRefines

-- @proof-triple positive: demo_positive
-- @proof-triple negative: demo_negative
-- @proof-triple hardened: demo_hardened
""")
    _write(root / SPEC_MANIFEST, f"# fixture\n{spec}\n")
    _write(root / SPEC_MUTANTS, json.dumps({"mutants": [{
        "name": "demo-mutant", "spec": spec, "proof": proof,
        "old": "def demo : Nat := 1", "new": "def demo : Nat := 2", "expect": "reject",
    }]}, ensure_ascii=False, indent=2) + "\n")
    _write(root / CHOICE_FREE, 'TARGETS = {\n    "lean/TritFormal/DemoRefines.lean": STRICT_ALLOWED,\n}\n')
    matrix = {
        "schema": 1,
        "required_source_paths": ["crates/trit-core/src/bulk.rs"],
        "entries": [{
            "id": "demo-entry",
            "component": "demo::surface",
            "source_paths": ["crates/trit-core/src/bulk.rs"],
            "spec": spec,
            "proof": proof,
            "refinement": "demo_hardened",
            "triple": {
                "positive": "demo_positive",
                "negative": "demo_negative",
                "hardened": "demo_hardened",
            },
            "mutants": ["demo-mutant"],
            "axiom_policy": "strict",
            "rust_anchors": [
                {
                    "kind": "test",
                    "path": "crates/trit-ir/tests/demo_anchor.rs",
                    "name": "demo_anchor_test",
                },
                {
                    "kind": "kani",
                    "path": "crates/trit-ir/kani/proofs.rs",
                    "name": "demo_kani_anchor",
                },
            ],
        }],
        "pending": [{"surface": "demo::pending", "source": "crates/trit-core/src/bulk.rs", "reason": "fixture"}],
    }
    _write(root / MATRIX, json.dumps(matrix, ensure_ascii=False, indent=2) + "\n")
    _write(root / BASELINE, json.dumps(baseline_from_matrix(matrix), ensure_ascii=False, indent=2) + "\n")
    _write(root / DOC, render_doc(matrix))
    return matrix


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, cond: bool) -> None:
        total[0] += 1
        if not cond:
            failures.append(name)
            print(f"FAIL {name}")

    def fresh() -> tuple[tempfile.TemporaryDirectory, pathlib.Path, dict]:
        td = tempfile.TemporaryDirectory(prefix="lean-engine-matrix-")
        root = pathlib.Path(td.name)
        matrix = _fixture(root)
        return td, root, matrix

    td, root, matrix = fresh()
    try:
        errs, _ = verify(root)
        check("正例：干净矩阵通过", errs == [])

        # 反证 1：删条目必须被反向棘轮抓住
        m = copy.deepcopy(matrix)
        m["entries"] = []
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = verify(root)
        check("反证：删除条目被棘轮抓住", any("被删除" in e for e in errs))

        # 反证 2：refinement 名改弱/不存在必须红
        m = copy.deepcopy(matrix)
        m["entries"][0]["refinement"] = "not_a_theorem"
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：refinement 不存在被判红", any("找不到 refinement" in e for e in errs))

        # 反证 3：删 proof-triple 标记必须红
        proof = "lean/TritFormal/DemoRefines.lean"
        orig_proof = (root / proof).read_text(encoding="utf-8")
        _write(root / proof, orig_proof.replace("-- @proof-triple hardened: demo_hardened\n", ""))
        errs, _ = audit_matrix(root)
        check("反证：缺少三件套标记被判红", any("缺少 @proof-triple" in e for e in errs))
        _write(root / proof, orig_proof)

        # 反证 4：negative 定理不是否定/反例形状必须红
        bad_proof = orig_proof.replace(
            "theorem demo_negative : (1 : Nat) ≠ 2 := by decide",
            "theorem demo_negative : (1 : Nat) = 1 := by rfl",
        )
        _write(root / proof, bad_proof)
        errs, _ = audit_matrix(root)
        check("反证：negative 命题形状过松被判红", any("否定/反例形状" in e for e in errs))
        _write(root / proof, orig_proof)

        # 反证 5：删除规格反向变异必须红
        muts = json.loads((root / SPEC_MUTANTS).read_text(encoding="utf-8"))
        orig_muts = json.dumps(muts, ensure_ascii=False, indent=2) + "\n"
        _write(root / SPEC_MUTANTS, json.dumps({"mutants": []}, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：删除变异被判红", any("变异 `demo-mutant` 不在" in e for e in errs))
        _write(root / SPEC_MUTANTS, orig_muts)

        # 反证 6：公理策略放宽但 TARGETS 没放开必须红
        m = copy.deepcopy(matrix)
        m["entries"][0]["axiom_policy"] = "classical-choice"
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：公理策略与 TARGETS 不一致被判红", any("Classical.choice" in e for e in errs))
        _write(root / MATRIX, json.dumps(matrix, ensure_ascii=False))

        # 反证 7：pending 新增缺口必须被棘轮抓住
        m = copy.deepcopy(matrix)
        m["pending"].append({"surface": "demo::new-gap", "source": "crates/trit-core/src/bulk.rs", "reason": "x"})
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = verify(root)
        check("反证：pending 增长被棘轮抓住", any("pending 新增" in e for e in errs))
        _write(root / MATRIX, json.dumps(matrix, ensure_ascii=False))

        # 反证 8：文档漂移必须红
        _write(root / DOC, "tampered\n")
        errs, _ = verify(root)
        check("反证：文档与矩阵漂移被判红", any("与矩阵渲染结果不一致" in e for e in errs))
        _write(root / DOC, render_doc(matrix))

        # 反证 9：源路径不存在必须红
        m = copy.deepcopy(matrix)
        m["entries"][0]["source_paths"] = ["crates/missing.rs"]
        m["required_source_paths"] = []
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：source_path 不存在被判红", any("source_path 不存在" in e for e in errs))
        _write(root / MATRIX, json.dumps(matrix, ensure_ascii=False))

        # 反证 10：manifest 里的规格没被矩阵覆盖必须红
        extra_spec = "lean/TritFormal/Spec/ExtraSpec.lean"
        _write(root / extra_spec, "def extra : Nat := 2\n")
        _write(root / SPEC_MANIFEST, f"{matrix['entries'][0]['spec']}\n{extra_spec}\n")
        errs, _ = audit_matrix(root)
        check("反证：未覆盖规格被判红", any("未被任何矩阵条目覆盖" in e for e in errs))
        _write(root / SPEC_MANIFEST, f"{matrix['entries'][0]['spec']}\n")

        # 反证 11：baseline 缺失按红处理
        (root / BASELINE).unlink()
        errs, _ = verify(root)
        check("反证：基线缺失被判红", any("基线缺失" in e for e in errs))
        _write(root / BASELINE, json.dumps(baseline_from_matrix(matrix), ensure_ascii=False, indent=2) + "\n")

        # 反证 12：rust_anchor 符号不存在必须红
        m = copy.deepcopy(matrix)
        m["entries"][0]["rust_anchors"][0]["name"] = "missing_test"
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：rust_anchor 符号不存在被判红", any("rust_anchor test 符号" in e for e in errs))

        # 反证 13：rust_anchor 路径不存在必须红
        m = copy.deepcopy(matrix)
        m["entries"][0]["rust_anchors"][0]["path"] = "crates/trit-ir/tests/missing.rs"
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = audit_matrix(root)
        check("反证：rust_anchor 文件不存在被判红", any("rust_anchor 不存在" in e for e in errs))

        # 反证 14：Kani 锚点未登记 verify.py 必须红
        verify_file = root / "scripts/verify.py"
        orig_verify = verify_file.read_text(encoding="utf-8")
        _write(verify_file, "KANI_HARNESSES = ()\n")
        errs, _ = audit_matrix(root)
        check("反证：Kani 锚点未接入 verify.py 被判红", any("未登记到 scripts/verify.py" in e for e in errs))
        _write(verify_file, orig_verify)

        # 反证 15：rust_anchors 被删除必须被棘轮抓住
        m = copy.deepcopy(matrix)
        del m["entries"][0]["rust_anchors"]
        _write(root / MATRIX, json.dumps(m, ensure_ascii=False))
        errs, _ = verify(root)
        check("反证：rust_anchors 缺失被棘轮抓住", any("rust_anchors 缺少基线项" in e for e in errs))
        _write(root / MATRIX, json.dumps(matrix, ensure_ascii=False))

        # 正例 2：从矩阵渲染文档包含条目、pending 与 Rust 锚点
        doc = render_doc(matrix)
        check(
            "正例：文档包含覆盖项、pending 与 Rust 锚点",
            "demo::surface" in doc and "demo::pending" in doc and "demo_anchor_test" in doc,
        )
        errs, _ = verify(root)
        check("正例：恢复后重新全绿", errs == [])
    finally:
        td.cleanup()

    print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
    return 1 if failures else 0


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description="引擎语义安全包证明覆盖矩阵与棘轮门禁")
    ap.add_argument("--verify", action="store_true", help="校验矩阵 + 棘轮 + 文档同步")
    ap.add_argument("--write-doc", action="store_true", help="由矩阵重写 ENGINE-PROOF-MATRIX.md")
    ap.add_argument("--update-baseline", action="store_true", help="显式更新反向棘轮基线")
    ap.add_argument("--self-test", action="store_true", help="内建正反例自测")
    args = ap.parse_args(argv)
    if args.self_test:
        return self_test()
    if args.write_doc:
        return write_doc(ROOT)
    if args.update_baseline:
        return update_baseline(ROOT)
    if args.verify:
        errs, matrix = verify(ROOT)
        if errs:
            for e in errs:
                print(f"FAIL {e}")
            print(f"\n引擎证明覆盖矩阵门禁红：{len(errs)} 条违规")
            return 1
        assert matrix is not None
        print(
            f"引擎证明覆盖矩阵通过：{len(matrix.get('entries', []))} 个覆盖项，"
            f"{len(matrix.get('pending', []))} 个 pending；棘轮与文档同步"
        )
        return 0
    ap.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))