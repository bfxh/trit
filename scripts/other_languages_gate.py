#!/usr/bin/env python3
"""跨语言端口契约门：按 golden vectors 盘点每个语言实现，拒绝“半翻译冒充全翻译”。

每个语言目录放一份 `port.json`，逐个 golden vector 文件声明：
- complete：covered == 该文件全部向量数；
- partial：必须列出 skipped 的逐条 vector id，且 covered == total - len(skipped)；
- out_of_scope：covered == 0，并写清原因。

门同时检查：`other-languages/` 下每个目录必须有 port.json、manifest 引用的 CI job 必须
在 `.github/workflows/conformance.yml` 里存在、README 的生成表必须与 manifest 一致。
新增语言只需新增目录 + port.json（+ README），不需要改本脚本。

用法：
  python3 scripts/other_languages_gate.py            # 检查（默认）
  python3 scripts/other_languages_gate.py --write    # 重新生成 README 表格
  python3 scripts/other_languages_gate.py --self-test
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VECTOR_DIR = Path("interop/vectors")
CI_WORKFLOW = Path(".github/workflows/conformance.yml")
EXTRA_PORTS = (Path("interop/lean"),)
README_BLOCKS = (
    (Path("README.md"), "<!-- OTHER-LANGUAGES:START -->", "<!-- OTHER-LANGUAGES:END -->"),
    (Path("other-languages/README.md"), "<!-- PORT-TABLE:START -->", "<!-- PORT-TABLE:END -->"),
)
SURFACE_KEYS = {"status", "covered", "skipped", "gap", "reason"}
TOP_KEYS = {"schema", "language", "path", "kind", "role", "scope", "ci_job",
            "conformance", "surfaces"}
STATUSES = {"complete", "partial", "out_of_scope"}
KINDS = {"port", "kernel-bench"}
BULK = "bulk"


def load_vectors(root: Path) -> dict[str, dict]:
    vectors: dict[str, dict] = {}
    for path in sorted((root / VECTOR_DIR).glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        ids = [v["id"] for v in data.get("vectors", [])]
        if len(ids) != len(set(ids)):
            raise ValueError(f"{path}: duplicate vector id")
        vectors[path.stem] = {
            "total": len(ids),
            "ids": set(ids),
            "profile": data.get("profile"),
            "encoding": data.get("encoding"),
        }
    if not vectors:
        raise ValueError(f"{root / VECTOR_DIR}: no vector files")
    return vectors


def _job_block(workflow: str, job: str) -> str | None:
    m = re.search(rf"(?m)^  {re.escape(job)}:\s*$", workflow)
    if m is None:
        return None
    nxt = re.search(r"(?m)^  [A-Za-z0-9_-]+:\s*$", workflow[m.end():])
    end = m.end() + nxt.start() if nxt else len(workflow)
    return workflow[m.start():end]


def _validate_surface(name: str, entry: object, surface: dict, errors: list[str]) -> None:
    where = f"surface {name}"
    if not isinstance(entry, dict):
        errors.append(f"{where}: 必须是对象")
        return
    unknown = set(entry) - SURFACE_KEYS
    if unknown:
        errors.append(f"{where}: 未知字段 {sorted(unknown)}")
    status = entry.get("status")
    covered = entry.get("covered")
    total = surface["total"]
    if status not in STATUSES:
        errors.append(f"{where}: 非法 status={status!r}")
        return
    if isinstance(covered, bool) or not isinstance(covered, int) or not 0 <= covered <= total:
        errors.append(f"{where}: covered={covered!r} 非法（应为 0..{total} 整数）")
        return
    skipped = entry.get("skipped")
    if status == "complete":
        if covered != total or skipped not in (None, []):
            errors.append(f"{where}: complete 必须 covered=={total} 且无 skipped")
        if entry.get("gap") or entry.get("reason"):
            errors.append(f"{where}: complete 不应带 gap/reason")
    elif status == "partial":
        if not 0 < covered < total:
            errors.append(f"{where}: partial 的 covered 必须在 1..{total - 1}")
        if not isinstance(skipped, list) or not skipped:
            errors.append(f"{where}: partial 必须逐条列出 skipped")
        elif len(skipped) != len(set(skipped)):
            errors.append(f"{where}: skipped 有重复 id")
        elif any(not isinstance(x, str) or x not in surface["ids"] for x in skipped):
            errors.append(f"{where}: skipped 含不存在的 vector id")
        elif covered != total - len(skipped):
            errors.append(f"{where}: partial 覆盖数不等于 total - len(skipped)")
        if not isinstance(entry.get("gap"), str) or not entry.get("gap", "").strip():
            errors.append(f"{where}: partial 必须写 gap")
    else:
        if covered != 0 or skipped:
            errors.append(f"{where}: out_of_scope 必须 covered=0 且无 skipped")
        if not isinstance(entry.get("reason"), str) or not entry.get("reason", "").strip():
            errors.append(f"{where}: out_of_scope 必须写 reason")


def validate_manifest(root: Path, manifest_path: Path, vectors: dict[str, dict],
                      workflow: str) -> tuple[dict | None, list[str]]:
    errors: list[str] = []
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return None, [f"{manifest_path.relative_to(root)}: 读不了: {exc}"]
    rel_dir = manifest_path.parent.relative_to(root).as_posix()
    if not isinstance(data, dict):
        return None, [f"{rel_dir}: manifest 必须是对象"]
    unknown_top = set(data) - TOP_KEYS
    if unknown_top:
        errors.append(f"{rel_dir}: 未知顶层字段 {sorted(unknown_top)}")
    if data.get("schema") != 1:
        errors.append(f"{rel_dir}: schema 必须为 1")
    for key in ("language", "path", "kind", "role", "scope", "ci_job", "conformance"):
        if not isinstance(data.get(key), str) or not data.get(key, "").strip():
            errors.append(f"{rel_dir}: 缺字段 {key}")
    if data.get("path") != rel_dir:
        errors.append(f"{rel_dir}: path 必须等于目录 {rel_dir!r}")
    if data.get("kind") not in KINDS:
        errors.append(f"{rel_dir}: kind 必须是 {sorted(KINDS)}")
    if isinstance(data.get("ci_job"), str):
        block = _job_block(workflow, data["ci_job"])
        if block is None:
            errors.append(f"{rel_dir}: ci_job={data.get('ci_job')!r} 不在 conformance.yml")
        elif data.get("path") and data["path"] not in block:
            errors.append(f"{rel_dir}: ci_job={data['ci_job']!r} 的 job 没引用目录 {data['path']!r}")
    readme = manifest_path.parent / "README.md"
    if not readme.is_file():
        errors.append(f"{rel_dir}: 缺 README.md")
    surfaces = data.get("surfaces")
    if not isinstance(surfaces, dict):
        errors.append(f"{rel_dir}: surfaces 必须是对象")
        surfaces = {}
    if set(surfaces) != set(vectors):
        missing = sorted(set(vectors) - set(surfaces))
        extra = sorted(set(surfaces) - set(vectors))
        errors.append(f"{rel_dir}: surfaces 与 golden vectors 不一致 缺={missing} 多={extra}")
    for name in sorted(set(surfaces) & set(vectors)):
        _validate_surface(f"{rel_dir}::{name}", surfaces[name], vectors[name], errors)
    if data.get("kind") == "kernel-bench":
        for name, entry in surfaces.items():
            if isinstance(entry, dict) and entry.get("status") != "out_of_scope":
                errors.append(f"{rel_dir}: kernel-bench 的 {name} 必须是 out_of_scope")
    if errors:
        return None, errors
    return {**data, "_dir": rel_dir}, []


def collect_ports(root: Path, vectors: dict[str, dict]) -> tuple[list[dict], list[str]]:
    errors: list[str] = []
    workflow_path = root / CI_WORKFLOW
    try:
        workflow = workflow_path.read_text(encoding="utf-8")
    except OSError as exc:
        return [], [f"{CI_WORKFLOW}: 读不了: {exc}"]
    manifests: list[Path] = []
    base = root / "other-languages"
    if not base.is_dir():
        return [], ["other-languages: 目录不存在"]
    for child in sorted(base.iterdir()):
        if child.is_dir() and not child.name.startswith("."):
            manifest = child / "port.json"
            if not manifest.is_file():
                errors.append(f"{child.relative_to(root)}: 缺 port.json（新增语言必须登记覆盖表）")
            else:
                manifests.append(manifest)
    for extra in EXTRA_PORTS:
        d = root / extra
        if d.is_dir():
            manifest = d / "port.json"
            if not manifest.is_file():
                errors.append(f"{extra}: 缺 port.json")
            else:
                manifests.append(manifest)
    ports: list[dict] = []
    seen_lang: dict[str, str] = {}
    seen_dir: set[str] = set()
    for manifest in manifests:
        port, errs = validate_manifest(root, manifest, vectors, workflow)
        errors.extend(errs)
        if port is None:
            continue
        if port["language"] in seen_lang:
            errors.append(f"{port['_dir']}: 语言名 {port['language']} 与 {seen_lang[port['language']]} 重复")
        if port["_dir"] in seen_dir:
            errors.append(f"{port['_dir']}: 目录重复登记")
        seen_lang[port["language"]] = port["_dir"]
        seen_dir.add(port["_dir"])
        ports.append(port)
    ports.sort(key=lambda p: p["_dir"])
    return ports, errors


def _stable_names(vectors: dict[str, dict]) -> list[str]:
    return [name for name, info in sorted(vectors.items()) if info["profile"] != BULK]


def _cell(entry: dict) -> str:
    if entry["status"] == "complete":
        return f"{entry['covered']}/{entry['covered']}"
    if entry["status"] == "partial":
        total = entry["covered"] + len(entry.get("skipped", []))
        return f"**{entry['covered']}/{total}**"
    return "—"


def _gap_summary(port: dict, vectors: dict[str, dict]) -> str:
    if port["kind"] == "kernel-bench":
        return "仅内核基准，不承诺 interop profile"
    names = _stable_names(vectors)
    parts: list[str] = []
    grouped: dict[str, list[str]] = {}
    for name in names:
        entry = port["surfaces"][name]
        total = vectors[name]["total"]
        if entry["status"] == "partial":
            parts.append(f"`{name}` 缺 {len(entry['skipped'])} 条：{entry['gap']}")
        elif entry["status"] == "out_of_scope":
            grouped.setdefault(entry["reason"], []).append(f"`{name}`({total})")
    for reason, items in grouped.items():
        parts.append(f"{'、'.join(items)} 未承诺：{reason}")
    return "；".join(parts) if parts else "无"


def _stable_fraction(port: dict, vectors: dict[str, dict]) -> str:
    if port["kind"] == "kernel-bench":
        return "—（内核基准）"
    names = _stable_names(vectors)
    covered = sum(port["surfaces"][n]["covered"] for n in names)
    total = sum(vectors[n]["total"] for n in names)
    return f"{covered}/{total}"


def render_root_table(ports: list[dict], vectors: dict[str, dict]) -> str:
    lines = [
        "| 语言 | 路径 | 定位 | stable 覆盖 | 缺口 |",
        "|---|---|---|---|---|",
    ]
    for port in ports:
        lines.append(
            f"| {port['language']} | `{port['path']}/` | {port['role']} | "
            f"{_stable_fraction(port, vectors)} | {_gap_summary(port, vectors)} |"
        )
    return "\n".join(lines)


def render_port_matrix(ports: list[dict], vectors: dict[str, dict]) -> str:
    names = sorted(vectors)
    lines = [
        "| 语言 | 路径 | 定位 | " + " | ".join(names) + " | CI job |",
        "|---|---|---|" + "---|" * len(names) + "---|",
    ]
    for port in ports:
        cells = " | ".join(_cell(port["surfaces"][n]) for n in names)
        lines.append(
            f"| {port['language']} | `{port['path']}/` | {port['role']} | {cells} | "
            f"`{port['ci_job']}` |"
        )
    notes: list[str] = []
    for port in ports:
        for name in names:
            entry = port["surfaces"][name]
            if entry["status"] == "partial":
                total = entry["covered"] + len(entry["skipped"])
                notes.append(
                    f"- **{port['language']}** `{name}`：{entry['covered']}/{total}，"
                    f"缺 {len(entry['skipped'])} 条（{entry['gap']}；逐条 id 见 "
                    f"`{port['path']}/port.json`）。"
                )
    if notes:
        lines.extend(["", "部分覆盖："] + notes)
    lines.extend(["", "`—` = `out_of_scope`（未承诺该 profile）；`**x/y**` = partial；y/x 全等即 complete。"])
    return "\n".join(lines)


def replace_block(text: str, start: str, end: str, body: str, label: str,
                  errors: list[str]) -> str:
    if text.count(start) != 1 or text.count(end) != 1:
        errors.append(f"{label}: 缺少或重复生成表标记")
        return text
    a = text.index(start) + len(start)
    b = text.index(end)
    if b < a:
        errors.append(f"{label}: 生成表标记顺序反了")
        return text
    return text[:a] + "\n" + body + "\n" + text[b:]


def sync_readmes(root: Path, ports: list[dict], vectors: dict[str, dict],
                 write: bool) -> list[str]:
    errors: list[str] = []
    for rel, start, end in README_BLOCKS:
        path = root / rel
        if rel == Path("README.md"):
            body = render_root_table(ports, vectors)
        else:
            body = render_port_matrix(ports, vectors)
        if not path.is_file():
            errors.append(f"{rel}: 文件不存在")
            continue
        text = path.read_text(encoding="utf-8")
        new_text = replace_block(text, start, end, body, str(rel), errors)
        if new_text != text:
            if write:
                path.write_text(new_text, encoding="utf-8")
            else:
                errors.append(f"{rel}: 生成表不是最新（跑 --write）")
    return errors


def check_root(root: Path) -> tuple[list[str], list[dict], dict[str, dict]]:
    try:
        vectors = load_vectors(root)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        return [f"vectors: {exc}"], [], {}
    ports, errors = collect_ports(root, vectors)
    if not errors:
        errors.extend(sync_readmes(root, ports, vectors, write=False))
    return errors, ports, vectors


def cmd_check(root: Path) -> int:
    errors, ports, vectors = check_root(root)
    if errors:
        for err in errors:
            print(f"FAIL {err}")
        print(f"other-languages: {len(errors)} 个问题")
        return 1
    print(f"OK other-languages: {len(ports)} 个实现，{len(vectors)} 个 vector 文件，契约与生成表一致")
    return 0


def cmd_write(root: Path) -> int:
    try:
        vectors = load_vectors(root)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"FAIL vectors: {exc}")
        return 1
    ports, errors = collect_ports(root, vectors)
    if errors:
        for err in errors:
            print(f"FAIL {err}")
        return 1
    errors = sync_readmes(root, ports, vectors, write=True)
    if errors:
        for err in errors:
            print(f"FAIL {err}")
        return 1
    print(f"已按 {len(ports)} 份 port.json 重写 README 生成表")
    return 0


def self_test() -> int:
    def put(root: Path, rel: str, text: str) -> None:
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")

    def base_fixture(root: Path) -> None:
        put(root, "interop/vectors/k3.json", json.dumps({
            "spec_version": "0.1.0", "profile": "k3", "encoding": "semantic",
            "vectors": [{"id": "k3.a"}, {"id": "k3.b"}],
        }))
        put(root, "interop/vectors/bulk.json", json.dumps({
            "spec_version": "0.1.0", "profile": "bulk", "encoding": "bitplane",
            "vectors": [{"id": "bulk.a"}],
        }))
        put(root, ".github/workflows/conformance.yml",
            "jobs:\n"
            "  go:\n    steps:\n      - run: cd other-languages/c && make test\n"
            "  asm:\n    steps:\n      - run: cd other-languages/asm && cargo run -- --conformance\n")
        put(root, "other-languages/README.md",
            "# ports\n\n<!-- PORT-TABLE:START -->\nold\n<!-- PORT-TABLE:END -->\n")
        put(root, "README.md",
            "# root\n\n<!-- OTHER-LANGUAGES:START -->\nold\n<!-- OTHER-LANGUAGES:END -->\n")
        c_manifest = {
            "schema": 1, "language": "C", "path": "other-languages/c", "kind": "port",
            "role": "header-only", "scope": "core", "ci_job": "go",
            "conformance": "make test",
            "surfaces": {
                "k3": {"status": "complete", "covered": 2},
                "bulk": {"status": "out_of_scope", "covered": 0, "reason": "experimental"},
            },
        }
        asm_manifest = {
            "schema": 1, "language": "asm", "path": "other-languages/asm", "kind": "port",
            "role": "hot kernels", "scope": "K3", "ci_job": "asm",
            "conformance": "cargo run -- --conformance",
            "surfaces": {
                "k3": {"status": "partial", "covered": 1, "skipped": ["k3.b"], "gap": "缺错误向量"},
                "bulk": {"status": "out_of_scope", "covered": 0, "reason": "experimental"},
            },
        }
        put(root, "other-languages/c/README.md", "# C\n")
        put(root, "other-languages/asm/README.md", "# asm\n")
        put(root, "other-languages/c/port.json", json.dumps(c_manifest, ensure_ascii=False))
        put(root, "other-languages/asm/port.json", json.dumps(asm_manifest, ensure_ascii=False))

    checks = 0
    failures: list[str] = []

    def expect(cond: bool, name: str) -> None:
        nonlocal checks
        checks += 1
        if not cond:
            failures.append(name)

    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        base_fixture(root)
        expect(cmd_write(root) == 0, "write 初跑")
        errors, ports, _ = check_root(root)
        expect(not errors and len(ports) == 2, f"合法夹具应绿: {errors}")

        # 1) complete 少报覆盖数 / 缺 surface / 未知 surface
        p = root / "other-languages/c/port.json"
        c = json.loads(p.read_text(encoding="utf-8"))
        c["surfaces"]["k3"] = {"status": "complete", "covered": 1}
        p.write_text(json.dumps(c, ensure_ascii=False), encoding="utf-8")
        expect(any("complete" in e for e in check_root(root)[0]), "拒绝假 complete")
        c["surfaces"]["k3"] = {"status": "complete", "covered": 2}
        del c["surfaces"]["bulk"]
        p.write_text(json.dumps(c, ensure_ascii=False), encoding="utf-8")
        expect(any("不一致" in e for e in check_root(root)[0]), "拒绝漏 surface")
        c["surfaces"]["bulk"] = {"status": "out_of_scope", "covered": 0, "reason": "experimental"}
        c["surfaces"]["extra"] = {"status": "out_of_scope", "covered": 0, "reason": "x"}
        p.write_text(json.dumps(c, ensure_ascii=False), encoding="utf-8")
        expect(any("不一致" in e for e in check_root(root)[0]), "拒绝多 surface")

        # 2) partial 漏写 skipped / skipped 不存在 / 数量对不上
        base_fixture(root)
        p = root / "other-languages/asm/port.json"
        a = json.loads(p.read_text(encoding="utf-8"))
        a["surfaces"]["k3"] = {"status": "partial", "covered": 1, "gap": "缺"}
        p.write_text(json.dumps(a, ensure_ascii=False), encoding="utf-8")
        expect(any("skipped" in e for e in check_root(root)[0]), "partial 必须列 skipped")
        a["surfaces"]["k3"] = {"status": "partial", "covered": 1, "skipped": ["nope"], "gap": "缺"}
        p.write_text(json.dumps(a, ensure_ascii=False), encoding="utf-8")
        expect(any("不存在" in e for e in check_root(root)[0]), "skipped 必须是真 id")
        put(root, "interop/vectors/k3.json", json.dumps({
            "spec_version": "0.1.0", "profile": "k3", "encoding": "semantic",
            "vectors": [{"id": "k3.a"}, {"id": "k3.b"}, {"id": "k3.c"}],
        }))
        cp = root / "other-languages/c/port.json"
        cm = json.loads(cp.read_text(encoding="utf-8"))
        cm["surfaces"]["k3"] = {"status": "complete", "covered": 3}
        cp.write_text(json.dumps(cm, ensure_ascii=False), encoding="utf-8")
        a["surfaces"]["k3"] = {"status": "partial", "covered": 1, "skipped": ["k3.a"], "gap": "缺"}
        p.write_text(json.dumps(a, ensure_ascii=False), encoding="utf-8")
        expect(any("total - len(skipped)" in e for e in check_root(root)[0]), "覆盖数与 skipped 对账")

        # 3) 缺 port.json / 假 CI job / 生成表过期
        base_fixture(root)
        (root / "other-languages/java").mkdir()
        expect(any("port.json" in e for e in check_root(root)[0]), "新语言目录必须有 port.json")
        (root / "other-languages/java").rmdir()
        c = json.loads((root / "other-languages/c/port.json").read_text(encoding="utf-8"))
        c["ci_job"] = "nope"
        (root / "other-languages/c/port.json").write_text(json.dumps(c, ensure_ascii=False), encoding="utf-8")
        expect(any("conformance.yml" in e for e in check_root(root)[0]), "ci_job 必须存在")
        base_fixture(root)
        (root / "README.md").write_text(
            "# root\n\n<!-- OTHER-LANGUAGES:START -->\nstale\n<!-- OTHER-LANGUAGES:END -->\n",
            encoding="utf-8",
        )
        expect(any("生成表不是最新" in e for e in check_root(root)[0]), "README 表过期判红")
        cmd_write(root)
        expect(not check_root(root)[0], "--write 后应恢复绿")

    if failures:
        for name in failures:
            print(f"FAIL {name}")
        return 1
    print(f"other-languages gate self-test: {checks}/{checks} passed")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    root = args.root.resolve()
    if args.write:
        return cmd_write(root)
    return cmd_check(root)


if __name__ == "__main__":
    sys.exit(main())