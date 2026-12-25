#!/usr/bin/env python3
"""self_update 运行面：检查/预览、隔离副本、锁与更新台账、落地回滚。"""

from __future__ import annotations

import hashlib
import json
import os
import pathlib
import shutil
import socket
import subprocess
import tempfile
import time
import zipfile

from self_update_common import _is_int, git
from self_update_policy import (_decode, cargo_surface_note, precheck, run_cmd, run_gates)
from self_update_ledgers import append_note, ledger_note
from self_update_build import (build_check, lean_gate, lean_scope_decision,
                               wsp_align_gate)
from self_update_refresh import (REFRESH_BASELINES, deps_report,
                                 discard_own_baseline_writes, refresh_ledgers)


def build_gate_on_payload(root: pathlib.Path, state: dict, lines: list[str],
                          offline: bool, level: str = "check") -> list[str]:
    """`--check` 侧的编译门：把载荷物化成隔离副本再编（只读仓库，零写入自证不受影响）。"""
    q, err = quarantine(root, state["new"])
    if q is None:
        lines.append(f"FAIL 隔离副本建不起来（{err}）⇒ 编译门没跑，不算绿")
        return ["载荷编译"]
    rc, note = build_check(q, lines, offline, level)
    unquarantine(root, q)
    lines.append(f"门 载荷编译: {'绿' if rc == 0 else '红'}（rc={rc}）{note[:160]}")
    return [] if rc == 0 else ["载荷编译"]


def check(root: pathlib.Path, offline: bool, base: str,
          deps_report_flag: bool = False, allow_build: bool = False,
          allow_drop: bool = False, build_level: str = "check",
          align_preview_flag: bool = False, lean_after: bool = True,
          preview_payload: bool = False) -> tuple[int, list[str]]:
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
        if align_preview_flag and state.get("relation") == "diverged":
            align_preview(root, state, lines, allow_build, build_level, offline)
        return rc, lines
    lock_note(root, lines)
    cargo_surface_note(root, state, lines, apply_mode=False)
    ledger_note(root, state, lines, apply_mode=False)
    append_note(root, state, lines, apply_mode=False, allow_drop=allow_drop)
    if lean_after and state.get("relation") == "fast-forward":
        relevant, align, scope_lines = lean_scope_decision(root, state)
        lines += scope_lines
        if relevant:
            lines.append("Lean 门：载荷触碰证明域 ⇒ --apply 落地后会跑 lake build + 对齐；"
                         "--check 不证明新树（落地前不执行载荷代码）")
        elif align:
            lines.append("WSP 对齐：载荷触碰未证明面 ⇒ --apply 落地后会跑 WSP 向量对齐 + "
                         "建 WspVectors；--check 不执行载荷代码（对齐不是绿）")
    if deps_report_flag:
        deps_report(root, lines, offline)
    red = run_gates(root, lines)
    if preview_payload and not red:
        if state.get("relation") == "fast-forward":
            q, err = quarantine(root, state["new"])
            if q is None:
                return 1, lines + [f"FAIL 预览：隔离副本建不起来（{err}）⇒ 新树没审过"]
            lines.append(f"预览：用当前判定者脚本审 {state['new'][:12]}（仓库外副本，仓库零写入）")
            red_preview = run_gates(q, lines, judge=root)
            unquarantine(root, q)
            if red_preview:
                return 1, lines + [f"FAIL 预览红：这次更新落地会被拒（门：{', '.join(red_preview)}）"]
            lines.append("预览绿：新树过得了当前这套门（Lean 门与编译门仍只在落地后跑）")
        else:
            lines.append("预览：本次没有可快进的新树 ⇒ 没得预览（不是绿）")
    if allow_build and state["relation"] == "fast-forward" and not red:
        red += build_gate_on_payload(root, state, lines, offline, build_level)
    _, after = git(root, "status", "--porcelain")
    if after != state["status"]:
        return 1, lines + ["FAIL 零写入被破坏：status 前后不一致（本命令不许写任何文件）"]
    lines.append("零写入自证：status 前后逐字节一致")
    if red:
        return 1, lines + [f"FAIL 门红：{', '.join(red)}"]
    return 0, lines


