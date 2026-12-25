#!/usr/bin/env python3
"""三值公开面盘点 + “第三态塌缩”变异清单门。

用法：
  python scripts/ternary_bias_audit.py              # 审核（CI 跑这个）
  python scripts/ternary_bias_audit.py --inventory  # 按 crate 列出公开三值签名
  python scripts/ternary_bias_audit.py --self-test  # 夹具自测

口径（代理尺，不是类型检查）：
- 扫 `crates/*/src/**/*.rs`，跳过 `tests/` 目录与 `*_test.rs`；只看行首 `pub`
  声明（含公开字段与 `pub use`），多行签名拼到 `{` / `;` 为止。
- 只要签名里出现三值标记（`Ternary` / `TriVec` / `B4` / `Trit` 等），该 crate
  就必须在 `scripts/ternary_bias_ledger.json` 里登记 domain 与归属依据。
- 固定塌缩变异按名字引用 `scripts/mutants/*.json` 的条目，并复核锚点仍唯一；
  真正的“测试能不能杀死变异”由 `scripts/mutation_check.py` 执行。
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from mutation_check_registry import load_mutants, preflight  # noqa: E402

LEDGER = pathlib.Path("scripts/ternary_bias_ledger.json")
MUTANT_DIR = pathlib.Path("scripts/mutants")

MARKER = re.compile(
    r"\b(?:Ternary\w*|TriVec|TriBit|TriValue|TriState|Tri[A-Z]\w*|B4|"
    r"Belnap\w*|K3|Ł3|F3|Balanced\w*|Trit\w*)\b"
)
PUBLIC_START = re.compile(r"^\s*pub\s+(?!\()")
PUBLIC_KINDS = (
    "fn", "struct", "enum", "type", "const", "trait", "use", "mod", "static",
)

DOMAINS = {"logic", "weights", "balanced", "fast-path", "mixed", "test"}
REQUIRED_CATEGORIES = {
    "unknown-as-false",
    "unknown-as-true",
    "unknown-as-bool",
    "not-X",
    "ignore-unknown-plane",
    "b4-N-as-F",
    "unverified-as-pass",
    "f3-digit-2",
}


def public_items(text: str) -> list[tuple[int, str]]:
    """返回 (起始行号, 声明确实文本)；只收 `pub` 且非 `pub(...)` 的声明。"""
    lines = text.splitlines()
    items: list[tuple[int, str]] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("*"):
            i += 1
            continue
        if not PUBLIC_START.match(line):
            i += 1
            continue
        if not re.match(rf"^\s*pub\s+(?:(?:const|async|unsafe)\s+)*(?:{'|'.join(PUBLIC_KINDS)})\b", line):
            # 公开字段：pub name: Type,
            if not re.match(r"^\s*pub\s+[A-Za-z_][A-Za-z0-9_]*\s*:", line):
                i += 1
                continue
        start = i
        chunk = stripped
        # 字段与单行项直接收一行；多行签名拼到 `{` 或 `;`，最多 12 行。
        field_line = ":" in stripped and not re.search(r"\b(?:fn|struct|enum|type|trait|use|const|mod|static)\b", stripped)
        while (not field_line and "{" not in chunk and ";" not in chunk
               and i + 1 < len(lines) and i - start < 12):
            nxt = lines[i + 1].strip()
            if not nxt or nxt.startswith(("//", "#[", "pub ", "}", ")")):
                break
            chunk += " " + nxt
            i += 1
        if MARKER.search(chunk):
            items.append((start + 1, " ".join(chunk.split())[:120]))
        i += 1
    return items


def scan_surfaces(root: pathlib.Path) -> dict[str, list[tuple[str, int, str]]]:
    """按 crate 收集公开三值声明（按文件路径排序，输出稳定）。"""
    found: dict[str, list[tuple[str, int, str]]] = {}
    crates = root / "crates"
    if not crates.is_dir():
        return found
    for path in sorted(crates.glob("*/src/**/*.rs")):
        rel_parts = path.relative_to(root).parts
        if "tests" in rel_parts or path.name.endswith("_test.rs"):
            continue
        crate = rel_parts[1]
        text = path.read_text(encoding="utf-8", errors="replace")
        for lineno, sig in public_items(text):
            found.setdefault(crate, []).append((path.relative_to(root).as_posix(), lineno, sig))
    return found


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
    return data, problems


def audit(root: pathlib.Path, *, check_anchors: bool = True) -> list[str]:
    data, problems = read_ledger(root)
    if data is None:
        return problems

    scanned = scan_surfaces(root)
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
    """夹具自测：覆盖扫描口径、缺登记、过期台账、坏 domain、漏分类、锚点漂移。"""
    checks: list[tuple[str, bool]] = []

    def check(label: str, got: bool, want: bool = True) -> None:
        checks.append((label, got == want))

    sample = """\
