#!/usr/bin/env python3
"""sandbox-run: 把一条命令放进临时 workspace 里跑，并证明宿主有没有被写。

    python tools/sandbox_run.py -Root . -Copy docs/AGENT-TASK-STANDARD.md \
        -- python -c "print(open('docs/AGENT-TASK-STANDARD.md').read()[:40])"
    python tools/sandbox_run.py -Root . -Role docs -Model deepseek-chat \
        -CapsMemMb 512 -CapsSeconds 60 -- python tools/some_generator.py
    python tools/sandbox_run.py --self-test
    python tools/sandbox_run.py -Root . -Copy script.py -Isolation wsl \
        -WslDistro Ubuntu-24.04 -- python3 script.py
    python tools/sandbox_run.py -Root . -CapabilityPolicy .agent/cap.json \
        -CapabilityBin target/debug/trit-orch -- python tools/some_generator.py
    python tools/sandbox_run.py --self-test-wsl -WslDistro Ubuntu-24.04

它做什么（逐条，默认模式别当成"内核沙盒"）：
  1. 在宿主根**之外**建一个空 workdir（默认 %TEMP%\\trit-sandbox-*）；
  2. 只把 -Copy 明确列出的相对路径复制进去（拒绝绝对路径、`..`、符号链接、
     `.git/.agent/node_modules/target` 组件，以及超量/超大输入）；
  3. 用 policy.py 按 workdir 为根预分类命令；policy 拒绝就**不运行**；
  3b. 可选 `-CapabilityPolicy <json>`：把 Exec（命令 basename）、Write
      （profile 非 read-only 时）、Network（`-AllowNetwork` 时）折成动作，逐条
      问 `trit-orch capability`；任一不是 True 就不运行，回执记 decisions。
      未给策略时完全保持旧行为；二进制按 `-CapabilityBin` / `TRIT_ORCH_BIN` /
      PATH / 仓库 target 目录定位，缺失即拒绝（fail-closed）。
  4. 用 run_caps.py 套内核资源帽（内存/进程数/超时），stdin 接 DEVNULL，
     环境变量只留白名单（密钥类变量会摘掉，回执只记变量名不记值）；
  4b. 只有显式 `-Isolation wsl` 才走 WSL2+bwrap `--unshare-all`：空根只读 bind
      系统目录、只把 workdir 挂到 `/work`、net/pid/user/ipc/uts/cgroup 全切、
      `--cap-drop ALL`；Windows `.exe` 和 Windows 绝对路径参数直接拒绝，不回退；
  5. 运行前后各取一次宿主指纹（git 状态 + diff，或非 git 的 manifest）；
     64 MiB 总预算内宿主文件按内容哈希，超预算判 `host-unprovable`；
     宿主变了且没有 -AllowHostWrite，判 `host-mutated` 并 exit 3；
  6. 回执写命令、policy、caps、run、env、host 前后指纹、stdout/stderr 的哈希与尾部。

诚实边界：
  * **默认模式**是协作式 workspace 沙盒，不是内核隔离：命令仍能通过绝对路径/网络/
    子进程逃出 workdir；本工具的价值是"默认 cwd 在 workdir + policy 拒绝显式越界 +
    事后宿主指纹能证明有没有写坏"，不是防蓄意逃逸。
  * `-Isolation wsl` 是真正的内核命名空间隔离，但只接受 Linux 命令；它不是 Windows
    任意命令沙盒，也不提供 Windows 主机的文件系统/网络 namespace。
  * 宿主指纹能发现"改了又改回"以外的变化；构建缓存子树和超出 64 MiB 预算的文件仍
    可能被恢复 size/mtime 逃过，这一点不承诺。
  * 默认不联网（policy 的 network 轴）；WSL 模式直接 `--unshare-all`，`-AllowNetwork`
    与之不兼容并会被拒绝。
  * 子智能体要写仓库，必须显式 `-AllowHostWrite` 或把产物从 workdir 取回后由
    主智能体另行落盘；默认拒绝，避免"沙盒里跑完悄悄改了宿主"。
  * capability 门是**动作级**的，不替代 policy：一条 `python script.py` 内部实际
    写哪些路径、连哪些域名不可预知，所以策略若给 Write/Network 配了目标白名单，
    本工具会保守拒绝；只声明类别放行（`allow`）才可通过。
"""