def mirror_scripts(judge: pathlib.Path, payload: pathlib.Path) -> str:
    """把判定者树里的 scripts/ 盖进被审副本；返回错误说明（空串 = 成）。

    门脚本的仓库根由 `__file__` 上推，所以只有镜像后才是「跑旧树的码、审新树的数据」。
    载荷新增的脚本不会被删（仍会被 hazard 类门看到），但载荷改过的门脚本与基线一律作废 ——
    作废后是否真被拒跑由 gates_for 逐字节核对，不靠这里的乐观假设。
    """
    src = judge / "scripts"
    if not src.is_dir():
        return ""
    try:
        shutil.copytree(src, payload / "scripts", dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns("__pycache__"))
    except OSError as exc:
        return f"门脚本镜像失败（{exc}）"
    return ""


def audit_base() -> pathlib.Path | None:
    """隔离区 / 锁 / 更新台账的**稳定**落点：`TRIT_AUDIT_ROOT` 可覆盖，Windows 上默认 `<系统盘>:\\trit-audit`。"""
    override = os.environ.get("TRIT_AUDIT_ROOT", "").strip()
    if override:
        return pathlib.Path(override)
    if os.name == "nt":
        return pathlib.Path(os.environ.get("SystemDrive", "C:") + "\\trit-audit")
    return None


def audit_root() -> pathlib.Path:
    """隔离副本的落点：Windows 上优先短根，`TRIT_AUDIT_ROOT` 可覆盖。

    为什么不是 `tempfile.mkdtemp()` 了事：`%TEMP%` 常是
    `C:\\Users\\<长用户名>\\AppData\\Local\\Temp`——副本根再套 `quarantine/` 与
    `crates/<crate>/tests/...` 之后就能撞上 Windows 的 260 字符上限，`cargo fmt --check`
    报 `os error 206（文件名或扩展名太长）`。那是路径红，不是代码红：同一棵树在
    `D:\\KF\\trit-wspace-wt` 下跑同样的命令是绿的（2026-12-03 A462 实测）。
    所以副本根固定成 `<系统盘>:\\trit-audit`，前缀只留 `su-`；建不出来才回落到 temp。
    """
    base = audit_base()
    if base is not None:
        try:
            base.mkdir(parents=True, exist_ok=True)
            return pathlib.Path(tempfile.mkdtemp(prefix="su-", dir=str(base)))
        except OSError:
            pass
    return pathlib.Path(tempfile.mkdtemp(prefix="trit-self-update-"))


def stable_base() -> pathlib.Path:
    """锁与更新台账的落点：与隔离副本同一个根，但**不**是每次新建的 `su-*` 子目录。"""
    return audit_base() or (pathlib.Path(tempfile.gettempdir()) / "trit-audit")


def repo_key(root: pathlib.Path) -> str:
    """按仓库绝对路径取哈希：不同仓库的锁/台账互不干扰。"""
    return hashlib.sha1(str(root.resolve()).encode("utf-8", "replace")).hexdigest()[:12]


def _now() -> str:
    return time.strftime("%Y-%m-%dT%H:%M:%S%z")


def _host() -> str:
    return socket.gethostname()


def _pid_alive(pid: int) -> bool:
    """pid 还在不在：Windows 用 OpenProcess，其它平台用 signal 0。"""
    if pid <= 0:
        return False
    if os.name == "nt":
        import ctypes
        handle = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)
        if not handle:
            return False
        ctypes.windll.kernel32.CloseHandle(handle)
        return True
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def lock_path(root: pathlib.Path) -> pathlib.Path:
    return stable_base() / f"self-update-lock-{repo_key(root)}.json"


