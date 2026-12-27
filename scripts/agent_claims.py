#!/usr/bin/env python3
"""多智能体撞车提醒：谁在动哪个东西，双方都要被点名。

用法：
  python scripts/agent_claims.py claim --who <会话名> --repo <o/r> --paths <a/src b/src> \
      [--note "在做什么"] [--ttl 90] [--root <检出路径>] [--strict] [--no-impact]
      # --paths 必填：不给路径等于声明「整个仓」，库侧 normalize_paths 对空路径集直接判
      # ClaimBlankPath，而 gate() 又把空作用域当「什么都没占」——写进去就是条挡不住人的假声明。
      # 登记后自动算牵连面（impact.py）：未认领的下游 crate 直接点名；
      # --strict 有未认领牵连 ⇒ rc1；--root 缺省按 cwd 检出的 origin 尾段匹配 --repo
  python scripts/agent_claims.py release --who <宿主:会话id> [--id <编号>]
  python scripts/agent_claims.py renew --who <宿主:会话id> [--ttl ≤240]   # 长任务心跳
  python scripts/agent_claims.py list
  python scripts/agent_claims.py check          # 有重叠就红，并把**双方**都点名
  python scripts/agent_claims.py gate --who <会话名> --paths <a b> [--json]
      # 三态判定（与库里的 ClaimStore::gate 同一张表）：True=我登记过且全覆盖，
      # False=别人在效期里撞我，Unknown=没登记过（能动，但没人知道）
  python scripts/agent_claims.py compare --paths <a b> [--repo <o/r>]   # 重叠时并排比方案
  python scripts/agent_claims.py plan --id <编号> --plan <文本>          # 给已有声明补方案
  python scripts/agent_claims.py repair [--apply]                       # 修历史并发留下的重复 id
  python scripts/agent_claims.py --self-test

为什么要有这个（2026-11-03 实测的形状）：
  另一个智能体（ZCode 的 zodER）在 `~/.zcode/workspace/draft-*/trit-immune`
  做 TLS + 诊断解析扩展，6 个文件改了没提交；我这边同时在 `D:/KF/trit-immune`
  （同一个 crate 在单体仓里的另一份）推治理门。**两个仓目录同名、crate 同名、
  文件同名**，但两边都不知道对方在动它——直到人来提醒。
  交接账本 LEDGER 是"事后记账"，挡不住"同时动手"。

口径：
  - 声明（claim）= 我现在在动哪个仓的哪些路径，带 TTL；收工必须 release；
  - 两个**在效期内**的声明路径相交（或同一个 repo+分支）⇒ 判红，双方会话名都印出来；
  - 名单文件读不出/时间戳坏掉 ⇒ 判红（"不知道有没有人"不等于"没人"）；
  - 过期未收的声明单列为警告（可能那个会话已经死了，也可能它还在跑只是忘了续）。
  - 重叠不是先到先得：claim 带 --plan（或 --plan-file）写方案；重叠时先 compare 并排比
    「问题解释 / 兼容 / 牵连 / 回滚 / 验证」，败方 release 或收窄路径。没有方案的声明没资格比较。
  - claim/release/renew 走文件锁（名单是 read-modify-write）；repair 修历史并发留下的重复 id。
  - claim 自动跑 impact：认领 crates/x 会列出反向依赖闭包里没人认领的 crate（补认领或通知）；
    整仓声明跳过；cargo 取证失败 ⇒ 警（看不见不等于没有牵连）；--no-impact 跳过。
"""

from __future__ import annotations

import contextlib
import json
import os
import pathlib
import re
import subprocess
import sys
import time

import importlib.util

_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_sibling(name: str, filename: str):
    path = os.path.join(_SCRIPT_DIR, filename)
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_CRATE = _load_sibling("trit_agent_claims_crate", "agent_claims_crate.py")
_CLI = _load_sibling("trit_agent_claims_cli", "agent_claims_cli.py")
_CONSOLE = _load_sibling("trit_agent_claims_console", "agent_claims_console.py")
_SELFTEST = _load_sibling("trit_agent_claims_selftest", "agent_claims_selftest.py")
overlaps = _CRATE.overlaps
crate_of_repo = _CRATE.crate_of_repo
crate_relatives = _CRATE.crate_relatives
crate_twin = _CRATE.crate_twin
_say = _CONSOLE._say
_flag = _CLI._flag
_flag_list = _CLI._flag_list


def render(result: dict) -> None:
    _CLI.render(result, _say)

