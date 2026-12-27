#!/usr/bin/env python3
"""文档翻译完整性门：中文源文档 → 每种语言的完整镜像，拒绝半翻译 / 旧翻译。

布局（语言无关，新语言只加一个目录，不改脚本）：

  i18n/README.md             契约与流程
  i18n/excluded.json         不参与翻译的源文档 glob + 理由（历史 / 生成物 / 第三方）
  i18n/baseline.json         存量未翻译文档清单（棘轮：只许缩短，禁止新增）
  i18n/<lang>/manifest.json  语言清单：每篇已译文档的源文 / 译文 sha256
  i18n/<lang>/<source.md>    与源文档同相对路径的完整译文

判红项：
  · 语种目录缺 manifest、译文文件未登记、登记项缺译文；
  · 源或译文 sha256 与 manifest 不符（源文改了没重译，或译文改了没封存）；
  · 结构不一致：标题层级、段落 / 列表项 / 代码块 / 表格行列 / 引用块数量不同；
    代码块内容不同；本地链接和图片目标不同；行内代码 token 不同；
  · 目标语言残留检查（英文要求 forbid_han）：正文仍有成段中文或被替换成 TODO；
  · 源文档既不在任何语言译文里，也不在 baseline 里（新增文档必须提供完整译文）；
  · baseline 含有已翻译 / 已删除文档（陈旧欠账，必须收紧）。

用法：
  python3 scripts/docs_translation_gate.py                 # 检查
  python3 scripts/docs_translation_gate.py --seal en [DOC ...]
                                                           # 校验完整后封存摘要并收紧 baseline
  python3 scripts/docs_translation_gate.py --self-test     # 正例 + 反证
"""

from __future__ import annotations

import argparse
import fnmatch
import hashlib
import json
import posixpath
import re
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
I18N = "i18n"
MANIFEST = "manifest.json"
BASELINE = "baseline.json"
EXCLUDED = "excluded.json"
SHA_RE = re.compile(r"^[0-9a-f]{64}$")
LANG_RE = re.compile(r"^[a-z]{2,3}(?:-[A-Za-z0-9]{2,8})?$")
CJK_RUN = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]{6,}")
CJK_ANY = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")
PLACEHOLDER = re.compile(r"\b(?:TODO|TBD|FIXME)\b|待翻译|未翻译|TRANSLATION\s+PENDING", re.I)
INLINE_CODE = re.compile(r"`+([^`\n]+?)`+")
LINK = re.compile(r"(!?)\[([^\]]*)\]\(([^)\s]+)(?:\s+[\"'][^)]*[\"'])?\)")
FENCE = re.compile(r"^ {0,3}(`{3,}|~{3,})(.*)$")
HEADING = re.compile(r"^ {0,3}(#{1,6})(?:\s+|$)")
LIST = re.compile(r"^(\s*)(?:([-*+])|(\d+)([.)]))\s+")
SEP = re.compile(r"^\s*\|?\s*:?-+:?\s*(?:\|\s*:?-+:?\s*)+\|?\s*$")
HR = re.compile(r"^ {0,3}(?:(?:\*\s*){3,}|(?:-\s*){3,}|(?:_\s*){3,})$")


def _sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _read(path: Path) -> bytes:
    return path.read_bytes()


def _tracked_markdown(root: Path) -> list[str]:
    try:
        out = subprocess.run(
            ["git", "-C", str(root), "ls-files", "-z", "--", "*.md"],
            check=True, capture_output=True, timeout=30,
        ).stdout
        return sorted(p for p in out.decode("utf-8").split("\0") if p)
    except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
        skip = {"target", ".git", ".lake", "__pycache__", "node_modules"}
        return sorted(
            p.relative_to(root).as_posix() for p in root.rglob("*.md")
            if not any(part in skip for part in p.parts)
        )


