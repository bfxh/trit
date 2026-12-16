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
CHAIN_NAME = "doc_chain_baseline.json"
ROLES = pathlib.Path("scripts") / "doc_roles.txt"

RULE = re.compile(r"禁止|严禁|不得|不许|不要|必须|一律|只许|绝不能")
GATE = re.compile(r"((?:scripts|tools)/[A-Za-z0-9_./-]+\.(?:py|sh))|(lean/[A-Za-z0-9_./-]+)")
TOOLS_GATE = re.compile(r"tools/[A-Za-z0-9_./-]+\.py")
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


def unclosed_fence(text: str) -> int | None:
    """返回没闭合的 ``` 围栏起始行号；全部闭合返回 None。

    未闭合时 `units()` 会把后面所有正文都当成代码块跳过 —— 一份文档开头放一个
    孤立的 ```，整份文档的规矩句就一条都数不到，所以这里必须硬判红。
    """
    opened: int | None = None
    for index, line in enumerate(text.splitlines(), start=1):
        if line.lstrip().startswith("```"):
            opened = index if opened is None else None
    return opened


def fence_problems(root: pathlib.Path) -> list[str]:
    """有文档 ``` 围栏没闭合就判红：后面的正文会被静默当代码跳过。"""
    problems: list[str] = []
    for path in docs(root):
        rel = path.relative_to(root).as_posix()
        line = unclosed_fence(path.read_text(encoding="utf-8", errors="replace"))
        if line is not None:
            problems.append(f"doc-unclosed-fence={rel}:{line}（``` 没闭合 ⇒ 后面正文全被当代码块跳过）")
    return problems


def gated(block: list[tuple[int, str]], root: pathlib.Path, registered: set[str] | None = None) -> bool:
    """这一块里有没有点名一个真实存在的门禁/证明。"""
    if registered is None:
        registered = gate_pkgs(root)
    for _, line in block:
        for match in GATE.finditer(line):
            rel = match.group(1) or match.group(2)
            if rel.startswith("tools/") and rel not in registered:
                continue
            if (root / rel).exists():
                return True
    return False


def scan_file(path: pathlib.Path, root: pathlib.Path,
              registered: set[str] | None = None) -> list[tuple[int, str]]:
    """返回这份文档里「未落到门禁上」的规矩句：[(行号, 文本)]。"""
    text = path.read_text(encoding="utf-8", errors="replace")
    found: list[tuple[int, str]] = []
    if registered is None:
        registered = gate_pkgs(root)
    for block in units(text):
        if gated(block, root, registered):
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


def glob_regex(pattern: str) -> re.Pattern[str]:
    """git 风格 glob → 正则：`**/` 可跨目录（含零段），`*` 不跨 `/`，`?` 单字符。"""
    out: list[str] = []
    i = 0
    while i < len(pattern):
        char = pattern[i]
        if char == "*" and pattern[i:i + 2] == "**":
            if pattern[i:i + 3] == "**/":
                out.append("(?:.*/)?")
                i += 3
            else:
                out.append(".*")
                i += 2
        elif char == "*":
            out.append("[^/]*")
            i += 1
        elif char == "?":
            out.append("[^/]")
            i += 1
        else:
            out.append(re.escape(char))
            i += 1
    return re.compile("^" + "".join(out) + "$")


def load_roles(root: pathlib.Path) -> tuple[list[tuple[str, str, str]], list[str]]:
    """读文档角色声明；返回 `([(glob, 角色, 理由)], 坏行)`。文件缺失 ⇒ 空表 + 判红。"""
    path = root / ROLES
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return [], [f"{ROLES.name} 读不到 ⇒ 哪些文档是「记录」没人声明"
                    "（删掉声明不等于都成了硬规矩，只是没人知道哪些不是）"]
    roles: list[tuple[str, str, str]] = []
    problems: list[str] = []
    for lineno, line in enumerate(text.splitlines(), 1):
        row = line.strip()
        if not row or row.startswith("#"):
            continue
        parts = row.split(None, 2)
        if len(parts) < 2 or parts[1] not in ("rule", "record"):
            problems.append(f"role-bad-line={lineno}: {row}（要 `路径glob rule|record 理由`）")
            continue
        pattern, role = parts[0], parts[1]
        reason = parts[2].strip() if len(parts) > 2 else ""
        if role == "record" and len(reason) < 4:
            problems.append(f"role-no-reason={pattern}（说 record 就得写清为什么它不是硬约束）")
            continue
        roles.append((pattern, role, reason))
    return roles, problems


