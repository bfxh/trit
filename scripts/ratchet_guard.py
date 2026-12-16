#!/usr/bin/env python3
"""棘轮守卫：台账只许收紧，不许放松。

各门禁自己的台账（`*_baseline.json` / `mutant_scope_baseline.txt`）只拿「当前实测 vs
台账数字」比对 —— 台账本身被谁改大一行 / 加一个条目，门禁自己看不出来。本门把每份
台账与 base 提交的版本做差：债务类指标只许持平或变小，集合只许删条目，不许新增；
`test_surface_baseline.json` 是反向的下限棘轮（测试条数只许多不许少），方向单独判。
`module_budget_baseline.json` 的例外只有「登记新文件」：`lines <= base 的 limit` 才放行，
超预算的新文件不能靠登记洗白。

用法：
  python scripts/ratchet_guard.py --base <sha>   # CI 传 event 的 base sha
  python scripts/ratchet_guard.py --self-test
"""

from __future__ import annotations

import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ROLES = "scripts/doc_roles.txt"

# (台账路径, 摊平方式)。新增台账要在这里登记，否则没有守卫。
LEDGERS: list[tuple[str, str]] = [
    ("scripts/claims_evidence_baseline.json", "count_map"),
    ("scripts/doc_rules_baseline.json", "doc_ledger"),
    ("scripts/doc_chain_baseline.json", "doc_ledger"),
    ("scripts/docs_hygiene_baseline.json", "docs_hygiene"),
    ("scripts/test_surface_baseline.json", "test_surface"),
    ("scripts/lean_native_decide_baseline.json", "lean_native"),
    ("scripts/output_write_baseline.json", "output_write"),
    ("scripts/module_budget_baseline.json", "module_budget"),
    ("scripts/privacy_scan_baseline.json", "privacy"),
    ("scripts/lean_lib_baseline.json", "lean_lib"),
    ("scripts/ai_vendor_baseline.json", "ai_vendor"),
    ("scripts/mutant_scope_baseline.txt", "line_set"),
]


def _load_json(text: str) -> dict:
    data = json.loads(text)
    if not isinstance(data, dict):
        raise ValueError("顶层不是对象")
    return data


def _int_map(body: dict, prefix: str) -> dict[str, int]:
    return {f"{prefix}{key}": int(value) for key, value in body.items()}


def extract(kind: str, text: str) -> dict[str, int]:
    """把一份台账摊平成 `指标名 -> 数值`；所有指标都只许变小。"""
    if kind == "line_set":
        out: dict[str, int] = {}
        for line in text.splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            key = f"line:{line}"
            out[key] = out.get(key, 0) + 1
        return out
    data = _load_json(text)
    if kind == "count_map":
        return _int_map(data, "count:")
    if kind == "test_surface":
        return _int_map(data, "test:")
    if kind == "doc_ledger":
        return _int_map(data.get("docs", {}), "doc:")
    if kind == "docs_hygiene":
        out = {"changelog": int(data["changelog"])}
        out.update(_int_map(data.get("drive_paths", {}), "drive:"))
        return out
    if kind == "lean_native":
        out = {"native_decide": int(data["native_decide"])}
        out.update(_int_map(data.get("per_file", {}), "file:"))
        return out
    if kind == "output_write":
        return _int_map(data.get("sites", {}), "site:")
    if kind == "module_budget":
        out = {"limit": int(data["limit"])}
        for entry in data.get("caps", []):
            out[f"cap:{entry['file']}"] = int(entry["lines"])
        return out
    if kind == "privacy":
        out = {}
        for group, items in data.get("allowed", {}).items():
            for item in items:
                key = f"allow:{group}:{item}"
                out[key] = out.get(key, 0) + 1
        return out
    if kind == "lean_lib":
        out = {}
        for lib, items in data.items():
            for item in items:
                key = f"lib:{lib}:{item}"
                out[key] = out.get(key, 0) + 1
        return out
    if kind == "ai_vendor":
        out = {}
        for sha, tags in data.get("allowed_commits", {}).items():
            for tag in tags or ["(commit)"]:
                key = f"commit:{sha}:{tag}"
                out[key] = out.get(key, 0) + 1
        return out
    raise ValueError(f"未知台账类型: {kind}")


