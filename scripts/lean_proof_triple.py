#!/usr/bin/env python3
"""Lean 证明三件套强制门：正向 + 反例 + 加固后，缺一即红。

规则（2026-12-17 起强制）：
  每一个新的证明模块（`lean/**/*.lean`，生成物除外）必须同时给出三个**不同**的
  `theorem`/`lemma`，并在文件内用标记登记：

      -- @proof-triple positive: <theorem>
      -- @proof-triple negative: <theorem>
      -- @proof-triple hardened: <theorem>

  - positive：现有实现/前置条件下「没有问题」的正向安全/正确性定理；
  - negative：反向证明「去掉该前提/不加防护时确实有问题」，命题必须带
    `¬` / `∃` / `False` / `≠` 的反例或否定形状；
  - hardened：加上条件、guard 或修复之后「没有问题」的独立定理。

  `positive`、`negative`、`hardened` 三个名字必须两两不同，且都是同一文件内真实
  声明的 `theorem`/`lemma`（`lean_axioms.py` 继续保证无 sorry/admit/axiom）。

豁免与续期：
  - `scripts/lean_proof_triple_baseline.json` 已清空（历史 192 条已全部补齐三件套）；
    基线只许变短，新文件不得登记进基线绕过门禁；
  - 非证明模块（构建配置 `lean/lakefile.lean`、转储入口 `CompileDump.lean` /
    `GaugeDump.lean`、导入伞 `TritFormal.lean`、向量生成脚本 `lean/scripts/**`）
    由 `NON_PROOF_FILES` / `NON_PROOF_PREFIXES` 明确排除，不冒充证明文件；
  - `*Source.lean` 与文件头含「自动生成 / **生成物」的数据文件自动跳过。

规格隔离与反向变异（Rattle 启发加固）：
  - `lean/TritFormal/Spec/**/*.lean` 是纯规格文件：只许定义/结构/归纳类型/import，
    禁止 theorem / lemma / example / axiom / opaque / partial / unsafe / `by` / `#` 命令；
    清单 `.github/lean-spec-files.txt` 必须覆盖 Spec 目录所有文件，且每个规格必须被
    非伞文件（不含 `TritFormal.lean`）的真实证明模块 import；
  - `--spec-audit` 单独跑规格隔离门；默认运行会在三件套之外一并跑它；
  - `--spec-mutation` 用 `scripts/lean_spec_mutants.json` 把规格/证明组合成临时模块，
    先编译未变异控制组，再逐个编译变异体，要求 `expect="reject"` 的确实被 Lean 拒绝，
    防止规格改松或证明写死却没人发现。

用法：
  python3 scripts/lean_proof_triple.py              # 扫描工作区（三件套 + 规格隔离）
  python3 scripts/lean_proof_triple.py --base FETCH_HEAD  # PR/对比基线模式
  python3 scripts/lean_proof_triple.py --spec-audit  # 只跑规格隔离/导入/变异清单校验
  python3 scripts/lean_proof_triple.py --spec-mutation # 调 lake env lean 跑规格反向变异
  python3 scripts/lean_proof_triple.py --self-test
"""

from __future__ import annotations