def _load_json(path: Path, errors: list[str]) -> object | None:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        errors.append(f"{path.name}: 读不了: {exc}")
        return None


def _excluded(root: Path, candidates: list[str], errors: list[str]) -> set[str]:
    path = root / I18N / EXCLUDED
    data = _load_json(path, errors)
    if not isinstance(data, dict) or data.get("schema") != 1:
        errors.append(f"{I18N}/{EXCLUDED}: schema 必须为 1")
        return set()
    patterns = data.get("patterns")
    if not isinstance(patterns, list):
        errors.append(f"{I18N}/{EXCLUDED}: patterns 必须是数组")
        return set()
    out: set[str] = set()
    seen: set[str] = set()
    for entry in patterns:
        if not isinstance(entry, dict) or set(entry) != {"glob", "reason"}:
            errors.append(f"{I18N}/{EXCLUDED}: 每项必须恰有 glob/reason")
            continue
        glob, reason = entry["glob"], entry["reason"]
        if not isinstance(glob, str) or not glob or not isinstance(reason, str) or not reason.strip():
            errors.append(f"{I18N}/{EXCLUDED}: glob 必须非空且 reason 写清理由")
            continue
        if glob in seen:
            errors.append(f"{I18N}/{EXCLUDED}: glob 重复 {glob}")
            continue
        seen.add(glob)
        hits = {p for p in candidates if fnmatch.fnmatchcase(p, glob)}
        if not hits:
            errors.append(f"{I18N}/{EXCLUDED}: glob 没命中任何文档 {glob!r}（陈旧排除项）")
        out |= hits
    return out


def _corpus(root: Path, errors: list[str]) -> list[str]:
    all_md = _tracked_markdown(root)
    pool = [p for p in all_md if not p.startswith(I18N + "/")]
    excluded = _excluded(root, pool, errors)
    return sorted(p for p in pool if p not in excluded)


def _is_table_sep(line: str) -> bool:
    return bool(SEP.match(line)) or (line.count("|") >= 2 and bool(SEP.match("|" + line.strip("|") + "|")))


def _cells(line: str) -> int:
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|") and not s.endswith("\\|"):
        s = s[:-1]
    return len(re.split(r"(?<!\\)\|", s))


def _starts_block(lines: list[str], i: int) -> bool:
    line = lines[i]
    if FENCE.match(line) or HEADING.match(line) or HR.match(line) or LIST.match(line):
        return True
    if line.lstrip().startswith(">") or line.lstrip().startswith("<!--"):
        return True
    if "|" in line and i + 1 < len(lines) and _is_table_sep(lines[i + 1]):
        return True
    return bool(re.match(r"^ {0,3}<[A-Za-z!/]", line))


