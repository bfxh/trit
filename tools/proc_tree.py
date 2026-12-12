#!/usr/bin/env python3
"""超时杀进程树：把子进程放进独立进程组，超时后连孙进程一起收。

`subprocess.run(..., timeout=N)` 只杀**直接子进程**：孙子继续跑，占着临时目录、
文件锁和 capacity 租约，看起来「这次超时处理过了」，实际上资源还活着。
`docs/engineering/AGENT-STABILITY.md` §阈值与边界 承诺「超时会杀进程树」，本模块
是这个承诺的唯一实现口——原先 `stability_probe.py` / `model_router.py` /
`subagent_dispatch.py` 各抄了一份，其余调用点一份都没有。

不要在这里 `import signal`：本仓的 `tools/signal.py` 在从 `tools/` 启动时会遮蔽
stdlib 同名模块（见 `.agent/pitfalls.jsonl` 的 pf-infra-001 一线）。POSIX 上直接
用 9（SIGKILL）。
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import time

SIGKILL = 9


def spawn_kwargs() -> dict:
    """让子进程自成进程组/会话，这样 killpg 只打到它这一棵树，不伤及本进程。"""
    if os.name == "nt":
        return {"creationflags": getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)}
    return {"start_new_session": True}


def kill_tree(proc) -> None:
    """收掉 `proc` 的整棵树；对已经退出的进程是 no-op。"""
    if proc is None:
        return
    kill_tree_by_pid(proc.pid)
    _reap(proc)


def kill_tree_by_pid(pid) -> None:
    """按 pid 杀树，用于手上只有 pid（没有 Popen）的续跑清理场景。

    POSIX 上先取目标的进程组：目标不在自己的组里才 `killpg`。少了这一步，
    一个没被放进独立进程组的子进程会让 `getpgid` 返回**调用方**的 pgid，
    `killpg` 于是把调用方自己一起杀掉（pid 复用时同样致命）。
    """
    if os.name == "nt":
        try:
            subprocess.run(["taskkill", "/PID", str(pid), "/T", "/F"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                           check=False)
        except OSError:
            pass
        return
    try:
        pgid = os.getpgid(pid)
    except OSError:
        return
    if pgid == os.getpgid(os.getpid()):
        _kill_only(pid)
        return
    try:
        os.killpg(pgid, SIGKILL)
    except (ProcessLookupError, PermissionError, OSError):
        _kill_only(pid)


def _kill_only(pid) -> None:
    try:
        os.kill(pid, SIGKILL)
    except OSError:
        pass


def _reap(proc) -> None:
    try:
        proc.wait(timeout=5)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()


def run(command, *, timeout=None, shell=False, cwd=None, capture_output=False,
        stdin=None, stdout=None, stderr=None, **popen_kw):
    """`subprocess.run` 的形状，但超时会先杀树再抛 `TimeoutExpired`。

    抛的还是同一个异常类型（带上已读到的部分输出），所以调用方原有的
    `except subprocess.TimeoutExpired` 分支不用改语义。
    """
    if capture_output:
        # 与 subprocess.run 同口径：capture_output 把 stdin 接到 DEVNULL，
        # 否则子进程读 stdin 会一直等一个没人写的管道，超时后看起来像「命令挂死」。
        stdin = subprocess.DEVNULL if stdin is None else stdin
        stdout = subprocess.PIPE if stdout is None else stdout
        stderr = subprocess.PIPE if stderr is None else stderr
    kwargs = dict(popen_kw)
    kwargs.update({"shell": shell, "cwd": cwd, "stdin": stdin,
                   "stdout": stdout, "stderr": stderr})
    kwargs.update(spawn_kwargs())
    proc = subprocess.Popen(command, **kwargs)
    try:
        out, err = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        kill_tree(proc)
        out, err = proc.communicate()
        raise subprocess.TimeoutExpired(exc.cmd, exc.timeout, output=out, stderr=err) from None
    return subprocess.CompletedProcess(proc.args, proc.returncode, out, err)


# -------------------------------------------------------------------- self-test

def _heartbeat_case(root: str, label: str) -> bool:
    """树里必须连孙一起死：用「心跳文件还长不长」判定，不依赖平台专属的 pid 探活。"""
    beat = os.path.join(root, f"beat-{label}.txt")
    leaf = os.path.join(root, f"leaf-{label}.py")
    with open(leaf, "w", encoding="utf-8") as fh:
        fh.write(
            "import sys, time\n"
            "with open(sys.argv[1], 'a', encoding='utf-8') as fh:\n"
            "    for _ in range(300):\n"
            "        fh.write('x\\n'); fh.flush(); time.sleep(0.05)\n"
        )
    parent = os.path.join(root, f"parent-{label}.py")
    with open(parent, "w", encoding="utf-8") as fh:
        fh.write(
            "import os, subprocess, sys, time\n"
            f"subprocess.Popen([sys.executable, {leaf!r}, {beat!r}])\n"
            "time.sleep(60)\n"
        )
    proc = subprocess.Popen([sys.executable, parent], stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, **spawn_kwargs())
    deadline = time.time() + 5.0
    while not os.path.exists(beat) and time.time() < deadline:
        time.sleep(0.05)
    if not os.path.exists(beat):
        kill_tree(proc)
        return False
    kill_tree(proc)
    first = os.path.getsize(beat)
    time.sleep(0.6)
    return os.path.getsize(beat) == first


def self_test() -> int:
    checks = []
    kw = spawn_kwargs()
    if os.name == "nt":
        checks.append(("nt uses CREATE_NEW_PROCESS_GROUP",
                       kw == {"creationflags": getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)}))
    else:
        checks.append(("posix uses start_new_session", kw == {"start_new_session": True}))

    done = subprocess.run([sys.executable, "-c", "pass"], stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL)
    proc = subprocess.Popen([sys.executable, "-c", "pass"])
    proc.wait()
    kill_tree(proc)
    checks.append(("kill_tree on exited child is a no-op", proc.returncode == done.returncode))
    kill_tree(None)
    checks.append(("kill_tree(None) does not raise", True))

    timed_out = False
    try:
        run([sys.executable, "-c", "import time; time.sleep(30)"], timeout=1)
    except subprocess.TimeoutExpired:
        timed_out = True
    checks.append(("run() raises TimeoutExpired like subprocess.run", timed_out))

    # 同进程组的子进程：按 pid 杀树不能把调用方自己带走（走到这一行本身就是断言）。
    sibling = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
    kill_tree_by_pid(sibling.pid)
    _reap(sibling)
    checks.append(("same-group child dies and the caller survives", sibling.poll() is not None))
    kill_tree_by_pid(0x7FFFFFFF)
    checks.append(("kill_tree_by_pid on a dead pid is a no-op", True))

    with tempfile.TemporaryDirectory() as root:
        checks.append(("grandchild is reaped with the tree", _heartbeat_case(root, "t")))

    failed = [name for name, ok in checks if not ok]
    print(f"proc_tree self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    for name in failed:
        print(f"  FAIL {name}")
    return 1 if failed else 0


if __name__ == "__main__":
    if "--self-test" in sys.argv[1:]:
        sys.exit(self_test())
    print(json.dumps({"tool": "proc_tree", "use": "import from tools/*.py; --self-test"}))
