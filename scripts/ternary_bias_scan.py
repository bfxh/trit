#!/usr/bin/env python3
"""三值公开面扫描与公开 API 合约检查。

负责从 `crates/*/src/**/*.rs` 提取公开三值声明，并检查：
- 规范化签名基线（`scripts/ternary_api_baseline.json`）是否漂移；
- `api_evidence` 证据文件与符号是否仍然存在；
- 三值入参却返回 `bool` / `Option` / `Result` 的外泄候选与 allowlist。

台账结构校验、锚点复核和 CLI 留在 `ternary_bias_audit.py`。
"""

from __future__ import annotations

import hashlib
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
LEDGER = pathlib.Path("scripts/ternary_bias_ledger.json")
API_BASELINE = pathlib.Path("scripts/ternary_api_baseline.json")
MUTANT_DIR = pathlib.Path("scripts/mutants")

MARKER = re.compile(
    r"\b(?:Ternary\w*|TriVec|TriBit|TriValue|TriState|Tri[A-Z]\w*|B4|"
    r"Belnap\w*|K3|Ł3|F3|Balanced\w*|Trit\w*)\b"
)
PUBLIC_START = re.compile(r"^\s*pub\s+(?!\()")
PUBLIC_KINDS = (
    "fn", "struct", "enum", "type", "const", "trait", "use", "mod", "static",
)
FN_START = re.compile(r"^pub\s+(?:(?:const|async|unsafe)\s+)*fn\s+([A-Za-z_]\w*)")
DECL_START = re.compile(
    r"^pub\s+(?:(?:const|async|unsafe)\s+)*"
    r"(fn|struct|enum|type|const|trait|use|mod|static)\s+([A-Za-z_]\w*)"
)
FIELD_START = re.compile(r"^pub\s+([A-Za-z_]\w*)\s*:")
LEAK_RETURN = re.compile(r"\b(?:bool|Option|Result)\b")
SYMBOL_DECL = r"(?:fn|theorem|lemma|def|example|abbrev|inductive)"

EVIDENCE_KINDS = {"witness", "truth_table", "oracle", "spec"}
REQUIRED_EVIDENCE_KINDS = ("witness", "truth_table", "oracle")
LEAK_CATEGORIES = {"predicate", "fallible", "optional", "reviewed"}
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
        if not re.match(
            rf"^\s*pub\s+(?:(?:const|async|unsafe)\s+)*(?:{'|'.join(PUBLIC_KINDS)})\b",
            line,
        ):
            # 公开字段：pub name: Type,
            if not re.match(r"^\s*pub\s+[A-Za-z_][A-Za-z0-9_]*\s*:", line):
                i += 1
                continue
        start = i
        chunk = stripped
        # 字段与单行项直接收一行；多行签名拼到 `{` 或 `;`，最多 12 行。
        field_line = ":" in stripped and not re.search(
            r"\b(?:fn|struct|enum|type|trait|use|const|mod|static)\b", stripped
        )
        while (
            not field_line
            and "{" not in chunk
            and ";" not in chunk
            and i + 1 < len(lines)
            and i - start < 12
        ):
            nxt = lines[i + 1].strip()
            if not nxt or nxt.startswith(("//", "#[", "pub ", "}", ")")):
                break
            chunk += " " + nxt
            i += 1
        if MARKER.search(chunk):
            items.append((start + 1, " ".join(chunk.split())))
        i += 1
    return items


def normalized_signature(sig: str) -> str:
    """去掉单行函数体，只留公开签名；字段与其他声明保留整段声明。"""
    if FN_START.match(sig):
        return " ".join(sig.split("{", 1)[0].split())
    return " ".join(sig.split())


def signature_hash(sig: str) -> str:
    return hashlib.sha256(normalized_signature(sig).encode("utf-8")).hexdigest()[:16]


def item_key(relpath: str, sig: str, seen: dict[str, int]) -> str:
    decl = DECL_START.match(sig)
    if decl:
        kind, name = decl.group(1), decl.group(2)
    else:
        field = FIELD_START.match(sig)
        kind, name = "field", field.group(1) if field else "item"
    if kind == "use":
        token = hashlib.sha256(normalized_signature(sig).encode("utf-8")).hexdigest()[:8]
        base = f"{relpath}::use:{token}"
    else:
        base = f"{relpath}::{kind}:{name}"
    n = seen.get(base, 0) + 1
    seen[base] = n
    return base if n == 1 else f"{base}#{n}"