def _blocks(text: str) -> list[tuple]:
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    out: list[tuple] = []
    i, n = 0, len(lines)
    while i < n:
        line = lines[i]
        if not line.strip():
            i += 1
            continue
        m = FENCE.match(line)
        if m:
            fence, info = m.group(1), m.group(2).strip().lower()
            ch, size = fence[0], len(fence)
            body: list[str] = []
            j = i + 1
            while j < n:
                s = lines[j].lstrip()
                if s.startswith(ch * size) and not s.lstrip(ch).strip():
                    break
                body.append(lines[j].rstrip())
                j += 1
            out.append(("code", info, len(body), sum(1 for b in body if b.strip())))
            i = j + 1
            continue
        m = HEADING.match(line)
        if m:
            out.append(("heading", len(m.group(1))))
            i += 1
            continue
        if HR.match(line):
            out.append(("hr",))
            i += 1
            continue
        if "|" in line and i + 1 < n and _is_table_sep(lines[i + 1]):
            rows: list[int] = []
            j = i
            while j < n and lines[j].strip() and "|" in lines[j]:
                if not _is_table_sep(lines[j]):
                    rows.append(_cells(lines[j]))
                j += 1
            out.append(("table", tuple(rows)))
            i = j
            continue
        if line.lstrip().startswith(">"):
            inner: list[str] = []
            j = i
            while j < n and lines[j].lstrip().startswith(">"):
                s = lines[j].lstrip()[1:]
                inner.append(s[1:] if s.startswith(" ") else s)
                j += 1
            out.append(("quote", tuple(_blocks("\n".join(inner)))))
            i = j
            continue
        if LIST.match(line):
            items: list[tuple] = []
            j = i
            while j < n:
                s = lines[j]
                if not s.strip():
                    k = j + 1
                    if k < n and (LIST.match(lines[k]) or lines[k].startswith(("  ", "\t"))):
                        j += 1
                        continue
                    break
                lm = LIST.match(s)
                if lm:
                    ordered = lm.group(3) is not None
                    items.append(("item", len(lm.group(1)), "ordered" if ordered else "bullet"))
                elif items and not _starts_block(lines, j):
                    pass  # 列表项的懒续行（源文档常见）
                elif not s.startswith(("  ", "\t")):
                    break
                j += 1
            out.append(("list", tuple(items)))
            i = j
            continue
        if line.lstrip().startswith("<!--"):
            j = i
            while j < n and "-->" not in lines[j]:
                j += 1
            i = j + 1
            continue
        if re.match(r"^ {0,3}<[A-Za-z!/]", line):
            j = i
            while j < n and lines[j].strip():
                j += 1
            out.append(("html",))
            i = j
            continue
        j = i
        while j < n and lines[j].strip() and (j == i or not _starts_block(lines, j)):
            j += 1
        out.append(("paragraph",))
        i = j
    return out


def _outside_fences(text: str) -> str:
    """去掉围栏代码块与 HTML 注释，保留行内代码 / 链接。"""
    out: list[str] = []
    lines = text.replace("\r\n", "\n").split("\n")
    i, n = 0, len(lines)
    while i < n:
        m = FENCE.match(lines[i])
        if m:
            ch, size = m.group(1)[0], len(m.group(1))
            i += 1
            while i < n:
                s = lines[i].lstrip()
                i += 1
                if s.startswith(ch * size) and not s.lstrip(ch).strip():
                    break
            continue
        out.append(lines[i])
        i += 1
    return re.sub(r"<!--.*?-->", "", "\n".join(out), flags=re.S)


def _prose(text: str) -> str:
    """去掉围栏代码块、HTML 注释、行内代码与 URL 后的正文，供残留语言检查。"""
    joined = INLINE_CODE.sub(" ", _outside_fences(text))
    return re.sub(r"https?://\S+", " ", joined)


def _inline_tokens(text: str) -> Counter:
    tokens = Counter(t.strip() for t in INLINE_CODE.findall(_outside_fences(text)))
    # 纯中文的反引号标签（如 `门`）允许随译文改写；命令/标识符类 token 必须原样保留。
    return Counter({k: v for k, v in tokens.items() if not CJK_ANY.search(k)})


def _links(text: str) -> tuple[Counter, Counter]:
    prose = _outside_fences(text)
    local: Counter = Counter()
    external: Counter = Counter()
    for bang, _label, target in LINK.findall(prose):
        target = target.strip()
        if target.startswith(("http://", "https://", "mailto:", "#")):
            external[(bang, target)] += 1
        else:
            local[(bang, target)] += 1
    return local, external


def _resolve(doc: str, target: str) -> str:
    path = target.split("#", 1)[0]
    return posixpath.normpath(posixpath.join(posixpath.dirname(doc), path))


def _normalize_links(doc: str, local: Counter, lang: str, translated: bool) -> Counter:
    prefix = f"{I18N}/{lang}/"
    out: Counter = Counter()
    for (bang, target), count in local.items():
        path = _resolve(doc, target)
        if translated and path.startswith(prefix):
            # 译文可以指向同语种镜像文档；归一化成源文档路径再比对。
            path = path[len(prefix):]
        out[(bang, path)] += count
    return out