def read_lock(path: pathlib.Path) -> tuple[dict | None, str]:
    """读锁文件：读不出来 / 不是 JSON / 形状不对 ⇒ (None, 原因)。判不出死活就按最坏处理。"""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        return None, f"读不出来（{exc}）"
    try:
        data = json.loads(text)
    except ValueError as exc:
        return None, f"不是 JSON（{exc}）"
    if not isinstance(data, dict) or not _is_int(data.get("pid")):
        return None, "形状不对（要 {pid:整数, host, branch, started, token}）"
    return data, ""


def acquire_lock(root: pathlib.Path, lines: list[str]) -> tuple[pathlib.Path | None, str, str]:
    """`--apply` 的单实例锁：`O_EXCL` 抢；别人活着 ⇒ 拒绝；pid 已死 ⇒ 接管并点名。

    返回 `(锁路径, token, 错误说明)`；读不懂 / 别的机器写的 ⇒ 判不出死活，按最坏处理拒绝
    （回执给路径，让人手工清）。
    """
    path = lock_path(root)
    token = os.urandom(8).hex()
    for _ in range(2):
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
            fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
        except FileExistsError:
            data, err = read_lock(path)
            if data is None:
                return None, "", (f"锁文件读不懂（{err}）⇒ 判不出有没有别的会话在更新，按最坏处理拒绝；"
                                  f"确认没有就删掉 {path}")
            if data.get("host") != _host():
                return None, "", (f"锁是别的机器写的（host={data.get('host')}）⇒ 判不出死活，拒绝；"
                                  f"确认后删掉 {path}")
            if _pid_alive(int(data["pid"])):
                return None, "", (f"另一个会话正在更新（pid={data['pid']} 分支={data.get('branch', '?')} "
                                  f"起于 {data.get('started', '?')}）⇒ 等它结束；"
                                  f"确认它已经死了就删掉 {path}")
            lines.append(f"接管：旧锁 pid={data['pid']} 已不在了（残留锁）⇒ 重新抢锁")
            try:
                path.unlink()
            except OSError as exc:
                return None, "", f"残留锁删不掉（{exc}）⇒ 拒绝：{path}"
            continue
        except OSError as exc:
            return None, "", f"锁文件建不出来（{exc}）⇒ 判不出有没有别的会话在更新，拒绝：{path}"
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump({"pid": os.getpid(), "host": _host(), "branch": _branch(root),
                       "started": _now(), "token": token}, fh, ensure_ascii=False)
        return path, token, ""
    return None, "", f"抢锁重试后仍拿不到：{path}"


def release_lock(path: pathlib.Path | None, token: str, lines: list[str]) -> None:
    """只删自己那把锁：token 对不上说明被接管了，别人的锁不许动。"""
    if path is None:
        return
    data, err = read_lock(path)
    if data is None or data.get("token") != token:
        lines.append(f"锁没删（{err or 'token 对不上：锁已被接管'}）：{path}")
        return
    try:
        path.unlink()
    except OSError as exc:
        lines.append(f"锁删不掉（{exc}）：{path}")


def lock_note(root: pathlib.Path, lines: list[str]) -> None:
    """`--check` 侧只报数：别的会话在更新时，本轮读数可能与它交错（不抢锁、不判红）。"""
    path = lock_path(root)
    if not path.exists():
        return
    data, err = read_lock(path)
    if data is None:
        lines.append(f"读数：单实例锁读不懂（{err}）⇒ 判不出有没有别的会话在更新：{path}")
        return
    alive = data.get("host") == _host() and _pid_alive(int(data["pid"]))
    lines.append("读数：另一个会话正在更新（pid=%s 分支=%s）⇒ 本轮读数可能与它交错"
                 % (data["pid"], data.get("branch", "?")) if alive else
                 "读数：残留的单实例锁（pid=%s 已不在）⇒ 下次 --apply 会接管：%s"
                 % (data["pid"], path))