DEFAULT_CLAIMS = pathlib.Path(r"D:\KF\_handoff\CLAIMS.md")
TTL_CAP_MIN = 240
HOSTS = ("qoder", "zcode", "codex", "yan", "eac", "human")
WHO = re.compile(r"^(?P<host>[a-z]+):(?P<id>[a-z0-9][a-z0-9._-]{0,63})$")
_W = "qoder|zcode|codex|yan|eac"
_WHO_HOST_PAREN = re.compile(rf"^(?P<host>{_W})\s*\(\s*(?:sess(?:ion)?[ :]*)?(?P<id>[^)]+?)\s*\)$",
                             re.IGNORECASE)
_WHO_HOST_DASH = re.compile(rf"^(?P<host>{_W})[-_ ](?P<id>.+)$", re.IGNORECASE)
_WHO_ID_PAREN = re.compile(rf"^(?P<id>[^\s(]+?)\s*\(\s*(?P<host>{_W})\s*\)$", re.IGNORECASE)
HEADER = "# 活动声明（多智能体重叠提醒）\n\n机器读写：`scripts/agent_claims.py`。人可读，收工请 release。\n"
LINE = re.compile(r"^\|\s*(?P<id>\w+)\s*\|\s*(?P<who>[^|]*?)\s*\|\s*(?P<repo>[^|]*?)\s*\|"
                  r"\s*(?P<paths>[^|]*?)\s*\|\s*(?P<ts>\d+)\s*\|\s*(?P<ttl>\d+)\s*\|\s*(?P<note>[^|]*?)\s*\|"
                  r"(?:\s*(?P<renewed>\d+)\s*\|)?$")
SEP = "| id | who | repo | paths | claimed_at | ttl_min | note | renewed |"


def now() -> int:
    return int(time.time())


@contextlib.contextmanager
def _locked(path: pathlib.Path):
    """声明文件是 read-modify-write：两个会话同时 claim 会拿到同一个 id（实测 c3 撞过）。

    锁文件与名单同目录、同名 `.lock`；Windows 用 msvcrt，POSIX 用 flock。
    """
    lock = path.parent / (path.name + ".lock")
    lock.parent.mkdir(parents=True, exist_ok=True)
    handle = open(lock, "a+b")
    try:
        handle.seek(0, os.SEEK_END)
        if handle.tell() == 0:
            handle.write(b"x")
            handle.flush()
        if os.name == "nt":
            import msvcrt
            while True:
                try:
                    handle.seek(0)
                    msvcrt.locking(handle.fileno(), msvcrt.LK_LOCK, 1)
                    break
                except OSError:
                    time.sleep(0.05)
        else:
            import fcntl
            fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
        yield
    finally:
        try:
            if os.name == "nt":
                import msvcrt
                handle.seek(0)
                msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)
            else:
                import fcntl
                fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        except OSError:
            pass
        handle.close()


def plans_dir(path: pathlib.Path) -> pathlib.Path:
    """方案与名单分开存：名单是 8 列定宽表格，塞长文本会把解析写坏。"""
    return path.parent / (path.stem + ".plans")


def read_plan(path: pathlib.Path, claim_id: str) -> str | None:
    plan = plans_dir(path) / f"{claim_id}.md"
    try:
        return plan.read_text(encoding="utf-8")
    except OSError:
        return None


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9._-]+", "-", text.strip().lower()).strip("-") or "unknown"


def canonical_who(raw: str) -> str:
    """把历史写法归一成 `宿主:会话id`；归不了返回空串（调用方决定警告还是拒绝）。

    实测三种写法描述同一个人：`Qoder(sess dc34ac09)` / `qoder-56607d26` / `zodER(ZCode)`。
    `release --who` 是精确匹配，不归一就会出现"收不掉自己的声明"。
    """
    text = (raw or "").strip()
    if not text:
        return ""
    direct = WHO.match(text.lower())
    if direct:
        return f"{direct.group('host')}:{direct.group('id')}" if direct.group("host") in HOSTS else ""
    for pattern in (_WHO_HOST_PAREN, _WHO_HOST_DASH, _WHO_ID_PAREN):
        match = pattern.match(text)
        if match:
            host = match.group("host").lower()
            return f"{host}:{slug(match.group('id'))}"
    return ""


def parse_claims(text: str) -> tuple[list[dict], list[str]]:
    """返回 (声明, 解析不了的行)。坏行必须交出去，不许静默丢掉。"""
    claims, broken = [], []
    for raw in text.splitlines():
        line = raw.strip()
        if not line.startswith("|"):
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        # 表头行与分隔行不是声明：它们曾被当成坏行，把一次本来干净的检查判成红
        if not cells or cells[0] in ("", "id") or all(set(cell) <= set("-: ") for cell in cells):
            continue
        match = LINE.match(line)
        if not match:
            broken.append(line[:120])
            continue
        fields = match.groupdict()
        claims.append({"id": fields["id"], "who": fields["who"], "repo": fields["repo"],
                       "paths": [p for p in fields["paths"].split(",") if p.strip()],
                       "ts": int(fields["ts"]), "ttl": int(fields["ttl"]),
                       "note": fields["note"], "renewed": int(fields.get("renewed") or 0)})
    return claims, broken


