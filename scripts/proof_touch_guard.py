#!/usr/bin/env python3
"""通用证明面触碰守卫（Lean / Verus / Kani）：证明「没碰」，碰了必有日志/告警。

不判断改得好不好，只看相对基准提交证明面是否原封未动：未触碰出收据（base/head +
domain + surface_digest）；动了就列出增/删/改/模式变化/未跟踪新文件，写追加式哈希链日志，
未授权判红并写告警（stderr + GitHub annotation + step summary + alert JSON）。保护范围见
`.github/proof-touch-protected.txt` 的 [common] / [lean] / [verus] / [kani] 分段：
三类证明本体 + 证明门禁，不含正常开发的 Rust 实现。

`--domain all`（默认）一次核验全部三类证明面；`--domain lean|verus|kani` 只核验该域
（加 [common] 守卫基础设施）。CI 的 lean.yml / verus.yml / kani.yml 各跑自己的域，
本地 pre-commit 跑 all。

开发者例外 = 白名单 `.github/proof-developers.txt` 身份 + 显式理由，缺一不可：本地
`--developer-reason` / `PROOF_TOUCH_DEV_REASON`（兼容旧名 `LEAN_TOUCH_DEV_REASON`），
CI 用 PR 标签 `proof-touch-approved`（兼容旧标签 `lean-touch-approved`）。
授权触碰仍记 DEVELOPER_AUTHORIZED_TOUCH + warning，不伪装成未触碰。

诚实边界：守卫记录/告警并让 CI 与本地 pre-commit 拦截越权触碰，但不是内核级沙箱；
能完全控制工作树与 CI 的仓库管理员可绕过仓内检查，强对抗保证靠分支保护/必需检查兜底。

用法：`--self-test`、`--verify`、`--domain lean|verus|kani|all`、`--base FETCH_HEAD`、
`--staged --base HEAD`、`--verify-log <path>`、`--developer-reason "更新证明"`。
"""

from __future__ import annotations

import argparse
import contextlib
import dataclasses
import datetime as dt
import hashlib
import json
import os
import pathlib
import re
import stat
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
MANIFEST = ".github/proof-touch-protected.txt"
DEVELOPERS = ".github/proof-developers.txt"
GUARD_SCRIPT = "scripts/proof_touch_guard.py"
SELF_PATHS = (MANIFEST, DEVELOPERS, GUARD_SCRIPT)
SHARED = "common"
DOMAINS = ("lean", "verus", "kani")
REQUIRED_ANCHORS = {
    "lean": "lean/**",
    "verus": "verus/**",
    "kani": "crates/trit-core/kani/**",
}
DEFAULT_LOG_NAME = "proof-touch-audit.jsonl"
GENESIS_HASH = "0" * 64
LOG_KIND = "proof-touch-receipt"
VERSION = 1


def env_value(env: dict[str, str], suffix: str) -> str:
    """读 PROOF_TOUCH_<suffix>，兼容旧 LEAN_TOUCH_<suffix>。"""
    return env.get(f"PROOF_TOUCH_{suffix}") or env.get(f"LEAN_TOUCH_{suffix}") or ""


class GuardError(Exception):
    """读不到/判不了时的 fail-closed 错误，调用方按红处理。"""

@dataclasses.dataclass(frozen=True)
class Entry:
    oid: str
    mode: str
    kind: str

def iso_now() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

def reconfigure_stdio() -> None:
    for s in (sys.stdout, sys.stderr):
        if hasattr(s, "reconfigure"): s.reconfigure(encoding="utf-8", errors="replace")

# git 与清单读取

