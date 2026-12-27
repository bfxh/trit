"""capacity_lease 的自测主体：通过注入的被测模块跑检查，不反向 import 主脚本。"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time


def self_test(api):
    CapacityError = api.CapacityError
    LeaseHeartbeat = api.LeaseHeartbeat
    PY = api.PY
    _check = api._check
    _lease_dir = api._lease_dir
    contract = api.contract
    load_lease = api.load_lease
    now_epoch = api.now_epoch
    probe = api.probe
    proc_tree = api.proc_tree
    release = api.release
    renew = api.renew
    reserve = api.reserve
    status = api.status
    LEASE_SCRIPT = api.__file__
    checks = []
    tmp = tempfile.mkdtemp(prefix="capacity-self-")
    state = os.path.join(tmp, "state")
    try:
        p = probe(cpu_override=8, memory_override_mb=8192, gpu_override=2,
                  disk_override_mb=4096, io_override=8, load_override=0.0)
        _check(checks, "probe has capacity", p["capacity"]["cpu_workers"] == 7
               and p["capacity"]["memory_mb"] > 0, str(p["capacity"]))
        overloaded = probe(cpu_override=8, memory_override_mb=8192, gpu_override=2,
                           disk_override_mb=4096, io_override=8, load_override=3.0)
        _check(checks, "probe subtracts load1 deterministically",
               overloaded["capacity"]["cpu_workers"] == 4, str(overloaded["capacity"]))
        _check(checks, "probe has gpu/disk/io dimensions",
               p["capacity"]["gpu"] == 2 and p["capacity"]["disk_mb"] == 4096
               and p["capacity"]["io_units"] == 8, str(p["capacity"]))
        r1 = reserve("project-a", "main", 3, 1024, 60, "first", state,
                     now=1000, probe_data=p)
        _check(checks, "reserve grants", r1["ok"] and r1["status"] == "granted"
               and r1["available_after"]["cpu_workers"] == 4, str(r1))
        r2 = reserve("project-b", "worker", 5, 1024, 60, "second", state,
                     now=1000, probe_data=p)
        _check(checks, "cross-project over-capacity refused",
               not r2["ok"] and r2["status"] == "capacity-refused", str(r2))
        s1 = status(state, now=1000)
        _check(checks, "status lists both projects", s1["ok"]
               and s1["by_project"]["project-a"]["cpu_workers"] == 3
               and len(s1["leases"]) == 1, str(s1["by_project"]))
        text = contract(r1["lease"], now=1000)
        _check(checks, "contract carries budget and deadline",
               "at most 3" in text and "memory: at most 1024 MB" in text
               and "gpu: at most" in text and "disk: at most" in text
               and "io: at most" in text and "deadline:" in text
               and "do not spawn extra threads" in text)
        res = reserve("project-res", "worker", 1, 512, 60, "resources", state,
                      now=1000, probe_data=p, gpu=1, disk_mb=1024, io_units=2)
        _check(checks, "gpu/disk/io are leased", res["ok"]
               and res["lease"]["resources"]["gpu"] == 1
               and res["lease"]["resources"]["disk_mb"] == 1024
               and res["lease"]["resources"]["io_units"] == 2, str(res))
        res_over = reserve("project-res2", "worker", 1, 512, 60, "gpu-over", state,
                           now=1000, probe_data=p, gpu=2)
        _check(checks, "gpu over-request refused", not res_over["ok"]
               and res_over["status"] == "capacity-refused", str(res_over))
        release(res["lease"]["id"], state)
        rel = release(r1["lease"]["id"], state, owner="project-a")
        _check(checks, "release works", rel["ok"] and rel["status"] == "released")
        r3 = reserve("project-c", "worker", 1, 512, 60, "after-release", state,
                     now=1000, probe_data=p)
        _check(checks, "capacity returned after release", r3["ok"], str(r3))
        release(r3["lease"]["id"], state)
        expired = reserve("project-d", "worker", 1, 512, 30, "short", state,
                          now=1001, probe_data=p)
        _check(checks, "short lease granted", expired["ok"], str(expired))
        s2 = status(state, now=1031)
        _check(checks, "expired lease is pruned", not s2["leases"]
               and expired["lease"]["id"] in s2["expired"], str(s2["expired"]))
        with open(os.path.join(_lease_dir(state), "bad.json"), "w", encoding="utf-8") as fh:
            fh.write("{not json")
        r4 = reserve("project-e", "worker", 1, 512, 60, "bad", state,
                     now=1003, probe_data=p)
        _check(checks, "unreadable lease fails closed",
               not r4["ok"] and r4["status"] == "capacity-unreadable", str(r4))
        os.remove(os.path.join(_lease_dir(state), "bad.json"))

        # Heartbeat: renews the TTL while the task runs, but never moves the
        # hard deadline.
        hstate = os.path.join(tmp, "heartbeat")
        hnow = now_epoch()
        hres = reserve("project-hb", "worker", 1, 512, 30, "heartbeat", hstate,
                       now=hnow, probe_data=p)
        deadline = hres["lease"]["deadline_at"]
        hb = LeaseHeartbeat(hres["lease"]["id"], 30, hstate, interval=1).start()
        time.sleep(1.2)
        hb_doc = hb.stop()
        loaded = load_lease(hres["lease"]["id"], hstate)
        _check(checks, "heartbeat renews without moving deadline",
               hb_doc["renewals"] >= 1 and loaded["ok"]
               and loaded["lease"]["deadline_at"] == deadline
               and loaded["lease"]["expires_at"] <= deadline, str(hb_doc))
        hb_again = hb.stop()
        _check(checks, "heartbeat stop is idempotent", hb_again["status"] == "ok"
               and hb_again["renewals"] == hb_doc["renewals"], str(hb_again))
        release(hres["lease"]["id"], hstate)

        # A TTL shorter than the hard deadline can expire first; contract must
        # refuse the expired lease even while the deadline is still in the future.
        sstate = os.path.join(tmp, "short-ttl")
        short = reserve("project-short", "worker", 1, 512, 60, "short-ttl", sstate,
                        now=1000, probe_data=p)
        renewed = renew(short["lease"]["id"], 30, sstate, now=1020)
        try:
            contract(renewed["lease"], now=1055)
            short_expired = False
        except CapacityError:
            short_expired = True
        _check(checks, "contract refuses expired TTL before deadline", short_expired)

        # Cross-process lock: 8 processes each ask 1 worker / 512 MB against a
        # fake 4-worker / 2560 MB host; exactly 4 may win.
        cstate = os.path.join(tmp, "concurrent")
        env = os.environ.copy()
        env.update({"TRIT_CAPACITY_DIR": cstate,
                    "TRIT_CAPACITY_ASSUME_CPU": "5",
                    "TRIT_CAPACITY_ASSUME_MEM_MB": "2560",
                    "TRIT_CAPACITY_ASSUME_LOAD1": "0"})
        procs = [subprocess.Popen([PY, os.path.abspath(LEASE_SCRIPT), "reserve",
                                   "--project", f"p{i}", "--workers", "1",
                                   "--memory-mb", "512", "--ttl", "60", "--json"],
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                  text=True, encoding="utf-8", errors="replace",
                                  env=env,
                                  **proc_tree.spawn_kwargs())
                 for i in range(8)]
        outs = []
        for proc in procs:
            try:
                out, err = proc.communicate(timeout=30)
            except subprocess.TimeoutExpired:
                proc_tree.kill_tree(proc)
                out, err = proc.communicate()
                err = (err or "") + "\n[reserve timed out after 30s, tree killed]"
            outs.append((proc.returncode, out, err))
        wins = sum(1 for rc, _, _ in outs if rc == 0)
        _check(checks, "cross-process lease honors capacity", wins == 4,
               f"wins={wins} results={[o[0] for o in outs]}")

        # Dispatch integration: --capacity enforce acquires before any provider call
        # and injects the contract into the prompt.
        import subagent_dispatch as sd
        root = os.path.join(tmp, "repo")
        os.makedirs(root)
        cfg = {"version": 1, "models": [{
            "id": "echo", "provider": "command",
            "command": [PY, "-c", "import sys; print(sys.stdin.read())"],
            "roles": ["docs"], "priority": 1, "cost": "free", "context": 1000,
            "capabilities": ["text"]}], "routes": {"docs": ["echo"], "default": ["echo"]}}
        cfg_path = os.path.join(tmp, "models.json")
        with open(cfg_path, "w", encoding="utf-8") as fh:
            json.dump(cfg, fh)
        os.environ["TRIT_CAPACITY_DIR"] = os.path.join(tmp, "dispatch")
        os.environ["TRIT_CAPACITY_ASSUME_CPU"] = "5"
        os.environ["TRIT_CAPACITY_ASSUME_MEM_MB"] = "2560"
        os.environ["TRIT_CAPACITY_ASSUME_LOAD1"] = "0"
        plan = {"version": 1, "tasks": [{"id": "doc", "role": "docs",
                                         "prompt": "hello", "out": "out/doc.txt"}]}
        args = sd.make_parser().parse_args([
            "--plan", "x", "--root", root, "--artifact-dir", os.path.join(root, "art"),
            "--parallel", "4", "--capacity", "enforce",
            "--capacity-dir", os.environ["TRIT_CAPACITY_DIR"]])
        doc, rc = sd.dispatch(root, plan, cfg, cfg_path, args)
        payload = open(os.path.join(root, "out/doc.txt"), encoding="utf-8").read()
        _check(checks, "dispatch enforces capacity and injects contract",
               rc == 0 and doc["ok"] and doc["capacity"]["lease"]
               and "CAPACITY CONTRACT" in payload
               and "at most 4" in payload, str(doc.get("capacity")))
        s3 = status(os.environ["TRIT_CAPACITY_DIR"], now=now_epoch())
        _check(checks, "dispatch releases lease", not s3["leases"], str(s3["leases"]))

        # Refuse before provider call when the slice is already taken.
        hold = reserve("holder", "test", 4, 2048, 300,
                       "hold all", os.environ["TRIT_CAPACITY_DIR"])
        args2 = sd.make_parser().parse_args([
            "--plan", "x", "--root", root, "--artifact-dir", os.path.join(root, "art2"),
            "--parallel", "4", "--capacity", "enforce",
            "--capacity-dir", os.environ["TRIT_CAPACITY_DIR"]])
        plan2 = {"version": 1, "tasks": [{"id": "doc2", "role": "docs",
                                          "prompt": "hello", "out": "out/doc2.txt"}]}
        doc2, rc2 = sd.dispatch(root, plan2, cfg, cfg_path, args2)
        _check(checks, "dispatch refuses before call when capacity is held",
               rc2 == 2 and doc2["status"] == "capacity-refused"
               and not os.path.exists(os.path.join(root, "out/doc2.txt")), str(doc2.get("status")))
        release(hold["lease"]["id"], os.environ["TRIT_CAPACITY_DIR"])
    except Exception as exc:
        _check(checks, "self-test did not crash", False, f"{type(exc).__name__}: {exc}")
    finally:
        import shutil
        shutil.rmtree(tmp, ignore_errors=True)
    passed = sum(1 for _, ok, _ in checks if ok)
    # 只打印失败项：checks.sh 截断到窗口尾部时，18 行 ok 会把真正失败的两项挤出日志。
    for name, ok, detail in checks:
        if ok:
            continue
        print("FAIL " + name + (("  [" + detail + "]") if detail else ""))
    print(f"capacity-lease self-test: {passed}/{len(checks)} passed")
    return 0 if passed == len(checks) else 1
