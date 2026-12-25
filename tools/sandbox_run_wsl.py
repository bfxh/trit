"""sandbox_run 的 WSL/bwrap 辅助：WSL 路径、命令规范化与隔离探针。"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys

_TOOLS = os.path.dirname(os.path.abspath(__file__))
if _TOOLS not in sys.path:
    sys.path.append(_TOOLS)
import proc_tree  # noqa: E402


WSL_BWRAP_BINDS = ("/usr", "/bin", "/lib", "/lib64", "/sbin", "/etc", "/usr/local")


def _wsl_exe():
    if os.name != "nt":
        return None
    return shutil.which("wsl.exe") or shutil.which("wsl")


def _wsl_prefix(distro=""):
    exe = _wsl_exe()
    if not exe:
        raise ValueError("WSL isolation requested but wsl.exe was not found")
    return [exe] + (["-d", distro] if distro else [])


def _wsl_run(distro, args, timeout=20):
    argv = [*_wsl_prefix(distro), "--", *args]
    proc = proc_tree.run(argv, capture_output=True, text=True, encoding="utf-8",
                         errors="replace", stdin=subprocess.DEVNULL, timeout=timeout)
    return proc.returncode, (proc.stdout or ""), (proc.stderr or "")


def wsl_isolation_probe(distro=""):
    """(ok, detail). Checks both WSL and bubblewrap; never silently falls back."""
    try:
        rc, out, err = _wsl_run(distro, ["bwrap", "--version"], timeout=15)
    except (OSError, subprocess.TimeoutExpired, ValueError) as exc:
        return False, f"WSL/bwrap unavailable: {exc}"
    text = (out + err).strip().splitlines()
    if rc != 0:
        return False, "WSL/bwrap unavailable: " + (text[0] if text else f"exit {rc}")
    return True, (text[0] if text else "bwrap available")


def _wsl_path(path, distro=""):
    # wslpath on this host needs forward slashes; backslashes are eaten by the
    # WSL argv bridge before wslpath sees them.
    win = os.path.abspath(path).replace("\\", "/")
    rc, out, err = _wsl_run(distro, ["wslpath", "-a", "-u", win], timeout=15)
    linux = (out or "").strip()
    if rc != 0 or not linux.startswith("/"):
        raise ValueError("cannot translate workdir to a WSL path: " +
                         ((err or out).strip() or f"exit {rc}"))
    return linux


def _normalize_wsl_command(command):
    if not command:
        raise ValueError("empty command")
    first = command[0]
    if first.lower().endswith(".exe"):
        raise ValueError("WSL isolation needs POSIX commands, not Windows .exe: " + first)
    if re.match(r"^[A-Za-z]:[\\/]", first):
        raise ValueError("WSL isolation cannot execute a Windows absolute-path executable: " + first)
    for arg in command[1:]:
        if re.match(r"^[A-Za-z]:[\\/]", arg):
            raise ValueError("WSL isolation rejects Windows absolute-path argument: " + arg)
    out = list(command)
    if out[0] == "python":
        out[0] = "python3"
    return out


def build_wsl_bwrap_command(work, command, distro=""):
    ok, detail = wsl_isolation_probe(distro)
    if not ok:
        raise ValueError(detail)
    wsl_work = _wsl_path(work, distro)
    argv = [*_wsl_prefix(distro), "--", "bwrap",
            "--unshare-all", "--die-with-parent", "--new-session",
            "--hostname", "trit-sandbox", "--cap-drop", "ALL"]
    for src in WSL_BWRAP_BINDS:
        argv += ["--ro-bind-try", src, src]
    argv += ["--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp",
             "--bind", wsl_work, "/work", "--chdir", "/work",
             "--clearenv",
             "--setenv", "PATH", "/usr/local/bin:/usr/bin:/bin",
             "--setenv", "HOME", "/work",
             "--setenv", "TMPDIR", "/tmp",
             "--setenv", "LANG", "C.UTF-8",
             "--setenv", "PYTHONIOENCODING", "utf-8",
             "--", *_normalize_wsl_command(command)]
    return argv, wsl_work
