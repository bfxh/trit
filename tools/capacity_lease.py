#!/usr/bin/env python3
"""capacity-lease: 本机容量租约 + 跨项目协调（不是 cgroup，也不是分布式锁）。

    python tools/capacity_lease.py probe --json
    python tools/capacity_lease.py reserve --project trit --agent main \
        --workers 4 --memory-mb 2048 --gpu 1 --disk-mb 4096 --io-units 4 \
        --ttl 900 --purpose "subagent dispatch"
    python tools/capacity_lease.py status --json
    python tools/capacity_lease.py contract --id cap-...
    python tools/capacity_lease.py renew --id cap-... --ttl 600
    python tools/capacity_lease.py release --id cap-...
    python tools/capacity_lease.py --self-test

它解决什么：
  1. 高并发不是“CL/CI 绿了就直接上”。先看这台机器现在还剩多少 CPU/内存/GPU/磁盘/IO；
  2. 多项目共用一台机器时，租约是共享的：A 项目占住的资源，B 项目不能
     再按“整机空闲”去算；
  3. 租约带可续租 TTL 和不可续租的硬 deadline，派发器把 deadline 写进子智能体的
     prompt：到点必须收工/交接，不许静默重试或临时加并发；
  4. 长任务用 `LeaseHeartbeat` 续租，但 heartbeat 不会把硬 deadline 往后推。

边界（诚实）：
  * 容量是本机探针的估算，不是 cgroup/Job Object 的硬隔离；租约靠调用方遵守，
    `subagent_dispatch --capacity enforce` 会在调用 provider 前拒绝，但绕过它直接
    调 provider 仍可超。
  * 只覆盖本机；不跨机、不做共识、不防恶意伪造（能写租约目录的人也能改租约）。
  * CPU 容量按逻辑核预留 1 核给系统，再扣当前 1 分钟 load；内存按可用量预留
    最多 1 GiB。Windows 没有 loadavg 时 load1=None，只按逻辑核预留。
  * 过期租约会被清理；时钟回拨/长时间休眠可能让 deadline 失真。
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import re
import secrets
import socket
import sys
import threading
import time

TOOLS = os.path.dirname(os.path.abspath(__file__))
if TOOLS not in sys.path:
    sys.path.insert(0, TOOLS)
import proc_tree  # noqa: E402  (same-directory tool, stdlib only; 超时杀进程树的实现口)
PY = sys.executable
LEASE_VERSION = 1
LEASE_ID_RX = re.compile(r"^cap-[A-Za-z0-9._-]{6,80}$")
LABEL_RX = re.compile(r"^[^\x00-\x1f\x7f/\\]{1,64}$")
DEFAULT_TTL = 900
MIN_TTL = 30
MAX_TTL = 86400
DEFAULT_MEMORY_MB = 1024
LOCK_TIMEOUT = 5.0


from capacity_env import (  # noqa: E402  (TOOLS 已在上面加入 sys.path)
    DEFAULT_IO_UNITS,
    MEMORY_RESERVE_MB,
    CapacityError,
    _env_float,
    _env_int,
    default_state_dir,
    iso_utc,
    now_epoch,
    probe,
    probe_gpu,
    probe_io_units,
    probe_load1,
    probe_memory_mb,
    resolve_state_dir,
)


def _lease_dir(state):
    return os.path.join(state, "leases")


def _lock_path(state):
    return os.path.join(state, "broker.lock")


class BrokerLock:
    """Cross-process broker lock. Windows byte-range locks are per-process, so the
    cross-project concurrency test uses subprocesses, not threads."""

    def __init__(self, state, timeout=LOCK_TIMEOUT):
        self.path = _lock_path(state)
        self.timeout = timeout
        self.fd = None

    def __enter__(self):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        self.fd = os.open(self.path, os.O_RDWR | os.O_CREAT, 0o600)
        if os.fstat(self.fd).st_size == 0:
            os.write(self.fd, b"\0")
        deadline = time.monotonic() + self.timeout
        while True:
            try:
                os.lseek(self.fd, 0, os.SEEK_SET)
                if os.name == "nt":
                    import msvcrt
                    msvcrt.locking(self.fd, msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(self.fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                return self
            except OSError:
                if time.monotonic() >= deadline:
                    os.close(self.fd)
                    self.fd = None
                    raise CapacityError(f"capacity broker lock timeout: {self.path}")
                time.sleep(0.05)

    def __exit__(self, exc_type, exc, tb):
        if self.fd is None:
            return False
        try:
            os.lseek(self.fd, 0, os.SEEK_SET)
            if os.name == "nt":
                import msvcrt
                msvcrt.locking(self.fd, msvcrt.LK_UNLCK, 1)
            else:
                import fcntl
                fcntl.flock(self.fd, fcntl.LOCK_UN)
        finally:
            os.close(self.fd)
            self.fd = None
        return False


def _clean_label(value, what, required=False):
    if value is None:
        value = ""
    value = str(value).strip()
    if not value:
        if required:
            raise CapacityError(f"{what} must be non-empty")
        return ""
    if len(value) > 64 or not LABEL_RX.match(value):
        raise CapacityError(f"{what} must be 1..64 chars without controls or path separators")
    return value


def _clean_purpose(value):
    value = str(value or "").strip()
    if len(value) > 200:
        raise CapacityError("purpose must be <= 200 chars")
    if any(ord(ch) < 32 or ord(ch) == 127 for ch in value):
        raise CapacityError("purpose contains control characters")
    return value


def _validate_lease(doc):
    if not isinstance(doc, dict):
        raise CapacityError("lease is not an object")
    if doc.get("version") != LEASE_VERSION:
        raise CapacityError("lease version mismatch")
    lid = doc.get("id")
    if not isinstance(lid, str) or not LEASE_ID_RX.match(lid):
        raise CapacityError("bad lease id")
    for key in ("project", "host", "created_at", "expires_at", "heartbeat_at", "pid"):
        if key not in doc:
            raise CapacityError(f"lease missing {key}")
    if not isinstance(doc["expires_at"], int) or not isinstance(doc["created_at"], int):
        raise CapacityError("lease timestamps must be integers")
    # 老租约没有 deadline_at / gpu / disk / io：补默认值而不是让 reader 崩。
    if not isinstance(doc.get("deadline_at"), int):
        doc["deadline_at"] = doc["expires_at"]
    resources = doc.setdefault("resources", {})
    for key in ("cpu_workers", "memory_mb"):
        value = resources.get(key)
        if not isinstance(value, int) or isinstance(value, bool) or value < 0:
            raise CapacityError(f"lease resources.{key} must be a non-negative integer")
    for key in ("gpu", "disk_mb", "io_units"):
        if key not in resources:
            resources[key] = 0
        value = resources[key]
        if not isinstance(value, int) or isinstance(value, bool) or value < 0:
            raise CapacityError(f"lease resources.{key} must be a non-negative integer")
    return doc


def _read_lease(path):
    with open(path, "r", encoding="utf-8-sig") as fh:
        return _validate_lease(json.load(fh))


def _scan(state, now):
    os.makedirs(_lease_dir(state), exist_ok=True)
    active, invalid, expired = [], [], []
    for name in sorted(os.listdir(_lease_dir(state))):
        if not name.endswith(".json"):
            continue
        path = os.path.join(_lease_dir(state), name)
        try:
            lease = _read_lease(path)
        except Exception as exc:
            invalid.append({"path": path, "error": str(exc)[:160]})
            continue
        if lease["expires_at"] <= now:
            expired.append(lease["id"])
            try:
                os.remove(path)
            except OSError:
                pass
            continue
        active.append(lease)
    active.sort(key=lambda x: (x["created_at"], x["id"]))
    return active, invalid, expired


def _write_lease(state, lease):
    path = os.path.join(_lease_dir(state), lease["id"] + ".json")
    tmp = path + f".tmp.{os.getpid()}.{secrets.token_hex(4)}"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(lease, fh, ensure_ascii=True, indent=2, sort_keys=True)
        fh.write("\n")
    os.replace(tmp, path)
    return path


def _usage(active):
    cpu = sum(x["resources"]["cpu_workers"] for x in active)
    mem = sum(x["resources"]["memory_mb"] for x in active)
    return cpu, mem


def _usage_resources(active):
    used = {"cpu_workers": 0, "memory_mb": 0, "gpu": 0, "disk_mb": 0, "io_units": 0}
    for lease in active:
        resources = lease["resources"]
        for key in used:
            used[key] += int(resources.get(key) or 0)
    return used


def _capacity_resources(snapshot):
    cap = snapshot["capacity"]
    return {
        "cpu_workers": int(cap["cpu_workers"]),
        "memory_mb": int(cap["memory_mb"]),
        "gpu": int(cap.get("gpu") or 0),
        "disk_mb": int(cap["disk_mb"] if "disk_mb" in cap
                        else snapshot.get("disk", {}).get("free_mb") or 0),
        "io_units": int(cap.get("io_units") or 0),
    }


def _free_resources(snapshot, used):
    cap = _capacity_resources(snapshot)
    return {key: max(0, cap[key] - used.get(key, 0)) for key in cap}


def _lease_id():
    return "cap-" + secrets.token_hex(12)


def _result(ok, status, **extra):
    base = {"ok": bool(ok), "status": status}
    base.update(extra)
    return base


def reserve(project, agent="", workers=1, memory_mb=DEFAULT_MEMORY_MB, ttl=DEFAULT_TTL,
            purpose="", state_dir="", now=None, probe_data=None, dry_run=False,
            gpu=0, disk_mb=0, io_units=0):
    project = _clean_label(project, "project", required=True)
    agent = _clean_label(agent, "agent")
    purpose = _clean_purpose(purpose)
    for name, value, minimum in (("workers", workers, 1), ("memory_mb", memory_mb, 1),
                                 ("ttl", ttl, MIN_TTL), ("gpu", gpu, 0),
                                 ("disk_mb", disk_mb, 0), ("io_units", io_units, 0)):
        if isinstance(value, bool) or not isinstance(value, int) or value < minimum:
            return _result(False, "bad-request", reason=f"{name} must be an integer >= {minimum}")
    if ttl > MAX_TTL:
        return _result(False, "bad-request", reason=f"ttl must be <= {MAX_TTL}")
    state = resolve_state_dir(state_dir)
    now = now_epoch() if now is None else int(now)
    with BrokerLock(state):
        active, invalid, expired = _scan(state, now)
        if invalid:
            return _result(False, "capacity-unreadable",
                           reason="one or more lease files are unreadable; refusing rather than guessing",
                           invalid=invalid, expired=expired)
        snapshot = probe_data or probe(state_dir=state)
        used = _usage_resources(active)
        free = _free_resources(snapshot, used)
        request = {"cpu_workers": workers, "memory_mb": memory_mb,
                   "gpu": gpu, "disk_mb": disk_mb, "io_units": io_units}
        over = [key for key, value in request.items() if value > free[key]]
        if over:
            return _result(False, "capacity-refused",
                           reason=(f"requested {request}, available {free}; over: {', '.join(over)}"),
                           requested=request, available=free, used=used,
                           capacity=snapshot, leases=active, expired=expired)
        lease = {
            "version": LEASE_VERSION,
            "id": _lease_id(),
            "project": project,
            "agent": agent,
            "purpose": purpose,
            "host": socket.gethostname(),
            "pid": os.getpid(),
            "cwd": os.getcwd(),
            "created_at": now,
            "heartbeat_at": now,
            "expires_at": now + ttl,
            "deadline_at": now + ttl,
            "state": "active",
            "resources": request,
        }
        if not dry_run:
            _write_lease(state, lease)
        after = {key: free[key] - request[key] for key in free}
        return _result(True, "granted" if not dry_run else "dry-run", lease=lease,
                       requested=request, available_before=free, available_after=after,
                       used=used, capacity=snapshot, leases=active, expired=expired,
                       state_dir=state, dry_run=bool(dry_run))


def _find(state, lease_id):
    lease_id = str(lease_id or "").strip()
    if not LEASE_ID_RX.match(lease_id):
        raise CapacityError("bad lease id")
    path = os.path.join(_lease_dir(state), lease_id + ".json")
    if not os.path.isfile(path):
        return None, path
    return _read_lease(path), path


def load_lease(lease_id, state_dir=""):
    """Public read-only lookup for tools that attach to an existing lease."""
    state = resolve_state_dir(state_dir)
    with BrokerLock(state):
        lease, _ = _find(state, lease_id)
        if lease is None:
            return _result(False, "not-found", lease_id=lease_id, state_dir=state)
        return _result(True, "active", lease=lease, state_dir=state)


def release(lease_id, state_dir="", owner="", now=None):
    state = resolve_state_dir(state_dir)
    now = now_epoch() if now is None else int(now)
    with BrokerLock(state):
        lease, path = _find(state, lease_id)
        if lease is None:
            return _result(False, "not-found", lease_id=lease_id, state_dir=state)
        if owner:
            owner = str(owner).strip()
            if owner not in (lease.get("project"), f"{lease.get('project')}:{lease.get('agent')}"):
                return _result(False, "owner-mismatch", lease=lease,
                               reason=f"lease belongs to {lease.get('project')}:{lease.get('agent')}")
        try:
            os.remove(path)
        except OSError as exc:
            return _result(False, "release-failed", lease=lease, error=str(exc))
        return _result(True, "released", lease=lease, state_dir=state)


def renew(lease_id, ttl=DEFAULT_TTL, state_dir="", now=None):
    if isinstance(ttl, bool) or not isinstance(ttl, int) or ttl < MIN_TTL or ttl > MAX_TTL:
        return _result(False, "bad-request", reason=f"ttl must be {MIN_TTL}..{MAX_TTL}")
    state = resolve_state_dir(state_dir)
    now = now_epoch() if now is None else int(now)
    with BrokerLock(state):
        lease, path = _find(state, lease_id)
        if lease is None:
            return _result(False, "not-found", lease_id=lease_id)
        deadline = int(lease.get("deadline_at") or lease["expires_at"])
        if lease["expires_at"] <= now:
            return _result(False, "expired", lease=lease)
        if now >= deadline:
            return _result(False, "deadline-exceeded", lease=lease,
                           reason="hard deadline reached; do not extend the lease")
        lease["heartbeat_at"] = now
        # TTL 可以续，但硬 deadline 不能续：heartbeat 只防“未完成就被别人抢走”，
        # 不把长时间运行偷偷变成无限预算。
        lease["expires_at"] = min(now + ttl, deadline)
        lease["deadline_at"] = deadline
        _write_lease(state, lease)
        return _result(True, "renewed", lease=lease, state_dir=state)


class LeaseHeartbeat:
    """后台续租线程：只在 deadline 前续 TTL，不延长硬 deadline。

    daemon=True，父进程退出不会把续租线程留成孤儿；stop() 必须 join，避免
    释放租约后线程又把同一 id 复活（release 后 renew 会 not-found）。
    """

    def __init__(self, lease_id, ttl=DEFAULT_TTL, state_dir="", interval=None):
        self.lease_id = lease_id
        self.ttl = int(ttl)
        self.state_dir = state_dir
        self.interval = max(1, int(interval or max(5, self.ttl // 3)))
        self.renewals = 0
        self.last = None
        self.error = None
        self._stop = threading.Event()
        self._thread = None

    def _run(self):
        while not self._stop.wait(self.interval):
            try:
                result = renew(self.lease_id, self.ttl, self.state_dir)
            except Exception as exc:
                self.error = {"status": "heartbeat-error", "error": str(exc)}
                return
            if not result.get("ok"):
                self.error = result
                return
            self.renewals += 1
            self.last = result

    def start(self):
        if self._thread is not None:
            return self
        self._thread = threading.Thread(target=self._run, name="capacity-heartbeat",
                                        daemon=True)
        self._thread.start()
        return self

    def stop(self):
        self._stop.set()
        if self._thread is not None:
            self._thread.join(timeout=max(1, self.interval + 1))
        return {
            "status": "ok" if self.error is None else "failed",
            "interval_s": self.interval,
            "renewals": self.renewals,
            "error": self.error,
            "last": self.last,
        }


def status(state_dir="", now=None):
    state = resolve_state_dir(state_dir)
    now = now_epoch() if now is None else int(now)
    with BrokerLock(state):
        active, invalid, expired = _scan(state, now)
        snapshot = probe(state_dir=state)
        used = _usage_resources(active)
        free = _free_resources(snapshot, used)
        by_project = {}
        for lease in active:
            key = lease["project"]
            row = by_project.setdefault(key, {"cpu_workers": 0, "memory_mb": 0,
                                              "gpu": 0, "disk_mb": 0, "io_units": 0,
                                              "leases": 0})
            for resource in ("cpu_workers", "memory_mb", "gpu", "disk_mb", "io_units"):
                row[resource] += int(lease["resources"].get(resource) or 0)
            row["leases"] += 1
        return _result(not invalid, "ok" if not invalid else "capacity-unreadable",
                       state_dir=state, now=now, capacity=snapshot,
                       used=used, free=free,
                       leases=active, by_project=by_project,
                       invalid=invalid, expired=expired)


def contract(lease, now=None):
    if isinstance(lease, str):
        raise CapacityError("contract expects a lease object, not an id; call find first")
    now = now_epoch() if now is None else int(now)
    deadline = int(lease.get("deadline_at") or lease["expires_at"])
    if lease["expires_at"] <= now:
        raise CapacityError("lease expired; renew before handing it to a subagent")
    if deadline <= now:
        raise CapacityError("lease deadline reached; do not hand it to a subagent")
    resources = lease["resources"]
    return (
        "CAPACITY CONTRACT (enforced by the parent before this task starts)\n"
        f"- lease: {lease['id']} on {lease['host']}\n"
        f"- project / agent: {lease['project']} / {lease.get('agent') or '-'}\n"
        f"- workers: at most {resources['cpu_workers']}; do not spawn extra threads or processes\n"
        f"- memory: at most {resources['memory_mb']} MB\n"
        f"- gpu: at most {resources.get('gpu', 0)} device slot(s)\n"
        f"- disk: at most {resources.get('disk_mb', 0)} MB of scratch/free-space budget\n"
        f"- io: at most {resources.get('io_units', 0)} advisory IO slot(s)\n"
        f"- deadline: {iso_utc(deadline)} (UTC); finish or hand off before it\n"
        "- shared host: other projects may hold leases; stay inside this slice\n"
        "- if blocked or unable to finish, stop and report; do not silently retry or raise concurrency\n"
        "- do not write outside the task's declared output paths"
    )


def _print(doc, as_json=False):
    if as_json:
        print(json.dumps(doc, ensure_ascii=False, indent=2, sort_keys=True))
        return
    status_name = doc.get("status", "?")
    if status_name in ("granted", "dry-run"):
        lease = doc["lease"]
        print(f"capacity: {status_name} {lease['id']} workers={lease['resources']['cpu_workers']} "
              f"memory={lease['resources']['memory_mb']}MB gpu={lease['resources'].get('gpu', 0)} "
              f"deadline={iso_utc(lease.get('deadline_at') or lease['expires_at'])}")
    elif status_name == "ok":
        cap = doc["capacity"]["capacity"]
        print(f"capacity: host={doc['capacity']['host']} cpu={doc['used']['cpu_workers']}/"
              f"{cap['cpu_workers']} mem={doc['used']['memory_mb']}/{cap['memory_mb']}MB "
              f"leases={len(doc['leases'])}")
        for lease in doc["leases"]:
            print(f"  {lease['id']} {lease['project']}:{lease.get('agent') or '-'} "
                  f"{lease['resources']['cpu_workers']}w/{lease['resources']['memory_mb']}MB "
                  f"until {iso_utc(lease['expires_at'])}")
    elif status_name == "refused" or status_name == "capacity-refused":
        print(f"capacity: refused -- {doc.get('reason', '')}")
    elif status_name in ("released", "renewed"):
        print(f"capacity: {status_name} {doc['lease']['id']} until "
              f"{iso_utc(doc['lease']['expires_at'])}")
    else:
        print(f"capacity: {status_name} -- {doc.get('reason', doc.get('error', ''))}")


def _build_parser():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--self-test", action="store_true")
    sub = p.add_subparsers(dest="cmd")
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--state-dir", default="")
    common.add_argument("--json", action="store_true")

    probe_p = sub.add_parser("probe", parents=[common])
    probe_p.set_defaults(func="probe")
    status_p = sub.add_parser("status", parents=[common])
    status_p.set_defaults(func="status")
    reserve_p = sub.add_parser("reserve", parents=[common])
    reserve_p.set_defaults(func="reserve")
    reserve_p.add_argument("--project", required=True)
    reserve_p.add_argument("--agent", default="")
    reserve_p.add_argument("--workers", type=int, default=1)
    reserve_p.add_argument("--memory-mb", type=int, default=DEFAULT_MEMORY_MB)
    reserve_p.add_argument("--gpu", type=int, default=0)
    reserve_p.add_argument("--disk-mb", type=int, default=0)
    reserve_p.add_argument("--io-units", type=int, default=0)
    reserve_p.add_argument("--ttl", type=int, default=DEFAULT_TTL)
    reserve_p.add_argument("--purpose", default="")
    reserve_p.add_argument("--dry-run", action="store_true")
    release_p = sub.add_parser("release", parents=[common])
    release_p.set_defaults(func="release")
    release_p.add_argument("--id", required=True)
    release_p.add_argument("--owner", default="")
    renew_p = sub.add_parser("renew", parents=[common])
    renew_p.set_defaults(func="renew")
    renew_p.add_argument("--id", required=True)
    renew_p.add_argument("--ttl", type=int, default=DEFAULT_TTL)
    contract_p = sub.add_parser("contract", parents=[common])
    contract_p.set_defaults(func="contract")
    contract_p.add_argument("--id", required=True)
    return p


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    args = _build_parser().parse_args(argv)
    if getattr(args, "self_test", False):
        return self_test()
    if not getattr(args, "cmd", None):
        print("capacity-lease: choose probe/status/reserve/release/renew/contract or --self-test",
              file=sys.stderr)
        return 2
    try:
        if args.cmd == "probe":
            doc = probe(state_dir=args.state_dir)
            doc["status"] = "ok"
            _print(doc, args.json)
            return 0
        if args.cmd == "status":
            doc = status(args.state_dir)
            _print(doc, args.json)
            return 0 if doc["ok"] else 2
        if args.cmd == "reserve":
            doc = reserve(args.project, args.agent, args.workers, args.memory_mb,
                          args.ttl, args.purpose, args.state_dir, dry_run=args.dry_run,
                          gpu=args.gpu, disk_mb=args.disk_mb, io_units=args.io_units)
            _print(doc, args.json)
            return 0 if doc["ok"] else 2
        if args.cmd == "release":
            doc = release(args.id, args.state_dir, args.owner)
            _print(doc, args.json)
            return 0 if doc["ok"] else 2
        if args.cmd == "renew":
            doc = renew(args.id, args.ttl, args.state_dir)
            _print(doc, args.json)
            return 0 if doc["ok"] else 2
        if args.cmd == "contract":
            state = resolve_state_dir(args.state_dir)
            lease, _ = _find(state, args.id)
            if lease is None:
                doc = _result(False, "not-found", lease_id=args.id)
                _print(doc, args.json)
                return 2
            print(contract(lease))
            return 0
    except CapacityError as exc:
        print(f"capacity: error -- {exc}", file=sys.stderr)
        return 2
    return 2


def _load_selftest():
    path = os.path.join(TOOLS, "capacity_lease_selftest.py")
    spec = importlib.util.spec_from_file_location("trit_capacity_lease_selftest", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def self_test():
    return _load_selftest().self_test(sys.modules[__name__])


def _check(checks, name, cond, detail=""):
    checks.append((name, bool(cond), detail))


if __name__ == "__main__":
    raise SystemExit(main())
