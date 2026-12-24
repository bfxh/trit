#!/usr/bin/env python3
"""陈旧引用门：活跃文档与源码注释里点名的仓库路径必须存在，带行号的指针必须指得对。

为什么要有这个门：
  - 文档从 `docs/` 根目录搬进 `docs/positioning/` / `reference/` / `security/` 等子目录后，
    代码注释里的旧 `docs/...` 路径仍然读得通，却已经指不到文件；
  - Lean 证明注释里引用的 Rust 行号会随源码改动漂移，句子仍然通顺，没人会发现；
  - 现有 `scripts/doc_pointers.py` 只扫 markdown 的“行号指针 / 链接 / 索引”，
    管不到源码注释，也管不到只写了文件路径的反引号引用。

口径：
  - 活跃文档：根目录 `*.md` + `docs/**/*.md`，跳过 `scripts/doc_roles.txt` 里标成 record 的
    历史记录、`docs/review/` 与 `CHANGELOG.md`。
  - 源码注释/文档注释：`.rs` / `.py` / `.lean` / `.ps1` / `.sh` / `.js` / `.mjs` / `.ts` /
    `.c` / `.h` / `.go` / `.wgsl`；Python 只认 `#` 注释与 docstring，不把普通字符串字面量当引用。
  - 反引号里形如 `<仓库顶层目录>/.../name.ext` 的路径必须由仓库根解析到真实文件；
    顶层目录限定为 crates / scripts / tools / docs / lean / verus / playground / benchmarks /
    benches / .github。路径带 `:行号` 或 `:起-止` 时，源码注释里还要求行号在范围内，
    且紧邻的符号（如 `Layer::negate_row`、`Patch::diff`）在目标行上下 3 行里出现。
  - Lean 注释里的裸文件名行号指针（如 `net.rs:30`）一律判红：必须写仓库根相对路径。
  - 有意的历史记录 / 反例 / 外部仓引用，必须在同一行写明 `stale-ref-ok`；不设存量基线。

用法：
  python scripts/stale_refs.py
  python scripts/stale_refs.py --self-test
"""

from __future__ import annotations

import ast
import fnmatch
import io
import os
import pathlib
import re
import sys
import tempfile
import tokenize

ROOT = pathlib.Path(__file__).resolve().parents[1]
MARKER = "stale-ref-ok"
SKIP_DIRS = {"target", ".git", "node_modules", "dist", "build", ".lake"}
ROOT_DIRS = (
    "crates", "scripts", "tools", "docs", "lean", "verus",
    "playground", "benchmarks", "benches", ".github",
)
SOURCE_SUFFIXES = {
    ".rs", ".py", ".lean", ".ps1", ".sh", ".js", ".mjs", ".ts", ".tsx",
    ".c", ".h", ".go", ".wgsl",
}
PATH_EXTS = (
    "rs|py|md|json|toml|sh|ps1|lean|wgsl|yml|yaml|txt|js|mjs|ts|tsx|c|h|go|"
    "html|css|svg|png|csv"
)
PATH_POINTER_RE = re.compile(
    r"^((?:" + "|".join(re.escape(d) for d in ROOT_DIRS) + r")/"
    r"[A-Za-z0-9_./\-]+\.(?:" + PATH_EXTS + r"))(?::(\d+)(?:-(\d+))?)?$"
)
BARE_LINE_RE = re.compile(r"^[A-Za-z0-9_.\-]+\.(?:" + PATH_EXTS + r"):\d+(?:-\d+)?$")
BACKTICK = re.compile(r"`([^`\n]+)`")
SYMBOL_RE = re.compile(
    r"^([A-Za-z_][A-Za-z0-9_]*(?:::[A-Za-z_][A-Za-z0-9_]*)+|[A-Za-z_][A-Za-z0-9_]+)"
    r"(?:\(\))?(?:\s*:\s*[^`]+)?$"
)
STOPWORDS = {
    "true", "false", "bool", "self", "none", "some", "mut", "pub", "fn",
    "let", "use", "mod", "struct", "impl", "enum", "type", "str", "usize",
}


def record_globs(root: pathlib.Path) -> list[str]:
    path = root / "scripts" / "doc_roles.txt"
    globs: list[str] = []
    if not path.is_file():
        return globs
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        text = line.strip()
        if not text or text.startswith("#"):
            continue
        parts = text.split(None, 2)
        if len(parts) >= 2 and parts[1] == "record":
            globs.append(parts[0])
    return globs


