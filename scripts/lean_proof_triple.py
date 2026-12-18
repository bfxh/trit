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

用法：
  python3 scripts/lean_proof_triple.py              # 扫描工作区（新文件 + 历史新增定理）
  python3 scripts/lean_proof_triple.py --base FETCH_HEAD  # PR/对比基线模式
  python3 scripts/lean_proof_triple.py --self-test
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
BASELINE = pathlib.Path("scripts") / "lean_proof_triple_baseline.json"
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
NON_PROOF_PREFIXES = ("lean/scripts/",)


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

    failed = [name for name, ok in checks if not ok]
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    if failed:
        for name in failed:
            print(f"  FAIL {name}")
        return 1
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Lean 证明三件套强制门")
    ap.add_argument("--base", help="对比基线（如 FETCH_HEAD），检查历史文件新增定理")
    ap.add_argument("--self-test", action="store_true", help="跑内建正反例自测")
    args = ap.parse_args(argv)
    if args.self_test:
        return self_test()
    violations, passed, exempt = audit(ROOT, args.base)
    if violations:
        for item in violations:
            print(f"FAIL {item}")
        print(
            f"\n证明三件套门禁红：{len(violations)} 条违规（通过 {passed}，历史豁免 {exempt}）"
        )
        return 1
    print(f"证明三件套通过：新增/续期模块 {passed} 个，历史豁免 {exempt} 个")
    return 0


if __name__ == "__main__":
    sys.exit(main())
