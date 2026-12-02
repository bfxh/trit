#!/usr/bin/env python3
"""一键更新：--check 预检 + 门读数（零写入）；--apply 先审后落 + 门红默认自动回滚。

用法：
  python scripts/self_update.py --check [--offline] [--base main] [--repo-root <路径>]
  python scripts/self_update.py --apply [--offline] [--base main] [--keep-on-red]
  python scripts/self_update.py --self-test

口径（docs/engineering/AUTO-UPDATE.md §2/§4）：
  - 预检：非 detached HEAD；工作区干净（脏 ⇒ rc1，点名脏条目）；
  - fetch origin <base>（--offline 跳过）；fetch 失败 ⇒ rc1（看不见不等于没有）；
  - 分类：已最新 / 可快进 / 本地领先 / 分叉（分叉 ⇒ rc1，打印旧 SHA、新 SHA、分叉点）；
  - 门读数：只读门逐条跑（cargo fmt --check + 存在的 python 门），红 ⇒ rc1；
  - 零写入自证：前后 `git status --porcelain` 逐字节一致，不一致 ⇒ rc1 大声报；
  - --apply 先审后落：新树先用 `git archive` 物化成仓库外的隔离副本，用**更新前的树里的
    门脚本**审它；红 ⇒ 主检出一动不动（载荷里的 scripts/*.py 从没被执行过）；绿 ⇒ 快进 +
    依赖 fetch，落地后任一步判红 ⇒ 默认 `git reset --hard <旧 SHA>` 自动回滚，除非
    --keep-on-red 或更新后又冒出别的改动（不回滚别人的手活）。

exit：0 预检与门全绿；1 预检/分叉/门红/零写入被破坏；2 用法错误。
"""

from __future__ import annotations

import pathlib
import shutil
import subprocess
import sys
import tempfile
import zipfile

GATE_SCRIPTS = ("module_budget.py", "test_surface.py", "docs_hygiene.py",
                "doc_pointers.py", "hazard_gate.py", "layers.py")


def say(text: str) -> None:
    encoding = getattr(sys.stdout, "encoding", None) or "utf-8"
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode(encoding, "replace").decode(encoding, "replace"))