from __future__ import annotations

import argparse
import importlib.util
import hashlib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import uuid

TOOLS = os.path.dirname(os.path.abspath(__file__))
PY = sys.executable
RUN_CAPS = os.path.join(TOOLS, "run_caps.py")
import capacity_lease as capacity  # noqa: E402  (same-directory tool, stdlib only)
import proc_tree  # noqa: E402  (same-directory tool; 超时杀进程树的唯一实现口)
POLICY = os.path.join(TOOLS, "policy.py")

MAX_INPUT_BYTES = 64 * 1024 * 1024
MAX_INPUT_FILES = 5000
MAX_OUTPUT_BYTES = 1024 * 1024
DENY_COPY_COMPONENTS = {".git", ".agent", "node_modules", "target", ".qoder"}
_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_sibling(name: str, filename: str):
    path = os.path.join(_SCRIPT_DIR, filename)
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_MANIFEST = _load_sibling("trit_sandbox_run_manifest", "sandbox_run_manifest.py")
for _name in (
    "sha256_bytes",
    "is_inside",
    "_is_linkish",
    "_content_digest",
    "_hashable_size",
    "_index_lock_present",
    "_index_lock_settled",
    "_index_semantic_digest",
    "_manifest_hash",
    "fingerprint",
    "MAX_HOST_FILES",
    "MANIFEST_SKIP_DIRS",
    "MANIFEST_VOLATILE",
    "MANIFEST_HASH_MAX_BYTES",
    "MANIFEST_HASH_TOTAL_BYTES",
):
    globals()[_name] = getattr(_MANIFEST, _name)

_WSL = _load_sibling("trit_sandbox_run_wsl", "sandbox_run_wsl.py")
for _name in (
    "WSL_BWRAP_BINDS",
    "_wsl_exe",
    "_wsl_prefix",
    "_wsl_run",
    "wsl_isolation_probe",
    "_wsl_path",
    "_normalize_wsl_command",
    "build_wsl_bwrap_command",
):
    globals()[_name] = getattr(_WSL, _name)

_SELFTEST = _load_sibling("trit_sandbox_run_selftest", "sandbox_run_selftest.py")


def self_test():
    rc = _SELFTEST.run_selftest(sys.modules[__name__])
    assert rc in (0, 1), f"sandbox_run self-test 返回异常码：{rc!r}"
    return rc


def wsl_self_test(distro=""):
    return _SELFTEST.wsl_self_test(sys.modules[__name__], distro)


SECRET_ENV_RX = re.compile(r"(api[_-]?key|token|secret|password|credential|auth|private)", re.I)
KEEP_ENV = {
    "PATH", "SYSTEMROOT", "WINDIR", "TEMP", "TMP", "USERPROFILE", "HOMEDRIVE",
    "HOMEPATH", "COMSPEC", "PATHEXT", "LANG", "LC_ALL", "TERM", "PWD",
}


def scrub_env(environ):
    env = {}
    for key, value in environ.items():
        if key.upper() in KEEP_ENV:
            env[key] = value
    env["TRIT_SANDBOX"] = "1"
    env["PYTHONIOENCODING"] = "utf-8"
    removed = sorted(k for k in environ if SECRET_ENV_RX.search(k))
    return env, removed