def scan_api(root: pathlib.Path) -> dict[str, dict]:
    """按文件路径收集公开三值声明，返回 key → 记录（签名完整，不截断）。"""
    records: dict[str, dict] = {}
    crates = root / "crates"
    if not crates.is_dir():
        return records
    for path in sorted(crates.glob("*/src/**/*.rs")):
        rel_parts = path.relative_to(root).parts
        if "tests" in rel_parts or path.name.endswith("_test.rs"):
            continue
        crate = rel_parts[1]
        relpath = path.relative_to(root).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        seen: dict[str, int] = {}
        for lineno, sig in public_items(text):
            key = item_key(relpath, sig, seen)
            record = {
                "crate": crate,
                "file": relpath,
                "line": lineno,
                "sig": sig,
                "hash": signature_hash(sig),
            }
            if key in records:
                records[f"{key}@{lineno}"] = record
            else:
                records[key] = record
    return records


def scan_surfaces(root: pathlib.Path) -> dict[str, list[tuple[str, int, str]]]:
    """按 crate 收集公开三值声明（按文件路径排序，输出稳定）。"""
    found: dict[str, list[tuple[str, int, str]]] = {}
    for rec in sorted(scan_api(root).values(), key=lambda r: (r["file"], r["line"])):
        found.setdefault(rec["crate"], []).append((rec["file"], rec["line"], rec["sig"]))
    return found


def load_api_baseline(root: pathlib.Path) -> tuple[dict[str, str] | None, list[str]]:
    path = root / API_BASELINE
    if not path.is_file():
        return None, [
            f"缺少 API 基线：{API_BASELINE}（恢复已提交的基线后再跑 --update-api-baseline）"
        ]
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return None, [f"{API_BASELINE} JSON 解析失败：{exc}"]
    problems: list[str] = []
    if not isinstance(data, dict) or data.get("schema") != 1:
        problems.append(f"{API_BASELINE}: schema 必须是 1 的对象")
    apis = data.get("apis") if isinstance(data, dict) else None
    if not isinstance(apis, dict):
        problems.append(f"{API_BASELINE}: 缺少 apis 对象")
        return None, problems
    clean: dict[str, str] = {}
    for key, digest in sorted(apis.items()):
        if not isinstance(key, str) or not isinstance(digest, str) or len(digest) != 16:
            problems.append(f"{API_BASELINE}: 条目格式错误：{key!r}")
        else:
            clean[key] = digest
    return (None if problems else clean), problems


def write_api_baseline(root: pathlib.Path, records: dict[str, dict]) -> None:
    payload = {
        "schema": 1,
        "note": "公开三值 API 签名基线：key → 规范化签名哈希；新增/改签名须先在 ternary_bias_ledger.json 的 api_evidence 登记证据。",
        "apis": {key: rec["hash"] for key, rec in sorted(records.items())},
    }
    (root / API_BASELINE).write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def validate_api_evidence(
    root: pathlib.Path, data: dict, records: dict[str, dict]
) -> tuple[set[str], list[str]]:
    evidence = data.get("api_evidence") if isinstance(data.get("api_evidence"), dict) else {}
    problems: list[str] = []
    kinds: set[str] = set()
    for key, spec in sorted(evidence.items()):
        if key not in records:
            problems.append(f"API 证据已过期（找不到对应公开 API）：{key}")
        if not isinstance(spec, dict):
            problems.append(f"api_evidence[{key}] 必须是对象")
            continue
        kind = spec.get("kind")
        if kind not in EVIDENCE_KINDS:
            problems.append(f"api_evidence[{key}]: kind={kind!r} 不在 {sorted(EVIDENCE_KINDS)}")
        else:
            kinds.add(kind)
        rel = spec.get("file")
        symbol = spec.get("symbol")
        note = spec.get("note")
        if not isinstance(note, str) or len(note.strip()) < 8:
            problems.append(f"api_evidence[{key}]: note 必须写明证据覆盖（至少 8 个字）")
        if not isinstance(symbol, str) or not re.match(r"^[A-Za-z_][\w.]*$", symbol):
            problems.append(f"api_evidence[{key}]: symbol 缺失或非法")
            symbol = None
        if not isinstance(rel, str) or not rel or rel.startswith("/") or "\\" in rel or ".." in pathlib.PurePosixPath(rel).parts:
            problems.append(f"api_evidence[{key}]: file 必须是仓库内相对路径")
            continue
        target = root / rel
        if not target.is_file():
            problems.append(f"api_evidence[{key}]: 证据文件不存在：{rel}")
            continue
        if symbol:
            text = target.read_text(encoding="utf-8", errors="replace")
            pattern = rf"\b{SYMBOL_DECL}\s+{re.escape(symbol)}\b"
            if not re.search(pattern, text):
                problems.append(f"api_evidence[{key}]: 文件 {rel} 中找不到符号 {symbol}")
    missing_kinds = sorted(set(REQUIRED_EVIDENCE_KINDS) - kinds)
    if missing_kinds:
        problems.append("API 证据缺少覆盖类型：" + "、".join(missing_kinds))
    return kinds, problems