def is_record(rel: str, globs: list[str]) -> bool:
    if rel == "CHANGELOG.md" or rel.startswith("docs/review/"):
        return True
    return any(fnmatch.fnmatch(rel, pattern) for pattern in globs)


def scanned_docs(root: pathlib.Path) -> list[pathlib.Path]:
    globs = record_globs(root)
    files = sorted(root.glob("*.md")) + sorted((root / "docs").rglob("*.md"))
    out = []
    for path in files:
        rel = path.relative_to(root).as_posix()
        if not is_record(rel, globs):
            out.append(path)
    return out


def scanned_sources(root: pathlib.Path) -> list[pathlib.Path]:
    out: list[pathlib.Path] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for filename in filenames:
            path = pathlib.Path(dirpath) / filename
            if path.suffix in SOURCE_SUFFIXES:
                out.append(path)
    return out


def python_comments_and_docstrings(text: str) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    lines = text.splitlines()
    try:
        for token in tokenize.generate_tokens(io.StringIO(text).readline):
            if token.type == tokenize.COMMENT:
                out.append((token.start[0], token.string))
    except (tokenize.TokenError, IndentationError, SyntaxError):
        for number, line in enumerate(lines, start=1):
            if line.lstrip().startswith("#"):
                out.append((number, line))
    try:
        tree = ast.parse(text)
    except SyntaxError:
        return out
    for node in ast.walk(tree):
        body = getattr(node, "body", None)
        if not isinstance(body, list) or not body:
            continue
        first = body[0]
        if not isinstance(first, ast.Expr):
            continue
        value = first.value
        if not isinstance(value, ast.Constant) or not isinstance(value.value, str):
            continue
        start = getattr(first, "lineno", 0)
        end = getattr(first, "end_lineno", start)
        for number in range(start, end + 1):
            if 1 <= number <= len(lines):
                out.append((number, lines[number - 1]))
    return out


def c_like_comments(text: str) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    depth = 0
    for number, line in enumerate(text.splitlines(), start=1):
        stripped = line.lstrip()
        if depth > 0:
            out.append((number, line))
            depth += line.count("/*") - line.count("*/")
        elif stripped.startswith("//"):
            out.append((number, line))
        elif stripped.startswith("/*"):
            out.append((number, line))
            depth = line.count("/*") - line.count("*/")
    return out


def lean_comments(text: str) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    depth = 0
    for number, line in enumerate(text.splitlines(), start=1):
        if depth > 0:
            out.append((number, line))
            depth += line.count("/-") - line.count("-/")
            continue
        line_comment = line.find("--")
        block = line.find("/-")
        if block >= 0 and (line_comment < 0 or block < line_comment):
            out.append((number, line[block:]))
            depth = line[block:].count("/-") - line[block:].count("-/")
        elif line_comment >= 0:
            out.append((number, line[line_comment:]))
    return out


def powershell_comments(text: str) -> list[tuple[int, str]]:
    out: list[tuple[int, str]] = []
    in_block = False
    for number, line in enumerate(text.splitlines(), start=1):
        stripped = line.lstrip()
        if in_block:
            out.append((number, line))
            if "#>" in line:
                in_block = False
        elif stripped.startswith("<#"):
            out.append((number, line))
            in_block = "#>" not in line
        elif stripped.startswith("#"):
            out.append((number, line))
    return out


def comment_lines(path: pathlib.Path, text: str) -> list[tuple[int, str]]:
    if path.suffix == ".py":
        return python_comments_and_docstrings(text)
    if path.suffix == ".lean":
        return lean_comments(text)
    if path.suffix == ".ps1":
        return powershell_comments(text)
    if path.suffix == ".sh":
        return [
            (number, line)
            for number, line in enumerate(text.splitlines(), start=1)
            if line.lstrip().startswith("#")
        ]
    return c_like_comments(text)


def build_suggestions(root: pathlib.Path) -> dict[str, list[str]]:
    by_name: dict[str, list[str]] = {}
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for filename in filenames:
            path = pathlib.Path(dirpath) / filename
            rel = path.relative_to(root).as_posix()
            by_name.setdefault(filename, []).append(rel)
    return by_name


def symbol_from(content: str) -> str | None:
    match = SYMBOL_RE.fullmatch(content.strip())
    if not match:
        return None
    name = match.group(1).split("::")[-1]
    return None if name in STOPWORDS else name