def history_path(root: pathlib.Path) -> pathlib.Path:
    return stable_base() / f"self-update-history-{repo_key(root)}.jsonl"


def history_append(path: pathlib.Path, record: dict) -> str:
    """追加一行（append-only）；写不进去 ⇒ 返回原因（空串 = 成）。"""
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
    except OSError as exc:
        return f"更新台账写不进去（{exc}）：{path}"
    return ""


def _branch(root: pathlib.Path) -> str:
    return git(root, "rev-parse", "--abbrev-ref", "HEAD")[1].strip()


def _objects_env(root: pathlib.Path, objects: pathlib.Path) -> dict | None:
    """让 git 把新对象写进仓库外的 `objects`，读还是走仓库自己的对象库（alternates）。

    `git merge-tree --write-tree` 默认会把合并树写进**本仓库**的 `.git/objects`（实测
    count-objects 36 → 37）—— 那是 `--check` 声称的「零写入」之外的一笔写入。导到仓库外
    之后仓库对象库一个字节都不多（实测 25 → 25），副本物化时带上同一份 env 照样读得到。
    """
    rc, common = git(root, "rev-parse", "--git-common-dir")
    if rc != 0:
        return None
    repo_objects = (root / common.strip()).resolve() / "objects"
    if not repo_objects.is_dir():
        return None
    return {**os.environ, "GIT_OBJECT_DIRECTORY": str(objects),
            "GIT_ALTERNATE_OBJECT_DIRECTORIES": str(repo_objects)}