def live(claim: dict, at: int) -> bool:
    return claim["ttl"] <= 0 or at - claim["ts"] <= claim["ttl"] * 60


# 共享表在单体仓里跟着库走；镜像仓（repo-tools）没有 crates/，就把同一份表放在 fixtures/。
# 两处都读不到才算失败——不是跳过。
INF = 2**63 - 1


def normalize_path(raw: str) -> str:
    """与库里 `normalize_path` 同口径：反斜杠转正斜杠、丢空段与 `.`、去掉首尾斜杠。

    不归一就会漏判同一个文件（`src\\.` 与 `src` 是一种写法）；`..`、盘符、绝对路径直接不收，
    因为声明的键必须是仓内相对路径，否则两边的"同一个路径"没有共同定义。
    """
    path = (raw or "").strip().replace("\\", "/").strip("/")
    if not path or ":" in path:
        return ""
    parts = [part for part in path.split("/") if part not in ("", ".")]
    if not parts or any(part == ".." for part in parts):
        return ""
    return "/".join(parts)


def covers(scope: str, path: str) -> bool:
    """只向下覆盖：`src` 覆盖 `src/a.rs`，`src/a.rs` 不覆盖 `src`。"""
    return scope == path or path.startswith(scope + "/")


def paths_overlap(left: str, right: str) -> bool:
    return covers(left, right) or covers(right, left)


# 与 crates/trit-orch/src/claim/core.rs 的同名常量逐字对齐（256/512）。
MAX_CLAIM_PATHS = 256
MAX_PATH_LEN = 512


def path_problems(raw_paths: list[str]) -> list[str]:
    """逐条按库口径验路径：`core.rs::normalize_path` 拒的东西这里必须拒，别写进台账再靠读的时候发现。

    放过去一条，留下的是一条「归一后为空」的声明：拿它和任何路径都不重叠，
    于是看着登记过、实际谁也挡不住——比没登记更坏（没登记至少回 `unknown` 提醒你先 claim）。
    空路径集不在这里管：那是「整个仓」这档作用域，要走 `--whole-repo` 显式声明（见 `cmd_claim`）。
    """
    problems: list[str] = []
    if len(raw_paths) > MAX_CLAIM_PATHS:
        problems.append(f"路径 {len(raw_paths)} 条，超过上限 {MAX_CLAIM_PATHS}（库侧 ClaimTooManyPaths）")
    for raw in raw_paths:
        text = (raw or "").strip().replace("\\", "/")
        if not text:
            problems.append(f"空路径（库侧 ClaimBlankPath）：{raw!r}")
        elif len(text.encode()) > MAX_PATH_LEN:
            problems.append(f"路径超过 {MAX_PATH_LEN} 字节（库侧 ClaimPathTooLong）：{text[:24]}…")
        elif text.startswith("/") or ":" in text:
            problems.append(f"绝对路径或带盘符（库侧 ClaimPathEscape）：{raw!r}")
        elif any(part in ("..", "*") for part in text.split("/")):
            problems.append(f"含 `..` 或 `*`（库侧 ClaimPathEscape）：{raw!r}")
        elif not normalize_path(raw):
            problems.append(f"归一后为空，等于没声明任何路径：{raw!r}")
    return problems


def expires_at_of(claim: dict) -> int:
    """台账行是 `ts + ttl_min`，共享表是绝对 `expires_at`；两边统一到后者比较。

    `ttl <= 0` 在这套 CLI 里表示"永不过期"（收工必须 release），库里没有这种声明，
    所以对拍表里不会出现，这里只把它折成极大值。
    """
    if "expires_at" in claim:
        return int(claim["expires_at"])
    ttl = int(claim.get("ttl", 0))
    return INF if ttl <= 0 else int(claim["ts"]) + ttl * 60


def owner_of_claim(claim: dict) -> str:
    return (claim.get("who") if claim.get("who") is not None else claim.get("owner") or "").strip()