def _compare_structure(source: str, target: str, lang: str, doc: str, forbid_han: bool) -> list[str]:
    problems: list[str] = []
    sb, tb = _blocks(source), _blocks(target)
    if sb != tb:
        if len(sb) != len(tb):
            problems.append(f"块数量不同：源 {len(sb)} / 译文 {len(tb)}（疑似漏段或半翻译）")
        for idx, (a, b) in enumerate(zip(sb, tb)):
            if a != b:
                if a[0] != b[0]:
                    problems.append(f"第 {idx + 1} 块类型不同：源 {a[0]} / 译文 {b[0]}")
                elif a[0] == "heading":
                    problems.append(f"第 {idx + 1} 块标题层级不同：源 h{a[1]} / 译文 h{b[1]}")
                elif a[0] == "code":
                    problems.append(f"第 {idx + 1} 块代码块不一致（语言或行数被改）")
                elif a[0] == "table":
                    problems.append(f"第 {idx + 1} 张表格行列数不同：源 {a[1]} / 译文 {b[1]}")
                elif a[0] == "list":
                    problems.append(f"第 {idx + 1} 个列表项结构不同：源 {len(a[1])} 项 / 译文 {len(b[1])} 项")
                else:
                    problems.append(f"第 {idx + 1} 块结构不同")
                break
    s_local, s_ext = _links(source)
    t_local, t_ext = _links(target)
    target_doc = f"{I18N}/{lang}/{doc}"
    s_norm = _normalize_links(doc, s_local, lang, False)
    t_norm = _normalize_links(target_doc, t_local, lang, True)
    if s_norm != t_norm:
        problems.append("本地链接/图片目标与源文不同（漏链、改路径或漏图）")
    if s_ext != t_ext:
        problems.append("外部链接目标与源文不同（漏链或改 URL）")
    if _inline_tokens(source) != _inline_tokens(target):
        missing = _inline_tokens(source) - _inline_tokens(target)
        extra = _inline_tokens(target) - _inline_tokens(source)
        detail = []
        if missing:
            detail.append(f"缺 {list(missing)[:3]}")
        if extra:
            detail.append(f"多 {list(extra)[:3]}")
        problems.append("行内代码 token 不一致（漏掉命令/标识符）：" + "；".join(detail))
    prose = _prose(target)
    if PLACEHOLDER.search(prose):
        problems.append("译文含有 TODO/TBD/待翻译等占位符")
    if forbid_han:
        runs = CJK_RUN.findall(prose)
        cjk = CJK_ANY.findall(prose)
        total = max(1, len(re.sub(r"\s", "", prose)))
        if runs:
            problems.append(f"译文正文残留成段中文：{runs[0][:24]!r}（{len(runs)} 处）")
        elif len(cjk) / total > 0.02:
            problems.append(f"译文正文中文占比 {len(cjk) / total:.1%} 超过 2%")
    return problems


def _manifest_errors(lang_dir: Path, data: object, errors: list[str]) -> dict:
    where = lang_dir.relative_to(lang_dir.parents[1]).as_posix()
    if not isinstance(data, dict):
        errors.append(f"{where}/{MANIFEST}: 必须是对象")
        return {}
    allowed = {"schema", "language", "name", "forbid_han", "translations"}
    unknown = set(data) - allowed
    if unknown:
        errors.append(f"{where}/{MANIFEST}: 未知字段 {sorted(unknown)}")
    if data.get("schema") != 1:
        errors.append(f"{where}/{MANIFEST}: schema 必须为 1")
    lang = data.get("language")
    if not isinstance(lang, str) or not LANG_RE.match(lang) or lang != lang_dir.name:
        errors.append(f"{where}/{MANIFEST}: language 必须等于目录名 {lang_dir.name!r} 且为合法语言码")
    if not isinstance(data.get("name"), str) or not data.get("name", "").strip():
        errors.append(f"{where}/{MANIFEST}: name 必须非空")
    if "forbid_han" in data and not isinstance(data["forbid_han"], bool):
        errors.append(f"{where}/{MANIFEST}: forbid_han 必须是布尔值")
    tr = data.get("translations")
    if not isinstance(tr, dict):
        errors.append(f"{where}/{MANIFEST}: translations 必须是对象")
        return {}
    return tr


