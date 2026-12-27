#!/usr/bin/env python3
"""非 Rust 职责面门：把「上帝对象」棘轮扩到其它语言，不只卡行数。

口径：Python/JS 看模块公开声明与 class 公开方法；Lean 看公开顶层声明、structure/class
字段与 inductive 构造子；PowerShell/Shell/Go/WGSL/C 看模块内函数声明数。注释/字符串先词法
清洗；模块新上限见 `MODULE_LIMITS`，新类型上限 `TYPE_LIMIT=16`（与 Rust 职责面同一口径）。
存量按当前值冻结、只降不升，`--update` 永不抬高；解析失败 fail-closed。
红：GREW（超台账）/ UNCAPPED（未登记）/ OVER（未登记且超上限）/ PARSE（解析失败）；
提醒：STALE（变瘦）/ ORPHAN（台账条目消失）。

用法：`python scripts/god_object_surface_nonrust.py [--update | --self-test]`
"""

from __future__ import annotations

import ast
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / "scripts" / "god_object_surface_nonrust.json"

# 新文件的模块级公开职责上限（按扩展名）。存量超限条目冻结在当前值。
MODULE_LIMITS = {
    ".py": 32,
    ".lean": 64,
    ".ps1": 32,
    ".js": 32,
    ".mjs": 32,
    ".cjs": 32,
    ".ts": 32,
    ".tsx": 32,
    ".sh": 32,
    ".go": 32,
    ".wgsl": 32,
    ".c": 32,
    ".h": 32,
}
# 新类型首次登记的职责面上限（与 Rust `god_object_surface` 的 16 对齐）。
TYPE_LIMIT = 16

EXCLUDE_DIRS = {
    "target",
    ".git",
    ".lake",
    "__pycache__",
    "node_modules",
    ".venv",
    "venv",
    "vendor",
    "third_party",
}


def strip_like(
    text: str,
    *,
    line: str = "",
    block: tuple[str, str] | None = None,
    nested: bool = False,
    quotes: str = "",
) -> str:
    """把注释/字符串替换成等长空白（保留换行），供词法级计数。"""
    out: list[str] = []
    i = 0
    n = len(text)
    depth = 0
    quote = ""
    while i < n:
        ch = text[i]
        if depth:
            if nested and block and text.startswith(block[0], i):
                depth += 1
                out.append(" " * len(block[0]))
                i += len(block[0])
            elif block and text.startswith(block[1], i):
                depth -= 1
                out.append(" " * len(block[1]))
                i += len(block[1])
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
            continue
        if quote:
            if ch == "\\" and i + 1 < n:
                out.append("  ")
                i += 2
                continue
            if ch == quote:
                quote = ""
                out.append(" ")
                i += 1
                continue
            out.append("\n" if ch == "\n" else " ")
            i += 1
            continue
        if block and text.startswith(block[0], i):
            depth = 1
            out.append(" " * len(block[0]))
            i += len(block[0])
            continue
        if line and text.startswith(line, i):
            j = text.find("\n", i)
            if j < 0:
                out.append(" " * (n - i))
                i = n
            else:
                out.append(" " * (j - i))
                i = j
            continue
        if quotes and ch in quotes:
            quote = ch
            out.append(" ")
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def _module_counts_python(rel: str, text: str, errors: list[str]) -> dict[str, int]:
    try:
        tree = ast.parse(text)
    except SyntaxError as exc:
        errors.append(f"{rel}: Python 解析失败: {exc}")
        return {}
    out = {f"{rel}::module::public": 0}
    public = 0
    for node in tree.body:
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            if not node.name.startswith("_"):
                public += 1
        elif isinstance(node, ast.ClassDef):
            if not node.name.startswith("_"):
                public += 1
            methods = sum(
                1
                for child in node.body
                if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef))
                and not child.name.startswith("_")
            )
            out[f"{rel}::class::{node.name}"] = methods
    out[f"{rel}::module::public"] = public
    return out


