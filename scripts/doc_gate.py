#!/usr/bin/env python3
"""文档里的规矩必须落在门禁上，不许只活在散文里。

为什么要有这道门：`docs/` 下有 159 份文件，「不要这么干」「必须那样做」这类句子
几百条，能自动判的却只有其中一部分。剩下的靠人记 —— 而人记不住，于是同一件事
在五个文件里写五遍，改一处漏四处。规矩要么有门禁（`scripts/*.py`）兜着，要么
就只是愿望。这份门禁把「只是愿望」的那部分逐份数出来，只许减少。

判定口径：
  - 「规矩句」：正文（不在 ``` 代码块里、不是标题）出现
    禁止 / 严禁 / 不得 / 不许 / 不要 / 必须 / 一律 / 只许 / 绝不能；
  - 「落到门禁上」：该句**所在段落**里出现一个真实存在的 `scripts/*.py`
    或 `scripts/*.sh`，或者一个真实存在的 `lean/` 路径 —— 段落是判定单位，
    因为「这条规矩由谁执行」通常紧挨着写；
  - 拦：某份文档「未落到门禁上」的规矩句数 > 台账 `scripts/doc_rules_baseline.json`；
  - 拦：台账里没有的新文档带了未落到门禁的规矩句（新文档从 0 起）；
  - 不拦：措辞、语气、长短（那些不该由门禁判）。

台账只许变小（`--update` 拒绝变大）：把一句规矩改写成「见 scripts/xxx.py」，
数字就减一；想加规矩，先写门禁。

用法：
  python scripts/doc_gate.py              # 全仓体检
  python scripts/doc_gate.py --update     # 收紧台账（只许变小）
  python scripts/doc_gate.py --list       # 逐条列出未落到门禁的规矩句
  python scripts/doc_gate.py --self-test
"""

from __future__ import annotations

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
LEDGER = pathlib.Path(__file__).resolve().parent / "doc_rules_baseline.json"

RULE = re.compile(r"禁止|严禁|不得|不许|不要|必须|一律|只许|绝不能")
GATE = re.compile(r"(scripts/[A-Za-z0-9_./-]+\.(?:py|sh))|(lean/[A-Za-z0-9_./-]+)")


def paragraphs(text: str) -> list[list[tuple[int, str]]]:
    """按空行切段，跳过 ``` 代码块；返回 [(行号, 行文本)] 的段落列表。"""
    out: list[list[tuple[int, str]]] = []
    block: list[tuple[int, str]] = []
    fenced = False
    for index, line in enumerate(text.splitlines(), start=1):
        if line.lstrip().startswith("```"):
            fenced = not fenced
            block.append((index, ""))
            continue
        if fenced:
            block.append((index, ""))
            continue
        if not line.strip():
            if block:
                out.append(block)
                block = []
            continue
        block.append((index, line))
    if block:
        out.append(block)
    return out


def gated(block: list[tuple[int, str]], root: pathlib.Path) -> bool:
    """这一段里有没有点名一个真实存在的门禁/证明。"""
    for _, line in block:
        for match in GATE.finditer(line):
            rel = match.group(1) or match.group(2)
            if (root / rel).exists():
                return True
    return False


def scan_file(path: pathlib.Path, root: pathlib.Path) -> list[tuple[int, str]]:
    """返回这份文档里「未落到门禁上」的规矩句：[(行号, 文本)]。"""
    text = path.read_text(encoding="utf-8", errors="replace")
    found: list[tuple[int, str]] = []
    for block in paragraphs(text):
        if gated(block, root):
            continue
        for number, line in block:
            if line.lstrip().startswith("#"):
                continue
            if RULE.search(line):
                found.append((number, line.strip()))
    return found


def docs(root: pathlib.Path) -> list[pathlib.Path]:
    files = sorted(root.glob("docs/**/*.md")) + sorted(root.glob("*.md"))
    return [path for path in files if path.name not in {"CHANGELOG.md", "README.md"}]


def measure(root: pathlib.Path) -> dict[str, list[tuple[int, str]]]:
    """逐份文档数出未落到门禁的规矩句（只留非零的）。"""
    out: dict[str, list[tuple[int, str]]] = {}
    for path in docs(root):
        rows = scan_file(path, root)
        if rows:
            out[path.relative_to(root).as_posix()] = rows
    return out


def load_ledger(path: pathlib.Path) -> dict[str, int]:
    if not path.is_file():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise SystemExit(f"{path.name}：台账顶层必须是对象（每份文档一条计数）")
    return {str(key): int(value) for key, value in data.items()}


def audit(root: pathlib.Path, ledger_path: pathlib.Path, list_all: bool = False) -> int:
    found = measure(root)
    ledger = load_ledger(ledger_path)
    problems: list[str] = []
    for rel, rows in sorted(found.items()):
        cap = ledger.get(rel, 0)
        if len(rows) > cap:
            problems.append(f"{rel}: 未落到门禁的规矩句 {len(rows)} 条 > 台账 {cap}")
            for number, line in rows[:3]:
                problems.append(f"    {rel}:{number}  {line[:90]}")
            if len(rows) > 3:
                problems.append(f"    …… 其余 {len(rows) - 3} 条同口径")
        elif list_all:
            print(f"OK {rel}: {len(rows)}/{cap}")
    for rel in sorted(set(ledger) - set(found)):
        print(f"收紧：{rel} 已经没有未落到门禁的规矩句了（台账 {ledger[rel]} ⇒ 0）")
    if problems:
        print(f"文档规矩台账判红（{len(problems)} 处）：")
        for line in problems[:30]:
            print("  " + line)
        if len(problems) > 30:
            print(f"  …… 其余 {len(problems) - 30} 处同口径（--list 看逐条）")
        print("修法：删掉这句散文，改成「见 scripts/<门禁>.py」；把门禁写进同一段也算。"
              "确要保留措辞，就先把它变成一条能判的规则。")
        return 1
    total = sum(len(rows) for rows in found.values())
    print(f"OK 文档规矩 {len(ledger)} 份在管、未落到门禁 {total} 条（只许减少）")
    return 0