def split_return(sig: str) -> tuple[str, str] | None:
    """按顶层括号深度找返回箭头，避免把 `Fn(&[Trit]) -> Trit` 里的箭头当返回。"""
    body = normalized_signature(sig).split(";", 1)[0]
    depth = 0
    for i, ch in enumerate(body):
        if ch in "([":
            depth += 1
        elif ch in ")]":
            depth = max(0, depth - 1)
        elif ch == "-" and i + 1 < len(body) and body[i + 1] == ">" and depth == 0:
            return body[:i], body[i + 2 :]
    return None


def leak_candidates(records: dict[str, dict]) -> dict[str, dict]:
    """接受三值输入却返回 bool/Option/Result 的公开函数。"""
    hits: dict[str, dict] = {}
    for key, rec in records.items():
        sig = normalized_signature(rec["sig"])
        if not FN_START.match(sig):
            continue
        parts = split_return(sig)
        if parts is None:
            continue
        params, ret = parts
        if MARKER.search(params) and LEAK_RETURN.search(ret):
            hits[key] = rec
    return hits


def baseline_drift(
    records: dict[str, dict], baseline: dict[str, str]
) -> tuple[list[str], list[str], list[str]]:
    added = sorted(set(records) - set(baseline))
    removed = sorted(set(baseline) - set(records))
    changed = sorted(
        key for key in set(records) & set(baseline) if records[key]["hash"] != baseline[key]
    )
    return added, changed, removed


def api_gate_problems(root: pathlib.Path, data: dict, records: dict[str, dict]) -> list[str]:
    """API 证据、签名基线漂移与布尔外泄 allowlist 的红线检查。"""
    problems: list[str] = []
    _, evidence_problems = validate_api_evidence(root, data, records)
    problems.extend(evidence_problems)
    evidence = data.get("api_evidence") if isinstance(data.get("api_evidence"), dict) else {}
    baseline, baseline_problems = load_api_baseline(root)
    problems.extend(baseline_problems)
    if baseline is not None:
        added, changed, removed = baseline_drift(records, baseline)
        for key in added + changed:
            if key not in evidence:
                problems.append(f"新增/变更公开三值 API 缺证据：{key}")
        if added or changed or removed:
            problems.append(
                "公开三值 API 基线与源码不一致："
                f"新增 {len(added)}、签名变更 {len(changed)}、删除 {len(removed)}；"
                "补证据后运行 --update-api-baseline"
            )
    allow = data.get("leak_allowlist")
    if not isinstance(allow, dict):
        allow = {}
    leaks = leak_candidates(records)
    for key in sorted(set(leaks) - set(allow)):
        sig = normalized_signature(leaks[key]["sig"])
        problems.append(
            f"未登记的布尔/选项外泄：{key} :: {sig}；"
            "确属 predicate/fallible/optional 请在 leak_allowlist 写明类别与理由，否则改回三值返回"
        )
    for key in sorted(set(allow) - set(leaks)):
        problems.append(f"leak_allowlist 过期：{key} 已不是三值入参+bool/Option/Result 返回")
    return problems