def merge_tree(root: pathlib.Path, old: str, new: str,
               objects: pathlib.Path | None = None) -> tuple[str, str]:
    """无副作用地算 merge(old, new) 的结果树：`git merge-tree --write-tree`（git ≥ 2.38）。

    有冲突时 git 仍会写出一棵带冲突标记的树并 rc=1 —— 那棵树**不能**拿去跑门（满树冲突标记），
    所以调用方按 rc 分家：rc=0 ⇒ 干净合并树；否则 ⇒ 报冲突/算不出来，不跑门。
    `objects` 给了就把新树写进那个仓库外目录（见 `_objects_env`），仓库本身保持零写入。
    """
    env = _objects_env(root, objects) if objects is not None else None
    proc = subprocess.run(["git", "-C", str(root), "merge-tree", "--write-tree", old, new],
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    out, err = _decode(proc.stdout).strip(), _decode(proc.stderr).strip()
    if proc.returncode == 0 and out:
        return out.splitlines()[0].strip(), ""
    return "", (out or err)[-300:]


def align_preview(root: pathlib.Path, state: dict, lines: list[str], allow_build: bool,
                  level: str, offline: bool) -> None:
    """分叉时的对齐预演（读数不是门）：审 merge(本地, origin) 的结果树，判定者仍是当前树。

    合并树写进仓库外的临时对象库 ⇒ 仓库零写入（不碰工作区 / 索引 / refs / 对象库）；
    副本物化带同一份 env 才读得到那棵树，用完连对象库一起收走。
    """
    staging = audit_root()
    objects = staging / "objects"
    try:
        objects.mkdir(parents=True, exist_ok=True)
        env = _objects_env(root, objects)
        if env is None:
            lines.append("对齐预演：仓库外的临时对象库建不起来（读不到仓库对象库）⇒ 不跑门（没结论）")
            return
        tree, err = merge_tree(root, state["old"], state["new"], objects)
        if not tree:
            lines.append(f"对齐预演：合并结果算不出来或有冲突（{err}）⇒ 不跑门（没结论）")
            return
        lines.append("对齐预演：审的是 merge(本地, origin) 的结果树 —— 载荷＋你本地的提交，"
                     "不是纯载荷；判定者仍是当前树的 scripts/；读数不是门，rc 不受影响")
        q, qerr = quarantine(root, tree, env)
        if q is None:
            lines.append(f"对齐预演：隔离副本建不起来（{qerr}）⇒ 没结论")
            return
        red = run_gates(q, lines, judge=root)
        if allow_build and not red:
            rc_b, note_b = build_check(q, lines, offline, level)
            lines.append(f"门 载荷编译: {'绿' if rc_b == 0 else '红'}（rc={rc_b}）{note_b[:160]}")
            if rc_b != 0:
                red.append("载荷编译")
        unquarantine(root, q)
        lines.append("对齐预演结论：合并后" + ("门全绿" if not red else f"会红：{', '.join(red)}"))
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def quarantine(root: pathlib.Path, sha: str,
               env: dict | None = None) -> tuple[pathlib.Path | None, str]:
    """把新树物化成仓库外的临时隔离副本：门在这里跑，落地前主检出一动不动。

    用 `git archive` 而不是 `git worktree`：worktree 会往主检出的 `.git/worktrees/` 里登记
    一条记录（还要 `--detach` 绕开分支锁，进程被打断就留残桩要 prune），而且落在仓库内的副本
    会被 `os.walk(ROOT)` 类的门当成自己的内容扫进去，报出与载荷无关的假红。archive 对仓库
    只读、什么都不留。
    代价：副本里没有 `.git`，且 export-ignore 的路径不会出现 —— 于是「靠 git 元数据判定」的
    门在这里会失真。本仓六个门都只读文件（os.walk/rglob），暂不触发；将来接入这类门时，
    这条口径必须重估。
    """
    staging = audit_root()
    zip_path = staging / "payload.zip"
    proc = subprocess.run(["git", "-C", str(root), "archive", "--format=zip", "-o",
                           str(zip_path), sha],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    if proc.returncode != 0:
        shutil.rmtree(staging, ignore_errors=True)
        return None, _decode(proc.stdout).strip()[-200:]
    path = staging / "quarantine"
    try:
        path.mkdir()
        with zipfile.ZipFile(zip_path) as zf:
            zf.extractall(path)
    except (OSError, zipfile.BadZipFile) as exc:
        shutil.rmtree(staging, ignore_errors=True)
        return None, f"载荷解不出来（{exc}）"
    err = mirror_scripts(root, path)
    if err:
        unquarantine(root, path)
        return None, err
    return path, ""


def unquarantine(root: pathlib.Path, path: pathlib.Path | None) -> None:
    if path is None:
        return
    shutil.rmtree(path.parent, ignore_errors=True)


def rollback(root: pathlib.Path, old: str, lines: list[str], keep_on_red: bool) -> None:
    """红 ⇒ 回到更新前；但更新后又冒出别的改动时不回滚（那可能不是这条命令带来的手活）。"""
    if keep_on_red:
        lines.append(f"--keep-on-red ⇒ 保留现场；要看旧状态用 git reset --hard {old}")
        return
    dirty = git(root, "status", "--porcelain")[1].strip()
    if dirty:
        lines.append(f"拒绝自动回滚：现在有 {len(dirty.splitlines())} 条改动，不回滚别人的手活；"
                     f"确认后用 git reset --hard {old}")
        return
    rc, out = git(root, "reset", "--hard", old)
    if rc == 0:
        lines.append(f"已自动回滚到 {old[:12]}")
    else:
        lines.append(f"FAIL 自动回滚失败（{out.strip()[-120:]}）：git reset --hard {old}")


def _apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool,
           allow_payload_cargo_config: bool, refresh_ledgers_flag: bool,
           deps_report_flag: bool, allow_build: bool, allow_drop: bool,
           build_level: str, align_preview_flag: bool, lean_after: bool,
           ctx: dict) -> tuple[int, list[str]]:
    """落地本体：先审后落 —— 隔离副本里用更新前的门脚本审新树，绿了才快进 + 依赖 fetch。"""
    rc, lines, state = precheck(root, offline, base)
    ctx["relation"], ctx["old"], ctx["new"] = (state.get("relation", ""), state.get("old", ""),
                                               state.get("new", ""))
    if rc != 0:
        if align_preview_flag and state.get("relation") == "diverged":
            align_preview(root, state, lines, allow_build, build_level, offline)
        return rc, lines
    if state["relation"] != "fast-forward":
        red = run_gates(root, lines)
        if red:
            return 1, lines + [f"FAIL 门红：{', '.join(red)}"]
        return 0, lines
    if cargo_surface_note(root, state, lines, apply_mode=True):
        if not allow_payload_cargo_config:
            return 1, lines + [f"FAIL 载荷 cargo 配置带执行/取源面 ⇒ 未落地，"
                               f"主检出仍在 {state['old'][:12]}"]
        lines.append("--allow-payload-cargo-config ⇒ 未隔离：这份配置随落地生效，"
                     "后续 cargo build/run/test 会按载荷指定的程序跑")
    if ledger_note(root, state, lines, apply_mode=True):
        return 1, lines + [f"FAIL 载荷台账比更新前更松 ⇒ 未落地，主检出仍在 {state['old'][:12]}"]
    if append_note(root, state, lines, apply_mode=True, allow_drop=allow_drop):
        return 1, lines + [f"FAIL 追加型清单少了覆盖面 ⇒ 未落地，主检出仍在 {state['old'][:12]}"]
    q, err = quarantine(root, state["new"])
    if q is None:
        return 1, lines + [f"FAIL 隔离副本建不起来（{err}）⇒ 不落地：没审过不等于绿"]
    lines.append(f"先审后落：在隔离副本里用更新前的门脚本审 {state['new'][:12]}")
    red = run_gates(q, lines, judge=root)
    if not red and allow_build:
        rc_build, note_build = build_check(q, lines, offline, build_level)
        lines.append(f"门 载荷编译: {'绿' if rc_build == 0 else '红'}（rc={rc_build}）{note_build[:160]}")
        if rc_build != 0:
            red.append("载荷编译")
    unquarantine(root, q)
    if red:
        return 1, lines + [f"FAIL 门红：{', '.join(red)}（未落地，主检出仍在 {state['old'][:12]}）"]
    merge_rc, merge_out = git(root, "merge", "--ff-only", f"origin/{base}")
    if merge_rc != 0:
        return 1, lines + [f"FAIL 快进失败（{merge_out.strip()[-200:]}）；未改动"]
    lines.append(f"已快进到 {state['new'][:12]}")
    landed = git(root, "rev-parse", "HEAD")[1].strip()
    if landed != state["new"]:
        lines.append(f"FAIL 落地内容与刚审过的副本不一致（HEAD {landed[:12]}）")
        rollback(root, state["old"], lines, keep_on_red)
        return 1, lines
    if not offline and (root / "Cargo.lock").is_file():
        rc_fetch, out = run_cmd(["cargo", "fetch", "--locked"], root)
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"cargo fetch --locked: rc={rc_fetch} {tail[:120]}")
        if rc_fetch != 0:
            lines.append("FAIL 依赖 fetch 失败")
            rollback(root, state["old"], lines, keep_on_red)
            return 1, lines
    if lean_after:
        relevant, align, scope_lines = lean_scope_decision(root, state)
        lines += scope_lines
        if relevant:
            red_lean = lean_gate(root, lines)
            if red_lean:
                lines.append(f"FAIL Lean 门红：{', '.join(red_lean)}（落地后验证不成立）")
                rollback(root, state["old"], lines, keep_on_red)
                return 1, lines
        elif align:
            red_wsp = wsp_align_gate(root, lines)
            if red_wsp:
                lines.append(f"FAIL WSP 对齐门红：{', '.join(red_wsp)}（落地后验证不成立）")
                rollback(root, state["old"], lines, keep_on_red)
                return 1, lines
        else:
            lines.append("Lean 门：本次载荷未触碰证明域 ⇒ 不跑（跳过，不是绿）")
    else:
        lines.append("Lean 门：--no-lean ⇒ 不跑（没证明，不是绿；已记入更新台账）")
    if refresh_ledgers_flag:
        if not refresh_ledgers(root, lines):
            lines.append("FAIL 台账刷新判红（--update 拒收 ⇒ 先把断言补回来，台账不许倒退）")
            if keep_on_red:
                lines.append("--keep-on-red ⇒ 半套基线保留现场，便于查哪个门、拒在哪条")
            else:
                discard_own_baseline_writes(root)
                rollback(root, state["old"], lines, keep_on_red)
            return 1, lines
        changed = git(root, "status", "--porcelain", "--", *REFRESH_BASELINES)[1].strip()
        if changed:
            lines.append(f"台账已刷新：{len(changed.splitlines())} 个基线改动留在工作区，"
                         "等审后提交（本命令不提交）")
    if deps_report_flag:
        deps_report(root, lines, offline)
    dirty = git(root, "status", "--porcelain")[1].strip()
    if dirty:
        lines.append(f"工作区出现 {len(dirty.splitlines())} 条改动（依赖/台账/工件）；本命令不自动提交")
    lines.append(f"回滚（如需）：git reset --hard {state['old']}")
    return 0, lines


def apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool = False,
          allow_payload_cargo_config: bool = False, refresh_ledgers_flag: bool = False,
          deps_report_flag: bool = False, allow_build: bool = False,
          allow_drop: bool = False, build_level: str = "check",
          history: bool = True, align_preview_flag: bool = False,
          lean_after: bool = True) -> tuple[int, list[str]]:
    """`--apply` 的外壳：单实例锁 + 更新台账（start/end 两行）包住先审后落。

    锁抢不到 ⇒ 什么都不动；台账 start 行写不进去 ⇒ 不落地（这次更新会没记录，要落就加
    `--no-history`）；end 行写不进去只大声报 —— 落地已经发生，不为记账回滚。
    """
    flags = [name for name, on in (
        ("--offline", offline), ("--keep-on-red", keep_on_red),
        ("--allow-payload-cargo-config", allow_payload_cargo_config),
        ("--refresh-ledgers", refresh_ledgers_flag),
        ("--no-deps-report", not deps_report_flag),
        ("--allow-payload-build", allow_build), (f"--payload-build {build_level}",
                                                 allow_build and build_level != "check"),
        ("--allow-ledger-drop", allow_drop), ("--no-history", not history),
        ("--align-preview", align_preview_flag), ("--no-lean", not lean_after)) if on]
    pre: list[str] = []
    lock, token, err = acquire_lock(root, pre)
    if lock is None:
        return 1, [f"FAIL 单实例锁抢不到：{err}"] + pre
    hist = history_path(root) if history else None
    if hist is not None:
        start_err = history_append(hist, {"phase": "start", "ts": _now(), "repo": str(root),
                                          "branch": _branch(root), "flags": flags})
        if start_err:
            release_lock(lock, token, [])
            return 1, [f"FAIL {start_err} ⇒ 不落地（这次更新会没记录；不需要记录就加 --no-history）"]
    ctx: dict = {}
    rc, lines = _apply(root, offline, base, keep_on_red, allow_payload_cargo_config,
                       refresh_ledgers_flag, deps_report_flag, allow_build, allow_drop,
                       build_level, align_preview_flag, lean_after, ctx)
    lines = pre + lines
    if hist is not None:
        end_err = history_append(hist, {
            "phase": "end", "ts": _now(), "rc": rc, "relation": ctx.get("relation", ""),
            "old": ctx.get("old", ""), "new": ctx.get("new", ""),
            "head": git(root, "rev-parse", "HEAD")[1].strip(),
            "lines": [line[:400] for line in lines[:60]]})
        lines.append(f"更新台账：{hist}（追加 start/end 两行）" if not end_err
                     else f"FAIL {end_err}（落地已发生，收尾行没写进去 ⇒ 这次更新没被完整记录）")
    release_lock(lock, token, lines)
    return rc, lines