import argparse
import copy
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
BASELINE = pathlib.Path("scripts") / "lean_proof_triple_baseline.json"
SPEC_MANIFEST = pathlib.Path(".github") / "lean-spec-files.txt"
SPEC_MUTANTS = pathlib.Path("scripts") / "lean_spec_mutants.json"
SPEC_PREFIX = "lean/TritFormal/Spec/"
KINDS = ("positive", "negative", "hardened")
MARKER = re.compile(
    r"^\s*--\s*@proof-triple\s+(positive|negative|hardened)\s*:\s*"
    r"([A-Za-z_][A-Za-z0-9_'.]*)\s*$"
)
DECL = re.compile(
    r"^[ \t]*(?:@\[[^\]]*\][ \t]*)*"
    r"(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:theorem|lemma)[ \t]+([A-Za-z_][A-Za-z0-9_']*)",
    re.M,
)
ADDED_DECL = re.compile(
    r"^\+[ \t]*(?:@\[[^\]]*\][ \t]*)*"
    r"(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:theorem|lemma)[ \t]+([A-Za-z_][A-Za-z0-9_']*)",
    re.M,
)
GENERATED_NAMES = {
    "GeneratedTables.lean",
    "WSPAuditVectors.lean",
    "WSPSkipVectors.lean",
    "WSPVectorsGen.lean",
    "WspVectors.lean",
    "WSPCanonicalTraceData.lean",
}
NEGATIVE_SHAPES = ("¬", "∃", "False", "≠")
NON_PROOF_FILES = {
    "lean/CompileDump.lean",
    "lean/GaugeDump.lean",
    "lean/TritFormal.lean",
    "lean/lakefile.lean",
}
NON_PROOF_PREFIXES = ("lean/scripts/", SPEC_PREFIX)
SPEC_FORBIDDEN_DECL = re.compile(
    r"(?m)^[ \t]*(?:@\[[^\]]*\][ \t]*)*"
    r"(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:theorem|lemma|example|axiom|opaque|partial|unsafe|instance|macro|syntax|"
    r"elab|attribute|notation|infix|prefix|postfix|initialize)\b"
)
SPEC_FORBIDDEN_TERM = re.compile(r"\b(?:sorry|admit|axiom|native_decide|unsafe|partial|by)\b")
SPEC_HAS_DECL = re.compile(
    r"(?m)^[ \t]*(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:def|abbrev|structure|inductive|class)[ \t]+[A-Za-z_]"
)


def strip_comments(text: str) -> str:
    """把 Lean 注释与字符串字面量换成空格（保留换行与行号）。"""
    out: list[str] = []
    i = 0
    n = len(text)
    depth = 0
    in_line = False
    in_str = False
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


def is_generated(rel: str, text: str) -> bool:
    name = pathlib.Path(rel).name
    if name.endswith("Source.lean") or name in GENERATED_NAMES:
        return True
    head = text[:2000]
    return "自动生成" in head or "**生成物" in head


def parse_markers(text: str) -> dict[str, list[str]]:
    found: dict[str, list[str]] = {k: [] for k in KINDS}
    for line in text.splitlines():
        m = MARKER.match(line)
        if m:
            found[m.group(1)].append(m.group(2))
    return found


def parse_declarations(text: str) -> dict[str, tuple[int, str]]:
    """返回 theorem/lemma 名字 -> (行号, 到 := / where 前的命题文本)。"""
    code = strip_comments(text)
    matches = list(DECL.finditer(code))
    out: dict[str, tuple[int, str]] = {}
    for i, m in enumerate(matches):
        start = m.start()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(code)
        chunk = code[start:end]
        cut = len(chunk)
        for sep in (":=", " where", "\nwhere"):
            pos = chunk.find(sep)
            if pos != -1 and pos < cut:
                cut = pos
        line = code.count("\n", 0, start) + 1
        out[m.group(1)] = (line, chunk[:cut])
    return out


def audit_text(text: str, rel: str = "<memory>") -> list[str]:
    """判一份 Lean 文本是否满足三件套；返回错误列表（空 = 通过）。"""
    errors: list[str] = []
    markers = parse_markers(text)
    missing = [k for k in KINDS if not markers[k]]
    if missing:
        errors.append(
            f"{rel}: 缺证明三件套标记 {missing}（需 positive / negative / hardened 各一条）"
        )
        return errors
    decls = parse_declarations(text)
    sets = {k: set(markers[k]) for k in KINDS}
    for kind in KINDS:
        for name in sorted(sets[kind]):
            if name not in decls:
                errors.append(f"{rel}: @proof-triple {kind} 指向不存在的定理 `{name}`")
    for a in range(len(KINDS)):
        for b in range(a + 1, len(KINDS)):
            both = sets[KINDS[a]] & sets[KINDS[b]]
            if both:
                errors.append(
                    f"{rel}: {KINDS[a]} 与 {KINDS[b]} 不能复用同一定理 {sorted(both)}"
                )
    for name in sorted(sets["negative"]):
        if name in decls:
            line, stmt = decls[name]
            if not any(shape in stmt for shape in NEGATIVE_SHAPES):
                errors.append(
                    f"{rel}:{line}: negative 定理 `{name}` 必须是反例/否定命题"
                    "（命题中出现 ¬ / ∃ / False / ≠）"
                )
    return errors


