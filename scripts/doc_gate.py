#!/usr/bin/env python3
"""文档里的规矩必须落在门禁上，不许只活在散文里。

为什么要有这道门：`docs/` 下有一百多份文件，「不要这么干」「必须那样做」这类句子
几百条，能自动判的却只有其中一部分。剩下的靠人记 —— 而人记不住，于是同一件事
在五个文件里写五遍，改一处漏四处。规矩要么有门禁（`scripts/*.py`）兜着，要么
就只是愿望。这份门禁把「只是愿望」的那部分逐份数出来，只许减少。

判定口径：
  - 「规矩句」：正文（不在 ``` 代码块里、不是标题）出现
    禁止 / 严禁 / 不得 / 不许 / 不要 / 必须 / 一律 / 只许 / 绝不能；
  - 「区块」是判定单位：一个列表项、一行表格、或一段普通正文各算一块。整串
    bullet 不算一块 —— 否则在列表末尾放一个 `scripts/x.py`，这一节十条规矩
    就全「落地」了；
  - 「落到门禁上」：该区块里出现一个真实存在的 `scripts/*.py` / `scripts/*.sh`，
    或者一个真实存在的 `lean/` 路径；
  - 只扫 git tracked 的 `docs/**/*.md` 与根目录 `*.md`（没有 `.git` 时退回文件系统
    遍历，那时副本里只有 tracked 文件，口径相同）；
  - 拦：某份文档「未落到门禁上」的规矩句数 > 台账 `scripts/doc_rules_baseline.json`；
  - 拦：台账里没有的新文档带了未落到门禁的规矩句（新文档从 0 起）；
  - 拦：台账不存在 / 是旧口径（没有 `unit` 标）—— 删台账不等于破例；
  - 不拦：措辞、语气、长短（那些不该由门禁判）。

台账只许变小（`--update` 拒绝变大）：把一句规矩改写成「见 scripts/xxx.py」，
数字就减一；想加规矩，先写门禁。判定单位换过一次，换口径只能 `--reseed`
（重播是显式的，会改整个台账，藏不住）。

用法：
  python scripts/doc_gate.py              # 全仓体检
  python scripts/doc_gate.py --update     # 收紧台账（只许变小）
  python scripts/doc_gate.py --reseed     # 按当前口径重播台账（换单位 / 首次播种）
  python scripts/doc_gate.py --list       # 逐条列出未落到门禁的规矩句
  python scripts/doc_gate.py --self-test
"""

from __future__ import annotations

import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
LEDGER = pathlib.Path(__file__).resolve().parent / "doc_rules_baseline.json"

RULE = re.compile(r"禁止|严禁|不得|不许|不要|必须|一律|只许|绝不能")
GATE = re.compile(r"(scripts/[A-Za-z0-9_./-]+\.(?:py|sh))|(lean/[A-Za-z0-9_./-]+)")
BULLET = re.compile(r"^(?:[-*+]|\d+[.)])\s")
TABLE_ROW = re.compile(r"^\|")
EXCLUDE = {"CHANGELOG.md", "README.md"}
UNIT = "区块"


def units(text: str) -> list[list[tuple[int, str]]]:
    """切成判定区块：列表项 / 表格行 / 普通段落各一块；跳过 ``` 代码块。"""
    out: list[list[tuple[int, str]]] = []
    cur: list[tuple[int, str]] = []
    fenced = False

    def flush() -> None:
        nonlocal cur
        if cur:
            out.append(cur)
            cur = []

    for index, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if line.lstrip().startswith("```"):
            fenced = not fenced
            cur.append((index, ""))
            continue
        if fenced:
            cur.append((index, ""))
            continue
        if not stripped:
            flush()
            continue
        if stripped.startswith("#") or BULLET.match(stripped) or TABLE_ROW.match(stripped):
            flush()
            cur.append((index, line))
            if stripped.startswith("#"):
                flush()  # 标题自成一块：标题里的路径不该给后面的正文背书
            continue
        cur.append((index, line))
    flush()
    return out


def gated(block: list[tuple[int, str]], root: pathlib.Path) -> bool:
    """这一块里有没有点名一个真实存在的门禁/证明。"""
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
    for block in units(text):
        if gated(block, root):
            continue
        for number, line in block:
            if line.lstrip().startswith("#"):
                continue
            if RULE.search(line):
                found.append((number, line.strip()))
    return found