def check(root: Path) -> tuple[list[str], dict]:
    errors: list[str] = []
    corpus = _corpus(root, errors)
    corpus_set = set(corpus)
    base_path = root / I18N / BASELINE
    base_data = _load_json(base_path, errors)
    baseline: list[str] = []
    if isinstance(base_data, dict) and base_data.get("schema") == 1 and isinstance(base_data.get("untranslated"), list):
        baseline = base_data["untranslated"]
    else:
        errors.append(f"{I18N}/{BASELINE}: 必须是 schema=1 且含 untranslated 数组")
    if len(baseline) != len(set(baseline)):
        errors.append(f"{I18N}/{BASELINE}: 有重复路径")
    i18n = root / I18N
    lang_dirs = sorted(p for p in i18n.iterdir() if p.is_dir()) if i18n.is_dir() else []
    if not lang_dirs:
        errors.append(f"{I18N}: 没有任何语言目录")
    baseline_set = {p for p in baseline if isinstance(p, str)}
    translated_any: set[str] = set()
    summary: dict[str, int] = {}
    for lang_dir in lang_dirs:
        lang = lang_dir.name
        mpath = lang_dir / MANIFEST
        if not mpath.is_file():
            errors.append(f"{I18N}/{lang}: 缺 {MANIFEST}")
            continue
        data = _load_json(mpath, errors)
        tr = _manifest_errors(lang_dir, data, errors)
        forbid_han = bool(data.get("forbid_han", False)) if isinstance(data, dict) else False
        seen_targets: set[Path] = set()
        if isinstance(data, dict) and data.get("translations") == {}:
            errors.append(f"{I18N}/{lang}/{MANIFEST}: translations 至少要有一篇完整译文")
        lang_translated = {k for k in tr if isinstance(k, str)}
        for p in sorted(corpus_set - lang_translated - baseline_set):
            errors.append(f"{p}: 缺少 {lang} 完整译文，也未登记在 {I18N}/{BASELINE}")
        for src, meta in sorted(tr.items()):
            if src not in corpus_set:
                errors.append(f"{I18N}/{lang}/{MANIFEST}: {src} 不在源文档语料内")
                continue
            target_rel = f"{I18N}/{lang}/{src}"
            if not (root / target_rel).is_file():
                errors.append(f"{target_rel}: 清单登记了但译文文件不存在")
                continue
            seen_targets.add(root / target_rel)
            if not isinstance(meta, dict) or set(meta) != {"source_sha256", "target_sha256"}:
                errors.append(f"{I18N}/{lang}/{MANIFEST}: {src} 必须恰有 source_sha256/target_sha256")
                continue
            if not all(isinstance(meta[k], str) and SHA_RE.match(meta[k]) for k in meta):
                errors.append(f"{I18N}/{lang}/{MANIFEST}: {src} 摘要不是 sha256")
                continue
            src_bytes, tgt_bytes = _read(root / src), _read(root / target_rel)
            if _sha(src_bytes) != meta["source_sha256"]:
                errors.append(f"{target_rel}: 源文已变更（sha256 不符，译文需要更新后 --seal）")
            if _sha(tgt_bytes) != meta["target_sha256"]:
                errors.append(f"{target_rel}: 译文已变更但未 --seal（或文件被替换）")
            problems = _compare_structure(
                src_bytes.decode("utf-8", "replace"), tgt_bytes.decode("utf-8", "replace"),
                lang, src, forbid_han,
            )
            errors.extend(f"{target_rel}: {p}" for p in problems)
            translated_any.add(src)
        for p in sorted(lang_dir.rglob("*.md")):
            if p not in seen_targets:
                errors.append(f"{p.relative_to(root).as_posix()}: 未在 {I18N}/{lang}/{MANIFEST} 登记")
        summary[lang] = len(tr)
    for p in baseline:
        if not isinstance(p, str):
            errors.append(f"{I18N}/{BASELINE}: 路径必须是字符串")
            continue
        if p not in corpus_set:
            errors.append(f"{I18N}/{BASELINE}: {p} 不在源文档语料内（陈旧欠账）")
        elif p in translated_any:
            errors.append(f"{I18N}/{BASELINE}: {p} 已有完整译文却还在欠账里（--seal 收紧）")
    summary["corpus"] = len(corpus)
    summary["baseline"] = len(baseline)
    return errors, summary