def candidate_files(root: pathlib.Path) -> list[str]:
    lean = root / "lean"
    if not lean.is_dir():
        return []
    out: list[str] = []
    for path in sorted(lean.rglob("*.lean")):
        rel = path.relative_to(root).as_posix()
        if rel in NON_PROOF_FILES or rel.startswith(NON_PROOF_PREFIXES):
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        if is_generated(rel, text):
            continue
        out.append(rel)
    return out


def load_baseline(root: pathlib.Path) -> tuple[set[str], str]:
    path = root / BASELINE
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        return set(), f"{BASELINE.as_posix()}: 基线读不到/损坏（{exc}）"
    files = payload.get("files") if isinstance(payload, dict) else payload
    if not isinstance(files, list) or not all(isinstance(x, str) for x in files):
        return set(), f"{BASELINE.as_posix()}: `files` 必须是字符串数组"
    return set(files), ""


def legacy_files_with_added_theorems(
    root: pathlib.Path, base: str, legacy: set[str]
) -> tuple[set[str], str]:
    try:
        changed = subprocess.run(
            ["git", "-C", str(root), "diff", "--name-only", base, "--", "lean"],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.splitlines()
    except (OSError, subprocess.CalledProcessError) as exc:
        return set(), f"无法与基线 {base} 做 git diff（{exc}）"
    hit: set[str] = set()
    for rel in changed:
        rel = rel.replace("\\", "/")
        if rel not in legacy or not rel.endswith(".lean"):
            continue
        try:
            diff = subprocess.run(
                ["git", "-C", str(root), "diff", "--unified=0", base, "--", rel],
                check=True,
                capture_output=True,
                text=True,
            ).stdout
        except (OSError, subprocess.CalledProcessError) as exc:
            return set(), f"无法读取 {rel} 的 diff（{exc}）"
        if ADDED_DECL.search(diff):
            hit.add(rel)
    return hit, ""


def audit(
    root: pathlib.Path,
    base: str | None = None,
    *,
    baseline: set[str] | None = None,
) -> tuple[list[str], int, int]:
    """返回 (违规清单, 满足三件套文件数, 基线豁免文件数)。"""
    if baseline is None:
        baseline, err = load_baseline(root)
        if err:
            return [err], 0, 0
    files = candidate_files(root)
    require: set[str] = set()
    for rel in files:
        if rel not in baseline:
            require.add(rel)
    if base:
        hit, err = legacy_files_with_added_theorems(root, base, baseline)
        if err:
            return [err], 0, 0
        require |= hit
    violations: list[str] = []
    passed = 0
    exempt = 0
    for rel in files:
        if rel not in require:
            exempt += 1
            continue
        text = (root / rel).read_text(encoding="utf-8", errors="replace")
        errs = audit_text(text, rel)
        if errs:
            violations.extend(errs)
        else:
            passed += 1
    return violations, passed, exempt


def audit_spec_text(text: str, rel: str = "<memory>") -> list[str]:
    """规格文件只能是纯定义：禁止证明/公理/部分函数/tactic/命令。"""
    code = strip_comments(text)
    errors: list[str] = []
    for m in SPEC_FORBIDDEN_DECL.finditer(code):
        line = code.count("\n", 0, m.start()) + 1
        errors.append(f"{rel}:{line}: 规格文件禁止出现 `{m.group(0).strip()}`")
    for m in SPEC_FORBIDDEN_TERM.finditer(code):
        line = code.count("\n", 0, m.start()) + 1
        errors.append(f"{rel}:{line}: 规格文件出现禁用词 `{m.group(0)}`")
    for m in re.finditer(r"(?m)^[ \t]*#", code):
        line = code.count("\n", 0, m.start()) + 1
        errors.append(f"{rel}:{line}: 规格文件禁止 `#` 命令")
    if not SPEC_HAS_DECL.search(code):
        errors.append(f"{rel}: 规格文件至少需要一个 def/abbrev/structure/inductive/class")
    return sorted(set(errors))


def load_spec_manifest(root: pathlib.Path) -> tuple[list[str], str]:
    path = root / SPEC_MANIFEST
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError as exc:
        return [], f"{SPEC_MANIFEST.as_posix()}: 读不到规格清单（{exc}）"
    entries: list[str] = []
    for line in lines:
        item = line.split("#", 1)[0].strip()
        if item:
            entries.append(item.replace("\\", "/"))
    if not entries:
        return [], f"{SPEC_MANIFEST.as_posix()}: 规格清单为空"
    return entries, ""


def _spec_module(rel: str) -> str:
    return rel.removeprefix("lean/").removesuffix(".lean").replace("/", ".")


def combined_source(root: pathlib.Path, spec_rel: str | None, proof_rel: str) -> str:
    """把规格与证明合并成自包含临时模块，并内联间接 import 规格的本地依赖。"""
    imp = lambda text: re.findall(r"(?m)^[ \t]*import[ \t]+(\S+)[ \t]*$", text)
    strip = lambda text: re.sub(r"(?m)^[ \t]*import[ \t]+\S+[ \t]*$\n?", "", text)
    spec_module = _spec_module(spec_rel) if spec_rel else None
    proof_text = (root / proof_rel).read_text(encoding="utf-8")
    spec_text = (root / spec_rel).read_text(encoding="utf-8") if spec_rel else ""
    imports: list[str] = []; inlined: list[str] = []; done: set[str] = set()
    path_of = lambda mod: root / "lean" / (mod.replace(".", "/") + ".lean")
    def depends(mod: str, seen: set[str]) -> bool:
        if mod == spec_module or mod in seen: return mod == spec_module
        seen.add(mod)
        return path_of(mod).is_file() and any(depends(c, seen) for c in imp(path_of(mod).read_text(encoding="utf-8")))
    def collect(mod: str) -> None:
        if mod == spec_module: return
        if spec_module and mod not in done and depends(mod, set()):
            done.add(mod); text = path_of(mod).read_text(encoding="utf-8"); [collect(c) for c in imp(text)]; inlined.append(strip(text))
        elif mod not in imports: imports.append(mod)
    for item in imp(spec_text) + imp(proof_text): collect(item)
    return ("\n".join(f"import {item}" for item in imports) + "\n\n" if imports else "") + "\n\n".join(part.strip() for part in [strip(spec_text), *inlined, strip(proof_text)] if part.strip()) + "\n"


def load_spec_mutants(root: pathlib.Path) -> tuple[list[dict], str]:
    path = root / SPEC_MUTANTS
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        return [], f"{SPEC_MUTANTS.as_posix()}: 读不到/损坏（{exc}）"
    items = raw.get("mutants") if isinstance(raw, dict) else raw
    if not isinstance(items, list) or not items:
        return [], f"{SPEC_MUTANTS.as_posix()}: `mutants` 必须是非空数组"
    out: list[dict] = []
    for idx, item in enumerate(items):
        if not isinstance(item, dict):
            return [], f"{SPEC_MUTANTS.as_posix()}[{idx}]: 必须是对象"
        for key in ("name", "proof", "old", "new", "expect"):
            if not isinstance(item.get(key), str) or not item[key]:
                return [], f"{SPEC_MUTANTS.as_posix()}[{idx}]: `{key}` 必须是非空字符串"
        if item["expect"] not in ("accept", "reject"):
            return [], f"{SPEC_MUTANTS.as_posix()}[{idx}]: expect 只能是 accept/reject"
        out.append(item)
    return out, ""


def audit_specs(root: pathlib.Path) -> tuple[list[str], int]:
    """规格隔离门：清单完备、纯定义、被真实证明 import、变异清单可替换。"""
    entries, err = load_spec_manifest(root)
    if err:
        return [err], 0
    violations: list[str] = []
    seen: set[str] = set()
    spec_dir = root / "lean" / "TritFormal" / "Spec"
    actual = sorted(
        p.relative_to(root).as_posix() for p in spec_dir.rglob("*.lean")
    ) if spec_dir.is_dir() else []
    for rel in entries:
        if rel in seen:
            violations.append(f"{SPEC_MANIFEST.as_posix()}: 重复条目 `{rel}`")
        seen.add(rel)
        if not rel.startswith(SPEC_PREFIX) or not rel.endswith(".lean"):
            violations.append(f"{SPEC_MANIFEST.as_posix()}: `{rel}` 必须位于 {SPEC_PREFIX} 且是 .lean")
            continue
        path = root / rel
        if not path.is_file():
            violations.append(f"{rel}: 规格清单指向不存在的文件")
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        violations.extend(audit_spec_text(text, rel))
    for rel in actual:
        if rel not in seen:
            violations.append(f"{rel}: 未登记到 {SPEC_MANIFEST.as_posix()}")
    lean_root = root / "lean"
    proof_imports: dict[str, list[str]] = {}
    if lean_root.is_dir():
        for path in sorted(lean_root.rglob("*.lean")):
            rel = path.relative_to(root).as_posix()
            if rel.startswith(SPEC_PREFIX) or rel == "lean/TritFormal.lean":
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
            for mod in re.findall(r"(?m)^[ \t]*import[ \t]+(\S+)[ \t]*$", text):
                proof_imports.setdefault(mod, []).append(rel)
    for rel in entries:
        if not (root / rel).is_file():
            continue
        mod = _spec_module(rel)
        if not proof_imports.get(mod):
            violations.append(f"{rel}: 没有非伞证明模块 import {mod}")
    mutants, merr = load_spec_mutants(root)
    if merr:
        violations.append(merr)
    else:
        for item in mutants:
            spec_rel = item.get("spec")
            if spec_rel is not None and spec_rel not in entries:
                violations.append(f"{SPEC_MUTANTS.as_posix()}: `{item['name']}` 的 spec 未登记")
                continue
            proof_rel = item["proof"]
            if not (root / proof_rel).is_file() or not proof_rel.endswith(".lean"):
                violations.append(f"{SPEC_MUTANTS.as_posix()}: `{item['name']}` 的 proof 不存在")
                continue
            base = combined_source(root, spec_rel, proof_rel)
            count = base.count(item["old"])
            if count != 1:
                violations.append(
                    f"{SPEC_MUTANTS.as_posix()}: `{item['name']}` 的 old 在合并文本中出现 {count} 次（需恰好 1 次）"
                )
        spec_rejects = {item.get("spec") for item in mutants if item["expect"] == "reject"}
        for rel in entries:
            if rel not in spec_rejects:
                violations.append(f"{rel}: 至少需要一条 expect=reject 的规格变异")
    return violations, len(entries)


def run_spec_mutation_check(root: pathlib.Path) -> tuple[list[str], int, int]:
    """用真实 Lean 编译控制组与变异体，返回 (错误, 通过数, 总数)。"""
    sv, _ = audit_specs(root)
    if sv:
        return sv, 0, 0
    mutants, merr = load_spec_mutants(root)
    if merr:
        return [merr], 0, 0
    lake = shutil.which("lake") or str(pathlib.Path.home() / ".elan" / "bin" / "lake")
    if not pathlib.Path(lake).exists():
        return ["找不到 lake 可执行文件，无法跑规格反向变异"], 0, 0
    lean_dir = root / "lean"
    errors: list[str] = []
    passed = 0
    total = 0
    with tempfile.TemporaryDirectory(prefix="lean-spec-mut-") as td:
        tmp = pathlib.Path(td)
        cache: dict[tuple[str | None, str], str] = {}

        def compile_text(text: str, name: str) -> tuple[bool, str]:
            path = tmp / f"{name}.lean"
            path.write_text(text, encoding="utf-8")
            try:
                proc = subprocess.run(
                    [lake, "env", "lean", str(path)],
                    cwd=lean_dir, capture_output=True, text=True, timeout=180,
                )
            except (OSError, subprocess.TimeoutExpired) as exc:
                return False, f"调用 Lean 失败：{exc}"
            out = (proc.stdout + proc.stderr).strip()
            return proc.returncode == 0, out

        for item in mutants:
            spec_rel = item.get("spec")
            proof_rel = item["proof"]
            key = (spec_rel, proof_rel)
            if key not in cache:
                base = combined_source(root, spec_rel, proof_rel)
                ok, out = compile_text(base, f"Control_{len(cache)}")
                total += 1
                if ok:
                    passed += 1
                    cache[key] = base
                else:
                    errors.append(
                        f"控制组 {item['name']} 编译失败（规格与证明组合本身不成立）：{out[-1600:]}"
                    )
                    continue
            base = cache[key]
            mutated = base.replace(item["old"], item["new"], 1)
            total += 1
            ok, out = compile_text(mutated, f"Mutant_{total}")
            if item["expect"] == "reject":
                if not ok and "error:" in out:
                    passed += 1
                else:
                    errors.append(
                        f"变异 `{item['name']}` 期望被 Lean 拒绝，实际"
                        f"{'通过' if ok else '失败但无 error:'}：{out[-1200:]}"
                    )
            else:
                if ok:
                    passed += 1
                else:
                    errors.append(f"变异 `{item['name']}` 期望通过编译，实际失败：{out[-1200:]}")
    return errors, passed, total


def _write(path: pathlib.Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(name: str, ok: bool) -> None:
        checks.append((name, bool(ok)))

    good = """
theorem item_safety : 0 < 1 := by decide
theorem item_counterexample : ¬ (1 < 0) := by decide
theorem item_safety_hardened : 0 ≤ 1 := by decide
-- @proof-triple positive: item_safety
-- @proof-triple negative: item_counterexample
-- @proof-triple hardened: item_safety_hardened
"""
    check("正例：三件套齐全", audit_text(good, "good.lean") == [])

    missing = good.replace("-- @proof-triple hardened: item_safety_hardened\n", "")
    errs = audit_text(missing, "missing.lean")
    check("反证：缺 hardened 必红", any("hardened" in e for e in errs))

    not_neg = """
theorem a : 0 < 1 := by decide
theorem b : 1 = 1 := by decide
theorem c : 0 ≤ 1 := by decide
-- @proof-triple positive: a
-- @proof-triple negative: b
-- @proof-triple hardened: c
"""
    errs = audit_text(not_neg, "notneg.lean")
    check("反证：negative 不是反例形状必红", any("negative" in e for e in errs))

    aliased = """
theorem a : 0 < 1 := by decide
theorem b : ¬ (1 < 0) := by decide
-- @proof-triple positive: a
-- @proof-triple negative: b
-- @proof-triple hardened: a
"""
    errs = audit_text(aliased, "aliased.lean")
    check("反证：复用同一定理必红", any("不能复用" in e for e in errs))

    unknown = good.replace("item_safety_hardened\n", "no_such_theorem\n", 1)
    errs = audit_text(unknown, "unknown.lean")
    check("反证：指向不存在定理必红", any("不存在" in e for e in errs))

    check(
        "生成物跳过",
        is_generated("lean/TritFormal/FooSource.lean", "theorem x : True := trivial"),
    )

    with tempfile.TemporaryDirectory() as td:
        root = pathlib.Path(td)
        _write(root / "lean/TritFormal/Old.lean", "theorem old : 0 < 1 := by decide\n")
        _write(root / "lean/TritFormal/New.lean", "theorem new : 0 < 1 := by decide\n")
        _write(root / BASELINE, json.dumps({"files": ["lean/TritFormal/Old.lean"]}))
        errs, passed, exempt = audit(root, baseline=None)
        check(
            "基线豁免旧文件、新文件缺三件套必红",
            len(errs) >= 1
            and passed == 0
            and exempt == 1
            and any("New.lean" in e for e in errs),
        )
        _write(root / "lean/TritFormal/New.lean", good)
        errs, passed, exempt = audit(root)
        check("新文件补齐三件套即绿", errs == [] and passed == 1 and exempt == 1)

    spec_good = """
import TritFormal.WSP

namespace Spec
/-- pure spec -/
def Size : Nat := 3
structure Contract where
  ok : Bool
end Spec
"""
    check("规格正例：纯定义放行", audit_spec_text(spec_good, "Spec.lean") == [])
    spec_bad = spec_good.replace("def Size : Nat := 3", "theorem Size : 3 = 3 := by decide")
    check("规格反证：混入 theorem 必红", any("theorem" in e for e in audit_spec_text(spec_bad, "Spec.lean")))
    spec_by = spec_good.replace("def Size : Nat := 3", "def Size : Nat := by decide")
    check("规格反证：混入 by 必红", any("by" in e for e in audit_spec_text(spec_by, "Spec.lean")))
    spec_empty = "import TritFormal.WSP\nnamespace Spec\nend Spec\n"
    check("规格反证：空规格必红", any("至少需要" in e for e in audit_spec_text(spec_empty, "Spec.lean")))

    with tempfile.TemporaryDirectory() as td:
        root = pathlib.Path(td)
        spec_rel = "lean/TritFormal/Spec/Demo.lean"
        proof_rel = "lean/TritFormal/DemoProof.lean"
        _write(root / spec_rel, "import X\nnamespace Spec\ndef ok : Bool := true\n")
        _write(root / proof_rel, "import X\nimport TritFormal.Spec.Demo\ntheorem t : True := trivial\n")
        _write(root / "lean/TritFormal.lean", "import TritFormal.Spec.Demo\n")
        _write(root / SPEC_MANIFEST, spec_rel + "\n")
        _write(root / SPEC_MUTANTS, json.dumps([
            {"name": "spec-tamper", "spec": spec_rel, "proof": proof_rel,
             "old": "def ok : Bool := true", "new": "def ok : Bool := false",
             "expect": "reject"}
        ]))
        errs, count = audit_specs(root)
        check("规格隔离：真实证明 import + reject 变异即绿", errs == [] and count == 1)
        combined = combined_source(root, spec_rel, proof_rel)
        check(
            "合并文本去掉原规格 import 且保留依赖",
            "import TritFormal.Spec.Demo" not in combined
            and "import X" in combined
            and "def ok" in combined and "theorem t" in combined,
        )
        _write(root / SPEC_MUTANTS, json.dumps([
            {"name": "bad-count", "spec": spec_rel, "proof": proof_rel,
             "old": "not-present", "new": "x", "expect": "reject"}
        ]))
        errs, _ = audit_specs(root)
        check("规格变异：old 找不到必红", any("恰好 1 次" in e for e in errs))

    failed = [name for name, ok in checks if not ok]
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    if failed:
        for name in failed:
            print(f"  FAIL {name}")
        return 1
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Lean 证明三件套 + 规格隔离 + 反向变异门")
    ap.add_argument("--base", help="对比基线（如 FETCH_HEAD），检查历史文件新增定理")
    ap.add_argument("--self-test", action="store_true", help="跑内建正反例自测")
    ap.add_argument("--spec-audit", action="store_true", help="只跑规格隔离门")
    ap.add_argument("--spec-mutation", action="store_true", help="跑规格/证明反向变异门")
    args = ap.parse_args(argv)
    if args.self_test:
        return self_test()
    if args.spec_mutation:
        errs, passed, total = run_spec_mutation_check(ROOT)
        if errs:
            for item in errs:
                print(f"FAIL {item}")
            print(f"\n规格反向变异门禁红：{len(errs)} 条失败（通过 {passed}/{total}）")
            return 1
        print(f"规格反向变异通过：控制组 + 变异体 {passed}/{total} 全部符合预期")
        return 0
    spec_errs, spec_count = audit_specs(ROOT)
    if args.spec_audit:
        if spec_errs:
            for item in spec_errs:
                print(f"FAIL {item}")
            print(f"\n规格隔离门禁红：{len(spec_errs)} 条违规")
            return 1
        print(f"规格隔离通过：{spec_count} 个纯规格文件")
        return 0
    violations, passed, exempt = audit(ROOT, args.base)
    if violations:
        for item in violations:
            print(f"FAIL {item}")
        print(
            f"\n证明三件套门禁红：{len(violations)} 条违规（通过 {passed}，历史豁免 {exempt}）"
        )
        return 1
    if spec_errs:
        for item in spec_errs:
            print(f"FAIL {item}")
        print(f"\n规格隔离门禁红：{len(spec_errs)} 条违规")
        return 1
    print(
        f"证明三件套通过：新增/续期模块 {passed} 个，历史豁免 {exempt} 个；"
        f"规格隔离 {spec_count} 个"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