def _module_counts_powershell(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(text, line="#", block=("<#", "#>"), quotes="\"'")
    funcs = re.findall(r"(?im)^\s*(?:function|filter)\s+([A-Za-z_][\w-]*)", clean)
    return {f"{rel}::module::functions": len(funcs)}


def _js_class_methods(body: str) -> int:
    methods = 0
    depth = 1
    for line in body.splitlines():
        before = depth
        if before == 1:
            m = re.match(
                r"^\s*(?:static\s+)?(?:async\s+)?(?:get\s+|set\s+)?"
                r"(#?[A-Za-z_$][\w$]*)\s*(?:<[^>]*>)?\s*\([^)]*\)\s*\{",
                line,
            )
            if m:
                name = m.group(1)
                if name != "constructor" and not name.startswith(("#", "_")):
                    methods += 1
        depth += line.count("{") - line.count("}")
    return methods


def _module_counts_js(rel: str, text: str, errors: list[str]) -> dict[str, int]:
    clean = strip_like(
        text, line="//", block=("/*", "*/"), quotes="\"'`"
    )
    out: dict[str, int] = {}
    for m in re.finditer(
        r"(?m)^[ \t]*(?:export\s+(?:default\s+)?)?class\s+([A-Za-z_$][\w$]*)[^{]*\{",
        clean,
    ):
        name = m.group(1)
        start = m.end() - 1
        depth = 0
        end = -1
        for idx in range(start, len(clean)):
            if clean[idx] == "{":
                depth += 1
            elif clean[idx] == "}":
                depth -= 1
                if depth == 0:
                    end = idx
                    break
        if end < 0:
            errors.append(f"{rel}: JS class {name} 花括号不闭合")
            continue
        key = f"{rel}::class::{name}"
        suffix = 2
        while key in out:
            key = f"{rel}::class::{name}#{suffix}"
            suffix += 1
        out[key] = _js_class_methods(clean[start + 1 : end])

    top_patterns = (
        r"^(?:export\s+(?:default\s+)?)?(?:async\s+)?function\s+[A-Za-z_$][\w$]*",
        r"^(?:export\s+(?:default\s+)?)?class\s+[A-Za-z_$][\w$]*",
        r"^export\s+(?:const|let|var)\s+[A-Za-z_$][\w$]*",
        r"^(?:export\s+)?(?:const|let|var)\s+[A-Za-z_$][\w$]*\s*=\s*"
        r"(?:async\s*)?(?:\([^)]*\)|[A-Za-z_$][\w$]*)\s*=>",
    )
    public = 0
    for line in clean.splitlines():
        if not line or line[0] in " \t":
            continue
        if any(re.match(pat, line) for pat in top_patterns):
            public += 1
    out[f"{rel}::module::public"] = public
    return out


_LEAN_DECL = re.compile(
    r"^\s*(?:@\[[^\n]*\]\s*)?"
    r"(?P<mods>(?:(?:private|protected|noncomputable|partial|unsafe|scoped|local)\s+)*)"
    r"(?P<kind>def|theorem|lemma|structure|class|inductive|abbrev|opaque|axiom|instance)\b"
    r"(?P<rest>.*)"
)
_LEAN_NAME = re.compile(
    r"\s+([A-Za-z_\u00C0-\uFFFF][\w.'\u00C0-\uFFFF]*)"
)
_LEAN_FIELD = re.compile(
    r"^(?:protected\s+|private\s+)?[^\s:()\[\]{}]+\s*:"
)


def _module_counts_lean(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(text, line="--", block=("/-", "-/"), nested=True, quotes='"')
    lines = clean.splitlines()
    out: dict[str, int] = {f"{rel}::module::public": 0}
    public = 0
    ns_stack: list[tuple[str, str]] = []

    def full_name(name: str) -> str:
        parts = [n for kind, n in ns_stack if kind == "namespace" and n]
        return ".".join(parts + [name])

    for i, line in enumerate(lines):
        ns = re.match(r"^\s*namespace\s+([^\s]+)", line)
        if ns:
            ns_stack.append(("namespace", ns.group(1)))
            continue
        sec = re.match(r"^\s*section(?:\s+([^\s]+))?\s*$", line)
        if sec:
            ns_stack.append(("section", sec.group(1) or ""))
            continue
        if re.match(r"^\s*end(?:\s+\S+)?\s*$", line) and ns_stack:
            ns_stack.pop()
            continue
        m = _LEAN_DECL.match(line)
        if not m:
            continue
        mods = m.group("mods").split()
        kind = m.group("kind")
        rest = m.group("rest")
        if "private" not in mods:
            public += 1
        if kind not in ("structure", "class", "inductive"):
            continue
        nm = _LEAN_NAME.match(rest)
        if not nm:
            continue
        name = full_name(nm.group(1))
        where = re.search(r"\bwhere\b", rest)
        if kind == "inductive":
            constructors = 0
            tail = rest if where is None else rest[where.end() :]
            constructors += len(re.findall(r"\|", tail))
            j = i + 1
            while j < len(lines):
                raw = lines[j]
                content = raw.strip()
                if not content:
                    j += 1
                    continue
                if content.startswith("|"):
                    constructors += 1
                    j += 1
                    continue
                if raw[0] not in " \t":
                    break
                j += 1
            key = f"{rel}::inductive::{name}"
            suffix = 2
            while key in out:
                key = f"{rel}::inductive::{name}#{suffix}"
                suffix += 1
            out[key] = constructors
        else:
            fields = 0
            j = i + 1
            while j < len(lines):
                raw = lines[j]
                content = raw.strip()
                if not content:
                    j += 1
                    continue
                if raw[0] not in " \t":
                    break
                if content.startswith(("--", "/-", "@[", "deriving", "extends")):
                    j += 1
                    continue
                if _LEAN_FIELD.match(content):
                    fields += 1
                j += 1
            key = f"{rel}::{kind}::{name}"
            suffix = 2
            while key in out:
                key = f"{rel}::{kind}::{name}#{suffix}"
                suffix += 1
            out[key] = fields
    out[f"{rel}::module::public"] = public
    return out


_SHELL_FUNC = re.compile(
    r"(?m)^\s*(?:function\s+[A-Za-z_][\w-]*(?:\s*\(\s*\))?|"
    r"[A-Za-z_][\w-]*\s*\(\s*\))\s*\{"
)


def _module_counts_shell(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(text, line="#", quotes="\"'")
    return {f"{rel}::module::functions": len(_SHELL_FUNC.findall(clean))}


def _module_counts_go(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(
        text, line="//", block=("/*", "*/"), quotes="\"'`"
    )
    funcs = re.findall(
        r"(?m)^\s*func\s+(?:\([^)]*\)\s*)?[A-Za-z_]\w*\s*\(", clean
    )
    return {f"{rel}::module::functions": len(funcs)}


def _module_counts_wgsl(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(
        text, line="//", block=("/*", "*/"), quotes="\"'"
    )
    funcs = re.findall(r"(?m)^\s*fn\s+[A-Za-z_]\w*\s*\(", clean)
    return {f"{rel}::module::functions": len(funcs)}


def _module_counts_c(rel: str, text: str) -> dict[str, int]:
    clean = strip_like(
        text, line="//", block=("/*", "*/"), quotes="\"'"
    )
    funcs = re.findall(
        r"(?m)^[A-Za-z_][A-Za-z0-9_\s\*]*?\b([A-Za-z_]\w*)\s*\([^;{}]*\)\s*\{",
        clean,
    )
    keywords = {"if", "for", "while", "switch", "return", "sizeof"}
    return {
        f"{rel}::module::functions": sum(
            1 for name in funcs if name not in keywords
        )
    }


def scan(root: Path) -> tuple[dict[str, int], list[str]]:
    """扫描非 Rust 源码，返回 `(职责面读数, 解析错误)`。"""
    counts: dict[str, int] = {}
    errors: list[str] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        for name in sorted(filenames):
            path = Path(dirpath) / name
            suffix = path.suffix.lower()
            if suffix not in MODULE_LIMITS:
                continue
            rel = path.relative_to(root).as_posix()
            text = path.read_text(encoding="utf-8", errors="replace")
            if suffix == ".py":
                part = _module_counts_python(rel, text, errors)
            elif suffix == ".lean":
                part = _module_counts_lean(rel, text)
            elif suffix == ".ps1":
                part = _module_counts_powershell(rel, text)
            elif suffix in (".js", ".mjs", ".cjs", ".ts", ".tsx"):
                part = _module_counts_js(rel, text, errors)
            elif suffix == ".sh":
                part = _module_counts_shell(rel, text)
            elif suffix == ".go":
                part = _module_counts_go(rel, text)
            elif suffix == ".wgsl":
                part = _module_counts_wgsl(rel, text)
            elif suffix in (".c", ".h"):
                part = _module_counts_c(rel, text)
            else:  # pragma: no cover - MODULE_LIMITS 与上面的分支保持同步
                errors.append(f"{rel}: 未实现的扩展名 {suffix}")
                continue
            counts.update(part)
    return counts, errors


def kind_of(key: str) -> str:
    return key.split("::", 2)[1]


def limit_of(key: str) -> int:
    kind = kind_of(key)
    if kind == "module":
        suffix = Path(key.split("::", 1)[0]).suffix.lower()
        return MODULE_LIMITS[suffix]
    return TYPE_LIMIT


def load_baseline(path: Path) -> dict[str, int]:
    if not path.exists():
        return {}
    with path.open(encoding="utf-8") as handle:
        data = json.load(handle)
    raw = data.get("caps", {})
    if not isinstance(raw, dict):
        raise ValueError("caps 必须是 {key: int}")
    return {str(k): int(v) for k, v in raw.items()}


def save_baseline(path: Path, caps: dict[str, int]) -> None:
    payload = {
        "note": (
            "非 Rust 职责面棘轮：module 键是新文件/模块公开职责上限，"
            "class/structure/inductive 键是类型职责面（新类型 ≤16）；"
            "--update 只登记与收紧，永不抬高。"
        ),
        "caps": {k: caps[k] for k in sorted(caps)},
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\n") as handle:
        json.dump(payload, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def check(
    root: Path, baseline_path: Path
) -> tuple[list[str], list[str]]:
    counts, errors = scan(root)
    caps = load_baseline(baseline_path)
    failures = [f"PARSE: {err}" for err in errors]
    notices: list[str] = []
    for key, value in sorted(counts.items()):
        cap = caps.get(key)
        if cap is None:
            lim = limit_of(key)
            if value > lim:
                failures.append(
                    f"OVER: {key} {value} > 新上限 {lim} 且未登记 —— 先拆，再 --update"
                )
            else:
                failures.append(f"UNCAPPED: {key} 不在台账（跑 --update 登记）")
            continue
        if value > cap:
            failures.append(
                f"GREW: {key} {value} > 台账上限 {cap}（要腾地方就拆，别抬台账）"
            )
        elif value < cap:
            notices.append(f"STALE: {key} 已降到 {value}（上限 {cap}），可 --update 收紧")
    for key in sorted(caps):
        if key not in counts:
            notices.append(f"ORPHAN: 台账里的 {key} 已不存在；跑 --update 移除")
    return failures, notices


def update(root: Path, baseline_path: Path) -> int:
    counts, errors = scan(root)
    caps = load_baseline(baseline_path)
    if errors:
        print("REFUSED: 源文件解析失败，不能更新职责面台账。")
        for err in errors:
            print(f"  PARSE {err}")
        return 1
    refused: list[str] = []
    for key, cap in sorted(caps.items()):
        value = counts.get(key)
        if value is not None and value > cap:
            refused.append(f"{key}: 台账 {cap} -> 实测 {value}")
    too_big = [
        f"{key} {value} > {limit_of(key)}"
        for key, value in sorted(counts.items())
        if key not in caps and value > limit_of(key)
    ]
    if refused or too_big:
        print("REFUSED: 职责面台账只登记与收紧，不抬高上限。")
        for line in refused:
            print(f"  GREW {line} —— 先拆掉新增职责再 --update")
        for line in too_big:
            print(f"  NEW OVER BUDGET {line} —— 新文件/新类型先拆到上限内")
        return 1
    merged = {key: min(caps.get(key, value), value) for key, value in counts.items()}
    save_baseline(baseline_path, merged)
    over = sum(1 for key, value in merged.items() if value > limit_of(key))
    print(
        "baseline updated: %d keys (types=%d, over-limit debt=%d)"
        % (
            len(merged),
            sum(1 for key in merged if kind_of(key) != "module"),
            over,
        )
    )
    return 0


def _write(root: Path, rel: str, text: str) -> None:
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _py_module(public: int) -> str:
    return "\n".join(f"def pub_{i}():\n    pass\n" for i in range(public))


def _lean_structure(fields: int, private: bool = False) -> str:
    mod = "private " if private else ""
    body = "\n".join(f"  f{i} : Nat" for i in range(fields))
    return f"{mod}structure Big where\n{body}\n"


def self_test() -> int:
    """每条规则都有真会红的反证；词法清洗和私有面也有反例。"""
    script = str(Path(__file__).resolve())
    failures: list[str] = []
    seen = [0]

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        baseline = root / "surface.json"

        def run(*args: str) -> subprocess.CompletedProcess[str]:
            return subprocess.run(
                [
                    sys.executable,
                    script,
                    "--root",
                    str(root),
                    "--baseline",
                    str(baseline),
                    *args,
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
            )

        def expect(
            name: str,
            result: subprocess.CompletedProcess[str],
            ok: bool,
            needle: str = "",
        ) -> None:
            seen[0] += 1
            good = (result.returncode == 0) == ok and (
                needle in result.stdout if needle else True
            )
            print(("PASS " if good else "FAIL ") + name)
            if not good:
                print(result.stdout[-1000:])
                failures.append(name)

        # 1. 默认全量：新的小文件不登记也红；--update 登记后绿
        _write(root, "scripts/small.py", "def a():\n    pass\n")
        expect("red: plain new python file uncapped", run(), False, "UNCAPPED")
        expect("update registers new file", run("--update"), True)
        expect("green: registered module at cap", run(), True)

        # 2. 模块公开 def 计数：加一个公开 def 就超过冻结上限 = 红
        _write(root, "scripts/small.py", "def a():\n    pass\n\ndef b():\n    pass\n")
        expect("red: public def grew", run(), False, "GREW")
        expect("update refuses to raise module cap", run("--update"), False, "REFUSED")

        # 3. 私有下划线 def 不进公开面：同文件可加 _helper，仍需行数门管
        _write(
            root,
            "scripts/small.py",
            "def a():\n    pass\n\ndef _helper():\n    pass\n",
        )
        expect("green: private helper not in public surface", run(), True)

        # 4. 新模块公开 def 超过 32：直接拒登，不能把大模块写进台账
        _write(root, "scripts/big.py", _py_module(33))
        expect("red: new over-limit python module", run(), False, "OVER:")
        expect("update refuses new over-limit module", run("--update"), False, "NEW OVER BUDGET")
        (root / "scripts/big.py").unlink()

        # 5. Python class 公开方法上限 16；新类超限拒登，存量类冻结只降不升
        _write(root, "scripts/classes.py", "class Many:\n" + "".join(
            f"    def m{i}(self):\n        pass\n" for i in range(17)
        ))
        expect("red: new python class over 16 methods", run(), False, "OVER:")
        expect("update refuses new over-limit class", run("--update"), False, "NEW OVER BUDGET")
        _write(root, "scripts/classes.py", "class Many:\n" + "".join(
            f"    def m{i}(self):\n        pass\n" for i in range(16)
        ) + "    def _private(self):\n        pass\n")
        expect("green: private methods excluded from class surface", run("--update"), True)
        expect("green: class 16 public methods", run(), True)
        _write(root, "scripts/classes.py", "class Many:\n" + "".join(
            f"    def m{i}(self):\n        pass\n" for i in range(17)
        ))
        expect("red: python class grew one public method", run(), False, "GREW")
        expect("update refuses class cap raise", run("--update"), False, "REFUSED")
        (root / "scripts/classes.py").unlink()

        # 5b. 存量超限条目冻结：已登记 17 方法类保持绿，但 18 就红、--update 不抬
        frozen_src = "class Frozen:\n" + "".join(
            f"    def m{i}(self):\n        pass\n" for i in range(17)
        )
        _write(root, "scripts/frozen.py", frozen_src)
        ledger = json.loads(baseline.read_text(encoding="utf-8"))
        ledger["caps"]["scripts/frozen.py::module::public"] = 1
        ledger["caps"]["scripts/frozen.py::class::Frozen"] = 17
        baseline.write_text(json.dumps(ledger, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        expect("green: frozen legacy type debt stays", run(), True)
        _write(root, "scripts/frozen.py", frozen_src + "    def m17(self):\n        pass\n")
        expect("red: frozen legacy type debt cannot grow", run(), False, "GREW")
        expect("update refuses legacy type cap raise", run("--update"), False, "REFUSED")
        (root / "scripts/frozen.py").unlink()

        # 6. Lean structure 字段数上限 16；注释里的 structure/字段不算
        lean17 = _lean_structure(17)
        _write(root, "lean/Big.lean", lean17)
        expect("red: new lean structure over 16 fields", run(), False, "OVER:")
        expect("update refuses lean structure over limit", run("--update"), False, "NEW OVER BUDGET")
        _write(
            root,
            "lean/Big.lean",
            "structure Big where\n"
            + "\n".join(f"  f{i} : Nat" for i in range(10))
            + "\n\n-- structure Fake where\n--   a : Nat\n",
        )
        expect("green: lean structure fields and comment ignored", run("--update"), True)
        expect("green: lean comment did not add surface", run(), True)
        _write(root, "lean/Big.lean", _lean_structure(17))
        expect("red: lean structure grew fields", run(), False, "GREW")
        (root / "lean/Big.lean").unlink()

        # 7. Lean 公开声明计数 + private 不算；module 新上限 64
        lean_defs = "\n".join(f"theorem t{i} : True := by trivial" for i in range(65))
        _write(root, "lean/Many.lean", lean_defs)
        expect("red: new lean module over 64 public decls", run(), False, "OVER:")
        lean_defs_ok = (
            "\n".join(f"theorem t{i} : True := by trivial" for i in range(64))
            + "\nprivate theorem hidden : True := by trivial\n"
        )
        _write(root, "lean/Many.lean", lean_defs_ok)
        expect("green: lean private declaration excluded, 64 public ok", run("--update"), True)
        expect("green: lean 64 public declarations at cap", run(), True)

        # 8. Lean inductive 构造子上限
        cons = "\n".join(f"  | c{i}" for i in range(17))
        _write(root, "lean/Ind.lean", f"inductive Many where\n{cons}\n")
        expect("red: new lean inductive over 16 constructors", run(), False, "OVER:")
        (root / "lean/Ind.lean").unlink()

        # 9. PowerShell 函数计数 + 注释/字符串 cleaning
        ps = "\n".join(f"function F{i} {{}}" for i in range(33))
        _write(root, "tools/big.ps1", ps)
        expect("red: powershell functions over 32", run(), False, "OVER:")
        _write(
            root,
            "tools/big.ps1",
            "function Real {}\n<# function Fake {} #>\n# function Fake2 {}\n$s = 'function Fake3 {}'\n",
        )
        expect("green: powershell comments/strings not counted", run("--update"), True)
        expect("green: powershell one real function", run(), True)

        # 10. JS class 公开方法 + 私有/constructor 不算 + 注释字符串不算
        js17 = "export class Big {\n  constructor() {}\n" + "".join(
            f"  m{i}() {{ return {i}; }}\n" for i in range(17)
        ) + "}\n"
        _write(root, "playground/big.mjs", js17)
        expect("red: new js class over 16 public methods", run(), False, "OVER:")
        js_ok = (
            "export class Big {\n  constructor() {}\n  #private() {}\n  _hidden() {}\n"
            + "".join(f"  m{i}() {{ return {i}; }}\n" for i in range(16))
            + "}\n// export class Fake { f() {} }\nconst s = `class Fake { g() {} }`;\n"
        )
        _write(root, "playground/big.mjs", js_ok)
        expect("green: js private/constructor/comment/string excluded", run("--update"), True)
        expect("green: js class 16 public methods", run(), True)

        # 11. JS 模块顶层公开声明数；缩进的嵌套函数不算
        js_mod = "\n".join(f"export function f{i}() {{}}" for i in range(33))
        _write(root, "playground/many.mjs", js_mod)
        expect("red: js module over 32 public decls", run(), False, "OVER:")
        _write(root, "playground/many.mjs", "export function f0() {\n  function nested() {}\n}\n")
        expect("green: nested js function not top-level surface", run("--update"), True)
        expect("green: js one top-level function", run(), True)

        # 12. Shell 函数计数 + 注释不计数
        sh = "\n".join(f"f{i}() {{ :; }}" for i in range(33))
        _write(root, "tools/many.sh", sh)
        expect("red: shell functions over 32", run(), False, "OVER:")
        _write(root, "tools/many.sh", "# f0() { :; }\nf1() { :; }\n")
        expect("green: shell comment function excluded", run("--update"), True)
        expect("green: shell one function", run(), True)

        # 13. Go / WGSL / C 的最简函数面也在门上
        _write(root, "other/big.go", "\n".join(f"func F{i}() {{}}" for i in range(33)))
        expect("red: go funcs over 32", run(), False, "OVER:")
        (root / "other/big.go").unlink()
        _write(root, "other/big.wgsl", "\n".join(f"fn f{i}() {{}}" for i in range(33)))
        expect("red: wgsl fn over 32", run(), False, "OVER:")
        (root / "other/big.wgsl").unlink()
        _write(
            root,
            "other/big.c",
            "\n".join(f"int f{i}(void) {{ return 0; }}" for i in range(33)),
        )
        expect("red: c function definitions over 32", run(), False, "OVER:")
        (root / "other/big.c").unlink()

        # 14. 变瘦是提醒不判红；孤儿条目提醒并可由 --update 清掉
        _write(root, "scripts/small.py", "def _only_private():\n    pass\n")
        expect("green: module shrink is notice", run(), True, "STALE")
        (root / "scripts/small.py").unlink()
        expect("green: orphan is notice", run(), True, "ORPHAN")
        expect("update removes orphan", run("--update"), True)

        # 15. 解析失败 fail-closed，不静默跳过
        _write(root, "scripts/broken.py", "def broken(:\n")
        expect("red: python parse error is fail-closed", run(), False, "PARSE:")
        expect("update refuses on parse error", run("--update"), False, "REFUSED")

    print("self-test: %d/%d passed" % (seen[0] - len(failures), seen[0]))
    return 1 if failures else 0


def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    root = ROOT
    baseline = BASELINE
    mode = "check"
    rest = argv[1:]
    while rest:
        arg = rest.pop(0)
        if arg == "--update":
            mode = "update"
        elif arg == "--self-test":
            mode = "self-test"
        elif arg == "--root":
            root = Path(rest.pop(0))
        elif arg == "--baseline":
            baseline = Path(rest.pop(0))
        else:
            print(f"unknown argument: {arg}")
            return 2

    if mode == "self-test":
        return self_test()
    if mode == "update":
        return update(root, baseline)

    failures, notices = check(root, baseline)
    counts, errors = scan(root)
    caps = load_baseline(baseline)
    debt = {k: v for k, v in caps.items() if v > limit_of(k)}
    print(
        "non-rust surface: files=%d keys=%d capped=%d debt=%d errors=%d"
        % (len({k.split("::", 1)[0] for k in counts}), len(counts), len(caps), len(debt), len(errors))
    )
    for key, cap in sorted(debt.items()):
        print(f"  DEBT {key} 上限 {cap}（> {limit_of(key)}，只能变短）")
    for notice in notices:
        print("NOTE " + notice)
    for failure in failures:
        print("FAIL " + failure)
    if failures:
        return 1
    print("OK 非 Rust 模块/类型职责面都在自己的上限内（默认棘轮，全仓依赖面）")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))