"""capacity_lease 的本机容量探针与环境/状态目录解析。

只负责读 host 容量（CPU/内存/GPU/磁盘/IO）和解析租约状态目录，不持有租约状态。
"""

from __future__ import annotations

import math
import os
import shutil
import socket
import subprocess
import sys
import time
from datetime import datetime, timezone


MEMORY_RESERVE_MB = 1024


DEFAULT_IO_UNITS = 16


class CapacityError(RuntimeError):
    pass


def now_epoch():
    return int(time.time())


def iso_utc(epoch):
    return datetime.fromtimestamp(int(epoch), tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _env_int(name, default=None):
    raw = os.environ.get(name)
    if raw is None or raw == "":
        return default
    try:
        return int(raw)
    except ValueError:
        return default


def _env_float(name, default=None):
    raw = os.environ.get(name)
    if raw is None or raw == "":
        return default
    try:
        return float(raw)
    except ValueError:
        return default


def default_state_dir():
    if os.name == "nt":
        base = os.environ.get("LOCALAPPDATA") or os.path.join(os.path.expanduser("~"), "AppData", "Local")
        return os.path.join(base, "trit", "capacity")
    base = os.environ.get("XDG_STATE_HOME") or os.path.join(os.path.expanduser("~"), ".local", "state")
    return os.path.join(base, "trit", "capacity")


def resolve_state_dir(explicit=""):
    raw = explicit or os.environ.get("TRIT_CAPACITY_DIR") or default_state_dir()
    return os.path.abspath(os.path.expanduser(raw))


def _windows_memory_mb():
    import ctypes
    from ctypes import wintypes

    class MEMORYSTATUSEX(ctypes.Structure):
        _fields_ = [
            ("dwLength", wintypes.DWORD),
            ("dwMemoryLoad", wintypes.DWORD),
            ("ullTotalPhys", ctypes.c_ulonglong),
            ("ullAvailPhys", ctypes.c_ulonglong),
            ("ullTotalPageFile", ctypes.c_ulonglong),
            ("ullAvailPageFile", ctypes.c_ulonglong),
            ("ullTotalVirtual", ctypes.c_ulonglong),
            ("ullAvailVirtual", ctypes.c_ulonglong),
            ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
        ]

    status = MEMORYSTATUSEX()
    status.dwLength = ctypes.sizeof(status)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
        raise CapacityError("GlobalMemoryStatusEx failed")
    return status.ullTotalPhys // (1024 * 1024), status.ullAvailPhys // (1024 * 1024)


def _linux_memory_mb():
    total = available = None
    try:
        with open("/proc/meminfo", "r", encoding="ascii", errors="replace") as fh:
            for line in fh:
                if line.startswith("MemTotal:"):
                    total = int(line.split()[1]) // 1024
                elif line.startswith("MemAvailable:"):
                    available = int(line.split()[1]) // 1024
    except OSError as exc:
        raise CapacityError(f"cannot read /proc/meminfo: {exc}") from exc
    if total is None:
        raise CapacityError("/proc/meminfo has no MemTotal")
    return total, available if available is not None else total


def _mac_memory_mb():
    try:
        total = (os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE")) // (1024 * 1024)
    except (OSError, ValueError):
        total = 0
    available = None
    try:
        import psutil  # type: ignore
        available = int(psutil.virtual_memory().available) // (1024 * 1024)
        total = total or int(psutil.virtual_memory().total) // (1024 * 1024)
    except Exception:
        pass
    if total <= 0:
        raise CapacityError("cannot determine physical memory")
    return total, available if available is not None else max(1, int(total * 0.7))


def probe_memory_mb():
    if os.name == "nt":
        return _windows_memory_mb()
    if sys.platform == "linux":
        return _linux_memory_mb()
    if sys.platform == "darwin":
        return _mac_memory_mb()
    try:
        import psutil  # type: ignore
        vm = psutil.virtual_memory()
        return int(vm.total) // (1024 * 1024), int(vm.available) // (1024 * 1024)
    except Exception as exc:
        raise CapacityError(f"cannot probe memory: {exc}") from exc


def probe_gpu():
    """GPU 不是可移植探针：`nvidia-smi` 能列出几张就报几张，否则报 0/unknown。

    capacity 是准入估算，不是驱动层的硬隔离；请求 GPU > 0 时如果探针给 0，
    reserve 会 fail-closed 拒绝，而不是假设“应该有”。
    """
    override = _env_int("TRIT_CAPACITY_ASSUME_GPU")
    if override is not None:
        return max(0, int(override)), "override"
    exe = shutil.which("nvidia-smi")
    if not exe:
        return 0, "unavailable"
    try:
        result = subprocess.run(
            [exe, "--query-gpu=name", "--format=csv,noheader"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, encoding="utf-8", errors="replace", timeout=5,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 0, f"probe-failed:{type(exc).__name__}"
    if result.returncode != 0:
        return 0, f"probe-failed:exit={result.returncode}"
    names = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    return len(names), "nvidia-smi"


def probe_io_units():
    override = _env_int("TRIT_CAPACITY_ASSUME_IO")
    if override is not None:
        return max(0, int(override)), "override"
    return DEFAULT_IO_UNITS, "default-advisory"


def probe_load1(cores, load_override=None):
    """Load average used for CPU capacity.

    ``load_override`` exists for deterministic self-tests: a shared CI runner
    can have an arbitrary load1, and a capacity assertion that depends on it
    turns red for reasons unrelated to the code under test.  Production
    callers leave it unset and use the real probe/env override.
    """
    if load_override is not None:
        return max(0.0, float(load_override)), "override"
    override = _env_float("TRIT_CAPACITY_ASSUME_LOAD1")
    if override is not None:
        return max(0.0, override), "override"
    try:
        return max(0.0, float(os.getloadavg()[0])), "getloadavg"
    except (AttributeError, OSError):
        pass
    try:
        import psutil  # type: ignore
        load = float(psutil.getloadavg()[0])
        return max(0.0, load), "psutil"
    except Exception:
        return None, "unknown"


def probe(cpu_override=None, memory_override_mb=None, gpu_override=None,
          disk_override_mb=None, io_override=None, state_dir="", load_override=None):
    cores = max(1, int(os.cpu_count() or 1))
    assume_cpu = cpu_override if cpu_override is not None else _env_int("TRIT_CAPACITY_ASSUME_CPU")
    assume_mem = memory_override_mb if memory_override_mb is not None else _env_int(
        "TRIT_CAPACITY_ASSUME_MEM_MB")
    if assume_cpu is not None:
        cores = max(1, int(assume_cpu))
    total_mb, available_mb = probe_memory_mb()
    if assume_mem is not None:
        total_mb = max(1, int(assume_mem))
        available_mb = max(1, int(assume_mem))
    load1, load_source = probe_load1(cores, load_override)
    cpu_workers = max(0, cores - 1 - int(math.floor(load1 or 0.0))) if load1 is not None else max(0, cores - 1)
    memory_reserve = min(MEMORY_RESERVE_MB, max(256, available_mb // 8))
    memory_capacity = max(0, available_mb - memory_reserve)
    gpu_count, gpu_source = probe_gpu()
    if gpu_override is not None:
        gpu_count, gpu_source = max(0, int(gpu_override)), "override"
    io_units, io_source = probe_io_units()
    if io_override is not None:
        io_units, io_source = max(0, int(io_override)), "override"
    state = resolve_state_dir(state_dir)
    try:
        disk_path = state
        while disk_path and not os.path.exists(disk_path):
            parent = os.path.dirname(disk_path)
            if parent == disk_path:
                break
            disk_path = parent
        disk_free_mb = shutil.disk_usage(disk_path).free // (1024 * 1024)
    except OSError:
        disk_free_mb = 0
    if disk_override_mb is not None:
        disk_free_mb = max(0, int(disk_override_mb))
    return {
        "host": socket.gethostname(),
        "platform": sys.platform,
        "pid": os.getpid(),
        "probed_at": now_epoch(),
        "cpu": {
            "logical": cores,
            "load1": None if load1 is None else round(load1, 3),
            "load_source": load_source,
            "capacity_workers": cpu_workers,
            "reserved_for_os": 1,
        },
        "memory": {
            "total_mb": total_mb,
            "available_mb": available_mb,
            "reserve_mb": memory_reserve,
            "capacity_mb": memory_capacity,
        },
        "gpu": {"count": gpu_count, "source": gpu_source},
        "disk": {"free_mb": disk_free_mb},
        "io": {"capacity_units": io_units, "source": io_source},
        "capacity": {
            "cpu_workers": cpu_workers,
            "memory_mb": memory_capacity,
            "gpu": gpu_count,
            "disk_mb": disk_free_mb,
            "io_units": io_units,
        },
        "assumptions": [
            "cpu: one logical core reserved for the OS; subtract floor(load1) when loadavg exists",
            "memory: keep up to 1 GiB (or 1/8 available) for the OS/other work",
            "gpu: nvidia-smi count, 0 when the probe is unavailable; a positive request is refused then",
            "disk: free space of the lease state filesystem, not a scratch-volume reservation",
            "io: advisory slots, not a syscall/bandwidth measurement",
            "not a cgroup/Job Object; leases are advisory until the caller enforces them",
        ],
    }