def copy_inputs(root, work, specs, max_bytes=MAX_INPUT_BYTES, max_files=MAX_INPUT_FILES):
    total = [0]
    files = [0]

    def add_file(src, rel):
        if _is_linkish(src):
            raise ValueError(f"symlink/junction input refused: {rel}")
        try:
            st = os.stat(src, follow_symlinks=False)
        except OSError as exc:
            raise ValueError(f"cannot stat input: {rel}: {exc}")
        # A relative hardlink inside root can still point at an outside inode;
        # realpath cannot distinguish it. Refuse multiple-link files rather than
        # claiming the copy is root-contained.
        if st.st_nlink > 1:
            raise ValueError(f"hardlink input refused: {rel}")
        size = st.st_size
        total[0] += size
        files[0] += 1
        if total[0] > max_bytes:
            raise ValueError(f"input exceeds {max_bytes} bytes")
        if files[0] > max_files:
            raise ValueError(f"input exceeds {max_files} files")
        dst = os.path.join(work, rel)
        if not is_inside(dst, work):
            raise ValueError(f"destination escapes workdir: {rel}")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst)

    for spec in specs:
        rel = os.path.normpath(spec)
        if os.path.isabs(rel) or rel in ("", ".", "..") or rel.startswith(".." + os.sep):
            raise ValueError(f"copy path must be a relative path inside root: {spec!r}")
        parts = [p for p in re.split(r"[\\/]+", rel) if p]
        if any(p.rstrip(" .").lower() in DENY_COPY_COMPONENTS for p in parts):
            raise ValueError(f"copy path contains a denied component: {spec!r}")
        src = os.path.join(root, rel)
        if not os.path.exists(src):
            raise ValueError(f"copy path does not exist: {spec!r}")
        real = os.path.realpath(src)
        if not is_inside(real, root):
            raise ValueError(f"copy path resolves outside root: {spec!r}")
        if _is_linkish(src):
            raise ValueError(f"symlink/junction input refused: {spec!r}")
        if os.path.isfile(src):
            add_file(src, rel)
            continue
        for dirpath, dirnames, filenames in os.walk(src):
            for name in list(dirnames):
                child = os.path.join(dirpath, name)
                if _is_linkish(child):
                    child_rel = os.path.relpath(child, root)
                    raise ValueError(f"symlink/junction directory refused: {child_rel}")
            dirnames[:] = sorted(d for d in dirnames if d not in DENY_COPY_COMPONENTS)
            for name in sorted(filenames):
                child = os.path.join(dirpath, name)
                child_rel = os.path.relpath(child, root)
                add_file(child, child_rel)
    return {"files": files[0], "bytes": total[0]}


def _capability_binary(root, explicit):
    if explicit:
        return explicit
    env = os.environ.get("TRIT_ORCH_BIN", "")
    if env:
        return env
    found = shutil.which("trit-orch")
    if found:
        return found
    roots = [root, os.environ.get("CARGO_TARGET_DIR", "")]
    for target_root in [r for r in roots if r]:
        for rel in ("target/debug/trit-orch", "target/release/trit-orch",
                    "debug/trit-orch", "release/trit-orch"):
            base = os.path.join(target_root, rel)
            for cand in (base, base + ".exe"):
                if os.path.isfile(cand):
                    return cand
    return ""


def _invoke_capability(binary, payload):
    try:
        proc = subprocess.run([binary, "capability"], input=json.dumps(payload),
                              capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=30)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return {"ok": False, "error": f"capability call failed: {exc}"}
    try:
        doc = json.loads((proc.stdout or "").strip())
    except ValueError:
        return {"ok": False, "error": f"capability returned non-JSON (exit {proc.returncode})"}
    if proc.returncode != 0 or not doc.get("ok"):
        return {"ok": False, "error": doc.get("error") or f"capability exit {proc.returncode}"}
    return doc


def capability_decide(policy_path, actions, root="", binary="", runner=None):
    """按给定动作列表查 `trit-orch capability`；未给策略时返回 None。"""
    if not policy_path:
        return None
    path = os.path.abspath(policy_path)
    try:
        with open(path, "r", encoding="utf-8-sig") as fh:
            policy = json.load(fh)
        with open(path, "rb") as fh:
            raw = fh.read()
    except (OSError, ValueError) as exc:
        return {"ok": False, "stage": "config", "error": f"policy unreadable: {exc}"}
    if not isinstance(policy, dict):
        return {"ok": False, "stage": "config", "error": "policy must be a JSON object"}
    if not isinstance(actions, list) or not actions:
        return {"ok": False, "stage": "config", "error": "actions must be a non-empty list"}
    exe = binary or _capability_binary(root, "")
    if not exe and runner is None:
        return {"ok": False, "stage": "config", "error": "capability binary not found"}
    invoke = runner or _invoke_capability
    decisions = []
    for action in actions:
        decision = invoke(exe, {"policy": policy, "action": action})
        decisions.append({"action": action, "decision": decision})
        if not decision.get("ok") or not decision.get("allow"):
            return {"ok": False, "stage": "decision", "policy_sha256":
                    sha256_bytes(raw), "actions": decisions}
    return {"ok": True, "policy_sha256": sha256_bytes(raw), "actions": decisions}