def seal(root: Path, lang: str, docs: list[str] | None) -> list[str]:
    errors: list[str] = []
    corpus = _corpus(root, errors)
    corpus_set = set(corpus)
    lang_dir = root / I18N / lang
    mpath = lang_dir / MANIFEST
    if not mpath.is_file():
        return [f"{I18N}/{lang}: 缺 {MANIFEST}"]
    data = _load_json(mpath, errors)
    tr = _manifest_errors(lang_dir, data, errors)
    if errors:
        return errors
    assert isinstance(data, dict)
    targets = docs if docs else sorted(tr)
    if not targets:
        return ["--seal 需要至少一篇译文（manifest 为空或未指定文档）"]
    forbid_han = bool(data.get("forbid_han", False))
    new_tr = dict(tr)
    for src in targets:
        if src not in corpus_set:
            errors.append(f"{src}: 不在源文档语料内，不能封存")
            continue
        target = lang_dir / src
        if not target.is_file():
            errors.append(f"{I18N}/{lang}/{src}: 译文不存在")
            continue
        src_bytes, tgt_bytes = _read(root / src), _read(target)
        for p in _compare_structure(
            src_bytes.decode("utf-8", "replace"), tgt_bytes.decode("utf-8", "replace"),
            lang, src, forbid_han,
        ):
            errors.append(f"{I18N}/{lang}/{src}: {p}")
        new_tr[src] = {"source_sha256": _sha(src_bytes), "target_sha256": _sha(tgt_bytes)}
    if errors:
        return errors
    data["translations"] = dict(sorted(new_tr.items()))
    mpath.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    base_path = root / I18N / BASELINE
    base = _load_json(base_path, errors)
    if isinstance(base, dict) and isinstance(base.get("untranslated"), list):
        old = base["untranslated"]
        kept = sorted(p for p in old if p in corpus_set and p not in new_tr)
        base["untranslated"] = kept
        base_path.write_text(json.dumps(base, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return errors


def self_test() -> int:
    failures: list[str] = []
    checks = 0

    def expect(cond: bool, name: str) -> None:
        nonlocal checks
        checks += 1
        if not cond:
            failures.append(name)

    def put(root: Path, rel: str, text: str) -> None:
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")

    src_doc = (
        "# 标题\n\n段落 `trit` 与 [文档](docs/a.md)。\n\n## 小节\n\n"
        "- 第一项\n- 第二项\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n"
        "```rust\nfn main() {}\n```\n\n> 引用\n"
    )
    tgt_doc = (
        "# Title\n\nParagraph with `trit` and [docs](../../docs/a.md).\n\n## Section\n\n"
        "- First\n- Second\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n"
        "```rust\nfn main() {}\n```\n\n> Quote\n"
    )

    def fixture(root: Path) -> None:
        put(root, "README.md", src_doc)
        put(root, "docs/a.md", "# A\n")
        put(root, "i18n/README.md", "# Contract\n")
        put(root, "i18n/excluded.json", json.dumps({
            "schema": 1, "patterns": [{"glob": "docs/review/*", "reason": "历史快照"}],
        }, ensure_ascii=False))
        put(root, "docs/review/old.md", "# old\n")
        put(root, "i18n/en/manifest.json", json.dumps({
            "schema": 1, "language": "en", "name": "English", "forbid_han": True, "translations": {},
        }))
        put(root, "i18n/en/README.md", tgt_doc)
        put(root, "i18n/baseline.json", json.dumps({"schema": 1, "untranslated": ["README.md", "docs/a.md"]}))
        errs = seal(root, "en", ["README.md"])
        expect(not errs, f"合法译文封存失败：{errs}")

    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        fixture(root)
        errors, summary = check(root)
        expect(not errors, f"正例应绿：{errors}")
        expect(summary.get("corpus") == 2 and summary.get("en") == 1, "计数应正确")

        def mutate(rel: str, old: str, new: str, name: str) -> None:
            p = root / rel
            text = p.read_text(encoding="utf-8")
            assert old in text, f"夹具找不到 {old!r}"
            p.write_text(text.replace(old, new, 1), encoding="utf-8")
            errs, _ = check(root)
            expect(any(name in e for e in errs), f"应拦住：{name}（{errs[:2]}）")

        # 1) 漏段 / 漏块
        root2 = Path(td) / "漏段"
        fixture(root2)
        p = root2 / "i18n/en/README.md"
        p.write_text(tgt_doc.replace("> Quote\n", ""), encoding="utf-8")
        seal(root2, "en", ["README.md"])
        errs, _ = check(root2)
        expect(any("块数量不同" in e or "译文已变更" in e for e in errs), "漏段应判红")
        # 2) 代码块少一行
        root3 = Path(td) / "代码"
        fixture(root3)
        (root3 / "i18n/en/README.md").write_text(tgt_doc.replace("fn main() {}\n", ""), encoding="utf-8")
        errs = seal(root3, "en", ["README.md"])
        expect(any("代码块不一致" in e for e in errs), "代码块漏行应判红")
        # 3) 表格少一行
        root4 = Path(td) / "表格"
        fixture(root4)
        (root4 / "i18n/en/README.md").write_text(tgt_doc.replace("| 1 | 2 |\n", ""), encoding="utf-8")
        errs = seal(root4, "en", ["README.md"])
        expect(any("表格行列数不同" in e for e in errs), "少表格行应判红")
        # 4) 本地链接改错
        root5 = Path(td) / "链接"
        fixture(root5)
        (root5 / "i18n/en/README.md").write_text(tgt_doc.replace("../../docs/a.md", "../../docs/b.md"), encoding="utf-8")
        errs = seal(root5, "en", ["README.md"])
        expect(any("本地链接/图片目标" in e for e in errs), "改本地链接应判红")
        # 5) 行内代码漏掉
        root6 = Path(td) / "行内代码"
        fixture(root6)
        (root6 / "i18n/en/README.md").write_text(tgt_doc.replace("`trit`", "trit"), encoding="utf-8")
        errs = seal(root6, "en", ["README.md"])
        expect(any("行内代码 token" in e for e in errs), "漏行内代码应判红")
        # 6) 残留中文
        root7 = Path(td) / "残留中文"
        fixture(root7)
        (root7 / "i18n/en/README.md").write_text(tgt_doc.replace("Paragraph with", "这是一段没有翻译的中文 Paragraph with"), encoding="utf-8")
        errs = seal(root7, "en", ["README.md"])
        expect(any("残留成段中文" in e or "中文占比" in e for e in errs), "残余中文应判红")
        # 7) 源文变更后旧译文失效
        root8 = Path(td) / "源变更"
        fixture(root8)
        put(root8, "README.md", src_doc + "\n新段落\n")
        errs, _ = check(root8)
        expect(any("源文已变更" in e for e in errs), "源文变更应判红")
        # 8) 新文档未登记翻译也不在 baseline
        root9 = Path(td) / "新文档"
        fixture(root9)
        put(root9, "docs/new.md", "# New\n")
        errs, _ = check(root9)
        expect(any("缺少 en 完整译文" in e for e in errs), "新增未翻译文档应判红")
        # 9) baseline 含已翻译项（陈旧欠账）
        root10 = Path(td) / "陈旧基线"
        fixture(root10)
        put(root10, "i18n/baseline.json", json.dumps({"schema": 1, "untranslated": ["README.md", "docs/a.md"]}))
        errs, _ = check(root10)
        expect(any("已有完整译文却还在欠账" in e for e in errs), "陈旧 baseline 应判红")
        # 10) 未登记译文文件
        root11 = Path(td) / "未登记文件"
        fixture(root11)
        put(root11, "i18n/en/extra.md", "# Extra\n")
        errs, _ = check(root11)
        expect(any("未在 i18n/en/manifest.json 登记" in e for e in errs), "未登记译文应判红")
        # 11) 占位符
        root12 = Path(td) / "占位符"
        fixture(root12)
        (root12 / "i18n/en/README.md").write_text(tgt_doc.replace("Quote", "TODO"), encoding="utf-8")
        errs = seal(root12, "en", ["README.md"])
        expect(any("占位符" in e for e in errs), "TODO 占位应判红")
        # 12) 排除 glob 陈旧
        root13 = Path(td) / "陈旧排除"
        fixture(root13)
        put(root13, "i18n/excluded.json", json.dumps({
            "schema": 1, "patterns": [{"glob": "docs/review/*", "reason": "历史"}, {"glob": "nope/*", "reason": "无"}],
        }, ensure_ascii=False))
        errs, _ = check(root13)
        expect(any("没命中任何文档" in e for e in errs), "陈旧排除 glob 应判红")
        # 13) 译文改了但没重新 --seal
        root14 = Path(td) / "未封存改动"
        fixture(root14)
        put(root14, "i18n/en/README.md", tgt_doc.replace("Title", "Updated Title"))
        errs, _ = check(root14)
        expect(any("译文已变更但未 --seal" in e for e in errs), "未封存译文改动应判红")
        # 14) 新语言目录空 manifest 不能白嫖通过
        root15 = Path(td) / "空语种"
        fixture(root15)
        put(root15, "i18n/ja/manifest.json", json.dumps({
            "schema": 1, "language": "ja", "name": "日本語", "translations": {},
        }, ensure_ascii=False))
        errs, _ = check(root15)
        expect(any("至少要有一篇完整译文" in e for e in errs), "空语言清单应判红")
        expect(any("缺少 ja 完整译文" in e for e in errs), "其他语言缺译文应判红")

    for name in failures:
        print(f"FAIL {name}")
    if failures:
        return 1
    print(f"docs_translation_gate self-test: {checks}/{checks} passed")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--seal", nargs="+", metavar="ARG")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    root = args.root.resolve()
    if args.seal:
        lang, docs = args.seal[0], args.seal[1:]
        errors = seal(root, lang, docs)
        if errors:
            for err in errors:
                print(f"FAIL {err}")
            return 1
        print(f"OK sealed {lang}: {len(docs) if docs else 'all manifest docs'}；baseline 只收紧")
        return 0
    errors, summary = check(root)
    if errors:
        for err in errors:
            print(f"FAIL {err}")
        print(f"docs_translation_gate: {len(errors)} 个问题")
        return 1
    print(f"OK docs_translation_gate: corpus={summary['corpus']} baseline={summary['baseline']} "
          + " ".join(f"{k}={v}" for k, v in summary.items() if k not in {"corpus", "baseline"}))
    return 0


if __name__ == "__main__":
    sys.exit(main())