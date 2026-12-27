#!/usr/bin/env python3
"""self_update 编译与 Lean 门面：隔离目标目录、载荷编译门、Lean 对齐门。"""

from __future__ import annotations

import os
import pathlib
import shlex
import shutil
import signal
import subprocess
import sys

from self_update_policy import (_decode, _gate_env, ancestor_cargo_configs,
                              BUILD_TIMEOUT_SECS, isolate_cargo_config)

BUILD_LEVELS = ("check", "clippy", "nextest")


def _tree_flags() -> dict:
    """让子进程自成一组/会话：超时时才能连它的整棵进程树一起收掉。"""
    if os.name == "nt":
        return {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP}
    return {"start_new_session": True}


def kill_tree(proc: subprocess.Popen) -> None:
    """超时后收掉整棵进程树：`Popen.kill()` 只杀直接子进程，cargo 拉起的 rustc 会留在原地烧核。"""
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass
    proc.kill()


def build_target_dir(payload: pathlib.Path) -> tuple[pathlib.Path, bool]:
    """编译门的 target 目录：默认落在副本自己的暂存目录里，用完随副本一起删。

    为什么不用环境里的 `CARGO_TARGET_DIR`：这台机器上它是共享的（`E:\\cargo-target\\…`），
    同一台机器两个会话各跑一轮就会抢同一把 target 锁 —— cargo 只等不编，编译门静默挂到超时
    （变异门那边 2026-11-05 实测踩过）。要图快可以 `TRIT_BUILD_TARGET_DIR` 指一个共享目录，
    代价是可能等锁、也可能把载荷的产物写进你自己的 target。
    """
    shared = os.environ.get("TRIT_BUILD_TARGET_DIR", "").strip()
    if shared:
        return pathlib.Path(shared), True
    return payload.parent / "target", False


BUILD_LEVELS = ("check", "clippy", "nextest")


def build_cmd(level: str, has_lock: bool, offline: bool) -> list[str]:
    """编译门按档拼命令：`check`（默认）/ `clippy`（带 `-D warnings`）/ `nextest`（真跑测试）。

    档位越往后执行面越大：`nextest` 会**跑载荷的测试代码**（不只是编译），所以它只在
    `--payload-build nextest` 显式点名时才用。档位起不来（没装 cargo-nextest 之类）算红。
    """
    if level == "clippy":
        cmd = ["cargo", "clippy", "--workspace", "--all-targets"]
    elif level == "nextest":
        cmd = ["cargo", "nextest", "run", "--workspace"]
    else:
        cmd = ["cargo", "check", "--workspace", "--all-targets"]
    if has_lock:
        cmd.append("--locked")
    if offline:
        cmd.append("--offline")
    if level == "clippy":
        cmd += ["--", "-D", "warnings"]
    return cmd