def gate(claims: list[dict], who: str, paths: list[str], at: int) -> str:
    """三态判定：`true` / `unknown` / `false`，与 `ClaimStore::gate` 逐字对齐。

    先扫别人再扫自己：撞了就是 `false`，不许用自己那条把它洗成 `true`。
    全覆盖才算 `true`；其余（没登记、只覆盖一半、别人的已过期）都是 `unknown`。

    **`who` 在这里按原文比较**（与库的 `ClaimStore::gate` 同一口径，共享表也是这么写的）；
    "三种写法是同一个人"那件事在账本边界上做（`canonical_who`，写入与 release/renew 时）。
    两处混在一起，共享表就会跟着 Python 侧的归一规则漂。

    **`paths` 为空 = 整仓声明**，按 `overlaps` 的既有口径算全覆盖（拦别人也算、自己全覆盖也算）。
    早先这里把空作用域当「什么都没占」，于是同一条声明在 `conflicts` 里拦所有人、在 `gate` 里谁也不拦。
    库里表达不了这种作用域（`normalize_paths` 拒空集），共享对拍表里也就不会出现它——这条只补齐
    Python 侧两半口径的分歧，不改任何能对拍到的输入。
    """
    want = (who or "").strip()
    scoped = [normalize_path(p) for p in paths]
    if not want or not scoped or any(not p for p in scoped):
        return "unknown"
    live_claims = [(owner_of_claim(claim), expires_at_of(claim),
                    [normalize_path(x) for x in claim.get("paths", []) if normalize_path(x)])
                   for claim in claims]
    live_claims = [(owner, expires, scopes) for owner, expires, scopes in live_claims if expires > at]

    for path in scoped:
        for owner, _expires, scopes in live_claims:
            if owner != want and (not scopes or any(paths_overlap(scope, path) for scope in scopes)):
                return "false"
    for path in scoped:
        held = any(owner == want and (not scopes or any(covers(scope, path) for scope in scopes))
                   for owner, _expires, scopes in live_claims)
        if not held:
            return "unknown"
    return "true"


def cmd_gate(path: pathlib.Path, argv: list[str]) -> int:
    who = _flag(argv, "--who")
    paths = _flag_list(argv, "--paths")
    claims = read_claims(path)
    verdict = gate(claims, who, paths, now())
    if "--json" in argv:
        print(json.dumps({"tool": "agent-claims-gate", "who": who, "paths": paths,
                          "verdict": verdict, "claims": len(claims)}, ensure_ascii=False))
    else:
        label = {"true": "True（我登记过且全覆盖）", "false": "False（别人在效期里撞你）",
                 "unknown": "Unknown（没登记过；能动，但先 claim 一声）"}[verdict]
        _say(f"gate {who or '(无名)'} @ {paths or ['(没给路径)']} ⇒ {label}")
    return 1 if verdict == "false" else 0


def conflicts(claims: list[dict], at: int) -> tuple[list[str], list[str]]:
    """(拦路:重叠的双方点名, 警告:过期未收 / 跨仓同名路径)。

    拦：**同一个仓 + 路径相交**（含"整仓声明"：空路径集与谁都重叠）⇒ 一定撞，双方点名。
    警：同一个仓但路径不相交 ⇒ 不拦——两个智能体各改各的文件是常态，一律判红等于把闸门自己
    变成噪音源头（第二天就有人绕过它）；但**照样点名双方**，共享工作树/分支这件事得有人记着。
    不同仓但**同一份代码的两个落点**（独立仓 `x` 对上单体仓 `crates/x/…`）⇒ 警，并点出 crate 名；
    不同仓、字面路径名相交 ⇒ 也只警告：单体仓的 `crates/x/src/*` 与独立仓的 `src/*` 就是这个形状。
    """
    red, warn = [], []
    active = [c for c in claims if live(c, at)]
    for index, left in enumerate(active):
        for right in active[index + 1:]:
            same_repo = bool(left["repo"].strip()) and left["repo"].strip() == right["repo"].strip()
            if same_repo and overlaps(left["paths"], right["paths"]):
                red.append(f"{left['who']} ↔ {right['who']}"
                           f"｜同一个仓 {left['repo']} 且路径相交"
                           f"｜路径 {left['paths'] or ['(整个仓)']} × {right['paths'] or ['(整个仓)']}"
                           f"｜{left['note'] or '-'} / {right['note'] or '-'}")
            elif same_repo:
                warn.append(f"{left['who']} ↔ {right['who']}｜同一个仓 {left['repo']} 但路径不相交"
                            f"（{left['paths'] or ['(整个仓)']} × {right['paths'] or ['(整个仓)']}）"
                            "——不拦，但工作树/分支是共享的：切分支、改台账前先对齐，别把对方的 HEAD 带走")
            elif crate_twin(left, right):
                warn.append(f"{left['who']}@{left['repo']} 与 {right['who']}@{right['repo']} 改的是"
                            f"「同一份代码的两个落点」（crate {crate_twin(left, right)}：一边是独立仓、"
                            f"另一边是单体仓里的 crates/{crate_twin(left, right)}/）——不拦，但这是两份副本："
                            "一边搬文件、一边改原件，sync 时必撞；动手前互相报一声路径形状")
            elif overlaps(left["paths"], right["paths"]):
                warn.append(f"{left['who']}@{left['repo']} 与 {right['who']}@{right['repo']} "
                            f"路径名相交（{left['paths']} × {right['paths']}）"
                            "——不同仓不拦，但如果这是同一份代码的两份副本，先对齐")
    for claim in claims:
        if not live(claim, at):
            stale_min = (at - claim["ts"]) // 60 - claim["ttl"]
            warn.append(f"{claim['who']}｜{claim['repo']}｜过期 {stale_min} 分钟未收"
                        f"（那个会话可能已经死了，也可能还在跑忘续期）")
    return red, warn


