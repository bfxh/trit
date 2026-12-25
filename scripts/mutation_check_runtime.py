"""mutation_check 的进程执行、单实例锁、重叠检查与并行分片运行。"""

from __future__ import annotations

import contextlib
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

from mutation_check_registry import argv_of, coverage_report, select_shard

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 一条变异正常是几秒到几十秒；900 秒是「慢」与「卡死」的分界，不是性能目标。
DEFAULT_TIMEOUT_SECS = float(os.environ.get("MUTANT_TIMEOUT_SECS", "900"))
# 超时用哨兵退出码，绝不能与真实 rc 撞上（真实测试失败是 101/10，崩溃是 0xC000…）。
TIMEOUT_RC = 100_000
# 等 target 目录锁超时也单列：等锁是"没结论"，不是抓住，也不是存活。
LOCK_WAIT_RC = 100_001
# 看到 cargo 的 file lock 消息后再给这么久等锁；默认 120 秒，超了就杀整棵树判红。
DEFAULT_LOCK_GRACE_SECS = float(os.environ.get("MUTANT_LOCK_GRACE_SECS", "120"))
LOCK_WAIT_RE = re.compile(r"^\s*Blocking waiting for file lock", re.I)
LOCK_DIR = pathlib.Path(__file__).resolve().parent / ".mutation-check.lock"
# 并行模式的整体墙钟上限：单片内部还有每条的 MUTANT_TIMEOUT_SECS，
# 这里防的是「片卡在 preflight/编译里」这种没有单条超时兜得住的形状。
PARALLEL_TIMEOUT_SECS = float(os.environ.get("MUTATION_PARALLEL_TIMEOUT_SECS", "3600"))
# 进度落在锁目录里：门被打断时，唯一还能从盘上读出来它跑到哪儿的就是这个文件。
PROGRESS_NAME = "progress"

def lock_path() -> pathlib.Path:
    """锁目录可注入：自测走临时目录，绝不碰仓里那把真锁。

    CI 会把 `mutation_check.py` 自己的变异也跑一遍（子进程走自测入口），那时外层门正持有真锁；
    自测若去抢同一把就是"自己挡自己"，基线直接判红（2026-11-05 在 CI 上实测踩到）。"""
    override = os.environ.get("MUTATION_CHECK_LOCK_DIR")
    return pathlib.Path(override) if override else LOCK_DIR


def kill_tree(proc: subprocess.Popen[str]) -> None:
    """连子进程一起杀。

    `subprocess.run(timeout=)` 只杀直接子进程：cargo 死了，它拉起的测试 exe 还在原地空转烧核
    （拆掉终止守卫的那条变异正是这种）。Windows 用 taskkill /T，POSIX 用进程组。"""
    with contextlib.suppress(OSError, subprocess.TimeoutExpired):
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=60,
            )
        else:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
    with contextlib.suppress(OSError):
        proc.kill()