def capability_check(root, command, profile, allow_network, policy_path,
                     untrusted_origin=False, binary="", runner=None):
    """把 sandbox 动作折成 capability 判定；未给策略时返回 None（旧行为）。

    `runner` 是测试缝：默认起 `trit-orch capability` 子进程；测试可注入纯函数。
    策略声明了 Write/Network 目标白名单时会拒绝本调用，因为一条命令内部实际
    写哪些路径/连哪些域名不可预知；这是有意保守。
    """
    if not policy_path:
        return None
    untrusted = bool(untrusted_origin)
    actions = [{"class": "exec", "target": os.path.basename(command[0]),
                "from_untrusted_data": untrusted}]
    if profile != "read-only":
        actions.append({"class": "write", "target": None,
                        "from_untrusted_data": untrusted})
    if allow_network:
        actions.append({"class": "network", "target": None,
                        "from_untrusted_data": untrusted})
    return capability_decide(policy_path, actions, root, binary, runner)


def policy_check(work, command, profile, allow_network):
    cmdstr = shlex.join(command) if os.name != "nt" else subprocess.list2cmdline(command)
    argv = [PY, POLICY, "-Profile", profile, "-Root", work, "-Command", cmdstr]
    if allow_network:
        argv.append("-AllowNetwork")
    proc = subprocess.run(argv, capture_output=True, text=True, encoding="utf-8",
                          errors="replace")
    lines = (proc.stdout + proc.stderr).splitlines()
    return {"exit": proc.returncode, "lines": lines[-12:], "command": cmdstr}


def run_capped(work, command, env, mem_mb, procs, seconds, max_output,
               lease_id="", capacity_dir=""):
    fd_out, out_path = tempfile.mkstemp(prefix="sandbox-out-", suffix=".log")
    fd_err, err_path = tempfile.mkstemp(prefix="sandbox-err-", suffix=".log")
    os.close(fd_out)
    os.close(fd_err)
    argv = [PY, RUN_CAPS, "--mem-mb", str(mem_mb), "--procs", str(procs),
            "--seconds", str(seconds)]
    if lease_id:
        argv += ["--lease", lease_id, "--capacity-dir", capacity_dir or ""]
    argv += ["--", *command]
    t0 = time.time()
    code = None
    timed_out = False
    try:
        with open(out_path, "wb") as fout, open(err_path, "wb") as ferr:
            proc = proc_tree.run(argv, cwd=work, env=env, stdin=subprocess.DEVNULL,
                                 stdout=fout, stderr=ferr, timeout=seconds + 5)
            code = proc.returncode
    except subprocess.TimeoutExpired:
        timed_out = True
        code = 124
    finally:
        pass
    seconds_used = round(time.time() - t0, 3)
    # run_caps reports its own kernel-watchdog timeout as 124; the outer subprocess
    # timeout is only a belt-and-braces fallback. Both count as timed_out.
    timed_out = bool(timed_out or code == 124)

    def hash_file(path):
        h = hashlib.sha256()
        with open(path, "rb") as fh:
            for chunk in iter(lambda: fh.read(1024 * 1024), b""):
                h.update(chunk)
        return h.hexdigest()

    def read_capped(path):
        size = os.path.getsize(path) if os.path.exists(path) else 0
        with open(path, "rb") as fh:
            data = fh.read(max_output)
        return data.decode("utf-8", "replace"), size > max_output, size, hash_file(path)

    stdout, out_trunc, out_size, out_sha = read_capped(out_path)
    stderr, err_trunc, err_size, err_sha = read_capped(err_path)
    for path in (out_path, err_path):
        try:
            os.unlink(path)
        except OSError:
            pass
    return {"exit": code, "timed_out": timed_out, "seconds": seconds_used,
            "stdout": stdout, "stderr": stderr, "stdout_truncated": out_trunc,
            "stderr_truncated": err_trunc, "stdout_bytes": out_size,
            "stderr_bytes": err_size, "stdout_sha256": out_sha,
            "stderr_sha256": err_sha}