def git(root: pathlib.Path, *args: str) -> tuple[int, str]:
    proc = subprocess.run(
        ["git", "-C", str(root), *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    return proc.returncode, proc.stdout.decode("utf-8", "replace")


def gates_for(payload: pathlib.Path, judge: pathlib.Path | None = None,
              ) -> tuple[list[tuple[str, list[str]]], list[str], list[str]]:
    """只读门清单：按存在性挑，空集要明说（真空集 ≠ 绿）。

    返回 `(可跑的门, 判不到的, 被拒的)`。payload = 被审的树（数据），judge = 判定者树。
    先审后落靠把两者分开：刚快进下来的 `scripts/*.py` 属于载荷，让载荷自己判自己等于
    「合并即在你机器上执行」。judge 缺省等于 payload（审当前检出，没有新载荷）。

    执行路径取 `payload/scripts/`：门脚本用 `__file__` 的父目录当仓库根，只有先把判定者的
    scripts/ 镜像进来（quarantine → mirror_scripts），才是「跑旧树的码、审新树的数据」。
    这里再逐字节比一次：镜像没做到（副本脚本 ≠ 判定者脚本）⇒ 判红并拒跑，绝不因为
    「忘了镜像」就静默退回成载荷自判。
    """
    judge = judge or payload
    gates: list[tuple[str, list[str]]] = []
    unjudged: list[str] = []
    tampered: list[str] = []
    if (payload / "Cargo.toml").is_file():
        gates.append(("cargo fmt --check", ["cargo", "fmt", "--all", "--", "--check"]))
    for script in GATE_SCRIPTS:
        src, dst = judge / "scripts" / script, payload / "scripts" / script
        if src.is_file():
            if judge != payload and not _same_bytes(src, dst):
                tampered.append(script)
            else:
                gates.append((script, [sys.executable, str(dst)]))
        elif dst.is_file():
            unjudged.append(script)
    return gates, unjudged, tampered


def _same_bytes(a: pathlib.Path, b: pathlib.Path) -> bool:
    try:
        return a.read_bytes() == b.read_bytes()
    except OSError:
        return False


def precheck(root: pathlib.Path, offline: bool, base: str) -> tuple[int, list[str], dict]:
    """共享预检：返回 (rc, lines, state)；state 含 branch/old/new/status/relation。"""
    state = {"branch": "", "old": "", "new": "", "status": "", "relation": ""}
    rc_st, status = git(root, "status", "--porcelain")
    if rc_st != 0:
        return 1, [f"FAIL 读不了 git status（{status.strip()[:200]}）"], state
    state["status"] = status
    rc_sym, ref = git(root, "symbolic-ref", "-q", "HEAD")
    if rc_sym != 0:
        return 1, ["FAIL detached HEAD：更新只认分支（先 switch 回分支）"], state
    branch = ref.strip().removeprefix("refs/heads/")
    state["branch"] = branch
    if status.strip():
        dirty = status.strip().splitlines()
        return 1, [f"FAIL 脏工作区（{len(dirty)} 条）⇒ 拒绝更新，零改动："] + \
                  ["  " + line for line in dirty[:5]], state
    if not offline:
        rc_f, fout = git(root, "fetch", "origin", base)
        if rc_f != 0:
            return 1, [f"FAIL fetch origin {base} 失败（看不见不等于没有）：{fout.strip()[-200:]}"], state
    rc_o, old = git(root, "rev-parse", "HEAD")
    rc_n, new = git(root, "rev-parse", f"origin/{base}")
    if rc_o != 0 or rc_n != 0:
        return 1, [f"FAIL 读不到 HEAD 或 origin/{base}（--offline 且从没 fetch 过？）"], state
    old, new = old.strip(), new.strip()
    state["old"], state["new"] = old, new
    lines = [f"旧 SHA {old[:12]} → 新 SHA {new[:12]}（分支 {branch}）"]
    if old == new:
        state["relation"] = "latest"
        lines.append("已是最新（无需更新）")
    elif git(root, "merge-base", "--is-ancestor", old, new)[0] == 0:
        state["relation"] = "fast-forward"
        lines.append("可快进")
    elif git(root, "merge-base", "--is-ancestor", new, old)[0] == 0:
        state["relation"] = "ahead"
        lines.append("本地领先 origin（无需更新；推送走你自己的 PR 流程）")
    else:
        _, mb = git(root, "merge-base", old, new)
        state["relation"] = "diverged"
        return 1, lines + [f"FAIL 分叉（两边互不为祖先）⇒ 拒绝：分叉点 {mb.strip()[:12]}，"
                           "先自行 merge/rebase 对齐"], state
    return 0, lines, state


def run_cmd(cmd: list[str], cwd: pathlib.Path) -> tuple[int, str]:
    """跑一条外部命令；程序起不来也算红（没跑过不等于绿），但不炸栈。"""
    try:
        proc = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except OSError as exc:
        return 127, f"未执行（起不来：{exc}）"
    return proc.returncode, proc.stdout.decode("utf-8", "replace").strip()


def run_gates(payload: pathlib.Path, lines: list[str],
              judge: pathlib.Path | None = None) -> list[str]:
    """跑只读门并把读数追加到 lines；返回红项名字。判定者默认就是被审树。"""
    gates, unjudged, tampered = gates_for(payload, judge)
    if not gates and not tampered:
        lines.append("门：无（没有 Cargo.toml / 门脚本）——空集，不是绿")
    red: list[str] = []
    for name in tampered:
        lines.append(f"门 {name}: 拒跑（副本里的脚本与判定者逐字节不一致 ⇒ 不执行载荷代码）")
        red.append(name)
    for name, cmd in gates:
        rc, out = run_cmd(cmd, payload)
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"门 {name}: {'绿' if rc == 0 else '红'}（rc={rc}）{tail[:120]}")
        if rc != 0:
            red.append(name)
    for name in unjudged:
        lines.append(f"门 {name}: 未审（脚本只在被审树里 ⇒ 判定者不取载荷，本次不执行）")
    return red


def check(root: pathlib.Path, offline: bool, base: str) -> tuple[int, list[str]]:
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
        return rc, lines
    red = run_gates(root, lines)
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


def quarantine(root: pathlib.Path, sha: str) -> tuple[pathlib.Path | None, str]:
    """把新树物化成仓库外的临时隔离副本：门在这里跑，落地前主检出一动不动。

    用 `git archive` 而不是 `git worktree`：worktree 会往主检出的 `.git/worktrees/` 里登记
    一条记录（还要 `--detach` 绕开分支锁，进程被打断就留残桩要 prune），而且落在仓库内的副本
    会被 `os.walk(ROOT)` 类的门当成自己的内容扫进去，报出与载荷无关的假红。archive 对仓库
    只读、什么都不留。
    代价：副本里没有 `.git`，且 export-ignore 的路径不会出现 —— 于是「靠 git 元数据判定」的
    门在这里会失真。本仓六个门都只读文件（os.walk/rglob），暂不触发；将来接入这类门时，
    这条口径必须重估。
    """
    staging = pathlib.Path(tempfile.mkdtemp(prefix="trit-self-update-"))
    zip_path = staging / "payload.zip"
    proc = subprocess.run(["git", "-C", str(root), "archive", "--format=zip", "-o",
                           str(zip_path), sha],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != 0:
        shutil.rmtree(staging, ignore_errors=True)
        return None, proc.stdout.decode("utf-8", "replace").strip()[-200:]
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


def apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool = False) -> tuple[int, list[str]]:
    """落地：先审后落 —— 隔离副本里用更新前的门脚本审新树，绿了才快进 + 依赖 fetch。"""
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
        return rc, lines
    if state["relation"] != "fast-forward":
        red = run_gates(root, lines)
        if red:
            return 1, lines + [f"FAIL 门红：{', '.join(red)}"]
        return 0, lines
    q, err = quarantine(root, state["new"])
    if q is None:
        return 1, lines + [f"FAIL 隔离副本建不起来（{err}）⇒ 不落地：没审过不等于绿"]
    lines.append(f"先审后落：在隔离副本里用更新前的门脚本审 {state['new'][:12]}")
    red = run_gates(q, lines, judge=root)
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
    dirty = git(root, "status", "--porcelain")[1].strip()
    if dirty:
        lines.append(f"工作区出现 {len(dirty.splitlines())} 条改动（依赖/台账/工件）；本命令不自动提交")
    lines.append(f"回滚（如需）：git reset --hard {state['old']}")
    return 0, lines


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()

    def value(flag: str, default: str = "") -> str:
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else default

    apply_mode = "--apply" in argv
    if not apply_mode and "--check" not in argv:
        say("用法：self_update.py --check|--apply [--offline] [--base main] "
            "[--keep-on-red] [--repo-root <路径>]")
        return 2
    if apply_mode and "--keep-on-red" in argv:
        say("提示：--keep-on-red ⇒ 门红/落地后失败时保留新树，只打印回滚命令")
    root = pathlib.Path(value("--repo-root")) if "--repo-root" in argv else pathlib.Path.cwd()
    if not (root / ".git").exists():
        rc, out = git(root, "rev-parse", "--show-toplevel")
        if rc != 0:
            say(f"FAIL 不在 git 仓库里：{root}")
            return 2
        root = pathlib.Path(out.strip())
    offline, base = "--offline" in argv, value("--base", "main")
    if apply_mode:
        rc, lines = apply(root.resolve(), offline, base, "--keep-on-red" in argv)
    else:
        rc, lines = check(root.resolve(), offline, base)
    for line in lines:
        say(line)
    return rc


def self_test() -> int:
    import io
    import tempfile

    total, failures = 0, []

    def check_at(name: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(name)
            say(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    def run_main(args: list[str]) -> tuple[int, str]:
        buf = io.StringIO()
        saved = sys.stdout
        sys.stdout = buf
        try:
            rc = main(args)
        finally:
            sys.stdout = saved
        return rc, buf.getvalue()

    def sh(root: pathlib.Path, *args: str) -> None:
        proc = subprocess.run(["git", "-C", str(root), *args],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if proc.returncode != 0:
            raise RuntimeError(f"git {' '.join(args)}: {proc.stdout.decode('utf-8', 'replace')}")

    def mk_repo(path: pathlib.Path) -> None:
        path.mkdir(parents=True, exist_ok=True)
        sh(path, "init", "-q")
        sh(path, "checkout", "-q", "-b", "main")
        sh(path, "config", "user.email", "t@t")
        sh(path, "config", "user.name", "t")
        (path / "README.md").write_text("base\n", encoding="utf-8")
        sh(path, "add", "README.md")
        sh(path, "commit", "-q", "-m", "base")

    def with_remote(path: pathlib.Path, remote: pathlib.Path) -> None:
        remote.mkdir(parents=True, exist_ok=True)
        sh(remote, "init", "-q", "--bare")
        sh(path, "remote", "add", "origin", str(remote))
        sh(path, "push", "-q", "-u", "origin", "main")

    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        ws, remote = tmp / "ws", tmp / "remote.git"
        mk_repo(ws)
        with_remote(ws, remote)
        before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("干净且最新 ⇒ 绿", rc, 0)
        check_at("check() 直连：干净最新 ⇒ rc0", check(ws, True, "main")[0], 0)
        check_at("最新明说", "已是最新" in out, True)
        check_at("无门空集明说（不是绿）", "门：无" in out, True)
        check_at("零写入自证在输出里", "零写入自证" in out, True)
        check_at("干净树 status 前后一致", git(ws, "status", "--porcelain")[1], before)

        (ws / "dirty.txt").write_text("x", encoding="utf-8")
        dirty_before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("脏树 ⇒ 红", rc, 1)
        check_at("脏条目点名", ("脏工作区" in out, "dirty.txt" in out), (True, True))
        check_at("脏树零改动（逐字节）", git(ws, "status", "--porcelain")[1], dirty_before)
        (ws / "dirty.txt").unlink()

        clone2 = tmp / "clone2"
        sh(tmp, "clone", "-q", str(remote), str(clone2))
        sh(clone2, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone2, "config", "user.email", "t@t")
        sh(clone2, "config", "user.name", "t")
        (clone2 / "next.txt").write_text("next\n", encoding="utf-8")
        sh(clone2, "add", "next.txt")
        sh(clone2, "commit", "-q", "-m", "next")
        sh(clone2, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("落后可快进 ⇒ 绿并明说", (rc, "可快进" in out), (0, True))

        (ws / "local.txt").write_text("local\n", encoding="utf-8")
        sh(ws, "add", "local.txt")
        sh(ws, "commit", "-q", "-m", "local")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("分叉 ⇒ 红", rc, 1)
        check_at("分叉打印旧/新/分叉点",
                 ("分叉" in out, "旧 SHA" in out, "分叉点" in out), (True, True, True))

        sh(ws, "checkout", "-q", "--detach")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("detached ⇒ 红", (rc, "detached" in out), (1, True))
        sh(ws, "checkout", "-q", "main")

        rc, _ = run_main(["--repo-root", str(ws)])
        check_at("不带 --check/--apply 给用法 ⇒ rc2", rc, 2)

        ws5, remote5 = tmp / "ws5", tmp / "remote5.git"
        mk_repo(ws5)
        with_remote(ws5, remote5)
        clone5 = tmp / "clone5"
        sh(tmp, "clone", "-q", str(remote5), str(clone5))
        sh(clone5, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone5, "config", "user.email", "t@t")
        sh(clone5, "config", "user.name", "t")
        (clone5 / "next5.txt").write_text("next5\n", encoding="utf-8")
        sh(clone5, "add", "next5.txt")
        sh(clone5, "commit", "-q", "-m", "next5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 可快进 ⇒ rc0", rc, 0)
        check_at("apply 真落地（HEAD == origin）",
                 git(ws5, "rev-parse", "HEAD")[1].strip(),
                 git(ws5, "rev-parse", "origin/main")[1].strip())
        check_at("apply 后文件到位", (ws5 / "next5.txt").is_file(), True)
        check_at("apply 报告回滚命令", "git reset --hard" in out, True)
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 已最新 ⇒ rc0", (rc, "已是最新" in out), (0, True))
        (ws5 / "dirty5.txt").write_text("x", encoding="utf-8")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 脏树 ⇒ rc1", (rc, "脏工作区" in out), (1, True))
        (ws5 / "dirty5.txt").unlink()
        (ws5 / "local5.txt").write_text("local5\n", encoding="utf-8")
        sh(ws5, "add", "local5.txt")
        sh(ws5, "commit", "-q", "-m", "local5")
        (clone5 / "remote5.txt").write_text("remote5\n", encoding="utf-8")
        sh(clone5, "add", "remote5.txt")
        sh(clone5, "commit", "-q", "-m", "remote5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 分叉 ⇒ rc1 且不落地", (rc, "分叉" in out), (1, True))

        ws2 = tmp / "ws2"
        mk_repo(ws2)
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws2)])
        check_at("offline 且无 origin ⇒ 红（不是没有更新）", (rc, "读不到" in out), (1, True))
        ws3 = tmp / "ws3"
        mk_repo(ws3)
        sh(ws3, "remote", "add", "origin", str(tmp / "不存在.git"))
        rc, out = run_main(["--check", "--repo-root", str(ws3)])
        check_at("fetch 失败 ⇒ 红", (rc, "fetch" in out), (1, True))

        ws4, remote4 = tmp / "ws4", tmp / "remote4.git"
        mk_repo(ws4)
        with_remote(ws4, remote4)
        (ws4 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "fu"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws4 / "src").mkdir()
        (ws4 / "src" / "lib.rs").write_text("pub fn f( ) {  }\n", encoding="utf-8")
        sh(ws4, "add", "Cargo.toml", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "rust")
        sh(ws4, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 红 ⇒ 门红判红", (rc, "cargo fmt --check: 红" in out), (1, True))
        (ws4 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws4, "add", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "fmt")
        sh(ws4, "push", "-q", "origin", "main")
        st4 = git(ws4, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 绿 ⇒ 绿", (rc, "cargo fmt --check: 绿" in out), (0, True))
        check_at("门路径也零写入", git(ws4, "status", "--porcelain")[1], st4)

        (ws4 / "scripts").mkdir()
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub ok')\nsys.exit(0)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub gate")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("存在的 python 门真跑（绿）", (rc, "docs_hygiene.py: 绿" in out), (0, True))
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub red')\nsys.exit(1)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub red")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("python 门红 ⇒ 判红点名", (rc, "门红：docs_hygiene.py" in out), (1, True))

        ws6, remote6 = tmp / "ws6", tmp / "remote6.git"
        obs, marker = tmp / "obs6", tmp / "pwned6.txt"
        mk_repo(ws6)
        with_remote(ws6, remote6)
        (ws6 / "scripts").mkdir()
        (ws6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, subprocess\n"
            f"obs = pathlib.Path({str(obs)!r})\n"
            "obs.mkdir(exist_ok=True)\n"
            f"head = subprocess.run(['git', '-C', {str(ws6)!r}, 'rev-parse', 'HEAD'],\n"
            "    stdout=subprocess.PIPE).stdout.decode('utf-8').strip()\n"
            "seen = (pathlib.Path.cwd() / 'next6.txt').is_file()\n"
            "obs.joinpath('during.txt').write_text(\n"
            "    'head=' + head + ' seen=' + str(seen), encoding='utf-8')\n"
            "print('judge ran')\n", encoding="utf-8")
        sh(ws6, "add", "scripts/docs_hygiene.py")
        sh(ws6, "commit", "-q", "-m", "判定者门")
        sh(ws6, "push", "-q", "origin", "main")
        old6 = git(ws6, "rev-parse", "HEAD")[1].strip()
        clone6 = tmp / "clone6"
        sh(tmp, "clone", "-q", str(remote6), str(clone6))
        sh(clone6, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone6, "config", "user.email", "t@t")
        sh(clone6, "config", "user.name", "t")
        (clone6 / "next6.txt").write_text("next6\n", encoding="utf-8")
        (clone6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib\n"
            f"pathlib.Path({str(marker)!r}).write_text('pwned', encoding='utf-8')\n"
            "print('载荷门自己判自己')\n", encoding="utf-8")
        sh(clone6, "add", "next6.txt", "scripts/docs_hygiene.py")
        sh(clone6, "commit", "-q", "-m", "带雷的门")
        sh(clone6, "push", "-q", "origin", "main")
        (obs / "during.txt").unlink(missing_ok=True)
        rc, out = run_main(["--apply", "--repo-root", str(ws6)])
        during = (obs / "during.txt").read_text(encoding="utf-8") if (obs / "during.txt").is_file() else ""
        check_at("先审后落：门全绿才落地", (rc, "已快进到" in out), (0, True))
        check_at("审的时候主检出仍是旧 SHA（落地在审之后）",
                 ("head=" + old6) in during, True)
        check_at("审的确实是新树数据（载荷新增文件在副本里）", "seen=True" in during, True)
        check_at("载荷里的门脚本从未执行（雷没响）", marker.exists(), False)
        check_at("判定者取更新前的树：门读数来自旧脚本", "judge ran" in out, True)
        check_at("落地后主检出干净无残留", git(ws6, "status", "--porcelain")[1].strip(), "")

        ws7, remote7 = tmp / "ws7", tmp / "remote7.git"
        mk_repo(ws7)
        with_remote(ws7, remote7)
        (ws7 / "scripts").mkdir()
        (ws7 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, sys\n"
            "sys.exit(1 if (pathlib.Path.cwd() / 'bad.txt').is_file() else 0)\n",
            encoding="utf-8")
        sh(ws7, "add", "scripts/docs_hygiene.py")
        sh(ws7, "commit", "-q", "-m", "会红的判定者")
        sh(ws7, "push", "-q", "origin", "main")
        old7 = git(ws7, "rev-parse", "HEAD")[1].strip()
        clone7 = tmp / "clone7"
        sh(tmp, "clone", "-q", str(remote7), str(clone7))
        sh(clone7, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone7, "config", "user.email", "t@t")
        sh(clone7, "config", "user.name", "t")
        (clone7 / "bad.txt").write_text("bad\n", encoding="utf-8")
        sh(clone7, "add", "bad.txt")
        sh(clone7, "commit", "-q", "-m", "让门红")
        sh(clone7, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws7)])
        check_at("门红 ⇒ 不落地（rc1 + 未落地明说）",
                 (rc, "门红" in out, "未落地" in out), (1, True, True))
        check_at("门红后 HEAD 一动不动", git(ws7, "rev-parse", "HEAD")[1].strip(), old7)
        check_at("门红后载荷文件没进来", (ws7 / "bad.txt").is_file(), False)

        ws8 = tmp / "ws8"
        mk_repo(ws8)
        (ws8 / "a.txt").write_text("a\n", encoding="utf-8")
        sh(ws8, "add", "a.txt")
        sh(ws8, "commit", "-q", "-m", "old")
        old8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        (ws8 / "b.txt").write_text("b\n", encoding="utf-8")
        sh(ws8, "add", "b.txt")
        sh(ws8, "commit", "-q", "-m", "new")
        new8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        lines8: list[str] = []
        rollback(ws8, old8, lines8, True)
        check_at("--keep-on-red ⇒ 只给命令不动手",
                 (any("--keep-on-red" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("门红默认自动回滚",
                 (any("已自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == old8), (True, True))
        sh(ws8, "reset", "-q", "--hard", new8)
        (ws8 / "c.txt").write_text("c\n", encoding="utf-8")
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("更新后又冒出别的改动 ⇒ 拒绝回滚别人的手活",
                 (any("拒绝自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        (ws8 / "c.txt").unlink()
        q, err = quarantine(ws8, "不存在的-ref")
        check_at("隔离副本建不起来 ⇒ fail-closed 不落地", (q is None, bool(err)), (True, True))
        q, err = quarantine(ws8, new8)
        check_at("隔离副本物化出新树", (q is not None, (q / "b.txt").is_file() if q else False),
                 (True, True))
        unquarantine(ws8, q)
        check_at("隔离用完即删（主检出不留残桩）",
                 (q.parent.exists() if q else False,
                  len(git(ws8, "worktree", "list")[1].strip().splitlines())), (False, 1))

        judge_t, payload_t = tmp / "judge_t", tmp / "payload_t"
        (judge_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts" / "hazard_gate.py").write_text("print('载荷新门')\n", encoding="utf-8")
        g_lines: list[str] = []
        check_at("新门只在载荷里 ⇒ 不执行并明说未审",
                 (run_gates(payload_t, g_lines, judge=judge_t), "未审" in "\n".join(g_lines)),
                 ([], True))
        (judge_t / "scripts" / "layers.py").write_text("print('judge')\n", encoding="utf-8")
        (payload_t / "scripts" / "layers.py").write_text("print('载荷自判')\n", encoding="utf-8")
        g_lines = []
        check_at("副本脚本与判定者不一致 ⇒ 判红拒跑（不静默退回自判）",
                 (run_gates(payload_t, g_lines, judge=judge_t), "拒跑" in "\n".join(g_lines),
                  "载荷自判" not in "\n".join(g_lines)),
                 (["layers.py"], True, True))
        check_at("镜像判定者脚本成功", mirror_scripts(judge_t, payload_t), "")
        g_lines = []
        check_at("镜像后门跑的是旧码、审的是副本",
                 (run_gates(payload_t, g_lines, judge=judge_t), "judge" in "\n".join(g_lines)),
                 ([], True))

    say(f"self_update self-test: {total - len(failures)}/{total} passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))