def proc_gone(pid: int) -> bool:
    """孙进程是否真的没了。

    POSIX 上 `os.kill(pid, 0)` 对**僵尸**仍然成功：父进程一起被杀后，孩子要等 init 收尸，
    这中间它既是"死的"又"还在"。CI 上踩过：判据用 _pid_alive ⇒ 把僵尸读成"没杀掉"，自测自己假红。"""
    if not _pid_alive(pid):
        return True
    if os.name == "nt":
        return False
    with contextlib.suppress(Exception):
        state = subprocess.run(
            ["ps", "-o", "stat=", "-p", str(pid)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
        ).stdout.strip()
        if not state or state.startswith("Z"):
            return True
    return False


def run_command(
    argv: list[str],
    timeout: float,
    *,
    lock_grace: float | None = None,
    detect_lock: bool = False,
) -> subprocess.CompletedProcess[str]:
    """跑一条命令；超时与等锁都**不当成抓住**，各返回独立哨兵 rc。

    这里不能再用 `communicate(timeout=)`：它在进程退出前拿不到任何输出，
    而 cargo 等锁时只打一行 `Blocking waiting for file lock` 然后静默。
    改成边读边攒，看到这行就开始计时：最多 `lock_grace` 秒（默认 120）就杀整棵树，
    报 `LOCK-WAIT`（没结论）；总超时仍按 `timeout` 判 `TIMEOUT`。

    `detect_lock` 只对 cargo 开：python/bash 的自测输出里可能带同样的字样，
    父门把它当 cargo 等锁会误杀（2026-11-06 门跑自己的自测时真踩到）。
    """
    kwargs: dict = {
        "cwd": ROOT,
        "stdout": subprocess.PIPE,
        "stderr": subprocess.STDOUT,
        "text": True,
        "encoding": "utf-8",
        "errors": "replace",
        "bufsize": 1,
    }
    if os.name != "nt":
        # POSIX：自成进程组，超时可以整组端掉（CI 的 ubuntu/macos 走这条）。
        kwargs["start_new_session"] = True
    proc = subprocess.Popen(argv, **kwargs)
    lines: list[str] = []
    lock_line: list[str] = []
    lock_seen = threading.Event()

    def pump() -> None:
        if proc.stdout is None:
            return
        for line in proc.stdout:
            lines.append(line)
            if detect_lock and not lock_seen.is_set() and LOCK_WAIT_RE.search(line):
                lock_line.append(line.strip())
                lock_seen.set()

    reader = threading.Thread(target=pump, daemon=True)
    reader.start()
    start = time.monotonic()
    lock_at: float | None = None
    grace = DEFAULT_LOCK_GRACE_SECS if lock_grace is None else max(0.0, lock_grace)

    def finish(rc: int, extra: str = "") -> subprocess.CompletedProcess[str]:
        # 进程已死/已退出：把管道读干净，别丢半截日志。
        with contextlib.suppress(Exception):
            proc.wait(timeout=10)
        with contextlib.suppress(Exception):
            reader.join(timeout=5)
        return subprocess.CompletedProcess(argv, rc, stdout="".join(lines) + extra, stderr="")

    while True:
        rc = proc.poll()
        if rc is not None:
            return finish(rc)
        now = time.monotonic()
        if lock_seen.is_set() and lock_at is None:
            lock_at = now
            detail = lock_line[-1] if lock_line else "file lock"
            print(
                f"LOCK-WAIT：cargo 在等 target 目录锁（{detail}）；"
                f"最多再等 {grace:g}s 就杀整棵树，不把等锁计成结论。",
                flush=True,
            )
        if lock_at is not None and now - lock_at >= grace:
            kill_tree(proc)
            tail = (
                f"\nMUTANT LOCK-WAIT {grace:g}s：cargo 在等 target 目录锁"
                "（`Blocking waiting for file lock`），已连同测试 exe 被杀 ⇒ 这条没有结论。"
                "等锁释放后重跑；并发实例请给每个工人独立的 CARGO_TARGET_DIR。\n"
            )
            return finish(LOCK_WAIT_RC, tail)
        if now - start >= timeout:
            kill_tree(proc)
            tail = (
                f"\nMUTANT TIMEOUT {timeout:.0f}s：子进程连同它的测试 exe 已被杀 ⇒ 这条没有结论。"
                "本机常见原因是另一个门/编译占着 target 目录锁"
                "（`cargo` 在 `Blocking waiting for file lock`：有 cargo、没有 rustc 子进程）。\n"
            )
            return finish(TIMEOUT_RC, tail)
        time.sleep(0.2)


def run_tests(
    pkg: str,
    test_filter: str,
    runner: str = "cargo",
    timeout: float | None = None,
    targets: list[str] | None = None,
    lock_grace: float | None = None,
    features: list[str] | None = None,
    test_args: list[str] | None = None,
) -> subprocess.CompletedProcess[str]:
    return run_command(
        argv_of(pkg, test_filter, runner, targets, features, test_args),
        DEFAULT_TIMEOUT_SECS if timeout is None else timeout,
        lock_grace=lock_grace,
        detect_lock=(runner == "cargo"),
    )


def write_atomic(path: pathlib.Path, data: bytes) -> None:
    """原地替换：中途被杀不可能留下半篇源文件（踩过：write_text 被 SIGKILL 打断 ⇒ 整篇成 0 字节）。"""
    tmp = path.with_name(path.name + ".mutant-tmp")
    tmp.write_bytes(data)
    os.replace(tmp, path)


def _pid_alive(pid: int) -> bool:
    """跨平台的"这个 pid 还在不在"。查不到就当作还在（宁可拒，也不要两个门互锁）。"""
    if pid <= 0:
        return False
    if os.name == "nt":
        import ctypes

        PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
        kernel32 = ctypes.windll.kernel32  # type: ignore[attr-defined]
        handle = kernel32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pid)
        if not handle:
            return False
        kernel32.CloseHandle(handle)
        return True
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def acquire_lock() -> tuple[bool, str]:
    """单实例：两个门互抢 target 锁会一起挂死 ⇒ 后来者直接被拒，而不是排队装忙。"""
    if os.environ.get("MUTATION_CHECK_ALLOW_CONCURRENT") == "1":
        return True, "并行已显式允许（MUTATION_CHECK_ALLOW_CONCURRENT=1）"
    here = lock_path()
    if here.exists():
        pid = -1
        try:
            pid = int((here / "pid").read_text(encoding="utf-8").strip() or "-1")
        except (OSError, ValueError):
            pass
        if _pid_alive(pid):
            return False, f"另一个变异门正在跑（pid {pid}）⇒ 等它结束，或确认它已死后删 {here}"
        done = total = -1
        match = re.match(r"(\d+)/(\d+)", read_progress(here))
        if match:
            done, total = int(match.group(1)), int(match.group(2))
        note = f"接管陈旧锁（原持有者 pid {pid} 已不在）；{stale_lock_note(done, total)}"
        release_lock()
    else:
        note = ""
    here.mkdir(parents=True, exist_ok=True)
    (here / "pid").write_text(str(os.getpid()), encoding="utf-8")
    return True, note