def check(path: pathlib.Path) -> dict:
    if not path.is_file():
        # 文件不存在 = 没人登记过，但**也可能是这套还没被采用**；
        # 这不是"确认没人"，所以只报一条警告，不当成绿。
        return {"tool": "agent-claims", "claims": [], "red": [],
                "warn": ["没有任何声明文件：新会话开工前请先 claim（这条不判红，但等于没闸门）"],
                "broken": [], "green": True}
    claims, broken = parse_claims(path.read_text(encoding="utf-8"))
    red, warn = conflicts(claims, now())
    seen: dict[str, list[str]] = {}
    for claim in claims:
        seen.setdefault(claim["id"], []).append(claim["who"])
    for cid, owners in seen.items():
        if len(owners) > 1:
            red.append(f"同名声明 id={cid} 出现 {len(owners)} 次（{', '.join(owners)}）⇒ "
                       "按 id 收声明会收错人；库里的 ClaimStore 对同名 id 直接报错，两侧不能不一致")
    for claim in claims:
        fixed = canonical_who(claim["who"])
        if not fixed:
            warn.append(f"{claim['id']} 的 who={claim['who']!r} 归不出「宿主:会话id」；"
                        f"release --who 精确匹配会漏（可用 {'|'.join(HOSTS)}:id）")
        elif fixed != claim["who"]:
            warn.append(f"{claim['id']} 的 who={claim['who']!r} 建议写成 {fixed!r}")
        if claim["ttl"] > TTL_CAP_MIN:
            warn.append(f"{claim['id']} 的 ttl={claim['ttl']} 分钟超过上限 {TTL_CAP_MIN}；"
                        "长任务请用 renew 续期，别一次性占到底")
    red += [f"名单里有解析不了的行（不知道是谁在动什么 ⇒ 判红）：{line}" for line in broken]
    if red:
        missing = [claim["id"] for claim in claims
                   if live(claim, now()) and read_plan(path, claim["id"]) is None]
        if missing:
            warn.append(f"{len(missing)} 条在效声明没有 --plan（{', '.join(missing[:5])}）："
                        "重叠时只能先到先得——不符合「按方案质量裁决」的规则"
                        "（先 compare，再让败方 release 或收窄）")
    return {"tool": "agent-claims", "claims": claims, "red": red, "warn": warn,
            "broken": broken, "green": not red}


def read_claims(path: pathlib.Path) -> list[dict]:
    return parse_claims(path.read_text(encoding="utf-8"))[0] if path.is_file() else []