def build_check(payload: pathlib.Path, lines: list[str], offline: bool,
                level: str = "check") -> tuple[int, str]:
    """载荷编译门（`--allow-payload-build` / `--payload-build <档>` 才跑）：隔离副本里编译。

    这一步会**执行载荷里的 build.rs**（以及它拉起的任何程序）—— 正是「判定者不取载荷」要避免的，
    所以默认关、必须显式放行。副本里的载荷 cargo 配置先摘掉（摘不动就不跑，按红处理）；
    `--locked` 只在载荷带 `Cargo.lock` 时加（没有锁硬加会直接报错）。
    """
    if isolate_cargo_config(payload, lines) is None:
        return 1, "载荷 cargo 配置摘不掉 ⇒ 编译门不跑（宁可没审）"
    if not (payload / "Cargo.toml").is_file():
        return 0, "没有 Cargo.toml ⇒ 这棵树不编译（跳过，不是红）"
    ambient = ancestor_cargo_configs(payload)
    if ambient:
        lines.append("编译门环境：副本祖先目录有 cargo 配置（本机环境，不是载荷；编译门读得到）："
                     + "；".join(ambient[:3]))
    target_dir, shared = build_target_dir(payload)
    lines.append(f"编译门 target：{target_dir}"
                 + ("（TRIT_BUILD_TARGET_DIR 指定 ⇒ 与别的会话共享，可能等锁）" if shared
                    else "（副本自己的暂存目录，不与本机别的构建抢锁）"))
    cmd = build_cmd(level, (payload / "Cargo.lock").is_file(), offline)
    lines.append(f"编译门档位：{level}（{' '.join(cmd)}）")
    env = {**os.environ, "CARGO_TARGET_DIR": str(target_dir)}
    try:
        proc = subprocess.Popen(cmd, cwd=payload, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, **_tree_flags())
    except OSError as exc:
        return 127, f"编译门起不来（{exc}）⇒ 没跑过不等于绿"
    try:
        out_bytes, _ = proc.communicate(timeout=BUILD_TIMEOUT_SECS)
    except subprocess.TimeoutExpired:
        kill_tree(proc)
        proc.communicate()
        return 1, (f"编译门超时（>{BUILD_TIMEOUT_SECS:.0f} 秒）⇒ 没结论，按红处理"
                   "（进程树已一起收掉）")
    out = _decode(out_bytes)
    if proc.returncode == 0:
        return 0, f"{' '.join(cmd)} 全绿"
    errors = [line.strip() for line in out.splitlines() if line.strip().startswith("error")]
    tail = "；".join(errors[:3]) if errors else (out.splitlines()[-1][:160] if out else "")
    return proc.returncode, f"载荷编译红（{' '.join(cmd[:2])}）：{tail}"


LEAN_TIMEOUT_SECS = float(os.environ.get("TRIT_LEAN_TIMEOUT_SECS", "1800"))


def lean_scope_decision(root: pathlib.Path, state: dict) -> tuple[bool, bool, list[str]]:
    """判载荷（old..new）是否触碰证明域 / 未证明面；读不到清单/模块 ⇒ 按触碰处理。

    清单与解释器都取**判定者树**的：`scripts/lean_scope.py` + `.github/lean-scope.txt`，
    和 CI 的 lean job 是同一份。这条只是作用域判定，不执行载荷代码。

    返回 `(relevant, align, notes)`：`relevant` 是证明域，`align` 是未证明面
    （不跑证明，但落地后要跑 WSP 向量对齐）。读不到解释器 ⇒ 两个都按 true。
    """
    path = root / "scripts" / "lean_scope.py"
    if not path.is_file():
        return True, True, ["<scripts/lean_scope.py 读不到 ⇒ 按触碰证明域处理（读不到不等于没有）>"]
    saved_bytecode = sys.dont_write_bytecode
    sys.dont_write_bytecode = True  # 只读判定：落 __pycache__ 会把树弄脏（--check 承诺零写，落地后也要求工作区干净）
    try:
        import importlib.util

        spec = importlib.util.spec_from_file_location("_trit_lean_scope", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)  # type: ignore[union-attr]
        verdict = module.decide(root, state.get("old", ""), state.get("new", "HEAD"))
    except Exception as exc:  # noqa: BLE001 —— 判不了就按最坏处理
        return True, True, [f"<lean_scope 判作用域失败（{type(exc).__name__}: {exc}）⇒ 按触碰处理>"]
    finally:
        sys.dont_write_bytecode = saved_bytecode
    note = f"Lean 作用域：{verdict.get('reason', '')}"
    hits = list(verdict.get("hits") or [])
    if hits:
        note += "（" + ", ".join(hits[:3]) + ("…" if len(hits) > 3 else "") + "）"
    align_hits = list(verdict.get("pending_hits") or [])
    if align_hits and not hits:
        note += "；未证明面：" + ", ".join(align_hits[:3]) + ("…" if len(align_hits) > 3 else "")
    return bool(verdict.get("relevant")), bool(verdict.get("align")), [note]


def lake_command() -> list[str]:
    """lake 命令：`TRIT_LAKE_BIN`（允许带参数，如 `python stub.py`）> PATH > elan 默认目录。"""
    override = os.environ.get("TRIT_LAKE_BIN", "").strip()
    if override:
        return shlex.split(override)
    found = shutil.which("lake")
    if found:
        return [found]
    home = pathlib.Path.home()
    for cand in (home / ".elan" / "bin" / "lake.exe", home / ".elan" / "bin" / "lake"):
        if cand.is_file():
            return [str(cand)]
    return []