def stale_lock_note(done: int, total: int) -> str:
    """接手陈旧锁时把「上一轮跑到哪儿」说出口：被打断在 3/254 和被打断在 254/254 查法不同。

    恢复只在正常收尾的路上（每个变异跑完在 finally 里按字节写回），SIGKILL 不走这条路 ⇒
    门自己不知道自己是被打断的，外面看管道 rc 也看不出来（2026-12-03 实测：后台 `| tail`
    报 exit 0 时 python 还在跑，工作树停在一个未还原的变异体上）。
    """
    if total <= 0 or done < 0:
        return "上一轮跑到哪儿读不出（进度读数形状不认识）⇒ 开工前自己核一遍工作树"
    if done == 0:
        return "上一轮一条变异都没开始就断了 ⇒ 大概不是门里哪条判据的事，先看它为什么没跑起来"
    if done >= total:
        return f"上一轮看着跑完了（{done}/{total}）却没回收锁 ⇒ 收尾那一步被打断，工作树要自己核"
    return (f"上一轮被打断在 {done}/{total} ⇒ 恢复只在正常收尾的路上，"
            "被打断时文件可能还留着变异体，开工前核一遍工作树")


def read_progress(here: pathlib.Path) -> str:
    """进度读数读不到就回空串：接管陈旧锁这件事不该因为少一个文件而卡住。"""
    try:
        return (here / PROGRESS_NAME).read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def write_progress(done: int, total: int, name: str) -> None:
    """进度写进锁目录（同一套原子替换）：中途被杀只会留下上一轮完整读数。"""
    here = lock_path()
    if here.is_dir():
        write_atomic(here / PROGRESS_NAME, f"{done}/{total} {name}".rstrip().encode("utf-8"))


def restore_leftovers(records: dict[pathlib.Path, bytes]) -> list[str]:
    """收尾复核：开工时记下的原样，跑完还得是那个样。

    按开工读数比，不按 HEAD 比——带着未提交改动跑门是正常用法（门版本要从仓里读那条说的
    就是这件事），按 HEAD 比会把人自己的手活喊成残留。
    """
    leftovers: list[str] = []
    for path, data in records.items():
        try:
            same = path.read_bytes() == data
        except OSError:
            same = False
        if not same:
            leftovers.append(str(path))
    return leftovers


def release_lock() -> None:
    here = lock_path()
    with contextlib.suppress(OSError):
        (here / "pid").unlink(missing_ok=True)
        (here / PROGRESS_NAME).unlink(missing_ok=True)
        here.rmdir()


def overlay_entries(porcelain: str) -> list[tuple[str, str]]:
    """`git status --porcelain` 的行 → [(相对路径, "copy"|"delete")]。

    并行片要在**独立检出**里还原「本树这一刻的内容」：改动/未跟踪的文件拷进去，
    已删的文件在那边也删掉——否则那棵树比原树多文件，测试看见的是幻影。
    重命名拆成「删旧 + 拷新」：只拷新的话旧路径还留在那边。
    """
    entries: list[tuple[str, str]] = []
    for line in porcelain.splitlines():
        if len(line) < 4:
            continue
        rest = line[3:]
        if " -> " in rest:
            old, new = rest.split(" -> ", 1)
            entries.append((old.strip().strip('"'), "delete"))
            entries.append((new.strip().strip('"'), "copy"))
            continue
        action = "delete" if line[0] == "D" or line[1] == "D" else "copy"
        entries.append((rest.strip().strip('"'), action))
    return entries


def overlay_copy(root: pathlib.Path, dest: pathlib.Path, entries: list[tuple[str, str]]) -> None:
    for rel, action in entries:
        src, dst = root / rel, dest / rel
        if action == "delete":
            with contextlib.suppress(OSError):
                dst.unlink()
        elif src.is_file():
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)


def git_text(args: list[str], root: pathlib.Path) -> str | None:
    """读一条 git 读数；失败回 None（调用方据此判红，不猜）。"""
    proc = subprocess.run(["git", "-C", str(root), *args], stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, text=True, encoding="utf-8", errors="replace")
    return proc.stdout if proc.returncode == 0 else None