def run_sandbox(root, work, command, copies=(), profile="workspace-write",
                allow_network=False, allow_host_write=False, mem_mb=2048,
                procs=64, seconds=1800, max_output=MAX_OUTPUT_BYTES, keep=False,
                role="", model="", max_input_bytes=MAX_INPUT_BYTES,
                max_input_files=MAX_INPUT_FILES, isolation="none", wsl_distro="",
                capacity_lease="", capacity_dir="", capability_policy="",
                capability_bin="", untrusted_origin=False, capability_runner=None):
    root = os.path.abspath(root)
    work = os.path.abspath(work)
    receipt = {"tool": "sandbox-run", "role": role, "model": model,
               "root": os.path.basename(root), "work": work,
               "command_sha256": sha256_bytes(" ".join(command).encode("utf-8")),
               "profile": profile, "ok": False, "exit": 2, "verdict": "bad-invocation",
               "copies": [], "policy": None, "capability": None, "run": None,
               "env_removed": [],
               "capacity": {"mode": "none"},
               "host": {"before": None, "after": None, "kind": "", "mutated": None},
               "isolation": {"mode": "none", "kernel": False}}
    if profile not in ("read-only", "workspace-write", "full"):
        receipt["error"] = "profile must be read-only, workspace-write or full"
        return receipt
    if isolation not in ("none", "wsl"):
        receipt["error"] = "isolation must be none or wsl"
        return receipt
    if isolation == "wsl":
        if os.name != "nt":
            receipt["error"] = "WSL isolation is only available on Windows"
            return receipt
        if allow_network:
            receipt["error"] = "WSL isolation is network-isolated; --allow-network is incompatible"
            return receipt
        ok, detail = wsl_isolation_probe(wsl_distro)
        if not ok:
            receipt["error"] = detail
            return receipt
    if not os.path.isdir(root):
        receipt["error"] = "root is not a directory"
        return receipt
    if is_inside(work, root):
        receipt["error"] = "workdir must be outside root"
        return receipt
    work_real = os.path.realpath(work)
    if os.path.normcase(work_real) != os.path.normcase(work):
        receipt["error"] = "workdir resolves through a link/junction; choose a plain directory"
        return receipt
    if not command:
        receipt["error"] = "empty command"
        return receipt
    lease = None
    if capacity_lease:
        try:
            loaded = capacity.load_lease(capacity_lease, capacity_dir)
        except capacity.CapacityError as exc:
            receipt["error"] = f"capacity lease {capacity_lease} not found ({exc})"
            receipt["capacity"] = {"mode": "lease-not-found", "lease_id": capacity_lease}
            return receipt
        except Exception as exc:
            receipt["error"] = f"capacity lease lookup failed: {type(exc).__name__}: {exc}"
            receipt["capacity"] = {"mode": "lease-error", "lease_id": capacity_lease}
            return receipt
        if not loaded.get("ok"):
            receipt["error"] = f"capacity lease {capacity_lease} not found"
            receipt["capacity"] = {"mode": "lease-not-found", "lease_id": capacity_lease}
            return receipt
        lease = loaded["lease"]
        deadline = int(lease.get("deadline_at") or lease["expires_at"])
        if capacity.now_epoch() >= float(lease["expires_at"]):
            receipt["error"] = f"capacity lease {capacity_lease} already expired"
            receipt["capacity"] = {"mode": "lease-expired", "lease_id": capacity_lease,
                                   "expires_at": lease["expires_at"]}
            return receipt
        if capacity.now_epoch() >= deadline:
            receipt["error"] = f"capacity lease {capacity_lease} reached its hard deadline"
            receipt["capacity"] = {"mode": "lease-deadline", "lease_id": capacity_lease,
                                   "deadline_at": deadline}
            return receipt
        lease_mem = int(lease.get("resources", {}).get("memory_mb", 0))
        if mem_mb > lease_mem:
            receipt["error"] = (f"requested memory {mem_mb} MB exceeds lease "
                                f"budget {lease_mem} MB")
            receipt["capacity"] = {"mode": "lease-memory-exceeded",
                                   "lease_id": capacity_lease,
                                   "lease_memory_mb": lease_mem}
            return receipt
        receipt["capacity"] = {"mode": "lease", "lease": lease,
                               "contract": capacity.contract(lease)}
    if os.path.exists(work):
        if not os.path.isdir(work):
            receipt["error"] = "workdir exists and is not a directory"
            return receipt
        if os.listdir(work):
            receipt["error"] = "workdir must be empty or absent"
            return receipt
    before, kind = fingerprint(root)
    lock_before = _index_lock_present(root)
    if not before:
        receipt["error"] = f"host state unprovable: {kind}"
        receipt["verdict"] = "host-unprovable"
        return receipt
    receipt["host"].update({"before": before, "kind": kind})
    try:
        os.makedirs(work, exist_ok=True)
        copied = copy_inputs(root, work, copies, max_input_bytes, max_input_files)
        receipt["copies"] = [{"path": c} for c in copies]
        receipt["copy"] = copied
    except (OSError, ValueError) as exc:
        receipt["error"] = str(exc)
        return receipt
    run_command = command
    if isolation == "wsl":
        try:
            run_command, wsl_work = build_wsl_bwrap_command(work, command, wsl_distro)
        except (OSError, ValueError, subprocess.TimeoutExpired) as exc:
            receipt["error"] = str(exc)
            if not keep:
                shutil.rmtree(work, ignore_errors=True)
            return receipt
        receipt["isolation"] = {"mode": "wsl-bwrap", "kernel": True,
                                "distro": wsl_distro or "default",
                                "wsl_work": wsl_work,
                                "network": "unshared",
                                "filesystem": "bwrap-empty-root"}
    capability = capability_check(root, command, profile, allow_network,
                                  capability_policy, untrusted_origin, capability_bin,
                                  capability_runner)
    receipt["capability"] = capability
    if capability is not None and not capability.get("ok"):
        receipt.update({"verdict": "capability-denied", "exit": 1})
        if not keep:
            shutil.rmtree(work, ignore_errors=True)
        return receipt
    policy = policy_check(work, command, profile, allow_network)
    receipt["policy"] = policy
    if policy["exit"] != 0:
        receipt.update({"verdict": "policy-denied", "exit": 1})
        if not keep:
            shutil.rmtree(work, ignore_errors=True)
        return receipt
    env, removed = scrub_env(os.environ)
    receipt["env_removed"] = removed
    heartbeat = None
    if lease is not None:
        lease_ttl = max(30, int(lease["expires_at"] - lease["created_at"]))
        heartbeat = capacity.LeaseHeartbeat(lease["id"], lease_ttl,
                                            capacity_dir).start()
    try:
        run = run_capped(work, run_command, env, mem_mb, procs, seconds, max_output,
                         lease_id=(lease["id"] if lease else ""),
                         capacity_dir=capacity_dir)
    finally:
        if heartbeat is not None:
            receipt["capacity"]["heartbeat"] = heartbeat.stop()
    receipt["run"] = {k: run[k] for k in ("exit", "timed_out", "seconds", "stdout_truncated",
                                           "stderr_truncated", "stdout_bytes", "stderr_bytes",
                                           "stdout_sha256", "stderr_sha256")}
    receipt["run"]["stdout_tail"] = run["stdout"][-800:]
    receipt["run"]["stderr_tail"] = run["stderr"][-800:]
    after, kind2 = fingerprint(root)
    lock_after = _index_lock_present(root)
    lock_new = bool(lock_after and not lock_before)
    lock_stable = _index_lock_settled(root) if lock_new else False
    receipt["host"].update({"after": after, "kind": kind2,
                            "index_lock_before": lock_before,
                            "index_lock_after": lock_after,
                            "index_lock_new": lock_new,
                            "index_lock_stable": lock_stable})
    if not after:
        receipt["host"]["mutated"] = None
        receipt.update({"verdict": "host-unprovable", "exit": 3})
        return receipt
    mutated = before != after or lock_stable
    receipt["host"]["mutated"] = mutated
    if mutated and not allow_host_write:
        receipt.update({"verdict": "host-mutated", "exit": 3})
        return receipt
    if run["exit"] != 0:
        receipt.update({"verdict": "run-timeout" if run["timed_out"] else "run-failed",
                        "exit": int(run["exit"] or 2)})
        return receipt
    hb = receipt["capacity"].get("heartbeat")
    if hb and hb.get("status") != "ok":
        receipt.update({"verdict": "capacity-heartbeat-failed", "exit": 1})
        return receipt
    receipt.update({"ok": True, "verdict": "ok", "exit": 0})
    if not keep:
        shutil.rmtree(work, ignore_errors=True)
        receipt["cleaned"] = True
    return receipt