def role_of(rel: str, roles: list[tuple[str, str, str]]) -> tuple[str, str]:
    """`(角色, 命中的 glob)`；没命中 ⇒ `("rule", "")`（新文档默认是硬规矩）。"""
    for pattern, role, _ in roles:
        if glob_regex(pattern).match(rel):
            return role, pattern
    return "rule", ""


def broad_record_pattern(pattern: str) -> bool:
    """record 的 glob 是否一把罩住整个 docs/（前缀空 / 只有 docs 这一级目录）。"""
    literal = re.split(r"[*?\[]", pattern, maxsplit=1)[0]
    if not literal:
        return True
    if literal.endswith("/"):
        parts = [part for part in literal.strip("/").split("/") if part]
        return len(parts) < 2
    return False


def cited_as_rule(root: pathlib.Path, rel: str) -> bool:
    """AGENTS.md 里是否把这个文件当规矩来源引用（「按 / 见 / 遵守 … 路径」）。"""
    agents = root / "AGENTS.md"
    try:
        text = agents.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return False
    pattern = re.compile(r"(?:^|[\s(（:：、，])(?:按|见|遵守|参照|依据|遵循|依照)"
                         r"[^。\n]{0,24}" + re.escape(rel), re.M)
    return bool(pattern.search(text))


def role_audit(root: pathlib.Path, roles: list[tuple[str, str, str]]) -> list[str]:
    """审角色声明：死条目、被 AGENTS.md 当规矩引用的却标成 record，两种都判红。"""
    rels = [path.relative_to(root).as_posix() for path in docs(root)]
    problems: list[str] = []
    for pattern, role, _ in roles:
        if role != "record":
            continue
        if broad_record_pattern(pattern):
            problems.append(f"role-too-broad={pattern}（record 的 glob 至少限定到 docs/ 下的具体子目录或文件名，"
                            "不许 docs/** 这种一把罩）")
        hits = [rel for rel in rels if glob_regex(pattern).match(rel)]
        if not hits:
            problems.append(f"role-dead={pattern}（没有 tracked 文档命中它）")
            continue
        for rel in hits:
            if cited_as_rule(root, rel):
                problems.append(f"role-cited-as-rule={rel}（AGENTS.md 按它执行 ⇒ 不能算记录）")
    return problems


def role_masks_debt(root: pathlib.Path, roles: list[tuple[str, str, str]],
                    ledger: dict[str, int]) -> list[str]:
    """台账里还有义务的文档被改判成 record：规矩句其实还在，只是被豁免藏起来了。"""
    problems: list[str] = []
    for rel, cap in ledger.items():
        if role_of(rel, roles)[0] != "record":
            continue
        path = root / rel
        if path.is_file():
            rows = scan_file(path, root)
            if rows:
                problems.append(f"role-masks-debt={rel}（改判 record 藏起 {len(rows)} 条未落到门禁的规矩句，"
                                f"台账 {cap}）")
    return problems