def run_parallel(mutants: list[dict], n: int, pkgs: list[str], only: str, files: list[str]) -> int:
    """开 n 棵临时检出并行跑分片，再按全表对账。

    为什么必须临时检出：门是**就地改文件**跑的（同树一把锁 + 共享 target），
    两片同树会互相踩。临时检出各自带独立锁，原树只被读。
    """
    root = ROOT
    commit = (git_text(["rev-parse", "HEAD"], root) or "").strip()
    if not commit:
        print("PARALLEL FAILED：读不出 HEAD（这不像是 git 检出）⇒ 判红")
        return 1
    entries = overlay_entries(git_text(["status", "--porcelain"], root) or "")
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="trit-mutparallel-"))
    workers: list[pathlib.Path] = []
    procs: list[tuple[int, subprocess.Popen, object, pathlib.Path]] = []
    results: list[tuple[int, int, pathlib.Path]] = []
    started = time.monotonic()
    try:
        for i in range(1, n + 1):
            dest = tmp / f"w{i}"
            proc = subprocess.run(["git", "-C", str(root), "worktree", "add", "--detach", str(dest), commit],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                  encoding="utf-8", errors="replace")
            if proc.returncode != 0:
                print(f"PARALLEL FAILED：第 {i} 棵检出建不起来（rc={proc.returncode}）：{proc.stdout.strip()} ⇒ 判红")
                return 1
            workers.append(dest)
            overlay_copy(root, dest, entries)
        child_args: list[str] = []
        for pkg in pkgs:
            child_args += ["--pkg", pkg]
        if only:
            child_args += ["--only", only]
        if files:
            child_args += ["--files", ",".join(files)]
        for i, dest in enumerate(workers, 1):
            log_path = tmp / f"shard{i}.log"
            handle = log_path.open("w", encoding="utf-8")
            env = {**os.environ, "PYTHONUTF8": "1", "PYTHONIOENCODING": "utf-8"}
            # 脚本要从**这棵树**里取：锁目录按 __file__ 定位，跑原树那份会让四片抢同一把锁
            script = str(dest / "scripts" / "mutation_check.py")
            procs.append((i, subprocess.Popen([sys.executable, script, *child_args, "--shard", f"{i}/{n}"],
                                              cwd=str(dest), stdout=handle, stderr=subprocess.STDOUT, env=env),
                          handle, log_path))
        deadline = time.monotonic() + PARALLEL_TIMEOUT_SECS
        for i, proc, handle, log_path in procs:
            remaining = max(1.0, deadline - time.monotonic())
            try:
                rc = proc.wait(timeout=remaining)
            except subprocess.TimeoutExpired:
                # 整棵子树杀：cargo 死了、它拉起的测试 exe 还会原地烧核
                kill_tree(proc)
                rc = TIMEOUT_RC
            with contextlib.suppress(Exception):
                handle.close()
            results.append((i, rc, log_path))
        logs = [path.read_text(encoding="utf-8", errors="replace") for _, _, path in results]
        cov = coverage_report(mutants, logs)
        problems = [f"片{i} rc={rc}（不是 0：片里有没结论的条目，见日志）"
                    for i, rc, _ in results if rc != 0]
        for label, names in (("缺判决", cov["missing"]), ("不认识条目", cov["unknown"]),
                             ("重复判决", cov["duplicated"]), ("非杀死", cov["not_killed"])):
            problems += [f"{label}: {name}" for name in names]
        elapsed = time.monotonic() - started
        detail = ", ".join(f"片{i}={len(select_shard(mutants, i, n))}" for i in range(1, n + 1))
        print(f"PARALLEL {n}：{detail}（共 {len(mutants)} 条，各在独立检出里跑，{elapsed:.0f}s）")
        print(f"PARALLEL 汇总：caught {cov['caught']} + crash {cov['crash']} + hang {cov['hang']}"
              f"（全表 {len(mutants)} 条）")
        if problems:
            keep = root / ".agent" / "logs" / f"mutation-parallel-{time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())}"
            with contextlib.suppress(OSError):
                keep.mkdir(parents=True, exist_ok=True)
                for _, _, path in results:
                    shutil.copy2(path, keep / path.name)
            print(f"PARALLEL RED（{len(problems)} 条问题）：")
            for problem in problems:
                print(f"  {problem}")
            print(f"  分片日志留档：{keep}")
            return 1
        return 0
    finally:
        for _, proc, handle, _ in procs:
            if proc.poll() is None:
                kill_tree(proc)
            with contextlib.suppress(Exception):
                handle.close()
        for path in workers:
            subprocess.run(["git", "-C", str(root), "worktree", "remove", "--force", str(path)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["git", "-C", str(root), "worktree", "prune"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        shutil.rmtree(tmp, ignore_errors=True)