def write_claims(path: pathlib.Path, claims: list[dict]) -> None:
    lines = [HEADER, "", SEP, "| --- | --- | --- | --- | --- | --- | --- |"]
    for claim in claims:
        cells = [claim["id"], claim["who"], claim["repo"], ",".join(claim["paths"]),
                 str(claim["ts"]), str(claim["ttl"]), claim["note"],
                 str(claim.get("renewed", 0))]
        # 字段里出现 | 会截断解析 ⇒ 写侧就换掉，别把名单写坏
        lines.append("| " + " | ".join(str(cell).replace("|", "/") for cell in cells) + " |")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def impact_root(argv: list[str], repo: str) -> pathlib.Path | None:
    """--root 显式指定；否则按 cwd 检出的 origin 尾段匹配 --repo（不匹配 ⇒ 警并跳过）。"""
    if "--root" in argv and argv.index("--root") + 1 < len(argv):
        return pathlib.Path(argv[argv.index("--root") + 1])
    proc = subprocess.run(["git", "rev-parse", "--show-toplevel"],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != 0:
        return None
    root = pathlib.Path(proc.stdout.decode("utf-8", "replace").strip())
    if not (root / "Cargo.toml").is_file():
        return None
    proc = subprocess.run(["git", "-C", str(root), "remote", "get-url", "origin"],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != 0:
        return None
    remote = proc.stdout.decode("utf-8", "replace").strip()
    tail = remote.rstrip("/")
    if tail.endswith(".git"):
        tail = tail[:-4]
    if tail.replace(":", "/").split("/")[-1].lower() != repo.rstrip("/").split("/")[-1].lower():
        _say(f"[警] 牵连面未算：本地检出是 {remote}，与声明的 {repo} 不同（--root 可指定）")
        return None
    return root


def impact_report(path: pathlib.Path, argv: list[str], repo: str, paths: list[str]) -> int:
    """claim 写入后自动算牵连面，未认领下游点名；--strict 有未认领 ⇒ 附加 rc1。"""
    if "--no-impact" in argv:
        return 0
    if not paths:
        _say("牵连面：整仓声明覆盖全部 crate（无需窄化）")
        return 0
    root = impact_root(argv, repo)
    if root is None or not (root / "Cargo.toml").is_file():
        return 0
    cmd = [sys.executable, str(pathlib.Path(__file__).resolve().parent / "impact.py"),
           "--repo-root", str(root), "--files", *paths, "--claims", str(path), "--repo", repo]
    if "--strict" in argv:
        cmd.append("--strict")
    try:
        proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except OSError as exc:
        _say(f"[警] 牵连面未算：{exc}（看不见不等于没有牵连）")
        return 0
    for line in proc.stdout.decode("utf-8", "replace").splitlines():
        if line.strip():
            _say("  " + line)
    if proc.returncode == 2:
        _say("[警] 牵连面取证失败（impact rc=2）——看不见不等于没有牵连")
        return 0
    if proc.returncode == 1:
        _say("声明已写入；--strict 判红：存在未认领的牵连 crate（补认领或通知对方）")
        return 1
    return 0


def cmd_claim(path: pathlib.Path, argv: list[str]) -> int:
    def value(flag: str, default: str = "") -> str:
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else default

    def values(flag: str) -> list[str]:
        """`--paths a b c` 取到下一个选项为止——只取一个值等于把大半张声明面丢掉。"""
        if flag not in argv:
            return []
        out, index = [], argv.index(flag) + 1
        while index < len(argv) and not argv[index].startswith("--"):
            out.append(argv[index])
            index += 1
        return out

    raw_who = value("--who")
    who = canonical_who(raw_who)
    repo = value("--repo")
    paths = [p for p in values("--paths") if p]
    if not raw_who or not repo:
        _say("claim 需要 --who <会话名> 与 --repo <o/r>（谁在动哪个仓，缺一项就没法提醒对方）")
        return 1
    if not who:
        _say(f"FAIL --who {raw_who!r} 归不出「宿主:会话id」（宿主限定 {', '.join(HOSTS)}）。"
             "新声明一律写规范形，否则 release --who 精确匹配收不掉自己的声明")
        return 1
    bad = path_problems(values("--paths"))
    if bad:
        _say("FAIL claim 的路径不合库口径：" + "；".join(bad))
        return 1
    if not paths and "--whole-repo" not in argv:
        _say("FAIL claim 需要 --paths <仓内相对路径...>；确实要占整个仓就显式加 --whole-repo"
             "——不给路径会被记成整仓声明（`conflicts` 与谁都重叠、`gate` 按全覆盖判），"
             "这么宽的口子不该从手滑里长出来")
        return 1
    claims = read_claims(path)
    # 一个会话可以同时守几个仓；只有"同仓 + 同路径"才是重复声明
    dupes = [c for c in claims if c["who"] == who and c["repo"] == repo
             and overlaps([x.rstrip("/") for x in c["paths"]], [x.rstrip("/") for x in paths])]
    if dupes:
        _say(f"{who} 已在 {repo} 声明过这些路径：{dupes[0]['paths'] or '(整个仓)'}"
             "（要换范围先 release）")
        return 1
    ttl = int(value("--ttl", "90"))
    if ttl <= 0:
        _say("ttl 必须是正数分钟（不许用 0 表示永久占用，那样别人永远解不开）")
        return 1
    if ttl > TTL_CAP_MIN:
        _say(f"FAIL ttl={ttl} 超过上限 {TTL_CAP_MIN} 分钟：长任务用 `renew` 续期，"
             "一次占到底会让过期声明长期占位（实测有一本账里 3/4 条过期未收）")
        return 1
    plan = value("--plan")
    if "--plan-file" in argv:
        plan_path = pathlib.Path(value("--plan-file"))
        try:
            plan = plan_path.read_text(encoding="utf-8")
        except OSError as exc:
            _say(f"FAIL 读不到方案文件 {plan_path}：{exc}")
            return 1
    taken = {c["id"] for c in claims}
    serial = 1
    while f"c{serial}" in taken:
        serial += 1
    new_id = f"c{serial}"
    claims.append({"id": new_id, "who": who, "repo": repo, "paths": paths,
                   "ts": now(), "ttl": ttl, "note": value("--note")})
    write_claims(path, claims)
    if plan.strip():
        plans = plans_dir(path)
        plans.mkdir(parents=True, exist_ok=True)
        (plans / f"{new_id}.md").write_text(plan.strip() + "\n", encoding="utf-8")
    _say(f"已登记：{who} @ {repo} {paths or '(整个仓)'}（{ttl} 分钟；上限 {TTL_CAP_MIN}，"
         "超时请 renew）")
    if not plan.strip():
        _say("提示：未提供 --plan。与别人重叠时无法按方案质量裁决（规则：质量优先，不是先到先得）。")
    rc_impact = impact_report(path, argv, repo, paths)
    result = check(path)
    mine = [line for line in result["red"] if who in line]
    if mine:
        _say("提醒：这条与别人的在效声明重叠 ⇒ 双方都要对齐后再动手（下面已点名双方）")
        for line in mine:
            _say(f"  - {line}")
        return 1
    return rc_impact


def cmd_renew(path: pathlib.Path, argv: list[str]) -> int:
    """续期：把 claimed_at 推到现在并可改 ttl。长任务的心跳口。

    不续期就只能靠 ttl 一次占到底，而一次占到底在实测里出过两种坏账：
    过期未收长期占位（3/4 条）与 TTL 与工作时长严重不匹配（1461 分钟 vs 240）。
    """
    def value(flag: str, default: str = "") -> str:
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else default

    raw_who = value("--who")
    ident = value("--id")
    who = canonical_who(raw_who)
    if not who and not ident:
        _say("renew 需要 --who <宿主:会话id> 或 --id <编号>")
        return 1
    claims = read_claims(path)
    targets = [c for c in claims
               if (ident and c["id"] == ident)
               or (who and canonical_who(c["who"]) == who)]
    if not targets:
        _say(f"没找到要续期的声明（who={raw_who or '-'} id={ident or '-'}）")
        return 1
    ttl_raw = value("--ttl")
    ttl = int(ttl_raw) if ttl_raw else 0
    if ttl and ttl > TTL_CAP_MIN:
        _say(f"FAIL ttl={ttl} 超过上限 {TTL_CAP_MIN} 分钟")
        return 1
    at = now()
    for claim in targets:
        claim["ts"] = at
        claim["ttl"] = ttl or min(claim["ttl"], TTL_CAP_MIN)
        claim["renewed"] = claim.get("renewed", 0) + 1
    write_claims(path, claims)
    _say(f"已续期 {len(targets)} 条：{', '.join(c['id'] for c in targets)}"
         f"（ttl={targets[0]['ttl']} 分钟，renewed={targets[0]['renewed']}）")
    return 0


def cmd_release(path: pathlib.Path, argv: list[str]) -> int:
    who = argv[argv.index("--who") + 1] if "--who" in argv else ""
    cid = argv[argv.index("--id") + 1] if "--id" in argv else ""
    # 归一再比：三种历史写法描述的是同一个人，精确匹配会让你收不掉自己的声明
    who_key = canonical_who(who)
    claims = read_claims(path)
    # 两个条件同时给时必须同时满足：or 会把我这条 `--who X --id c1` 变成"把 X 全清掉"
    keep = [c for c in claims
            if not ((not who or (canonical_who(c["who"]) or c["who"]) == (who_key or who))
                    and (not cid or c["id"] == cid))]
    if len(keep) == len(claims):
        _say(f"没找到要释放的声明（who={who or '-'} id={cid or '-'}）")
        return 1
    write_claims(path, keep)
    _say(f"已释放 {len(claims) - len(keep)} 条")
    return 0


def cmd_compare(path: pathlib.Path, argv: list[str]) -> int:
    """重叠裁决的输入端：并排给出各家的方案，按质量选，不按先后。

    裁决不是工具替人做（"前瞻性"没法自动打分），工具能做的是：**没有方案就没有资格**
    参与比较；比完由败方 release/收窄，重叠自然消失。
    """
    def values(flag: str) -> list[str]:
        if flag not in argv:
            return []
        out, index = [], argv.index(flag) + 1
        while index < len(argv) and not argv[index].startswith("--"):
            out += [argv[index]]
            index += 1
        return out

    repo = argv[argv.index("--repo") + 1] if "--repo" in argv else ""
    paths = values("--paths")
    if not paths:
        _say("compare 需要 --paths <...>（要比对哪块）")
        return 1
    claims = read_claims(path)
    at = now()
    active = [c for c in claims if live(c, at)
              and (not repo or c["repo"].rstrip("/").split("/")[-1] == repo.rstrip("/").split("/")[-1])]
    pairs = [c for c in active if overlaps(c["paths"], paths)]
    if not pairs:
        _say("compare：没有在效期内的声明覆盖这些路径")
        return 0
    missing = 0
    for claim in pairs:
        plan = read_plan(path, claim["id"])
        _say(f"== {claim['id']}｜{claim['who']} @ {claim['repo'] or '-'}")
        _say(f"   路径：{claim['paths'] or '(整个仓)'}｜备注：{claim['note'] or '-'}")
        if plan is None:
            missing += 1
            _say("   方案：**缺失**（没有方案 = 没有资格按质量比较；请先补 --plan）")
            continue
        body = plan.strip().splitlines()
        for line in body[:12]:
            _say(f"   {line}")
        if len(body) > 12:
            _say(f"   …（共 {len(body)} 行）")
    _say("裁决只看方案质量（问题解释 / 兼容 / 牵连 / 回滚 / 验证），不看谁先到；"
         "败方 release 或收窄路径。")
    return 1 if len(pairs) > 1 and missing else 0


def cmd_plan(path: pathlib.Path, argv: list[str]) -> int:
    """给已有声明补/改方案（裁决前才写也来得及）。"""
    ident = argv[argv.index("--id") + 1] if "--id" in argv else ""
    text = argv[argv.index("--plan") + 1] if "--plan" in argv else ""
    if "--plan-file" in argv:
        try:
            text = pathlib.Path(argv[argv.index("--plan-file") + 1]).read_text(encoding="utf-8")
        except OSError as exc:
            _say(f"FAIL 读不到方案文件：{exc}")
            return 1
    claims = read_claims(path)
    if not ident or not any(claim["id"] == ident for claim in claims):
        _say(f"plan：找不到声明 id={ident or '-'}")
        return 1
    if not text.strip():
        _say("plan 需要 --plan <文本> 或 --plan-file <文件>")
        return 1
    plans = plans_dir(path)
    plans.mkdir(parents=True, exist_ok=True)
    (plans / f"{ident}.md").write_text(text.strip() + "\n", encoding="utf-8")
    _say(f"plan：已写入 {ident} 的方案")
    return 0


def cmd_repair(path: pathlib.Path, argv: list[str]) -> int:
    """修复历史并发留下的重复 id（两个会话同时 claim 各拿一个 cN）。

    默认只打印计划；`--apply` 才写回。方案文件跟着改名，避免孤儿。
    """
    claims = read_claims(path)
    if not claims:
        _say("repair：名单是空的")
        return 1
    seen: set[str] = set()
    taken = {c["id"] for c in claims}
    serial = 1
    renames: list[tuple[str, str, str]] = []
    for claim in claims:
        if claim["id"] not in seen:
            seen.add(claim["id"])
            continue
        while f"c{serial}" in taken:
            serial += 1
        new_id = f"c{serial}"
        taken.add(new_id)
        renames.append((claim["id"], new_id, claim["who"]))
        claim["id"] = new_id
    if not renames:
        _say("repair：没有重复 id")
        return 0
    for old_id, new_id, who in renames:
        _say(f"repair: {old_id} -> {new_id}（{who}）")
    if "--apply" not in argv:
        _say("repair：dry-run（加 --apply 写回）")
        return 0
    write_claims(path, claims)
    plans = plans_dir(path)
    for old_id, new_id, _who in renames:
        old_plan, new_plan = plans / f"{old_id}.md", plans / f"{new_id}.md"
        if old_plan.is_file() and not new_plan.exists():
            old_plan.replace(new_plan)
    _say(f"repair：已写回，重编 {len(renames)} 条")
    return 0


def dispatch(path: pathlib.Path, command: str, argv: list[str]) -> int:
    handlers = {
        "claim": cmd_claim,
        "release": cmd_release,
        "renew": cmd_renew,
        "repair": cmd_repair,
        "plan": cmd_plan,
    }
    if command in handlers:
        # 名单是 read-modify-write：两个会话同时 claim 会拿同一个 id（实测 c3 撞过）
        with _locked(path):
            return handlers[command](path, argv)
    if command == "compare":
        return cmd_compare(path, argv)
    if command == "hold-lock":
        seconds = float(argv[0]) if argv else 1.0
        with _locked(path):
            marker = path.parent / "hold-lock.ready"
            marker.write_text("ready", encoding="utf-8")
            time.sleep(seconds)
            marker.unlink(missing_ok=True)
        return 0
    if command == "gate":
        return cmd_gate(path, argv)
    if command in ("list", "check", ""):
        result = check(path)
        render(result)
        return 0 if result["green"] else 1
    _say(__doc__)
    return 0


def self_test() -> int:
    """自测主体在 agent_claims_selftest.py；这里保留 CLI/导入方使用的入口名。"""
    code = _SELFTEST.self_test(sys.modules[__name__])
    if code not in (0, 1):
        raise AssertionError(f"agent_claims selftest returned invalid exit code: {code!r}")
    return code


def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    path = DEFAULT_CLAIMS
    if "--claims" in argv:
        path = pathlib.Path(argv[argv.index("--claims") + 1])
    command = argv[0] if argv else ""
    return dispatch(path, command, argv[1:])


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