def measure(root: pathlib.Path, roles: list[tuple[str, str, str]] | None = None
            ) -> tuple[dict[str, list[tuple[int, str]]], int]:
    """逐份文档数出未落到门禁的规矩句；record 文档不计数，返回 `(表, 跳过的条数)`。"""
    if roles is None:
        roles, _ = load_roles(root)
    out: dict[str, list[tuple[int, str]]] = {}
    skipped = 0
    registered = gate_pkgs(root)
    for path in docs(root):
        rel = path.relative_to(root).as_posix()
        rows = scan_file(path, root, registered)
        if role_of(rel, roles)[0] == "record":
            skipped += len(rows)
            continue
        if rows:
            out[rel] = rows
    return out, skipped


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
    roles, role_problems = load_roles(root)
    found, skipped = measure(root, roles)
    ledger, ledger_problems = load_ledger(ledger_path)
    problems = role_problems + ledger_problems + fence_problems(root)
    if problems:
        print(f"文档规矩台账判红（{len(problems)} 处）：")
        for line in problems:
            print("  " + line)
        return 1
    problems += role_audit(root, roles)
    if problems:
        print(f"文档规矩台账判红（{len(problems)} 处）：")
        for line in problems:
            print("  " + line)
        return 1
    problems += role_masks_debt(root, roles, ledger)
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
    chain_cap, chain_problems = load_ledger(ledger_path.with_name(CHAIN_NAME))
    chain = chain_measure(root, roles) if not chain_problems else {}
    problems += chain_problems
    for rel, count in sorted(chain.items()):
        if count > chain_cap.get(rel, 0):
            problems.append(f"{rel}: 规矩压在「没有变异条目」的门上 {count} 条"
                            f" > 台账 {chain_cap.get(rel, 0)}（门自己没被抓过，"
                            "它给规矩背书是空的 ⇒ 补变异条目，或把这句话改成能判的规则）")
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
    print(f"OK 文档规矩 {len(ledger)} 份在管、未落到门禁 {total} 条（只许减少）；"
          f"另有 {skipped} 条在 record 文档里（不算义务）")
    return 0


def update(root: pathlib.Path, ledger_path: pathlib.Path) -> int:
    roles, role_problems = load_roles(root)
    if role_problems:
        for line in role_problems:
            print(f"REFUSED {line}")
        return 1
    fences = fence_problems(root)
    if fences:
        for line in fences:
            print(f"REFUSED {line}")
        return 1
    found, _ = measure(root, roles)
    payload = {rel: len(rows) for rel, rows in sorted(found.items())}
    old, problems = load_ledger(ledger_path)
    if problems:
        for line in problems:
            print(f"REFUSED {line}")
        return 1
    masked = role_masks_debt(root, roles, old)
    if masked:
        for line in masked:
            print(f"REFUSED {line}")
        return 1
    grew = [f"{rel} {old.get(rel, 0)} -> {count}（规矩变多且没有门禁，--update 不接受）"
            for rel, count in payload.items() if count > old.get(rel, 0)]
    chain_old, chain_problems = load_ledger(ledger_path.with_name(CHAIN_NAME))
    if chain_problems:
        for line in chain_problems:
            print(f"REFUSED {line}")
        return 1
    chain = chain_measure(root, roles)
    grew += [f"{rel} {chain_old.get(rel, 0)} -> {count}（规矩压到没变异条目的门上，"
             "--update 不接受）"
             for rel, count in chain.items() if count > chain_old.get(rel, 0)]
    if grew:
        for line in grew:
            print(f"REFUSED {line}")
        return 1
    write_ledger(ledger_path, payload)
    write_ledger(ledger_path.with_name(CHAIN_NAME), chain)
    print(f"台账已写：{len(payload)} 份，合计 {sum(payload.values())} 条 → {ledger_path.name}")
    return 0


