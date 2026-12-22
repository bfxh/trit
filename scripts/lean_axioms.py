#!/usr/bin/env python3
"""Lean 证明完整性闸：`sorry` / `admit` / `axiom` / `unsafe` 一律红，`native_decide` 与
`partial` 只许减不许增（Rattle 启发加固：防新增 partial / 额外公理绕过证明）。

`lake build` 只证明「编得过」：`sorry` 在 Lean 里只是一条 warning，退出码仍是 0。
「证明还在不在」是另一面，必须在编译之外单独判。本脚本零依赖、只读、不碰 `.git`，
因此也进得了 `self_update.py` 落地前的隔离审面（判定者不取载荷，这里只读文本）。

用法：
  python3 scripts/lean_axioms.py              # 判定；红 ⇒ rc1
  python3 scripts/lean_axioms.py --update     # 收紧 native_decide 基线（变多时拒绝）
  python3 scripts/lean_axioms.py --self-test

口径：
  - 扫描 `lean/**/*.lean`，先剥注释与字符串字面量（注释里写 sorry 不算）。
  - `sorry` / `admit` / `axiom`（含 `private axiom` / `protected axiom`）出现即红，逐条给 `路径:行`。
  - `native_decide` 是「信任编译器」的证明：总数超过
    `scripts/lean_native_decide_baseline.json` 即红；变少只提示「可以收紧基线」，不自动改文件。
  - `unsafe` 现有为零，出现即红；`partial` 只允许历史可执行解码器存量，
    逐文件不超过 `scripts/lean_partial_baseline.json`，新文件或新增位置即红。
  - 基线读不到 ⇒ 按 0 处理（读不到不等于没有）：此时任何 `native_decide`/`partial` 都红。
  - 没有 `lean/` 目录 ⇒ 明说「跳过（不是绿）」，rc0：这条门只对 Lean 仓成立。
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
LEAN_DIR = pathlib.Path("lean")
BASELINE = pathlib.Path("scripts") / "lean_native_decide_baseline.json"
PARTIAL_BASELINE = pathlib.Path("scripts") / "lean_partial_baseline.json"

SORRY = re.compile(r"\b(?:sorry|admit)\b")
AXIOM = re.compile(r"^\s*(?:private\s+|protected\s+)?axiom\b")
NATIVE = re.compile(r"\bnative_decide\b")
PARTIAL = re.compile(r"\bpartial\b")
UNSAFE = re.compile(r"\bunsafe\b")


def strip_comments(text: str) -> str:
    """把注释与字符串字面量换成空格（保留换行与行号），块注释按 Lean 规则可嵌套。"""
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


def audit(root: pathlib.Path) -> dict:
    """扫 `lean/**/*.lean`：返回违规点、native_decide 计数与逐文件分布。"""
    lean = root / LEAN_DIR
    files = sorted(lean.rglob("*.lean")) if lean.is_dir() else []
    violations: list[tuple[str, int, str]] = []
    per_file: dict[str, int] = {}
    partial_per_file: dict[str, int] = {}
    native = 0
    partial = 0
    unsafe = 0
    for path in files:
        rel = path.relative_to(root).as_posix()
        code = strip_comments(path.read_text(encoding="utf-8", errors="replace"))
        count = 0
        pcount = 0
        for no, line in enumerate(code.splitlines(), 1):
            if SORRY.search(line):
                violations.append((rel, no, "sorry/admit"))
            if AXIOM.search(line):
                violations.append((rel, no, "axiom"))
            if UNSAFE.search(line):
                violations.append((rel, no, "unsafe"))
            pcount += len(PARTIAL.findall(line))
            count += len(NATIVE.findall(line))
        unsafe += sum(1 for n in code.splitlines() if UNSAFE.search(n))
        if count:
            per_file[rel] = count
            native += count
        if pcount:
            partial_per_file[rel] = pcount
            partial += pcount
    return {"files": len(files), "violations": violations,
            "native_decide": native, "per_file": per_file,
            "partial": partial, "partial_per_file": partial_per_file,
            "unsafe": unsafe}


def load_baseline(path: pathlib.Path) -> int:
    """读基线；读不到/读不懂 ⇒ 0（读不到不等于没有，按最坏处理）。"""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return max(0, int(data.get("native_decide", 0)))
    except (OSError, ValueError, TypeError):
        return 0


def load_partial_baseline(path: pathlib.Path) -> tuple[int, dict[str, int]]:
    """读 partial 基线；读不到/损坏 ⇒ 0（按最坏处理）。"""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        total = max(0, int(data.get("partial", 0)))
        raw = data.get("per_file", {})
        per = {str(k): max(0, int(v)) for k, v in raw.items()} if isinstance(raw, dict) else {}
        return total, per
    except (OSError, ValueError, TypeError):
        return 0, {}


def judge(root: pathlib.Path) -> tuple[int, list[str]]:
    """判定并返回 (rc, 回执行)。rc1 的条件：有禁用构造，或 native_decide/partial 超基线。"""
    report = audit(root)
    lines: list[str] = []
    if report["files"] == 0:
        lines.append("Lean 完整性：没有 lean/ 目录 ⇒ 跳过（不是绿）")
        return 0, lines
    base = load_baseline(root / BASELINE)
    pbase, pbase_per_file = load_partial_baseline(root / PARTIAL_BASELINE)
    for rel, no, kind in report["violations"]:
        lines.append(f"FAIL lean_axioms: {rel}:{no} 出现 {kind}"
                     "（lake build 只给 warning，编得过不等于证得对）")
    if report["native_decide"] > base:
        growth = {rel: n for rel, n in report["per_file"].items()}
        lines.append(f"FAIL lean_axioms: native_decide {report['native_decide']} > 基线 {base}"
                     "（信任编译器的证明不许悄悄变多；确实要加就 --update --force 并在 PR 里说明）")
        for rel in sorted(growth):
            lines.append(f"       {rel}: {growth[rel]}")
    if report["partial"] > pbase:
        lines.append(f"FAIL lean_axioms: partial {report['partial']} > 基线 {pbase}"
                     "（partial 只许历史存量、只减不增；新证明模块禁止 partial，确属必要需 --update --force 并说明）")
    for rel, n in sorted(report["partial_per_file"].items()):
        allowed = pbase_per_file.get(rel, 0)
        if n > allowed:
            lines.append(f"       {rel}: partial {n} > 基线 {allowed}"
                         + ("" if allowed else "（新文件禁止 partial）"))
    lines.insert(0, f"Lean 完整性：{report['files']} 个文件，"
                    f"sorry/admit {sum(1 for v in report['violations'] if v[2] == 'sorry/admit')}，"
                    f"axiom {sum(1 for v in report['violations'] if v[2] == 'axiom')}，"
                    f"unsafe {report['unsafe']}，partial {report['partial']}/{pbase}，"
                    f"native_decide {report['native_decide']}/{base}")
    if report["native_decide"] < base:
        lines.append(f"提示：native_decide 比基线少 {base - report['native_decide']} 处，"
                     "可以跑 --update 收紧基线")
    if report["partial"] < pbase:
        lines.append(f"提示：partial 比基线少 {pbase - report['partial']} 处，"
                     "可以跑 --update 收紧基线")
    bad = bool(report["violations"]) or report["native_decide"] > base or report["partial"] > pbase or any(
        n > pbase_per_file.get(rel, 0) for rel, n in report["partial_per_file"].items())
    return (1 if bad else 0), lines


def update(root: pathlib.Path, force: bool) -> tuple[int, list[str]]:
    """写基线；抬高任一基线与不加 --force 一律拒绝（棘轮只能往紧的方向走）。"""
    report = audit(root)
    base = load_baseline(root / BASELINE)
    pbase, pbase_per_file = load_partial_baseline(root / PARTIAL_BASELINE)
    grew_native = report["native_decide"] > base
    grew_partial = report["partial"] > pbase or any(
        n > pbase_per_file.get(rel, 0) for rel, n in report["partial_per_file"].items())
    if (grew_native or grew_partial) and not force:
        return 1, ["FAIL lean_axioms: 基线被抬高（"
                   f"native_decide {report['native_decide']} vs {base}，"
                   f"partial {report['partial']} vs {pbase}），"
                   "拒绝改写；确属必要加 --force，并在 PR 里说明为什么"]
    payload = {"native_decide": report["native_decide"],
               "per_file": dict(sorted(report["per_file"].items()))}
    path = root / BASELINE
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=1) + "\n",
                    encoding="utf-8", newline="\n")
    ppayload = {"partial": report["partial"],
                "per_file": dict(sorted(report["partial_per_file"].items()))}
    ppath = root / PARTIAL_BASELINE
    ppath.parent.mkdir(parents=True, exist_ok=True)
    ppath.write_text(json.dumps(ppayload, ensure_ascii=False, indent=1) + "\n",
                     encoding="utf-8", newline="\n")
    return 0, [f"已写入 {BASELINE.as_posix()}：native_decide {report['native_decide']}；"
               f"已写入 {PARTIAL_BASELINE.as_posix()}：partial {report['partial']}"]


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    base = 'theorem t : True := by trivial\nnative_decide\n'
    cases = [
        ("干净文件不报", "import X\n\ndef f := 1\n", 0),
        ("sorry 判红", "theorem t : True := by sorry\n", 1),
        ("admit 判红", "theorem t : True := by admit\n", 1),
        ("行注释里的 sorry 不算", "-- 这里曾经 sorry 过\ndef f := 1\n", 0),
        ("块注释里的 sorry 不算", "/- sorry -/\ndef f := 1\n", 0),
        ("嵌套块注释也不漏", "/- /- sorry -/ sorry -/\ndef f := 1\n", 0),
        ("字符串里的 sorry 不算", 'def s := "sorry"\n', 0),
        ("axiom 判红", "axiom bad : False\n", 1),
        ("private axiom 判红", "private axiom bad : False\n", 1),
        ("partial 判红（基线 0）", "partial def bad : Nat := 0\n", 1),
        ("unsafe 判红", "unsafe def bad : Nat := 0\n", 1),
        ("注释里的 partial/unsafe 不算", "-- partial unsafe\ndef f := 1\n", 0),
    ]
    for name, body, expect_rc in cases:
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / "lean" / "TritFormal").mkdir(parents=True)
            (root / "lean" / "TritFormal" / "A.lean").write_text(body, encoding="utf-8")
            (root / "scripts").mkdir()
            (root / "scripts" / "lean_native_decide_baseline.json").write_text(
                '{"native_decide": 5}\n', encoding="utf-8")
            (root / "scripts" / "lean_partial_baseline.json").write_text(
                '{"partial": 0, "per_file": {}}\n', encoding="utf-8")
            rc, out = judge(root)
            check(name, (rc, any("FAIL" in line for line in out)), (expect_rc, bool(expect_rc)))

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "lean").mkdir()
        (root / "scripts").mkdir()
        (root / "lean" / "A.lean").write_text(base, encoding="utf-8")
        baseline = root / "scripts" / "lean_native_decide_baseline.json"
        check("基线读不到 ⇒ native_decide 按 0 处理（判红）", judge(root)[0], 1)
        baseline.write_text('{"native_decide": 1}\n', encoding="utf-8")
        check("数与基线相同 ⇒ 绿", judge(root)[0], 0)
        baseline.write_text('{"native_decide": 0}\n', encoding="utf-8")
        check("超基线 ⇒ 红", judge(root)[0], 1)
        check("--update 拒绝抬高基线", update(root, False)[0], 1)
        check("--update 不加 --force 不落盘", baseline.read_text(encoding="utf-8"),
              '{"native_decide": 0}\n')
        check("--update --force 落盘", (update(root, True)[0],
                                        load_baseline(baseline)), (0, 1))
        check("--update 同步收紧 partial 基线",
              load_partial_baseline(root / PARTIAL_BASELINE)[0], 0)
        (root / "lean" / "A.lean").write_text("def f := 1\n", encoding="utf-8")
        check("--update 可以收紧基线", (update(root, False)[0], load_baseline(baseline)), (0, 0))
        (root / "scripts" / "lean_partial_baseline.json").write_text(
            '{"partial": 1, "per_file": {"lean/A.lean": 1}}\n', encoding="utf-8")
        (root / "lean" / "A.lean").write_text("partial def f : Nat := 0\n", encoding="utf-8")
        check("partial 在历史基线内 ⇒ 绿", judge(root)[0], 0)
        (root / "lean" / "A.lean").write_text(
            "partial def f : Nat := 0\npartial def g : Nat := 0\n", encoding="utf-8")
        check("同文件新增 partial ⇒ 红", judge(root)[0], 1)
        (root / "lean" / "A.lean").write_text("", encoding="utf-8")
        (root / "lean").rename(root / "lean2")
        check("没有 lean/ ⇒ 跳过不判红", judge(root)[0], 0)

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    root = pathlib.Path(argv[argv.index("--root") + 1]) if "--root" in argv else ROOT
    if "--update" in argv:
        rc, lines = update(root, "--force" in argv)
    else:
        rc, lines = judge(root)
    for line in lines:
        print(line)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