def run_git(root: pathlib.Path, args: list[str], *, binary: bool = False) -> bytes | str:
    env = {**os.environ, "GIT_TERMINAL_PROMPT": "0", "LC_ALL": "C"}
    try:
        proc = subprocess.run(["git", "-C", str(root), *args],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    except OSError as exc:
        raise GuardError(f"git 起不来：{exc}") from exc
    if proc.returncode != 0:
        err = proc.stderr.decode("utf-8", "replace").strip()
        raise GuardError(f"git {' '.join(args[:3])} 失败（rc={proc.returncode}）：{err[:300]}")
    return proc.stdout if binary else proc.stdout.decode("utf-8", "replace")

def git_ok(root: pathlib.Path, args: list[str]) -> bool:
    try:
        run_git(root, args); return True
    except GuardError:
        return False

def glob_regex(pattern: str) -> re.Pattern[str]:
    """git 风格 glob：** 跨目录，* 不跨 /，? 单字符。"""
    out: list[str] = []
    i, n = 0, len(pattern)
    while i < n:
        if pattern.startswith("**", i):
            out.append(".*"); i += 2
        elif pattern[i] == "*":
            out.append("[^/]*"); i += 1
        elif pattern[i] == "?":
            out.append("[^/]"); i += 1
        else:
            out.append(re.escape(pattern[i])); i += 1
    return re.compile("^" + "".join(out) + "$")

def _read_file(path: pathlib.Path, label: str) -> str:
    if not path.is_file():
        raise GuardError(f"{label} 读不到：{path.name}（读不到不等于没碰）")
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:
        raise GuardError(f"{label} 读不出来：{exc}") from exc

def patterns_for(sections: dict[str, list[str]], domain: str) -> list[str]:
    common = list(sections[SHARED])
    if domain == "all":
        out = list(common)
        for d in DOMAINS:
            for pattern in sections[d]:
                if pattern not in out:
                    out.append(pattern)
        return out
    if domain not in DOMAINS:
        raise GuardError(f"未知证明域：{domain!r}（应为 lean / verus / kani / all）")
    return common + list(sections[domain])

def load_manifest(root: pathlib.Path) -> dict[str, list[str]]:
    sections: dict[str, list[str]] = {SHARED: [], **{d: [] for d in DOMAINS}}
    current: str | None = None
    for lineno, raw in enumerate(_read_file(root / MANIFEST, "受保护面清单").splitlines(), start=1):
        line = raw.split("#", 1)[0].strip()
        if not line: continue
        if line.startswith("[") and line.endswith("]"):
            name = line[1:-1].strip()
            if name not in sections:
                raise GuardError(f"{MANIFEST}:{lineno} 未知段名：{line!r}（只允许 [common]/[lean]/[verus]/[kani]）")
            current = name
            continue
        if current is None:
            raise GuardError(f"{MANIFEST}:{lineno} 路径必须写在 [common]/[lean]/[verus]/[kani] 段内：{line!r}")
        if line.startswith("/") or ".." in line.split("/") or "\\" in line:
            raise GuardError(f"{MANIFEST}:{lineno} 非法 pattern：{line!r}")
        sections[current].append(line)
    if not sections[SHARED]:
        raise GuardError(f"{MANIFEST} 缺少 [common] 段 ⇒ 守卫自身与共享门禁失明，按红处理")
    for domain, anchor in REQUIRED_ANCHORS.items():
        if not sections[domain]:
            raise GuardError(f"{MANIFEST} 缺少 [{domain}] 段 ⇒ 该证明面失明，按红处理")
        if anchor not in sections[domain]:
            raise GuardError(f"{MANIFEST} [{domain}] 缺少 {anchor} ⇒ 该证明本体不受保护，按红处理")
    for domain in DOMAINS:
        rxs = [glob_regex(p) for p in patterns_for(sections, domain)]
        for required in SELF_PATHS:
            if not any(rx.match(required) for rx in rxs):
                raise GuardError(f"{MANIFEST} [{domain}] 未覆盖守卫自身路径 {required} ⇒ 防失明检查失败")
    return sections

def load_developers(root: pathlib.Path) -> list[tuple[str, str]]:
    devs: list[tuple[str, str]] = []
    for lineno, raw in enumerate(_read_file(root / DEVELOPERS, "开发者白名单").splitlines(), start=1):
        line = raw.split("#", 1)[0].strip()
        if not line: continue
        parts = line.split()
        if len(parts) > 2:
            raise GuardError(f"{DEVELOPERS}:{lineno} 格式应为 <login> [email]")
        devs.append((parts[0].lower(), parts[1].lower() if len(parts) == 2 else ""))
    if not devs:
        raise GuardError(f"{DEVELOPERS} 是空表 ⇒ 无人可授权，按红处理")
    return devs

def is_developer(login: str, email: str, devs: list[tuple[str, str]]) -> bool:
    ident = (login or email).lower()
    return any(ident == d[0] or (bool(d[1]) and ident == d[1]) for d in devs)

def git_config(root: pathlib.Path, key: str) -> str:
    try:
        return str(run_git(root, ["config", "--get", key])).strip()
    except GuardError:
        return ""

def resolve_actor(root: pathlib.Path, explicit: str | None, env: dict[str, str]) -> tuple[str, str]:
    login = (explicit or env_value(env, "ACTOR") or git_config(root, "user.name")).strip()
    email = (env_value(env, "ACTOR_EMAIL") or git_config(root, "user.email")).strip()
    login = login or email
    if not login:
        raise GuardError("取不到触碰者身份（git user.name 与 PROOF_TOUCH_ACTOR 都为空）")
    return login, email

# 证明面快照与差异
def git_blob_oid(data: bytes) -> str:
    header = f"blob {len(data)}\0".encode("ascii")
    return hashlib.sha1(header + data).hexdigest()

def parse_ls_tree(raw: bytes, rxs: list[re.Pattern[str]]) -> dict[str, Entry]:
    snap: dict[str, Entry] = {}
    for record in raw.split(b"\0"):
        if not record: continue
        meta, sep, rel_b = record.partition(b"\t")
        if not sep: raise GuardError("git ls-tree 输出形状不对")
        rel = rel_b.decode("utf-8", "surrogateescape")
        if not any(rx.match(rel) for rx in rxs): continue
        parts = meta.decode("ascii").split()
        if len(parts) != 3: raise GuardError(f"git ls-tree 元数据形状不对：{meta!r}")
        mode, kind, oid = parts
        snap[rel] = Entry(oid=oid, mode=mode, kind=kind)
    return snap

def snapshot_base(root: pathlib.Path, base_sha: str, patterns: list[str]) -> dict[str, Entry]:
    rxs = [glob_regex(p) for p in patterns]
    raw = run_git(root, ["ls-tree", "-r", "-z", base_sha, "--"], binary=True)
    assert isinstance(raw, bytes)
    return parse_ls_tree(raw, rxs)

def parse_ls_files(raw: bytes, rxs: list[re.Pattern[str]]) -> tuple[dict[str, Entry], set[str]]:
    snap: dict[str, Entry] = {}
    conflicts: set[str] = set()
    for record in raw.split(b"\0"):
        if not record: continue
        meta, sep, rel_b = record.partition(b"\t")
        if not sep: raise GuardError("git ls-files 输出形状不对")
        rel = rel_b.decode("utf-8", "surrogateescape")
        if not any(rx.match(rel) for rx in rxs): continue
        parts = meta.decode("ascii").split()
        if len(parts) != 3: raise GuardError(f"git ls-files 元数据形状不对：{meta!r}")
        mode, oid, stage = parts
        if stage != "0":
            conflicts.add(rel)
            continue
        kind = "symlink" if mode == "120000" else ("gitlink" if mode == "160000" else "blob")
        snap[rel] = Entry(oid=oid, mode=mode, kind=kind)
    return snap, conflicts

def snapshot_index(root: pathlib.Path, patterns: list[str]) -> dict[str, Entry]:
    rxs = [glob_regex(p) for p in patterns]
    raw = run_git(root, ["ls-files", "-s", "-z"], binary=True)
    assert isinstance(raw, bytes)
    snap, conflicts = parse_ls_files(raw, rxs)
    if conflicts:
        raise GuardError(f"索引在受保护路径上有未解决冲突：{sorted(conflicts)[:5]}")
    return snap

def _index_modes(root: pathlib.Path) -> dict[str, str]:
    raw = run_git(root, ["ls-files", "-s", "-z"], binary=True)
    assert isinstance(raw, bytes)
    modes: dict[str, str] = {}
    for record in raw.split(b"\0"):
        if not record:
            continue
        meta, sep, rel_b = record.partition(b"\t")
        if not sep:
            continue
        parts = meta.decode("ascii").split()
        if len(parts) == 3 and parts[2] == "0":
            modes[rel_b.decode("utf-8", "surrogateescape")] = parts[0]
    return modes

def _worktree_entry(path: pathlib.Path, rel: str, index_modes: dict[str, str]) -> Entry:
    st = path.lstat()
    if stat.S_ISLNK(st.st_mode):
        target = os.readlink(path).encode("utf-8", "surrogateescape")
        return Entry(oid=git_blob_oid(target), mode="120000", kind="symlink")
    if not stat.S_ISREG(st.st_mode):
        raise GuardError(f"受保护路径不是普通文件/软链接：{rel}")
    data = path.read_bytes()
    mode = index_modes.get(rel)
    if mode is None:
        mode = "100755" if (os.name != "nt" and st.st_mode & 0o111) else "100644"
    return Entry(oid=git_blob_oid(data), mode=mode, kind="blob")

def snapshot_worktree(root: pathlib.Path, patterns: list[str]) -> dict[str, Entry]:
    rxs = [glob_regex(p) for p in patterns]
    index_modes = _index_modes(root)
    snap: dict[str, Entry] = {}

    def add(rel: str, path: pathlib.Path, rx: re.Pattern[str]) -> None:
        if rel not in snap and rx.match(rel):
            snap[rel] = _worktree_entry(path, rel, index_modes)

    for pattern, rx in zip(patterns, rxs):
        if not any(ch in pattern for ch in "*?"):
            path = root / pattern
            if os.path.lexists(path):
                if path.is_dir() and not path.is_symlink():
                    raise GuardError(f"受保护路径是目录而非文件：{pattern}")
                add(pattern, path, rx)
            continue
        prefix = re.split(r"[*?]", pattern, maxsplit=1)[0]
        base_rel = prefix.rsplit("/", 1)[0] if "/" in prefix else ""
        base_dir = root / base_rel if base_rel else root
        if not base_dir.is_dir():
            continue
        for dirpath, dirnames, filenames in os.walk(base_dir, topdown=True, followlinks=False):
            here = pathlib.Path(dirpath)
            rel_dir = here.relative_to(root).as_posix()
            if rel_dir == ".":
                rel_dir = ""
            dirnames[:] = sorted(
                d for d in dirnames
                if d != ".git" and not (rel_dir == "lean" and d == ".lake")
            )
            for d in list(dirnames):
                dp = here / d
                if dp.is_symlink():
                    add(dp.relative_to(root).as_posix(), dp, rx)
                    dirnames.remove(d)
            for name in sorted(filenames):
                fp = here / name
                add(fp.relative_to(root).as_posix(), fp, rx)
    return snap

def surface_digest(snap: dict[str, Entry]) -> str:
    h = hashlib.sha256()
    for rel in sorted(snap):
        e = snap[rel]
        h.update(f"{rel}\0{e.mode}\0{e.oid}\n".encode("utf-8", "surrogateescape"))
    return h.hexdigest()

def diff_snapshots(base: dict[str, Entry], now: dict[str, Entry]) -> list[dict]:
    def row(status: str, rel: str, old: Entry | None, new: Entry | None) -> dict:
        return {"status": status, "path": rel,
                "old_mode": old.mode if old else None, "old_oid": old.oid if old else None,
                "new_mode": new.mode if new else None, "new_oid": new.oid if new else None}

    changes: list[dict] = []
    for rel in sorted(set(base) | set(now)):
        old, new = base.get(rel), now.get(rel)
        if old is None:
            changes.append(row("A", rel, old, new))
        elif new is None:
            changes.append(row("D", rel, old, new))
        elif old.mode != new.mode or old.oid != new.oid:
            changes.append(row("T" if old.mode != new.mode and old.oid == new.oid else "M", rel, old, new))
    return changes

def resolve_base(root: pathlib.Path, explicit: str | None, staged: bool, env: dict[str, str]) -> tuple[str, str]:
    base = explicit or env_value(env, "BASE").strip()
    if staged:
        base = base or "HEAD"
    elif not base:
        if git_ok(root, ["rev-parse", "--verify", "--quiet", "origin/main^{commit}"]):
            merged = str(run_git(root, ["merge-base", "origin/main", "HEAD"])).strip()
            base = merged or "HEAD"
        else:
            base = "HEAD"
    sha = str(run_git(root, ["rev-parse", "--verify", "--quiet", f"{base}^{{commit}}"])).strip()
    if not sha:
        raise GuardError(f"基准提交解析不到：{base!r}")
    return base, sha

# 追加式哈希链日志
def canonical_bytes(obj: dict) -> bytes:
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")

def entry_hashes(entry: dict) -> tuple[str, str]:
    body = {k: v for k, v in entry.items() if k not in ("payload_hash", "entry_hash")}
    payload_hash = hashlib.sha256(canonical_bytes(body)).hexdigest()
    chain = f"{entry.get('prev_hash', '')}\n{payload_hash}".encode("ascii")
    return payload_hash, hashlib.sha256(chain).hexdigest()

def anchor_path(log_path: pathlib.Path) -> pathlib.Path:
    return log_path.with_name(log_path.name + ".head")

def verify_log(log_path: pathlib.Path) -> tuple[list[str], str, int]:
    """校验日志哈希链与头锚；返回 (问题清单, 最后 entry_hash, 条数)。"""
    problems: list[str] = []
    if not log_path.exists():
        if anchor_path(log_path).exists():
            return [f"日志缺失但头锚存在：{log_path}"], GENESIS_HASH, 0
        return [], GENESIS_HASH, 0
    try:
        lines = log_path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError) as exc:
        return [f"日志读不出来：{exc}"], GENESIS_HASH, 0
    prev = GENESIS_HASH
    count = 0
    for lineno, line in enumerate(lines, start=1):
        if not line.strip():
            problems.append(f"第 {lineno} 行是空行")
            continue
        try:
            row = json.loads(line)
        except ValueError as exc:
            problems.append(f"第 {lineno} 行坏 JSON：{exc}")
            continue
        if not isinstance(row, dict):
            problems.append(f"第 {lineno} 行不是 JSON 对象")
            continue
        if row.get("kind") != LOG_KIND or row.get("version") != VERSION:
            problems.append(f"第 {lineno} 行 kind/version 不对")
        if row.get("seq") != count:
            problems.append(f"第 {lineno} 行 seq={row.get('seq')!r}，期望 {count}")
        if row.get("prev_hash") != prev:
            problems.append(f"第 {lineno} 行 prev_hash 断链")
        payload_hash, entry_hash = entry_hashes(row)
        if row.get("payload_hash") != payload_hash:
            problems.append(f"第 {lineno} 行 payload_hash 不匹配（内容被改）")
        if row.get("entry_hash") != entry_hash:
            problems.append(f"第 {lineno} 行 entry_hash 不匹配")
        prev = str(row.get("entry_hash") or "")
        count += 1
    if problems:
        return problems, prev, count
    head = anchor_path(log_path)
    if head.exists():
        try:
            anchor = json.loads(head.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return [f"日志头锚读不出来：{head}"], prev, count
        if not isinstance(anchor, dict) or anchor.get("count") != count or anchor.get("entry_hash") != prev:
            problems.append(f"日志头锚不一致（疑似截断/替换）：log count={count} anchor={anchor!r}")
    return problems, prev, count

@contextlib.contextmanager
def log_lock(log_path: pathlib.Path):
    log_path.parent.mkdir(parents=True, exist_ok=True)
    lock = log_path.with_name(log_path.name + ".lock")
    deadline = time.time() + 10.0
    while True:
        try:
            fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.write(fd, str(os.getpid()).encode("ascii"))
            break
        except FileExistsError:
            try:
                if time.time() - lock.stat().st_mtime > 30.0:
                    lock.unlink()
                    continue
            except OSError:
                pass
            if time.time() > deadline:
                raise GuardError(f"审计日志锁等待超时：{lock}")
            time.sleep(0.05)
    try:
        yield
    finally:
        os.close(fd)
        try:
            lock.unlink()
        except OSError:
            pass

def append_log(log_path: pathlib.Path, payload: dict) -> dict:
    with log_lock(log_path):
        problems, prev, count = verify_log(log_path)
        if problems:
            raise GuardError("审计日志完整性校验失败，拒绝追加：" + "；".join(problems[:3]))
        entry = {"seq": count, "kind": LOG_KIND, "version": VERSION, "ts": iso_now(),
                 "prev_hash": prev, **payload}
        payload_hash, entry_hash = entry_hashes(entry)
        entry["payload_hash"] = payload_hash
        entry["entry_hash"] = entry_hash
        line = json.dumps(entry, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n"
        with open(log_path, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(line)
            fh.flush()
            os.fsync(fh.fileno())
        head = anchor_path(log_path)
        tmp = head.with_name(head.name + ".tmp")
        tmp.write_text(json.dumps({"count": count + 1, "entry_hash": entry_hash},
                                  ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")
        os.replace(tmp, head)
        return entry

def resolve_log_path(root: pathlib.Path, explicit: str | None, env: dict[str, str]) -> pathlib.Path:
    if explicit or env_value(env, "LOG"):
        return pathlib.Path(explicit or env_value(env, "LOG")).resolve()
    common = pathlib.Path(str(run_git(root, ["rev-parse", "--git-common-dir"])).strip())
    return ((common if common.is_absolute() else root / common) / DEFAULT_LOG_NAME).resolve()

def resolve_alert_path(log_path: pathlib.Path, env: dict[str, str]) -> pathlib.Path:
    if env_value(env, "ALERT_FILE"):
        return pathlib.Path(env_value(env, "ALERT_FILE")).resolve()
    return log_path.with_name(log_path.name + ".alert.json")

def write_json_atomic(path: pathlib.Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
                   encoding="utf-8")
    os.replace(tmp, path)

# 判定与输出

def gh_escape(text: str) -> str:
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")

def append_summary(path: pathlib.Path | None, md: str) -> None:
    if path is None:
        return
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, "a", encoding="utf-8", newline="\n") as fh:
            fh.write(md.rstrip("\n") + "\n\n")
    except OSError:
        pass

def changed_lines(changes: list[dict]) -> list[str]:
    return [f"  {c['status']} {c['path']}  ({c['old_mode'] or '-'}→{c['new_mode'] or '-'})"
            for c in changes[:40]]

def run_check(
    root: pathlib.Path,
    *,
    base_arg: str | None = None,
    staged: bool = False,
    actor_arg: str | None = None,
    email_arg: str | None = None,
    reason_arg: str | None = None,
    log_arg: str | None = None,
    alert_arg: str | None = None,
    step_summary_arg: str | None = None,
    quiet_clean: bool = False,
    domain: str = "all",
    env: dict[str, str] | None = None,
    write_output: bool = True,
) -> dict:
    env = dict(os.environ) if env is None else dict(env)
    sections = load_manifest(root)
    patterns = patterns_for(sections, domain)
    devs = load_developers(root)
    if not git_ok(root, ["rev-parse", "--verify", "--quiet", "HEAD^{commit}"]):
        raise GuardError("仓库没有 HEAD 提交，无法建立基准")
    head_sha = str(run_git(root, ["rev-parse", "HEAD"])).strip()
    base_ref, base_sha = resolve_base(root, base_arg, staged, env)
    base_snap = snapshot_base(root, base_sha, patterns)
    if staged:
        now_snap = snapshot_index(root, patterns)
    else:
        now_snap = snapshot_worktree(root, patterns)
    if not base_snap and not now_snap:
        raise GuardError("证明面快照 0 个文件（清单/仓库错误），拒绝给出未触碰结论")
    changes = diff_snapshots(base_snap, now_snap)
    actor, email = resolve_actor(root, actor_arg, env)
    developer = is_developer(actor, email, devs)
    reason = (reason_arg if reason_arg is not None else env_value(env, "DEV_REASON")).strip()
    touch = bool(changes)
    authorized = False
    if not touch:
        verdict, exit_code = "UNTOUCHED", 0
    elif developer and reason:
        verdict, exit_code, authorized = "DEVELOPER_AUTHORIZED_TOUCH", 0, True
    else:
        verdict, exit_code = "UNAUTHORIZED_TOUCH", 1

    log_path = resolve_log_path(root, log_arg, env)
    alert_path = pathlib.Path(alert_arg).resolve() if alert_arg else resolve_alert_path(log_path, env)
    summary_path = (pathlib.Path(step_summary_arg) if step_summary_arg
                    else (pathlib.Path(env["GITHUB_STEP_SUMMARY"]) if env.get("GITHUB_STEP_SUMMARY") else None))
    digest_base = surface_digest(base_snap)
    digest_now = surface_digest(now_snap)
    payload = {"domain": domain, "verdict": verdict, "touch": touch, "authorized": authorized, "actor": actor,
               "actor_email": email, "developer": developer, "reason": reason, "base_ref": base_ref,
               "base": base_sha, "head": head_sha, "staged": staged,
               "protected_files_base": len(base_snap), "protected_files_now": len(now_snap),
               "surface_digest_base": digest_base, "surface_digest_now": digest_now,
               "changed_count": len(changes), "changed": changes}
    entry = append_log(log_path, payload)
    if touch:
        write_json_atomic(alert_path, {
            "kind": "proof-touch-alert", "version": VERSION, "ts": entry["ts"], "domain": domain, "verdict": verdict,
            "touch": touch, "authorized": authorized, "actor": actor, "reason": reason,
            "base": base_sha, "head": head_sha, "changed_count": len(changes), "changed": changes,
            "seq": entry["seq"], "entry_hash": entry["entry_hash"], "log": str(log_path)})
    result = {**payload, "exit_code": exit_code, "log_path": str(log_path),
              "alert_path": str(alert_path), "seq": entry["seq"], "entry_hash": entry["entry_hash"]}
    if not write_output:
        return result
    gh = env.get("GITHUB_ACTIONS") == "true"
    title = f"## 证明面触碰守卫（{domain}）\n"
    if verdict == "UNTOUCHED":
        if not quiet_clean:
            print("\n".join([
                f"[proof-touch-guard] 未触碰证明面（{domain}）：UNTOUCHED",
                f"  base={base_ref} ({base_sha}) head={head_sha} staged={staged}",
                f"  protected_files={len(now_snap)} (base={len(base_snap)})",
                f"  surface_digest={digest_now}",
                f"  receipt: seq={entry['seq']} entry_hash={entry['entry_hash']} log={log_path}"]))
        if gh:
            print(f"::notice::证明面未触碰（{domain}）：protected_files={len(now_snap)} "
                  f"surface_digest={digest_now[:16]} base={base_sha[:12]}")
        append_summary(summary_path, title +
                       f"- 结论：**未触碰（UNTOUCHED）**\n"
                       f"- base：`{base_sha}`｜head：`{head_sha}`｜staged：`{staged}`\n"
                       f"- 受保护文件：{len(now_snap)}｜surface_digest：`{digest_now}`\n"
                       f"- 收据：seq={entry['seq']} entry_hash=`{entry['entry_hash']}`")
    elif verdict == "DEVELOPER_AUTHORIZED_TOUCH":
        print("\n".join([
            f"[proof-touch-guard] 开发者授权触碰证明面（{domain}，已记录）：DEVELOPER_AUTHORIZED_TOUCH",
            f"  actor={actor} reason={reason!r} base={base_ref} ({base_sha}) head={head_sha}",
            *changed_lines(changes),
            f"  log={log_path} alert={alert_path} seq={entry['seq']} entry_hash={entry['entry_hash']}"]))
        if gh:
            print(f"::warning title=证明面被开发者授权触碰::actor={gh_escape(actor)}；domain={domain}；"
                  f"{len(changes)} 个受保护文件；reason={gh_escape(reason)}")
        append_summary(summary_path, title +
                       f"- 结论：**开发者授权触碰（DEVELOPER_AUTHORIZED_TOUCH）**\n"
                       f"- actor：`{actor}`｜理由：{reason}\n"
                       f"- base：`{base_sha}`｜head：`{head_sha}`｜改动：{len(changes)} 个受保护文件\n"
                       f"- 记录：seq={entry['seq']} entry_hash=`{entry['entry_hash']}`")
    else:
        note = (" 说明:   身份在白名单里，但缺少显式开发者授权理由 ⇒ 仍按未授权处理"
                if developer and not reason else
                " 说明:   触碰者不在 .github/proof-developers.txt 白名单")
        lines = ["=" * 64, f" [证明面触碰守卫] 检测到未授权的证明面触碰（{domain}），已拦截并记录！",
                 "=" * 64, f" 触碰者: {actor}" + (f" <{email}>" if email else ""),
                 f" 基准:   {base_ref} ({base_sha})", f" 当前:   {head_sha} staged={staged}",
                 f" 改动:   {len(changes)} 个受保护文件", *changed_lines(changes)]
        if len(changes) > 40:
            lines.append(f"  ... 其余 {len(changes) - 40} 个见日志")
        lines += [note, f" 日志:   {log_path} (seq={entry['seq']} hash={entry['entry_hash']})",
                  f" 告警:   {alert_path}",
                  " 处理:   不是开发者碰证明面 ⇒ 回滚这些文件；确为开发者改证明：",
                  "         本地设 PROOF_TOUCH_DEV_REASON=\"原因\" 重试；PR 由白名单开发者加标签 proof-touch-approved",
                  "=" * 64]
        print("\n".join(lines), file=sys.stderr)
        if gh:
            print(f"::error title=证明面被未授权触碰::actor={gh_escape(actor)}；domain={domain}；"
                  f"{len(changes)} 个受保护文件被改动；日志已写入 {gh_escape(str(log_path))}；"
                  f"告警已写入 {gh_escape(str(alert_path))}")
        append_summary(summary_path, title +
                       f"- 结论：**未授权触碰（UNAUTHORIZED_TOUCH）— 已判红**\n"
                       f"- actor：`{actor}`｜base：`{base_sha}`｜head：`{head_sha}`\n"
                       f"- 改动文件：{len(changes)} 个（明细见日志/告警）\n"
                       f"- 日志：seq={entry['seq']} entry_hash=`{entry['entry_hash']}`")
    return result

def verify_surface(root: pathlib.Path) -> int:
    sections = load_manifest(root)
    load_developers(root)
    tracked_raw = run_git(root, ["ls-files", "-z"], binary=True)
    assert isinstance(tracked_raw, bytes)
    tracked = [p.decode("utf-8", "surrogateescape") for p in tracked_raw.split(b"\0") if p]
    problems: list[str] = []
    patterns = 0
    matched: set[str] = set()
    for section in (SHARED, *DOMAINS):
        for pattern in sections[section]:
            rx = glob_regex(pattern)
            hits = [p for p in tracked if rx.match(p)]
            if not hits:
                problems.append(f"死条目：[{section}] {pattern} 不命中任何 tracked 文件")
            patterns += 1
            matched.update(hits)
    if not (root / GUARD_SCRIPT).is_file():
        problems.append(f"守卫脚本不存在：{GUARD_SCRIPT}")
    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        return 1
    print(f"proof-touch-guard --verify: OK（{patterns} 条 pattern，命中 {len(matched)} 个 tracked 文件；域：{'/'.join((SHARED, *DOMAINS))}）")
    return 0

# 自测：正向 + 反向 + 域隔离 + 加固后（全部真跑 git，不靠 mock）
def self_test() -> int:
    passed, failed = 0, []

    def ok(name: str, cond: bool) -> None:
        nonlocal passed
        if cond:
            passed += 1
        else:
            failed.append(name)

    def git(root: pathlib.Path, *args: str) -> subprocess.CompletedProcess:
        env = {**os.environ, "GIT_TERMINAL_PROMPT": "0", "LC_ALL": "C"}
        no_hooks = f"core.hooksPath={root / '.no-hooks'}"
        return subprocess.run(["git", "-C", str(root), "-c", no_hooks, *args],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)

    with tempfile.TemporaryDirectory(prefix="proof-touch-selftest-") as td:
        root = pathlib.Path(td) / "repo"
        root.mkdir()
        files = {
            ".github/proof-touch-protected.txt":
                "[common]\nscripts/proof_touch_guard.py\n"
                "scripts/mutants/scripts__proof_touch_guard.py.json\n"
                ".github/proof-touch-protected.txt\n.github/proof-developers.txt\n\n"
                "[lean]\nlean/**\nscripts/lean_*.py\n\n"
                "[verus]\nverus/**\nscripts/verify.py\nscripts/check_k3_impl.py\n\n"
                "[kani]\ncrates/trit-core/kani/**\nscripts/verify.py\n",
            ".github/proof-developers.txt": "# dev list\nbfxh bfxh@users.noreply.github.com\n",
            "lean/Proof.lean": "theorem proof_ok : True := trivial\n",
            "verus/src/k3.rs": "// verus proof placeholder\n",
            "crates/trit-core/kani/proofs.rs": "// kani harness placeholder\n",
            "scripts/proof_touch_guard.py": "# guard placeholder\n",
            "scripts/mutants/scripts__proof_touch_guard.py.json": "[]\n",
            "scripts/lean_other.py": "print('x')\n",
            "scripts/verify.py": "print('verify')\n",
            "scripts/check_k3_impl.py": "print('sync')\n",
            "notes.txt": "outside protected surface\n",
        }
        for rel, text in files.items():
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        git(root, "init", "-q")
        for key, value in (("core.autocrlf", "false"), ("user.name", "bfxh"),
                           ("user.email", "bfxh@users.noreply.github.com"), ("commit.gpgsign", "false")):
            git(root, "config", key, value)
        git(root, "add", ".")
        ok("自测仓库初始提交", git(root, "commit", "-q", "-m", "base").returncode == 0)
        base = git(root, "rev-parse", "HEAD").stdout.decode().strip()
        log, alert, summary = root / "audit.jsonl", root / "alert.json", root / "summary.md"
        env = {"PROOF_TOUCH_ACTOR": "", "PROOF_TOUCH_DEV_REASON": "",
               "LEAN_TOUCH_ACTOR": "", "LEAN_TOUCH_DEV_REASON": "", "GITHUB_ACTIONS": "false"}
        proof = root / "lean" / "Proof.lean"
        verus_file = root / "verus" / "src" / "k3.rs"
        kani_file = root / "crates" / "trit-core" / "kani" / "proofs.rs"
        guard_file = root / "scripts" / "proof_touch_guard.py"
        manifest = root / ".github" / "proof-touch-protected.txt"
        original_manifest = manifest.read_text(encoding="utf-8")

        def run(**kw):
            return run_check(root, log_arg=str(log), env=env, write_output=False, **kw)

        # 1 正向：全部三类证明面未触碰
        r = run(base_arg=base, alert_arg=str(alert), step_summary_arg=str(summary), domain="all")
        ok("正向：未触碰收据（all）", r["exit_code"] == 0 and r["verdict"] == "UNTOUCHED"
           and r["domain"] == "all" and r["surface_digest_base"] == r["surface_digest_now"]
           and verify_log(log)[0] == [] and verify_log(log)[2] == 1)
        # 2 反向：未授权改 Lean
        proof.write_text("-- touched\n" + files["lean/Proof.lean"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert), step_summary_arg=str(summary))
        ok("反向：未授权修改 Lean", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["lean/Proof.lean"]
           and json.loads(alert.read_text(encoding="utf-8"))["authorized"] is False
           and json.loads(alert.read_text(encoding="utf-8"))["domain"] == "all"
           and verify_log(log)[0] == [] and verify_log(log)[2] == 2)
        proof.write_text(files["lean/Proof.lean"], encoding="utf-8")
        # 3 反向：未授权改 Verus / Kani 也进入同一判定、日志与告警
        verus_file.write_text("// touched\n" + files["verus/src/k3.rs"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert))
        ok("反向：未授权修改 Verus", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["verus/src/k3.rs"])
        verus_file.write_text(files["verus/src/k3.rs"], encoding="utf-8")
        kani_file.write_text("// touched\n" + files["crates/trit-core/kani/proofs.rs"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert))
        ok("反向：未授权修改 Kani", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["crates/trit-core/kani/proofs.rs"])
        # 4 域隔离：kani 改动在 lean / verus 域不可见，在 kani 域可见
        r_lean = run(base_arg=base, domain="lean")
        r_verus = run(base_arg=base, domain="verus")
        r_kani = run(base_arg=base, domain="kani")
        ok("域隔离：kani 改动不污染 lean/verus 域", r_lean["verdict"] == "UNTOUCHED"
           and r_verus["verdict"] == "UNTOUCHED" and r_kani["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r_kani["changed"]] == ["crates/trit-core/kani/proofs.rs"])
        kani_file.write_text(files["crates/trit-core/kani/proofs.rs"], encoding="utf-8")
        # 5 [common] 守卫自身改动在任何域都算触碰（防改守卫失明）
        guard_file.write_text("# guard touched\n" + files["scripts/proof_touch_guard.py"], encoding="utf-8")
        r_lean = run(base_arg=base, domain="lean")
        r_kani = run(base_arg=base, domain="kani")
        ok("公共段：改守卫在 lean/kani 域均被看见", r_lean["exit_code"] == 1
           and r_kani["exit_code"] == 1
           and [c["path"] for c in r_lean["changed"]] == ["scripts/proof_touch_guard.py"]
           and [c["path"] for c in r_kani["changed"]] == ["scripts/proof_touch_guard.py"])
        guard_file.write_text(files["scripts/proof_touch_guard.py"], encoding="utf-8")
        # 6 反向：未跟踪新文件也算触碰（不看内容是什么）
        (root / "lean" / "Probe.lean").write_text("-- local probe\n", encoding="utf-8")
        r = run(base_arg=base)
        ok("反向：未跟踪新增", r["exit_code"] == 1
           and [(c["status"], c["path"]) for c in r["changed"]] == [("A", "lean/Probe.lean")])
        (root / "lean" / "Probe.lean").unlink()
        # 7 反向：删除受保护文件
        proof.unlink()
        r = run(base_arg=base)
        ok("反向：删除文件", r["exit_code"] == 1
           and [(c["status"], c["path"]) for c in r["changed"]] == [("D", "lean/Proof.lean")])
        git(root, "checkout", "--", "lean/Proof.lean")
        # 8 反向：改清单本身也算触碰；缺锚点段/缺自身保护则 fail-closed
        manifest.write_text(original_manifest + "\n# touched\n", encoding="utf-8")
        r = run(base_arg=base)
        ok("反向：改清单被识别", r["exit_code"] == 1
           and [c["path"] for c in r["changed"]] == [".github/proof-touch-protected.txt"])
        manifest.write_text(original_manifest.replace("[verus]\nverus/**\n", "[verus]\n"), encoding="utf-8")
        try:
            run(base_arg=base)
            ok("反向：缺 verus 锚点应抛错", False)
        except GuardError:
            ok("反向：缺 verus 锚点应抛错", True)
        manifest.write_text(original_manifest.replace(".github/proof-developers.txt\n", ""), encoding="utf-8")
        try:
            run(base_arg=base)
            ok("反向：缺自身保护应抛错", False)
        except GuardError:
            ok("反向：缺自身保护应抛错", True)
        manifest.write_text(original_manifest, encoding="utf-8")

        # 9 反向：开发者身份但没理由 ⇒ 仍拦（防「身份=自动放行」）
        proof.write_text("-- dev without reason\n" + files["lean/Proof.lean"], encoding="utf-8")
        r = run(base_arg=base, actor_arg="bfxh")
        ok("反向：开发者无理由仍拦", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH")
        # 10 反向：非白名单身份即使带理由也拦
        r = run(base_arg=base, actor_arg="some-ai-bot", reason_arg="想改证明")
        ok("反向：非白名单带理由仍拦", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH")
        # 11 加固后：白名单开发者 + 显式理由 ⇒ 放行但记成授权触碰，不伪装未触碰
        r = run(base_arg=base, actor_arg="bfxh", reason_arg="更新证明", alert_arg=str(alert))
        ok("加固后：授权放行留痕", r["exit_code"] == 0 and r["verdict"] == "DEVELOPER_AUTHORIZED_TOUCH"
           and "更新证明" in log.read_text(encoding="utf-8")
           and json.loads(alert.read_text(encoding="utf-8"))["authorized"] is True)
        # 12 加固后：授权改动提交后，相对新基准恢复未触碰
        proof.write_text("theorem proof_ok : True := trivial\n-- v2\n", encoding="utf-8")
        git(root, "add", "lean/Proof.lean")
        ok("加固后：提交授权改动", git(root, "commit", "-q", "-m", "dev proof change").returncode == 0)
        new_base = git(root, "rev-parse", "HEAD").stdout.decode().strip()
        r = run(base_arg=new_base)
        ok("加固后：新基准未触碰", r["exit_code"] == 0 and r["verdict"] == "UNTOUCHED")
        # 13 反向：staged 模式只看暂存区（未暂存脏改不误报；暂存改动会拦）
        proof.write_text("theorem proof_ok : True := trivial\n-- unstaged only\n", encoding="utf-8")
        ok("staged：未暂存不误报", run(base_arg="HEAD", staged=True)["exit_code"] == 0)
        git(root, "add", "lean/Proof.lean")
        r = run(base_arg="HEAD", staged=True)
        ok("staged：暂存改动被拦", r["exit_code"] == 1
           and [c["path"] for c in r["changed"]] == ["lean/Proof.lean"])
        git(root, "checkout", "HEAD", "--", "lean/Proof.lean")
        # 14 反向：日志被改/被截断均能抓到（头锚）；恢复后链仍完整
        raw = log.read_text(encoding="utf-8")
        log.write_text(raw.replace("更新证明", "更新证明(篡改)"), encoding="utf-8")
        ok("日志篡改被抓", bool(verify_log(log)[0]))
        log.write_text(raw, encoding="utf-8")
        log.write_text("".join(raw.splitlines(keepends=True)[:-1]), encoding="utf-8")
        ok("日志截断被头锚抓到", bool(verify_log(log)[0]))
        log.write_text(raw, encoding="utf-8")
        ok("日志恢复后校验通过", verify_log(log)[0] == [])
        # 15 清单体检：死条目判红，正常清单绿
        ok("清单体检正常", verify_surface(root) == 0)
        manifest.write_text(original_manifest + "\n[kani]\ncrates/trit-core/kani/NoSuchFile.rs\n", encoding="utf-8")
        git(root, "add", ".github/proof-touch-protected.txt")
        with contextlib.redirect_stderr(open(os.devnull, "w", encoding="utf-8")):
            ok("死条目清单体检判红", verify_surface(root) != 0)

    if failed:
        print(f"self-test: {passed}/{passed + len(failed)} passed", file=sys.stderr)
        for item in failed:
            print(f"SELF-TEST FAIL: {item}", file=sys.stderr)
        return 1
    print(f"self-test: {passed}/{passed} passed（正向 + 未授权增/删/改/未跟踪 + 三类证明域与隔离 + "
          "公共段守卫自身 + 清单缺锚点/失明 + 开发者无理由/非白名单 + 授权放行留痕 + "
          "提交后未触碰 + staged + 篡改/截断日志）")
    return 0


def main(argv: list[str]) -> int:
    reconfigure_stdio()
    parser = argparse.ArgumentParser(add_help=True)
    parser.add_argument("--root", help="仓库根")
    parser.add_argument("--domain", choices=("all", *DOMAINS), default="all",
                        help="核验哪个证明面：lean / verus / kani / all（默认 all）")
    parser.add_argument("--base", help="基准提交/引用（CI 传 FETCH_HEAD）")
    parser.add_argument("--staged", action="store_true", help="只检查 index（pre-commit 用）")
    parser.add_argument("--actor", help="触碰者登录名（默认 PROOF_TOUCH_ACTOR / 兼容 LEAN_TOUCH_ACTOR 或 git user.name）")
    parser.add_argument("--email", help="触碰者邮箱")
    parser.add_argument("--developer-reason", help="开发者显式授权理由（需白名单身份）")
    parser.add_argument("--log", help="审计日志路径")
    parser.add_argument("--alert-file", help="告警 JSON 路径")
    parser.add_argument("--step-summary", help="GitHub step summary 路径")
    parser.add_argument("--quiet-clean", action="store_true", help="未触碰时不打印收据")
    parser.add_argument("--verify", action="store_true", help="只校验保护清单")
    parser.add_argument("--verify-log", metavar="PATH", help="校验哈希链日志")
    parser.add_argument("--self-test", action="store_true", help="正向 + 反向 + 域隔离自测")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    root = pathlib.Path(args.root).resolve() if args.root else ROOT
    try:
        if args.verify_log:
            problems, tail, count = verify_log(pathlib.Path(args.verify_log).resolve())
            for problem in problems:
                print(f"FAIL {problem}", file=sys.stderr)
            if not problems:
                print(f"proof-touch-guard --verify-log: OK（{count} 条，tail={tail}）")
            return 1 if problems else 0
        if args.verify:
            return verify_surface(root)
        result = run_check(
            root, base_arg=args.base, staged=args.staged, actor_arg=args.actor,
            email_arg=args.email, reason_arg=args.developer_reason, log_arg=args.log,
            alert_arg=args.alert_file, step_summary_arg=args.step_summary,
            quiet_clean=args.quiet_clean, domain=args.domain,
        )
        return int(result["exit_code"])
    except GuardError as exc:
        print(f"[proof-touch-guard] FAIL-CLOSED: {exc}", file=sys.stderr)
        if os.environ.get("GITHUB_ACTIONS") == "true":
            print(f"::error title=证明面触碰守卫无法判定（fail-closed）::{gh_escape(str(exc))}")
        return 2

if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