def parse_args(argv):
    out = {"root": "", "work": "", "copies": [], "profile": "workspace-write",
           "allow_network": False, "allow_host_write": False, "mem_mb": 2048,
           "procs": 64, "seconds": 1800, "max_output": MAX_OUTPUT_BYTES,
           "keep": False, "receipt": "", "role": "", "model": "", "command": [],
           "self_test": False, "self_test_wsl": False,
           "isolation": "none", "wsl_distro": "",
           "capacity_lease": "", "capacity_dir": "",
           "capability_policy": "", "capability_bin": "", "untrusted_origin": False}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--":
            out["command"] = argv[i + 1:]
            break
        if a in ("--self-test", "-SelfTest"):
            out["self_test"] = True
            i += 1
            continue
        if a in ("--self-test-wsl", "-WslSelfTest", "--wsl-self-test"):
            out["self_test_wsl"] = True
            i += 1
            continue
        name = a.lstrip("-").lower().replace("_", "").replace("-", "")
        if name in ("root", "work", "profile", "receipt", "role", "model", "copy",
                    "copies", "isolation", "wsldistro", "capacitylease", "capacitydir",
                    "capabilitypolicy", "capabilitybin"):
            val = argv[i + 1] if i + 1 < len(argv) else ""
            if name in ("copy", "copies"):
                out["copies"].append(val)
            else:
                key = {"wsldistro": "wsl_distro", "capacitylease": "capacity_lease",
                       "capacitydir": "capacity_dir",
                       "capabilitypolicy": "capability_policy",
                       "capabilitybin": "capability_bin"}.get(name, name)
                out[key] = val
            i += 2
            continue
        if name in ("allownetwork", "allowhostwrite", "keep", "untrustedorigin"):
            out["allow_network" if name == "allownetwork" else
                "allow_host_write" if name == "allowhostwrite" else
                "untrusted_origin" if name == "untrustedorigin" else "keep"] = True
            i += 1
            continue
        if name in ("capsmemmb", "capsprocs", "capsseconds", "maxoutputbytes"):
            val = argv[i + 1] if i + 1 < len(argv) else ""
            try:
                out["mem_mb" if name == "capsmemmb" else
                    "procs" if name == "capsprocs" else
                    "seconds" if name == "capsseconds" else "max_output"] = int(val)
            except ValueError:
                out["error"] = f"{a} needs an integer"
                return out
            i += 2
            continue
        out["error"] = f"unknown argument: {a}"
        return out
    return out