def reseed(root: pathlib.Path, ledger_path: pathlib.Path) -> int:
    """按当前口径重播（换判定单位 / 首次播种）。整本台账都会被改写，藏不住。

    同口径旧台账读得出来时，重播也不接受变大（缺台账 / 旧口径 / 换单位才放行）；
    否则 audit 红了跑一次 --reseed 就能把新规矩洗成「台账内」。
    """
    roles, role_problems = load_roles(root)
    if role_problems:
        for line in role_problems:
            print(f"REFUSED {line}")
        return 1
    fences = fence_problems(root)
    if fences:
        for line in fences:
            print(f"REFUSED {line}")
        return 1
    old, old_problems = load_ledger(ledger_path)
    chain_old, chain_problems = load_ledger(ledger_path.with_name(CHAIN_NAME))
    if not old_problems:
        masked = role_masks_debt(root, roles, old)
        if masked:
            for line in masked:
                print(f"REFUSED {line}")
            return 1
    found, skipped = measure(root, roles)
    payload = {rel: len(rows) for rel, rows in sorted(found.items())}
    chain = chain_measure(root, roles)
    loosened: list[str] = []
    if not old_problems:
        loosened += [f"{rel} {old.get(rel, 0)} -> {count}（同口径台账可读时 --reseed 不接受变大）"
                     for rel, count in payload.items() if count > old.get(rel, 0)]
    if not chain_problems:
        loosened += [f"{rel} {chain_old.get(rel, 0)} -> {count}（chain 台账可读时 --reseed 不接受变大）"
                     for rel, count in chain.items() if count > chain_old.get(rel, 0)]
    if loosened:
        for line in loosened:
            print(f"REFUSED {line}")
        return 1
    write_ledger(ledger_path, payload)
    write_ledger(ledger_path.with_name(CHAIN_NAME), chain)
    print(f"台账已按「{UNIT}」重播：{len(payload)} 份，合计 {sum(payload.values())} 条"
          f"（另有 {skipped} 条在 record 文档里）→ {ledger_path.name}（之后只许减少）；"
          f"另有 {sum(chain.values())} 条压在没变异条目的门上 → {CHAIN_NAME}")
    return 0


def write_ledger(path: pathlib.Path, payload: dict[str, int]) -> None:
    data = {"unit": UNIT, "docs": payload}
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                    encoding="utf-8", newline="\n")