def compare(kind: str, rel: str, base_text: str | None, cur_text: str) -> list[str]:
    """当前台账相对 base 松了多少处。base 里没有这份台账 ⇒ 新账本，无基线可比。"""
    cur = extract(kind, cur_text)
    if base_text is None:
        return []
    base = extract(kind, base_text)
    out: list[str] = []
    if kind == "test_surface":
        # 反向棘轮：测试面台账是下限（只许多不许少），改小它等于删测试不被拦。
        for key, old in sorted(base.items()):
            value = cur.get(key, 0)
            if value < old:
                out.append(f"ratchet-shrunk={rel}::{key}（测试下限 {old} -> {value}；只许变多不许变少）")
        return out
    limit = base.get("limit")
    for key, value in sorted(cur.items()):
        old = base.get(key, 0)
        if value <= old:
            continue
        if kind == "module_budget" and key.startswith("cap:") and key not in base:
            if limit is None or value <= limit:
                continue
        out.append(f"ratchet-loosened={rel}::{key}（台账 {old} -> {value}；棘轮只许收紧）")
    return out


def role_globs(text: str) -> set[str]:
    """doc_roles.txt 里的 record glob 集合。"""
    out: set[str] = set()
    for line in text.splitlines():
        row = line.strip()
        if not row or row.startswith("#"):
            continue
        parts = row.split(None, 2)
        if len(parts) >= 2 and parts[1] == "record":
            out.add(parts[0])
    return out


def role_widening(root: pathlib.Path, base: str) -> list[str]:
    """record 覆盖不许靠改 doc_roles.txt 放宽到还有未落地规矩句的文档。

    旧 record glob 是历史豁免，维持不动能过；本 PR 新增（或把 rule 改成 record）
    的 glob 命中文档时，只要那些文档还有「未落到门禁」的规矩句，就判红 —— 否则
    一行 `docs/** record 理由` 就能把 476 条义务洗成 0。
    """
    shown = subprocess.run(["git", "-C", str(root), "show", f"{base}:{ROLES}"], capture_output=True)
    base_patterns = role_globs(shown.stdout.decode("utf-8", "replace")) if shown.returncode == 0 else set()
    path = root / ROLES
    if not path.is_file():
        return []
    new_patterns = sorted(role_globs(path.read_text(encoding="utf-8")) - base_patterns)
    if not new_patterns:
        return []
    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
    import doc_gate
    rels = [doc_path.relative_to(root).as_posix() for doc_path in doc_gate.docs(root)]
    out: list[str] = []
    for pattern in new_patterns:
        regex = doc_gate.glob_regex(pattern)
        for rel in rels:
            if not regex.match(rel):
                continue
            rows = doc_gate.scan_file(root / rel, root)
            if rows:
                out.append(f"role-widened={pattern}::{rel}（新增 record 覆盖藏起 {len(rows)} 条未落到门禁的规矩句）")
    return out


def run(root: pathlib.Path, base: str) -> int:
    probe = subprocess.run(
        ["git", "-C", str(root), "cat-file", "-e", f"{base}^{{commit}}"],
        capture_output=True, text=True,
    )
    if probe.returncode != 0:
        print(f"ratchet-base-missing={base}（拿不到 base 提交：checkout 要 fetch-depth: 0，"
              "或 --base 传错；fail-closed）")
        return 2
    problems: list[str] = []
    for rel, kind in LEDGERS:
        path = root / rel
        shown = subprocess.run(
            ["git", "-C", str(root), "show", f"{base}:{rel}"],
            capture_output=True,
        )
        base_text = shown.stdout.decode("utf-8") if shown.returncode == 0 else None
        if not path.is_file():
            if base_text is not None and extract(kind, base_text):
                problems.append(f"ratchet-deleted={rel}（base 里这份台账有数，现在文件没了）")
            continue
        try:
            problems.extend(compare(kind, rel, base_text, path.read_text(encoding="utf-8")))
        except (ValueError, KeyError, TypeError) as exc:
            problems.append(f"ratchet-bad-shape={rel}（{exc}）")
    problems.extend(role_widening(root, base))
    for line in problems:
        print(line)
    if problems:
        print(f"FAIL 棘轮松动 {len(problems)} 处：台账只许收紧，不许加数 / 加条目")
        return 1
    print(f"OK 棘轮守卫：{len(LEDGERS)} 份台账相对 {base[:12]} 只紧不松")
    return 0