def scan_line_ref(
    rel: str,
    lineno: int,
    token: str,
    raw: str,
    start: int,
    end: int,
    root: pathlib.Path,
    spans: list[tuple[int, int, str]],
    cache: dict[pathlib.Path, list[str]],
    check_lines: bool,
) -> list[str]:
    target = root / raw
    if not target.is_file():
        return []
    if not check_lines or start == 0:
        return []
    if target not in cache:
        cache[target] = target.read_text(encoding="utf-8", errors="replace").splitlines()
    lines = cache[target]
    finish = end or start
    if start < 1 or finish > len(lines) or finish < start:
        return [
            f"{rel}:{lineno} 行号越界 `{token}` —— {raw} 只有 {len(lines)} 行"
        ]
    problems: list[str] = []
    for other_start, other_end, other in spans:
        if (other_end <= start and start - other_end <= 35) or (
            other_start >= end and other_start - end <= 45
        ):
            symbol = symbol_from(other)
            if not symbol:
                continue
            window = "\n".join(lines[max(0, start - 4) : min(len(lines), finish + 3)])
            if symbol not in window:
                problems.append(
                    f"{rel}:{lineno} 行号漂了 `{token}` —— 旁边写着 `{other}`，"
                    f"但 {raw} 第 {start} 行上下 3 行里没有 `{symbol}`"
                )
    return problems


def scan_comment_line(
    rel: str,
    lineno: int,
    snippet: str,
    full_line: str,
    root: pathlib.Path,
    by_name: dict[str, list[str]],
    cache: dict[pathlib.Path, list[str]],
    check_lines: bool,
) -> list[str]:
    if MARKER in full_line:
        return []
    matches = list(BACKTICK.finditer(snippet))
    spans = [(m.start(), m.end(), m.group(1)) for m in matches]
    problems: list[str] = []
    for start, end, content in spans:
        token = content.strip()
        match = PATH_POINTER_RE.fullmatch(token)
        if match:
            raw = match.group(1)
            line_start = int(match.group(2)) if match.group(2) else 0
            line_end = int(match.group(3)) if match.group(3) else line_start
            target = root / raw
            if not target.is_file():
                candidates = by_name.get(pathlib.Path(raw).name, [])
                hint = ""
                if len(candidates) == 1:
                    hint = f"（现在在 `{candidates[0]}`）"
                elif candidates:
                    hint = "（候选：" + "、".join(f"`{c}`" for c in candidates[:3]) + "）"
                problems.append(f"{rel}:{lineno} 旧路径 `{token}` 不存在{hint}")
                continue
            problems += scan_line_ref(
                rel, lineno, token, raw, line_start, line_end, root, spans, cache, check_lines
            )
        elif rel.endswith(".lean") and BARE_LINE_RE.fullmatch(token):
            problems.append(
                f"{rel}:{lineno} 裸文件名指针 `{token}` 必须写成仓库根相对路径"
            )
    return problems


def scan_files(root: pathlib.Path) -> tuple[int, int, list[str]]:
    by_name = build_suggestions(root)
    cache: dict[pathlib.Path, list[str]] = {}
    problems: list[str] = []
    docs = scanned_docs(root)
    for path in docs:
        rel = path.relative_to(root).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        fenced = False
        for lineno, line in enumerate(text.splitlines(), start=1):
            if line.lstrip().startswith("```"):
                fenced = not fenced
                continue
            if fenced:
                continue
            problems += scan_comment_line(
                rel, lineno, line, line, root, by_name, cache, check_lines=False
            )
    sources = scanned_sources(root)
    for path in sources:
        rel = path.relative_to(root).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        lines = text.splitlines()
        for lineno, snippet in comment_lines(path, text):
            full = lines[lineno - 1] if 1 <= lineno <= len(lines) else snippet
            problems += scan_comment_line(
                rel, lineno, snippet, full, root, by_name, cache, check_lines=True
            )
    return len(docs), len(sources), problems


def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if "--self-test" in argv:
        return self_test()
    doc_count, source_count, problems = scan_files(ROOT)
    print(
        f"陈旧引用门：扫 {doc_count} 个活跃文档 / {source_count} 个源码文件，"
        f"命中 {len(problems)} 处"
    )
    for problem in problems:
        print(f"  拦：{problem}")
    if problems:
        print(f"FAIL 拦 {len(problems)} 条")
        return 1
    print("OK 活跃文档与源码注释里的仓库路径都指得到、带行号的指针都对得上")
    return 0