def registry_fast_tools(root: pathlib.Path) -> set[str]:
    """CI 经 `tools/checks.sh run -Ci` 会执行的 registry fast 自测工具。"""
    try:
        doc = json.loads((root / ".agent" / "checks" / "registry.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return set()
    checks = doc.get("checks") if isinstance(doc, dict) else None
    if not isinstance(checks, list):
        return set()
    out: set[str] = set()
    for check in checks:
        if not isinstance(check, dict) or check.get("kind") != "cmd":
            continue
        if check.get("tier") == "heavy" or check.get("local_only"):
            continue
        run = check.get("run")
        if isinstance(run, str):
            out.update(TOOLS_GATE.findall(run))
    return {rel for rel in out if (root / rel).is_file()}


def gate_pkgs(root: pathlib.Path) -> set[str]:
    """有变异条目的 scripts 门，或登记了 CI fast 自测的 tools 门 —— 才算「这道门被抓过」。"""
    out: set[str] = set()
    for path in sorted((root / "scripts" / "mutants").glob("*.json")):
        try:
            rows = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        for row in rows:
            if isinstance(row, dict) and isinstance(row.get("pkg"), str):
                out.add(row["pkg"])
    out.update(registry_fast_tools(root))
    return out


def chain_measure(root: pathlib.Path, roles: list[tuple[str, str, str]]) -> dict[str, int]:
    """每份文档里「指到没有变异条目的脚本」的规矩句数。

    规矩 → 门 → 变异：门禁自己没被人证过，它给规矩背书就是空的。`lean/` 不算 ——
    那一路由 Lean 的 CI 自己证明，不靠变异。
    """
    registered = gate_pkgs(root)
    out: dict[str, int] = {}
    for path in docs(root):
        rel = path.relative_to(root).as_posix()
        if "record" == role_of(rel, roles)[0]:  # 记录类不承担背书
            continue
        count = 0
        for block in units(path.read_text(encoding="utf-8", errors="replace")):
            if not any(RULE.search(line) for _, line in block):
                continue
            for _, line in block:
                for match in GATE.finditer(line):
                    target = match.group(1)
                    if target and target.startswith("tools/") and target not in registered:
                        continue
                    if target and (root / target).exists() and target not in registered:
                        count += 1
        if count:
            out[rel] = count
    return out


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
        (root / "scripts").mkdir()
        (root / "scripts" / "doc_roles.txt").write_text("# 没有 record 文档\n", encoding="utf-8")
        if gate:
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
    bad_fence = repo("```\n禁止直接推 main\n")
    bf_ledger = bad_fence / "scripts" / "ledger.json"
    check("未闭合围栏：重播拒绝（不能把后面规矩洗掉）", quiet_reseed(bad_fence, bf_ledger), 1)
    write_ledger(bf_ledger, {})
    write_ledger(bf_ledger.with_name(CHAIN_NAME), {})
    check("未闭合围栏 ⇒ 硬判红（不靠台账计数）", quiet_audit(bad_fence, bf_ledger), 1)
    check("未闭合围栏：--update 也拒绝（不能把被吞的规矩当零）", quiet_update(bad_fence, bf_ledger), 1)
    check("未闭合围栏被点名", any("unclosed-fence" in p for p in fence_problems(bad_fence)), True)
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
    check("--reseed 同口径也拒绝变大", quiet_reseed(root, ledger), 1)
    (root / "docs" / "a.md").write_text("见 scripts/real_gate.py\n", encoding="utf-8")
    check("改写成指门禁 ⇒ 绿", quiet_audit(root, ledger), 0)
    check("--update 允许变小", quiet_update(root, ledger), 0)
    check("变小后台账空了", json.loads(ledger.read_text(encoding="utf-8"))["docs"], {})

    # 文档角色：record 不计义务，但必须写理由、不能是死条目、不能被 AGENTS.md 当规矩
    rroot = repo("禁止直接推 main\n")
    (rroot / "AGENTS.md").write_text("# 规矩\n", encoding="utf-8")
    roles = rroot / "scripts" / "doc_roles.txt"
    rledger = rroot / "scripts" / "ledger.json"
    quiet_reseed(rroot, rledger)
    check("默认角色是 rule：规矩句进台账",
          json.loads(rledger.read_text(encoding="utf-8"))["docs"], {"docs/a.md": 1})
    roles.write_text("docs/a.md record 教训日志，写的是当时踩过什么\n", encoding="utf-8")
    check("改判 record 想抹掉台账旧义务 ⇒ 红", quiet_audit(rroot, rledger), 1)
    check("--reseed 拒绝用 record 抹掉台账旧义务", quiet_reseed(rroot, rledger), 1)
    write_ledger(rledger, {})
    write_ledger(rledger.with_name(CHAIN_NAME), {})
    check("record 文档不进义务台账",
          json.loads(rledger.read_text(encoding="utf-8"))["docs"], {})
    check("record 文档不计数 ⇒ 绿", quiet_audit(rroot, rledger), 0)
    roles.write_text("docs/** record 教训日志一把罩所有文档\n", encoding="utf-8")
    check("record 宽 glob 一把罩整个 docs ⇒ 红", quiet_audit(rroot, rledger), 1)
    roles.write_text("docs/a.md record 教训日志，写的是当时踩过什么\n", encoding="utf-8")
    roles.write_text("docs/a.md record\n", encoding="utf-8")
    check("record 没写理由 ⇒ 红", quiet_audit(rroot, rledger), 1)
    roles.write_text("docs/a.md maybe 理由在这里\n", encoding="utf-8")
    check("角色词写错 ⇒ 红", quiet_audit(rroot, rledger), 1)
    roles.write_text("docs/a.md record 教训日志\ndocs/none.md record 死条目没人写\n",
                     encoding="utf-8")
    check("record 没命中任何文档 ⇒ 红", quiet_audit(rroot, rledger), 1)
    roles.write_text("docs/a.md record 教训日志\n", encoding="utf-8")
    (rroot / "AGENTS.md").write_text("按 docs/a.md 的黑板口径执行\n", encoding="utf-8")
    check("被 AGENTS.md 当规矩引用 ⇒ 不能算 record", quiet_audit(rroot, rledger), 1)
    (rroot / "AGENTS.md").write_text("背景见 docs/a.md（历史事故记录）\n", encoding="utf-8")
    check("只是「背景见」引用 ⇒ 仍可算 record", quiet_audit(rroot, rledger), 0)

    # 规矩 → 门 → 变异：门自己没被变异抓过，它给规矩背书就是空的。
    croot = repo("禁止直接推 main：见 scripts/gate.py\n")
    (croot / "scripts" / "gate.py").write_text("x = 1\n", encoding="utf-8")
    cledger = croot / "scripts" / "ledger.json"
    ledger_seed = json.dumps({"unit": "区块", "docs": {}}, ensure_ascii=False) + "\n"
    cledger.write_text(ledger_seed, encoding="utf-8")
    (croot / "scripts" / "doc_chain_baseline.json").write_text(ledger_seed, encoding="utf-8")
    check("指到没变异条目的门 ⇒ 红", quiet_audit(croot, cledger), 1)
    check("这条规矩不算「没落地」（它确实点了门）",
          json.loads(cledger.read_text(encoding="utf-8"))["docs"], {})
    check("门自己没被变异抓过就不该被算成「落地」",
          chain_measure(croot, []), {"docs/a.md": 1})
    cledger.with_name("doc_chain_baseline.json").unlink()  # 首次播种：缺台账才放行链条增长
    quiet_reseed(croot, cledger)
    check("重播后冻结成台账 ⇒ 绿（欠账可见、只许减少）", quiet_audit(croot, cledger), 0)
    (croot / "scripts" / "mutants").mkdir()
    (croot / "scripts" / "mutants" / "gate.json").write_text(
        '[{"name": "m", "pkg": "scripts/gate.py", "file": "scripts/gate.py",'
        ' "old": "x", "new": "y"}]', encoding="utf-8")
    quiet_reseed(croot, cledger)
    check("门有了变异条目 ⇒ 绿", quiet_audit(croot, cledger), 0)
    check("有变异条目的门不算欠账（链的末段要真的查表）", chain_measure(croot, []), {})
    check("变异登记表被认出来", gate_pkgs(croot), {"scripts/gate.py"})
    (croot / "tools").mkdir()
    (croot / "tools" / "gtool.py").write_text("x = 1\n", encoding="utf-8")
    (croot / "docs" / "a.md").write_text("禁止乱来：见 tools/gtool.py\n", encoding="utf-8")
    check("tools 门存在但没登记 CI 自测 ⇒ 规矩仍不算落地",
          [n for n, _ in scan_file(croot / "docs" / "a.md", croot)], [1])
    check("未登记的 tools 门不冒充已落地，也不记链条欠账",
          chain_measure(croot, []), {})
    (croot / ".agent" / "checks").mkdir(parents=True)
    (croot / ".agent" / "checks" / "registry.json").write_text(
        json.dumps({"checks": [{"id": "C1", "kind": "cmd", "tier": "fast",
                                "run": "python tools/gtool.py --self-test"}]}),
        encoding="utf-8")
    check("tools 门有 registry fast 自测 ⇒ 链条认它", chain_measure(croot, []), {})
    check("registry fast 自测的 tools 门被认出来", gate_pkgs(croot),
          {"scripts/gate.py", "tools/gtool.py"})
    (croot / "docs" / "a.md").write_text(
        "禁止直接推 main：见 scripts/gate.py\n\n禁止跳过 hook：见 scripts/hook.py\n",
        encoding="utf-8")
    (croot / "scripts" / "hook.py").write_text("y = 1\n", encoding="utf-8")
    check("新欠一条压在没有条目的门上 ⇒ 红", quiet_audit(croot, cledger), 1)
    check("--reseed 拒绝新欠账（chain 变大）", quiet_reseed(croot, cledger), 1)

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