def self_test() -> int:
    import contextlib
    import io
    import tempfile

    failures: list[str] = []
    total = [0]

    def check(label: str, got, want) -> None:
        total[0] += 1
        if got != want:
            failures.append(f"{label}：期望 {want!r}，实际 {got!r}")

    def loosened(kind: str, base: str | None, cur: str) -> bool:
        return bool(compare(kind, "x", base, cur))

    base_map = json.dumps({"README.md": 9, "docs/a.md": 2})
    check("count_map 持平不算松", loosened("count_map", base_map, base_map), False)
    check("count_map 收紧放行", loosened("count_map", base_map, json.dumps({"README.md": 8})), False)
    check("count_map 改大判松", loosened("count_map", base_map, json.dumps({"README.md": 10})), True)
    check("count_map 新增键判松",
          loosened("count_map", base_map, json.dumps({"README.md": 9, "docs/new.md": 1})), True)

    ts_base = json.dumps({"crate/a": 3, "script/x.py": 1})
    check("test_surface 持平放行", loosened("test_surface", ts_base, ts_base), False)
    check("test_surface 变多放行",
          loosened("test_surface", ts_base, json.dumps({"crate/a": 4, "script/x.py": 1})), False)
    check("test_surface 变少判松",
          loosened("test_surface", ts_base, json.dumps({"crate/a": 2, "script/x.py": 1})), True)
    check("test_surface 删条目判松", loosened("test_surface", ts_base, json.dumps({"crate/a": 3})), True)
    check("test_surface 新增单位放行",
          loosened("test_surface", ts_base,
                   json.dumps({"crate/a": 3, "script/x.py": 1, "script/y.py": 1})), False)

    doc_base = json.dumps({"unit": "区块", "docs": {"AGENTS.md": 20}})
    check("doc_ledger 改大判松",
          loosened("doc_ledger", doc_base, json.dumps({"unit": "区块", "docs": {"AGENTS.md": 21}})), True)
    check("doc_ledger 变小放行",
          loosened("doc_ledger", doc_base, json.dumps({"unit": "区块", "docs": {"AGENTS.md": 19}})), False)

    hyg_base = json.dumps({"changelog": 100, "drive_paths": {"README.md": 1}})
    check("docs_hygiene changelog 改大判松",
          loosened("docs_hygiene", hyg_base,
                   json.dumps({"changelog": 101, "drive_paths": {"README.md": 1}})), True)
    check("docs_hygiene drive_paths 新增判松",
          loosened("docs_hygiene", hyg_base,
                   json.dumps({"changelog": 100, "drive_paths": {"README.md": 1, "docs/x.md": 1}})), True)

    lnd_base = json.dumps({"native_decide": 22, "per_file": {"a.lean": 3}})
    check("lean_native 总数改大判松",
          loosened("lean_native", lnd_base,
                   json.dumps({"native_decide": 23, "per_file": {"a.lean": 3}})), True)
    check("lean_native per_file 改大判松",
          loosened("lean_native", lnd_base,
                   json.dumps({"native_decide": 22, "per_file": {"a.lean": 4}})), True)

    ow_base = json.dumps({"note": "x", "sites": {"a.rs\tfs::write(x)": 1}})
    check("output_write 新增裸写点判松",
          loosened("output_write", ow_base,
                   json.dumps({"note": "x", "sites": {"a.rs\tfs::write(x)": 1, "b.rs\tFile::create": 1}})), True)
    check("output_write 删点放行",
          loosened("output_write", ow_base, json.dumps({"note": "x", "sites": {}})), False)

    mb_base = json.dumps({"limit": 800, "note": "x",
                          "caps": [{"file": "a.rs", "lines": 700}]})
    check("module_budget 抬高 limit 判松",
          loosened("module_budget", mb_base,
                   json.dumps({"limit": 820, "note": "x", "caps": [{"file": "a.rs", "lines": 700}]})), True)
    check("module_budget 已有文件抬上限判松",
          loosened("module_budget", mb_base,
                   json.dumps({"limit": 800, "note": "x", "caps": [{"file": "a.rs", "lines": 701}]})), True)
    check("module_budget 登记新文件且在预算内放行",
          loosened("module_budget", mb_base,
                   json.dumps({"limit": 800, "note": "x",
                               "caps": [{"file": "a.rs", "lines": 700}, {"file": "b.rs", "lines": 600}]})), False)
    check("module_budget 登记超预算新文件判松",
          loosened("module_budget", mb_base,
                   json.dumps({"limit": 800, "note": "x",
                               "caps": [{"file": "a.rs", "lines": 700}, {"file": "b.rs", "lines": 900}]})), True)

    priv_base = json.dumps({"version": 1, "note": "x", "allowed": {"drive-path": ["AGENTS.md", "AGENTS.md"]}})
    check("privacy 新增放行条目判松",
          loosened("privacy", priv_base,
                   json.dumps({"version": 1, "note": "x",
                               "allowed": {"drive-path": ["AGENTS.md", "AGENTS.md", "b.md"]}})), True)
    check("privacy 重复计数变多判松",
          loosened("privacy", priv_base,
                   json.dumps({"version": 1, "note": "x",
                               "allowed": {"drive-path": ["AGENTS.md", "AGENTS.md", "AGENTS.md"]}})), True)
    check("privacy 删条目放行",
          loosened("privacy", priv_base,
                   json.dumps({"version": 1, "note": "x", "allowed": {"drive-path": ["AGENTS.md"]}})), False)

    lib_base = json.dumps({"crates/x/src/lib.rs": ["a.rs", "b.rs"]})
    check("lean_lib 加条目判松",
          loosened("lean_lib", lib_base, json.dumps({"crates/x/src/lib.rs": ["a.rs", "b.rs", "c.rs"]})), True)
    check("lean_lib 删条目放行",
          loosened("lean_lib", lib_base, json.dumps({"crates/x/src/lib.rs": ["a.rs"]})), False)

    av_base = json.dumps({"note": "x", "allowed_commits": {"20b500eb": ["vendor-email"]}})
    check("ai_vendor 新增放行提交判松",
          loosened("ai_vendor", av_base,
                   json.dumps({"note": "x",
                               "allowed_commits": {"20b500eb": ["vendor-email"], "deadbeef": ["vendor-email"]}})), True)
    check("ai_vendor 同提交多一个理由判松",
          loosened("ai_vendor", av_base,
                   json.dumps({"note": "x",
                               "allowed_commits": {"20b500eb": ["vendor-email", "vendor-trailer"]}})), True)

    line_base = "# 注释\nscripts/a.py\n"
    check("line_set 新增欠账行判松", loosened("line_set", line_base, "# 注释\nscripts/a.py\nscripts/b.py\n"), True)
    check("line_set 只改注释放行", loosened("line_set", line_base, "# 新注释\nscripts/a.py\n"), False)
    check("line_set 删行放行", loosened("line_set", line_base, ""), False)
    check("base 里没有这份台账 ⇒ 不比较", loosened("count_map", None, base_map), False)

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "scripts").mkdir()
        ledger = root / "scripts" / "claims_evidence_baseline.json"
        ledger.write_text('{"README.md": 9}\n', encoding="utf-8")

        def git(*args: str) -> None:
            subprocess.run(["git", "-C", str(root), "-c", "user.email=t@t", "-c", "user.name=t", *args],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        git("init", "-q")
        git("add", "-A")
        git("commit", "-q", "-m", "seed")

        def quiet_run(base: str) -> int:
            with contextlib.redirect_stdout(io.StringIO()):
                return run(root, base)

        ledger.write_text('{"README.md": 10}\n', encoding="utf-8")
        check("端到端：台账相对 base 被改大 ⇒ 红", quiet_run("HEAD"), 1)
        ledger.write_text('{"README.md": 8}\n', encoding="utf-8")
        check("端到端：台账收紧 ⇒ 绿", quiet_run("HEAD"), 0)
        ledger.unlink()
        check("端到端：删掉有数的台账 ⇒ 红", quiet_run("HEAD"), 1)
        ledger.write_text('{"README.md": 9}\n', encoding="utf-8")
        check("端到端：拿不到 base 提交 ⇒ 红（fail-closed）", quiet_run("no-such-sha"), 2)

    with tempfile.TemporaryDirectory() as tmp:
        rroot = pathlib.Path(tmp)
        (rroot / "scripts").mkdir()
        (rroot / "docs").mkdir()
        (rroot / "scripts" / "doc_roles.txt").write_text("# 没有 record 文档\n", encoding="utf-8")
        (rroot / "docs" / "a.md").write_text("禁止直接推 main\n", encoding="utf-8")

        def rgit(*args: str) -> None:
            subprocess.run(["git", "-C", str(rroot), "-c", "user.email=t@t", "-c", "user.name=t", *args],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        rgit("init", "-q")
        rgit("add", "-A")
        rgit("commit", "-q", "-m", "seed")
        (rroot / "scripts" / "doc_roles.txt").write_text(
            "docs/** record 教训日志一把罩所有文档\n", encoding="utf-8")

        def quiet_run_role() -> int:
            with contextlib.redirect_stdout(io.StringIO()):
                return run(rroot, "HEAD")

        check("端到端：新增宽 record glob 藏起规矩句 ⇒ 红", quiet_run_role(), 1)
        (rroot / "docs" / "a.md").write_text("见 scripts/gate.py\n", encoding="utf-8")
        (rroot / "scripts" / "gate.py").write_text("", encoding="utf-8")
        check("端到端：新增 record 覆盖的文档没有未落地规矩 ⇒ 不算放宽", quiet_run_role(), 0)

    if failures:
        for line in failures:
            print("  FAIL " + line)
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


def main(argv: list[str]) -> int:
    if "--self-test" in argv:
        return self_test()
    base = ""
    if "--base" in argv:
        index = argv.index("--base")
        if index + 1 < len(argv):
            base = argv[index + 1].strip()
    if not base:
        print("用法：python scripts/ratchet_guard.py --base <sha>")
        return 2
    return run(ROOT, base)


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
