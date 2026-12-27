#!/usr/bin/env python3
"""三值偏见审计的夹具自测：正例 + 逐项反证。

覆盖扫描口径、缺登记、过期台账、坏 domain、漏分类、锚点漂移、
API 证据/基线棘轮与布尔外泄 allowlist。由 `ternary_bias_audit.py` 的自测入口调用。
"""

from __future__ import annotations

import contextlib
import io
import json
import pathlib
import tempfile
from collections.abc import Callable

from ternary_bias_scan import (
    LEDGER,
    REQUIRED_CATEGORIES,
    public_items,
    scan_api,
    scan_surfaces,
    write_api_baseline,
)


def run_self_test(
    *, audit: Callable[[pathlib.Path], list[str]], update_api_baseline: Callable[[pathlib.Path], int]
) -> int:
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
    long_sig = "pub fn long_" + "x" * 130 + "(x: Ternary) -> bool { true }"
    check("公开签名不再截断到 120 字符", long_sig.split("{")[0].strip() in public_items(long_sig)[0][1])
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
        lib = root / "crates/trit-core/src/lib.rs"
        lib.write_text("\n".join(lines) + "\n", encoding="utf-8")
        (root / "crates/trit-core/tests").mkdir(parents=True)
        (root / "crates/trit-core/tests/a.rs").write_text(
            "pub fn only_in_tests(x: Ternary) -> Ternary { x }\n", encoding="utf-8"
        )
        evidence_file = root / "crates/trit-core/tests/evidence.rs"
        evidence_file.write_text(
            "fn witness_a() {}\nfn table_b() {}\nfn oracle_c() {}\n", encoding="utf-8"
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
        base_key = "crates/trit-core/src/lib.rs::fn:"
        ledger = {
            "schema": 1,
            "surfaces": {"trit-core": {"domain": "logic", "basis": "夹具：K3 三值逻辑核心"}},
            "collapse_mutants": entries,
            "api_evidence": {
                base_key + "f0": {
                    "kind": "witness",
                    "file": "crates/trit-core/tests/evidence.rs",
                    "symbol": "witness_a",
                    "note": "夹具 witness：覆盖三态输入",
                },
                base_key + "f1": {
                    "kind": "truth_table",
                    "file": "crates/trit-core/tests/evidence.rs",
                    "symbol": "table_b",
                    "note": "夹具真值表：覆盖全部 3^n 组合",
                },
                base_key + "f2": {
                    "kind": "oracle",
                    "file": "crates/trit-core/tests/evidence.rs",
                    "symbol": "oracle_c",
                    "note": "夹具 oracle：独立路径交叉复核",
                },
            },
            "leak_allowlist": {},
        }
        write_api_baseline(root, scan_api(root))

        def write_and_audit() -> list[str]:
            (root / LEDGER).write_text(
                json.dumps(ledger, ensure_ascii=False), encoding="utf-8"
            )
            return audit(root)

        check("自测夹具：合法台账通过", write_and_audit() == [])

        # v2：新增一个 bool 返回的三值 API，先证明缺证据/缺基线会红。
        leak_line = "pub fn leaky(x: Ternary) -> bool { x != Ternary::False }"
        lib.write_text("\n".join(lines + [leak_line]) + "\n", encoding="utf-8")
        problems = write_and_audit()
        check("自测夹具：新增 API 缺证据会红", any("缺证据" in p for p in problems))
        check("自测夹具：新增 API 基线漂移会红", any("基线" in p for p in problems))
        check("自测夹具：新增 bool 外泄会红", any("未登记" in p for p in problems))
        with contextlib.redirect_stderr(io.StringIO()):
            check("自测夹具：无证据时拒绝更新基线", update_api_baseline(root) != 0)
        leak_key = base_key + "leaky"
        ledger["api_evidence"][leak_key] = {
            "kind": "witness",
            "file": "crates/trit-core/tests/evidence.rs",
            "symbol": "witness_a",
            "note": "夹具：新增 API 的 witness 证据",
        }
        write_and_audit()
        with contextlib.redirect_stdout(io.StringIO()):
            check("自测夹具：有证据可更新基线", update_api_baseline(root) == 0)
        problems = write_and_audit()
        check("自测夹具：登记证据但漏外泄 allowlist 仍红", any("未登记" in p for p in problems))
        ledger["leak_allowlist"][leak_key] = {
            "category": "predicate",
            "reason": "夹具：判断输入是否非假的谓词",
        }
        check("自测夹具：补齐外泄理由后通过", write_and_audit() == [])

        bad_evidence = {
            **ledger["api_evidence"],
            base_key + "f3": {
                "kind": "witness",
                "file": "crates/trit-core/tests/evidence.rs",
                "symbol": "missing_symbol",
                "note": "夹具：指向不存在符号的证据",
            },
        }
        ledger["api_evidence"] = bad_evidence
        check(
            "自测夹具：证据符号不存在会红",
            any("找不到符号" in p for p in write_and_audit()),
        )
        ledger["api_evidence"].pop(base_key + "f3")

        ledger["collapse_mutants"] = entries[:1]
        check("自测夹具：缺固定类别会红", any("缺少类别" in p for p in write_and_audit()))
        check(
            "自测夹具：tests/ 不被扫描",
            "only_in_tests" not in scan_surfaces(root)["trit-core"][0][2],
        )

        broken = [dict(entry) for entry in entries]
        broken[-1]["name"] = "core: 未登记变异"
        ledger["collapse_mutants"] = broken
        check("自测夹具：名单缺失变异会红", any("不存在" in p for p in write_and_audit()))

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
        check("自测夹具：logic 缺固定塌缩变异会红", any("缺固定塌缩变异" in p for p in problems))

    failed = [label for label, ok in checks if not ok]
    for label, ok in checks:
        print(f"  {'FAILED' if not ok else 'ok    '} {label}")
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    return 1 if failed else 0