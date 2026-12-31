"""depth_sweep 的机器级 GPU 租约：按稳定指纹串行、心跳续租、崩溃后过期抢占。"""

from __future__ import annotations

import json
import os
import pathlib
import tempfile
import threading
import time
from urllib.parse import quote

LEASE_DIR = pathlib.Path(tempfile.gettempdir()) / "trit-gpu-leases"

def _lease_id(gpu):
    return getattr(gpu, "lease_id", None)

def lease_path(gpu):
    key = _lease_id(gpu)
    if key is None:
        return LEASE_DIR / f"gpu{gpu}.json"
    return LEASE_DIR / f"gpu_{quote(str(key), safe='')}.json"

def lease_read(gpu):
    try:
        return json.loads(lease_path(gpu).read_text(encoding="utf-8"))
    except Exception:
        return None

def lease_held(gpu, now=None):
    """该卡当前是否被**未过期**的租约占着。"""
    now = time.time() if now is None else now
    d = lease_read(gpu)
    return bool(d) and float(d.get("expires", 0)) > now

def lease_write(gpu, data):
    LEASE_DIR.mkdir(parents=True, exist_ok=True)
    p = lease_path(gpu)
    tmp = p.with_name(f"{p.name}.{os.getpid()}.tmp")
    tmp.write_text(json.dumps(data), encoding="utf-8")
    tmp.replace(p)


def lease_try(gpu, owner, ttl=120.0):
    """尝试拿租约：不存在就原子创建；已过期就抢占（写临时再 replace，回读确认）。"""
    LEASE_DIR.mkdir(parents=True, exist_ok=True)
    now = time.time()
    data = {"gpu": int(gpu) if isinstance(gpu, int) else gpu,
            "owner": owner, "pid": os.getpid(), "expires": now + ttl}
    key = _lease_id(gpu)
    if key is not None:
        data["gpu_id"] = str(key)
    try:
        fd = os.open(lease_path(gpu), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        if lease_held(gpu, now):
            return False
        lease_write(gpu, data)
    else:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f)
        return True
    back = lease_read(gpu) or {}
    return back.get("owner") == owner


def lease_acquire(pool, owner, wait=0.0, ttl=120.0, poll=0.5):
    """在 `pool` 里等一张空闲卡；`wait` 秒内拿不到返回 None（排队）。"""
    deadline = time.time() + max(0.0, wait)
    while True:
        for gpu in pool:
            if lease_try(gpu, owner, ttl):
                return gpu
        if time.time() >= deadline:
            return None
        time.sleep(poll)


def lease_release(gpu, owner):
    d = lease_read(gpu)
    if d and d.get("owner") == owner:
        try:
            lease_path(gpu).unlink()
        except FileNotFoundError:
            pass
        return True
    return False


def lease_heartbeat(gpu, owner, ttl, stop):
    """长任务续租：每 `ttl/3` 把 expires 往后推；租约被别人抢走就退出。"""
    while not stop.wait(max(0.2, ttl / 3.0)):
        d = lease_read(gpu)
        if not d or d.get("owner") != owner:
            return
        d["expires"] = time.time() + ttl
        lease_write(gpu, d)


def lease_start(gpu, owner, ttl):
    stop = threading.Event()
    threading.Thread(target=lease_heartbeat, args=(gpu, owner, ttl, stop), daemon=True).start()
    return stop


def lease_stop(gpu, owner, stop):
    stop.set()
    lease_release(gpu, owner)