def tracked(root: pathlib.Path) -> list[str] | None:
    """`git ls-files -z` 的路径；没有 `.git` / git 失败 ⇒ None（调用方退文件系统）。"""
    proc = subprocess.run(["git", "-C", str(root), "ls-files", "-z"],
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    if proc.returncode != 0:
        return None
    text = proc.stdout.decode("utf-8", "replace")
    return [rel for rel in text.split("\0") if rel]


def docs(root: pathlib.Path) -> list[pathlib.Path]:
    """要扫的文档：tracked 的 `docs/**/*.md` 与根目录 `*.md`（排除 CHANGELOG/README）。"""
    tracked_rels = tracked(root)
    if tracked_rels is None:
        files = sorted(root.glob("docs/**/*.md")) + sorted(root.glob("*.md"))
        return [path for path in files if path.name not in EXCLUDE]
    out = []
    for rel in tracked_rels:
        if not rel.endswith(".md") or pathlib.Path(rel).name in EXCLUDE:
            continue
        if rel.startswith("docs/") or "/" not in rel:
            out.append(root / rel)
    return sorted(out)


def measure(root: pathlib.Path) -> dict[str, list[tuple[int, str]]]:
    """逐份文档数出未落到门禁的规矩句（只留非零的）。"""
    out: dict[str, list[tuple[int, str]]] = {}
    for path in docs(root):
        rows = scan_file(path, root)
        if rows:
            out[path.relative_to(root).as_posix()] = rows
    return out


def load_ledger(path: pathlib.Path) -> tuple[dict[str, int], list[str]]:
    """读台账；不存在 / 旧口径 / 形状不对 ⇒ `(空表, 判红理由)`，不静默当空表。"""
    if not path.is_file():
        return {}, [f"{path.name} 不存在：跑 --reseed 播种（删台账不等于没有规矩）"]
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return {}, [f"{path.name} 不是 JSON（{exc}）⇒ 读不出任何上限"]
    if not isinstance(data, dict) or "docs" not in data:
        return {}, [f"{path.name} 是旧口径（每份文档一条计数）：判定单位已改成「{UNIT}」，"
                    "跑 --reseed 重播"]
    if data.get("unit") != UNIT:
        return {}, [f"{path.name} 的单位是 {data.get('unit')!r}，本轮是 {UNIT!r}"
                    " ⇒ 读数不可比，跑 --reseed 重播"]
    body = data["docs"]
    if not isinstance(body, dict):
        return {}, [f"{path.name} 的 docs 必须是对象（每份文档一条计数）"]
    return {str(key): int(value) for key, value in body.items()}, []


def audit(root: pathlib.Path, ledger_path: pathlib.Path, list_all: bool = False) -> int:
    found = measure(root)
    ledger, problems = load_ledger(ledger_path)
    if problems:
        print(f"文档规矩台账判红（{len(problems)} 处）：")
        for line in problems:
            print("  " + line)
        return 1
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
        print("修法：删掉这句散文，改成「见 scripts/<门禁>.py」；把门禁写进同一区块也算。"
              "确要保留措辞，就先把它变成一条能判的规则。")
        return 1
    total = sum(len(rows) for rows in found.values())
    print(f"OK 文档规矩 {len(ledger)} 份在管、未落到门禁 {total} 条（只许减少）")
    return 0


def update(root: pathlib.Path, ledger_path: pathlib.Path) -> int:
    found = measure(root)
    payload = {rel: len(rows) for rel, rows in sorted(found.items())}
    old, problems = load_ledger(ledger_path)
    if problems:
        for line in problems:
            print(f"REFUSED {line}")
        return 1
    grew = [f"{rel} {old.get(rel, 0)} -> {count}（规矩变多且没有门禁，--update 不接受）"
            for rel, count in payload.items() if count > old.get(rel, 0)]
    if grew:
        for line in grew:
            print(f"REFUSED {line}")
        return 1
    write_ledger(ledger_path, payload)
    print(f"台账已写：{len(payload)} 份，合计 {sum(payload.values())} 条 → {ledger_path.name}")
    return 0


def reseed(root: pathlib.Path, ledger_path: pathlib.Path) -> int:
    """按当前口径重播（换判定单位 / 首次播种）。整本台账都会被改写，藏不住。"""
    found = measure(root)
    payload = {rel: len(rows) for rel, rows in sorted(found.items())}
    write_ledger(ledger_path, payload)
    print(f"台账已按「{UNIT}」重播：{len(payload)} 份，合计 {sum(payload.values())} 条"
          f" → {ledger_path.name}（之后只许减少）")
    return 0


def write_ledger(path: pathlib.Path, payload: dict[str, int]) -> None:
    data = {"unit": UNIT, "docs": payload}
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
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

    def quiet_reseed(root_: pathlib.Path, ledger_: pathlib.Path) -> int:
        with muted():
            return reseed(root_, ledger_)

    def repo(doc: str, *, gate: bool = True) -> pathlib.Path:
        root = pathlib.Path(tempfile.mkdtemp(prefix="docgate-"))
        (root / "docs").mkdir()
        if gate:
            (root / "scripts").mkdir()
            (root / "scripts" / "real_gate.py").write_text("", encoding="utf-8")
        (root / "docs" / "a.md").write_text(doc, encoding="utf-8")
        return root

    root = repo("禁止直接推 main：见 scripts/real_gate.py\n")
    check("区块里点名真门禁 ⇒ 不算未落地", scan_file(root / "docs/a.md", root), [])
    root = repo("禁止直接推 main\n")
    check("光写规矩、没有门禁 ⇒ 点名到行",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main")])
    root = repo("禁止直接推 main：见 scripts/missing_gate.py\n")
    check("点名的门禁文件不存在 ⇒ 不算落地",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main：见 scripts/missing_gate.py")])
    root = repo("禁止直接推 main\n\n见 scripts/real_gate.py\n")
    check("门禁写在另一区块 ⇒ 不算",
          scan_file(root / "docs/a.md", root), [(1, "禁止直接推 main")])

    bullet = "- 禁止直接推 main\n- 禁止跳过签名\n- 必须等检查全绿\n- 见 scripts/real_gate.py\n"
    root = repo(bullet)
    check("列表里只有列尾那一项点了门禁 ⇒ 其余三行照样点名",
          [number for number, _ in scan_file(root / "docs/a.md", root)], [1, 2, 3])
    root = repo("| 规矩 | 门禁 |\n| --- | --- |\n| 禁止推 main | scripts/real_gate.py |\n| 禁止跳签名 | 无 |\n")
    check("表格按行判：有门禁那行放行、没门禁那行点名",
          [number for number, _ in scan_file(root / "docs/a.md", root)], [4])

    root = repo("```\n禁止直接推 main\n```\n")
    check("代码块里的 `禁止` 不算规矩句", scan_file(root / "docs/a.md", root), [])
    root = repo("# 禁止直接推 main\n")
    check("标题不算规矩句（那是目录，不是规矩）", scan_file(root / "docs/a.md", root), [])

    # git tracked 口径：没被 tracked 的文件不算（本机临时文件曾经被数进去过）
    gitroot = pathlib.Path(tempfile.mkdtemp(prefix="docgate-git-"))
    (gitroot / "docs").mkdir()
    (gitroot / "docs" / "kept.md").write_text("禁止推\n", encoding="utf-8")
    (gitroot / "docs" / "untracked.md").write_text("禁止推\n", encoding="utf-8")
    (gitroot / "crate").mkdir()
    (gitroot / "crate" / "NOTES.md").write_text("禁止推\n", encoding="utf-8")

    def g(*args: str) -> None:
        subprocess.run(["git", "-C", str(gitroot), "-c", "user.email=t@t", "-c", "user.name=t",
                        *args], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    g("init", "-q")
    (gitroot / "scripts").mkdir()
    (gitroot / "scripts" / "real_gate.py").write_text("", encoding="utf-8")
    g("add", "-A", "docs/kept.md", "crate/NOTES.md", "scripts/real_gate.py")
    check("只扫 tracked 的 docs/ 与根目录 md（未跟踪 + 子目录 README 不算）",
          [path.name for path in docs(gitroot)], ["kept.md"])

    root = repo("禁止直接推 main\n")
    ledger = root / "scripts" / "ledger.json"
    check("台账不存在 ⇒ 红（不许静默当空表）", quiet_audit(root, ledger), 1)
    quiet_reseed(root, ledger)
    check("重播后等于台账 ⇒ 绿", quiet_audit(root, ledger), 0)
    ledger.write_text('{"docs/a.md": 1}\n', encoding="utf-8")
    check("旧口径台账 ⇒ 红", quiet_audit(root, ledger), 1)
    ledger.write_text(json.dumps({"unit": "段落", "docs": {"docs/a.md": 1}}) + "\n", encoding="utf-8")
    check("单位对不上 ⇒ 红", quiet_audit(root, ledger), 1)

    quiet_reseed(root, ledger)
    (root / "docs" / "a.md").write_text("禁止推\n禁止合\n", encoding="utf-8")
    check("超过台账 ⇒ 红", quiet_audit(root, ledger), 1)
    check("--update 拒绝变大", quiet_update(root, ledger), 1)
    (root / "docs" / "a.md").write_text("见 scripts/real_gate.py\n", encoding="utf-8")
    check("改写成指门禁 ⇒ 绿", quiet_audit(root, ledger), 0)
    check("--update 允许变小", quiet_update(root, ledger), 0)
    check("变小后台账空了", json.loads(ledger.read_text(encoding="utf-8"))["docs"], {})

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
    if "--reseed" in argv:
        return reseed(ROOT, LEDGER)
    if "--update" in argv:
        return update(ROOT, LEDGER)
    return audit(ROOT, LEDGER, list_all="--list" in argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))