def run_timed(cmd: list[str], cwd: pathlib.Path, timeout: float,
              env: dict | None = None) -> tuple[int, str, bool]:
    """跑子进程并按墙钟收尸；返回 (rc, 输出, 是否超时)。超时是「没结论」，由调用方按红处理。"""
    try:
        proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, **_tree_flags())
    except OSError as exc:
        return 127, f"起不来（{exc}）", False
    try:
        out_bytes, _ = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        kill_tree(proc)
        proc.communicate()
        return 1, f"超时（>{timeout:.0f} 秒，进程树已收掉）", True
    return proc.returncode, _decode(out_bytes), False


def lean_gate(root: pathlib.Path, lines: list[str]) -> list[str]:
    """落地后的 Lean 门：`lake build` + 存在的对齐脚本；红项交给调用方回滚。

    放在落地后而不是审副本里，是因为两个对齐器都要 `cargo run` 载荷代码 —— 落地前跑就违反
    「判定者不取载荷」。落地后这棵树已经是你的，跑的是本地验证。
    没有 `lake` ⇒ 红：没跑过不等于绿；要跳过必须显式 `--no-lean`（记进更新台账）。
    """
    red: list[str] = []
    if not (root / "lean" / "lakefile.lean").is_file():
        lines.append("Lean 门：这棵树没有 lean/lakefile.lean ⇒ 跳过（跳过，不是绿）")
        return red
    lake = lake_command()
    if not lake:
        lines.append("FAIL Lean 门：找不到 lake（PATH 与 ~/.elan/bin 都没有）⇒ 没跑过不等于绿；"
                     "装 elan，或显式 --no-lean（会记进更新台账）")
        return ["Lean"]
    rc, out, timed_out = run_timed(lake + ["build"], root / "lean", LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 Lean lake build: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("Lean")
    for script in ("lean_axioms.py", "lean_align.py", "wsp_lean_align.py", "native_lean_align.py"):
        script_path = root / "scripts" / script
        if not script_path.is_file():
            continue
        rc, out, timed_out = run_timed([sys.executable, str(script_path)], root,
                                       LEAN_TIMEOUT_SECS, _gate_env())
        tail = out.strip().splitlines()[-1] if out.strip() else ""
        lines.append(f"门 Lean {script}: {'绿' if rc == 0 else '红'}（rc={rc}）"
                     + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
        if rc != 0:
            red.append(script)
    return red


def wsp_align_gate(root: pathlib.Path, lines: list[str]) -> list[str]:
    """未证明面被改后的窄门：WSP 向量对齐 + 只建 `TritFormal.WspVectors`。

    为什么窄：这些路径还没有证明，跑全量 `lake build` 与真值表对齐等于拿别的证明冒充
    「这里验过了」。但「Rust 语义改了、Lean 向量没跟上」正是 `.github/lean-pending.txt`
    承诺要盯的漂移，所以对齐必须跑；没有 lake / 没有对齐器都按红算（没跑过不等于绿）。
    """
    red: list[str] = []
    script = root / "scripts" / "wsp_lean_align.py"
    if not script.is_file():
        lines.append("WSP 对齐：树里没有 scripts/wsp_lean_align.py ⇒ 跳过（跳过，不是绿）")
        return red
    lake = lake_command()
    if not lake:
        lines.append("FAIL WSP 对齐：找不到 lake（PATH 与 ~/.elan/bin 都没有）⇒ 没跑过不等于绿")
        return ["WSP 对齐"]
    rc, out, timed_out = run_timed([sys.executable, str(script)], root,
                                   LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 WSP 向量对齐: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("WSP 向量对齐")
    rc, out, timed_out = run_timed(lake + ["build", "TritFormal.WspVectors"], root / "lean",
                                   LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 WspVectors 构建: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("WspVectors")
    return red