// pub fn ignored_comment(x: Ternary) -> bool { true }
pub fn visible(x: Ternary) -> bool { true }
pub(crate) fn hidden_visibility(x: Ternary) -> bool { true }
pub fn multi_line(
    values: &[Ternary],
    flag: bool,
) -> bool { flag }
pub struct Holder {
    pub values: Vec<Ternary>,
    inner: bool,
}
fn private_fn(x: Ternary) -> bool { true }
"""
    found = public_items(sample)
    sigs = [sig for _, sig in found]
    check("扫描到单行公开函数", any("visible" in s for s in sigs))
    check("扫描到多行公开函数", any("multi_line" in s and "Ternary" in s for s in sigs))
    check("扫描到公开字段", any("pub values: Vec<Ternary>" in s for s in sigs))
    check("pub(crate) 不算公开", not any("hidden_visibility" in s for s in sigs))
    check("私有函数与注释不命中", not any("private_fn" in s or "ignored_comment" in s for s in sigs))

    with tempfile.TemporaryDirectory() as td:
        root = pathlib.Path(td)
        (root / "crates/trit-core/src").mkdir(parents=True)
        lines = [
            f"pub fn f{i}(x: Ternary) -> Ternary {{ x }}"
            for i in range(len(REQUIRED_CATEGORIES))
        ]
        (root / "crates/trit-core/src/lib.rs").write_text(
            "\n".join(lines) + "\n", encoding="utf-8"
        )
        (root / "crates/trit-core/tests").mkdir(parents=True)
        (root / "crates/trit-core/tests/a.rs").write_text(
            "pub fn only_in_tests(x: Ternary) -> Ternary { x }\n", encoding="utf-8"
        )
        (root / "scripts/mutants").mkdir(parents=True)
        mutants = [
            {
                "name": f"core: 夹具塌缩变异{i}",
                "file": "crates/trit-core/src/lib.rs",
                "old": line,
                "new": line.replace("Ternary", "bool"),
                "pkg": "trit-core",
                "filter": f"f{i}",
            }
            for i, line in enumerate(lines)
        ]
        (root / "scripts/mutants/trit-core.json").write_text(
            json.dumps(mutants, ensure_ascii=False), encoding="utf-8"
        )
        categories = sorted(REQUIRED_CATEGORIES)
        entries = [
            {"name": f"core: 夹具塌缩变异{i}", "category": categories[i]}
            for i in range(len(categories))
        ]
        ledger = {
            "schema": 1,
            "surfaces": {"trit-core": {"domain": "logic", "basis": "夹具：K3 三值逻辑核心"}},
            "collapse_mutants": entries,
        }

        def write_and_audit() -> list[str]:
            (root / LEDGER).write_text(
                json.dumps(ledger, ensure_ascii=False), encoding="utf-8"
            )
            return audit(root)

        check("自测夹具：合法台账通过", write_and_audit() == [])

        ledger["collapse_mutants"] = entries[:1]
        check(
            "自测夹具：缺固定类别会红",
            any("缺少类别" in p for p in write_and_audit()),
        )
        check(
            "自测夹具：tests/ 不被扫描",
            "only_in_tests" not in scan_surfaces(root)["trit-core"][0][2],
        )

        broken = [dict(entry) for entry in entries]
        broken[-1]["name"] = "core: 未登记变异"
        ledger["collapse_mutants"] = broken
        check(
            "自测夹具：名单缺失变异会红",
            any("不存在" in p for p in write_and_audit()),
        )

        ledger["collapse_mutants"] = entries
        ledger["surfaces"]["trit-core"]["domain"] = "whatever"
        ledger["surfaces"]["trit-empty"] = {"domain": "logic", "basis": "过期夹具条目测试"}
        (root / "crates/trit-other/src").mkdir(parents=True)
        (root / "crates/trit-other/src/lib.rs").write_text(
            "pub fn g(x: B4) -> B4 { x }\n", encoding="utf-8"
        )
        problems = write_and_audit()
        check("自测夹具：坏 domain 会红", any("domain" in p for p in problems))
        check("自测夹具：过期条目会红", any("台账过期" in p for p in problems))
        check("自测夹具：缺登记 crate 会红", any("未登记" in p for p in problems))

    failed = [label for label, ok in checks if not ok]
    for label, ok in checks:
        print(f"  {'FAILED' if not ok else 'ok    '} {label}")
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    return 1 if failed else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--inventory", action="store_true", help="按 crate 列出公开三值声明")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--root", default=str(ROOT))
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()

    root = pathlib.Path(args.root)
    if args.inventory:
        print(render_inventory(root))
        return 0

    problems = audit(root)
    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        return 1
    scanned = scan_surfaces(root)
    data = json.loads((root / LEDGER).read_text(encoding="utf-8"))
    print(
        f"三值公开面审计通过：{len(scanned)} 个 crate / "
        f"{sum(len(v) for v in scanned.values())} 项公开声明已登记；"
        f"固定塌缩变异 {len(data.get('collapse_mutants', []))} 条 / "
        f"{len(REQUIRED_CATEGORIES)} 类，锚点有效。"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))