def write_receipt(path, doc):
    if not path:
        return
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(doc, fh, ensure_ascii=True, indent=2)
        fh.write("\n")


def main(argv):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    args = parse_args(argv)
    if args["self_test"]:
        return self_test()
    if args["self_test_wsl"]:
        return wsl_self_test(args["wsl_distro"])
    if args.get("error"):
        print("sandbox-run: " + args["error"], file=sys.stderr)
        return 2
    root = args["root"] or os.getcwd()
    work = args["work"]
    if not work:
        work = os.path.join(tempfile.gettempdir(), "trit-sandbox-" + uuid.uuid4().hex[:10])
    rec = run_sandbox(root, work, args["command"], copies=args["copies"],
                      profile=args["profile"], allow_network=args["allow_network"],
                      allow_host_write=args["allow_host_write"], mem_mb=args["mem_mb"],
                      procs=args["procs"], seconds=args["seconds"],
                      max_output=args["max_output"], keep=args["keep"],
                      role=args["role"], model=args["model"],
                      isolation=args["isolation"], wsl_distro=args["wsl_distro"],
                      capacity_lease=args["capacity_lease"],
                      capacity_dir=args["capacity_dir"],
                      capability_policy=args["capability_policy"],
                      capability_bin=args["capability_bin"],
                      untrusted_origin=args["untrusted_origin"])
    if args["receipt"]:
        write_receipt(args["receipt"], rec)
    if rec.get("run"):
        if rec["run"].get("stdout_tail"):
            print(rec["run"]["stdout_tail"])
        if rec["run"].get("stderr_tail"):
            print(rec["run"]["stderr_tail"], file=sys.stderr)
    if not rec["ok"]:
        print(f"sandbox-run: {rec['verdict']}: {rec.get('error', '')}", file=sys.stderr)
    return int(rec["exit"])


def _unused_guard():
    # keep threading imported for callers that monkeypatch; self-test uses it.
    return threading


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