def update(root: pathlib.Path, ledger_path: pathlib.Path) -> int:
    found = measure(root)
    payload = {rel: len(rows) for rel, rows in sorted(found.items())}
    if not ledger_path.is_file():
        write_ledger(ledger_path, payload)
        print(f"台账首次播种：{len(payload)} 份，合计 {sum(payload.values())} 条（之后只许减少）")
        return 0
    old = load_ledger(ledger_path)
    grew = [f"{rel} {old.get(rel, 0)} -> {count}（规矩变多且没有门禁，--update 不接受）"
            for rel, count in payload.items() if count > old.get(rel, 0)]
    if grew:
        for line in grew:
            print(f"REFUSED {line}")
        return 1
    write_ledger(ledger_path, payload)
    print(f"台账已写：{len(payload)} 份，合计 {sum(payload.values())} 条 → {ledger_path.name}")
    return 0


def write_ledger(path: pathlib.Path, payload: dict[str, int]) -> None:
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                    encoding="utf-8", newline="\n")


def self_test() -> int:
    """每条判据一条反证：改坏必须变红。"""
    import contextlib
    import io
    import tempfile

    total, failures = 0, []

    @contextlib.contextmanager
    def muted():
        with contextlib.redirect_stdout(io.StringIO()):
            yield

    def check(label: str, got, want) -> None:
        nonlocal total
        total += 1
        if got != want:
            failures.append(f"{label}：期望 {want!r}，实际 {got!r}")

    def quiet_audit(root_: pathlib.Path, ledger_: pathlib.Path) -> int:
        with muted():
            return audit(root_, ledger_)

    def quiet_update(root_: pathlib.Path, ledger_: pathlib.Path) -> int:
        with muted():
            return update(root_, ledger_)

    def repo(doc: str, *, gate: bool = True) -> pathlib.Path:
        root = pathlib.Path(tempfile.mkdtemp(prefix="docgate-"))
        (root / "docs").mkdir()
        if gate:
            (root / "scripts").mkdir()
            (root / "scripts" / "real_gate.py").write_text("", encoding="utf-8")
        (root / "docs" / "a.md").write_text(doc, encoding="utf-8")
        return root

    check("段落里点名真门禁 ⇒ 不算未落地",
          scan_file(repo("# a\n\n禁止直接推 main：见 scripts/real_gate.py\n").joinpath("docs/a.md"),
                    repo("# a\n\n禁止直接推 main：见 scripts/real_gate.py\n")), [])
    root = repo("禁止直接推 main\n")
    check("光写规矩、没有门禁 ⇒ 点名到行",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main")])
    root = repo("禁止直接推 main：见 scripts/missing_gate.py\n")
    check("点名的门禁文件不存在 ⇒ 不算落地",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main：见 scripts/missing_gate.py")])
    root = repo("禁止直接推 main\n\n见 scripts/real_gate.py\n")
    check("门禁写在另一段 ⇒ 不算（段落就是判定单位）",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main")])
    root = repo("```\n禁止直接推 main\n```\n")
    check("代码块里的 `禁止` 不算规矩句", scan_file(root / "docs/a.md", root), [])
    root = repo("# 禁止直接推 main\n")
    check("标题不算规矩句（那是目录，不是规矩）", scan_file(root / "docs/a.md", root), [])

    root = repo("禁止直接推 main\n")
    ledger = root / "scripts" / "ledger.json"
    ledger.write_text('{"docs/a.md": 1}\n', encoding="utf-8")
    check("等于台账 ⇒ 绿", quiet_audit(root, ledger), 0)
    ledger.write_text("{}\n", encoding="utf-8")
    check("新文档带规矩 ⇒ 红（从 0 起）", quiet_audit(root, ledger), 1)
    ledger.write_text('{"docs/a.md": 1}\n', encoding="utf-8")
    (root / "docs" / "a.md").write_text("禁止推\n禁止合\n", encoding="utf-8")
    check("超过台账 ⇒ 红", quiet_audit(root, ledger), 1)
    check("--update 拒绝变大", quiet_update(root, ledger), 1)
    (root / "docs" / "a.md").write_text("见 scripts/real_gate.py\n", encoding="utf-8")
    check("改写成指门禁 ⇒ 绿", quiet_audit(root, ledger), 0)
    check("--update 允许变小", quiet_update(root, ledger), 0)
    check("变小后台账空了", json.loads(ledger.read_text(encoding="utf-8")), {})

    broken = repo("禁止推\n")
    bad = broken / "scripts" / "ledger.json"
    bad.write_text("[]\n", encoding="utf-8")
    try:
        load_ledger(bad)
        check("台账顶层不是对象 ⇒ 必须报错", "没报错", "报错")
    except SystemExit:
        check("台账顶层不是对象 ⇒ 必须报错", "报错", "报错")

    if failures:
        for line in failures:
            print("  FAIL " + line)
        print(f"self-test: {total - len(failures)}/{total} passed")
        return 1
    print(f"self-test: {total}/{total} passed")
    return 0


def main(argv: list[str]) -> int:
    if "--self-test" in argv:
        return self_test()
    if "--update" in argv:
        return update(ROOT, LEDGER)
    return audit(ROOT, LEDGER, list_all="--list" in argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))