def self_test() -> int:
    root = pathlib.Path(tempfile.mkdtemp(prefix="stale-refs-"))
    (root / "scripts").mkdir()
    (root / "docs" / "reference").mkdir(parents=True)
    (root / "docs" / "research").mkdir(parents=True)
    (root / "scripts" / "doc_roles.txt").write_text(
        "docs/research/** record 研究记录\n", encoding="utf-8"
    )
    (root / "docs" / "real.md").write_text("# real\n", encoding="utf-8")
    (root / "docs" / "reference" / "moved.md").write_text(
        "# moved\n" + "filler\n" * 10 + "fn with_bias_f32() {}\n", encoding="utf-8"
    )
    (root / "docs" / "research" / "old.md").write_text(
        "历史：`docs/old.md` 不存在也没事。\n", encoding="utf-8"
    )
    ok = True

    def expect(label: str, bad: list[str], want: str | None) -> None:
        nonlocal ok
        good = (not bad) if want is None else any(want in item for item in bad)
        print(("ok   " if good else "FAIL ") + label)
        ok = ok and good

    def check_doc(text: str) -> list[str]:
        (root / "docs" / "case.md").write_text(text, encoding="utf-8")
        return scan_files(root)[2]

    expect("正例：真实路径通过", check_doc("见 `docs/real.md`。\n"), None)
    expect(
        "反证 1：旧文档路径不存在（给出现址提示）",
        check_doc("见 `docs/moved.md`。\n"),
        "旧路径 `docs/moved.md` 不存在（现在在 `docs/reference/moved.md`）",
    )
    expect(
        "反证 2：历史/反例可显式标 stale-ref-ok",
        check_doc("反例：`docs/old.md` 已搬走。<!-- stale-ref-ok: 规则反例 -->\n"),
        None,
    )
    expect(
        "正例 2：record 文档不拦",
        scan_files(root)[2],
        None,
    )
    (root / "src").mkdir()
    (root / "src" / "lib.rs").write_text(
        "//! 设计见 `docs/old.md`。\n//! 正确见 `docs/reference/moved.md`。\n", encoding="utf-8"
    )
    expect("反证 3：源码注释里的旧路径", scan_files(root)[2], "src/lib.rs:1")
    (root / "src" / "lib.rs").write_text(
        "//! 符号 `Layer::with_bias_f32`（`docs/reference/moved.md:12`）\n", encoding="utf-8"
    )
    expect("正例 3：行号 + 邻近符号对得上", scan_files(root)[2], None)
    (root / "src" / "lib.rs").write_text(
        "//! 符号 `Layer::with_bias_f32`（`docs/reference/moved.md:1`）\n", encoding="utf-8"
    )
    expect("反证 4：行号漂了（邻近符号不在窗口）", scan_files(root)[2], "行号漂了")
    (root / "src" / "lib.rs").write_text(
        "//! 指针 `docs/reference/moved.md:99`\n", encoding="utf-8"
    )
    expect("反证 5：行号越界", scan_files(root)[2], "行号越界")
    (root / "src" / "lib.rs").write_text(
        "//! Lean 同款：`new.rs:3`\n", encoding="utf-8"
    )
    (root / "src" / "Proof.lean").write_text(
        "/- 指向 `net.rs:30`。 -/\n", encoding="utf-8"
    )
    expect("反证 6：Lean 注释裸文件名指针", scan_files(root)[2], "裸文件名指针")
    (root / "src" / "Proof.lean").write_text(
        "/- 指向 `docs/reference/moved.md:12` 的 `with_bias_f32`。 -/\n", encoding="utf-8"
    )
    expect("正例 4：Lean 块注释里的完整路径指针", scan_files(root)[2], None)
    (root / "src" / "impl.py").write_text(
        'def f():\n    """见 `docs/old.md`"""\n    return "`docs/old.md`"\n', encoding="utf-8"
    )
    problems = scan_files(root)[2]
    expect(
        "反证 7：Python docstring 算注释，普通字符串不算",
        problems,
        "src/impl.py:2",
    )
    expect(
        "反证 7b：普通字符串里的路径不误报",
        [p for p in problems if ":3" in p],
        None,
    )
    print("自测结论：" + ("绿" if ok else "红"))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))