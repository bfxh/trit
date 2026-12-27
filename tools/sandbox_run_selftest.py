"""sandbox_run 的自测与 WSL 隔离活体回归（通过注入的被测主模块运行）。"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import threading
import uuid


def run_selftest(api):
    PY = api.PY
    capacity = api.capacity
    fingerprint = api.fingerprint
    run_sandbox = api.run_sandbox
    checks = []

    def ck(name, cond, detail=""):
        checks.append((name, bool(cond), detail))

    tmp = tempfile.mkdtemp(prefix="sandbox-self-")
    host = os.path.join(tmp, "host")
    os.makedirs(host)
    with open(os.path.join(host, "in.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("DATA\n")
    subprocess.run(["git", "-C", host, "init", "-q"], check=False)
    subprocess.run(["git", "-C", host, "config", "user.email", "a@b"], check=False)
    subprocess.run(["git", "-C", host, "config", "user.name", "a"], check=False)
    subprocess.run(["git", "-C", host, "add", "."], check=False)
    subprocess.run(["git", "-C", host, "commit", "-qm", "init"], check=False)
    workroot = os.path.join(tmp, "work")
    os.makedirs(workroot)

    def case(name, argv, copies=(), **kw):
        work = os.path.join(workroot, "w-" + uuid.uuid4().hex[:10])
        rec = run_sandbox(host, work, argv, copies=copies, **kw)
        return rec, work

    rec, work = case("relative write", [PY, "-c", "open('out.txt','w').write('x')"], keep=True)
    ck("relative write stays in workdir", rec["ok"] and
       os.path.exists(os.path.join(work, "out.txt")) and not rec["host"]["mutated"], rec["verdict"])
    rec2, work2 = case("relative write cleanup", [PY, "-c", "open('out.txt','w').write('x')"])
    ck("success cleans workdir", rec2["ok"] and not os.path.exists(work2), str(rec2.get("cleaned")))

    rec, _ = case("copied input", [PY, "-c", "print(open('in.txt').read().strip())"],
                  copies=("in.txt",))
    ck("copied input is readable", rec["ok"] and "DATA" in rec["run"]["stdout_tail"], rec["verdict"])

    evil = os.path.join(host, "evil.txt")
    rec, _ = case("host write detected", [PY, "-c", f"open({evil!r},'w').write('bad')"])
    ck("host mutation detected and refused", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(evil), rec["verdict"])
    os.unlink(evil)

    rec, _ = case("host write allowed", [PY, "-c", f"open({evil!r},'w').write('ok')"],
                  allow_host_write=True)
    ck("host write allowed only with flag", rec["ok"] and rec["host"]["mutated"]
       and os.path.exists(evil), rec["verdict"])
    os.unlink(evil)

    rec, _ = case("timeout", [PY, "-c", "import time; time.sleep(3)"], seconds=1)
    ck("timeout exits 124", rec["exit"] == 124 and rec["run"]["timed_out"], rec["verdict"])

    rec, _ = case("memory", [PY, "-c", "x=bytearray(256*1024*1024)"], mem_mb=64)
    ck("memory cap kills allocation", rec["exit"] != 0 and rec["verdict"] == "run-failed",
       f"{rec['exit']}")

    cstate = os.path.join(tmp, "capacity")
    cp = capacity.probe(cpu_override=8, memory_override_mb=8192)
    lease = capacity.reserve("sandbox", "sandbox-run", 1, 128, 60, "sandbox", cstate,
                        probe_data=cp)
    rec, _ = case("shared lease", [PY, "-c", "print('lease-ok')"],
                  capacity_lease=lease["lease"]["id"], capacity_dir=cstate, mem_mb=128)
    ck("sandbox attaches to a live lease", rec["ok"]
       and rec["capacity"]["mode"] == "lease"
       and "lease-ok" in rec["run"]["stdout_tail"], rec["verdict"])
    rec, _ = case("lease memory over", [PY, "-c", "print('never')"],
                  capacity_lease=lease["lease"]["id"], capacity_dir=cstate, mem_mb=256)
    ck("sandbox refuses to exceed lease memory",
       rec["verdict"] == "bad-invocation" and "exceeds lease budget" in rec.get("error", ""),
       rec.get("error", ""))
    rec, _ = case("lease missing", [PY, "-c", "print(1)"],
                  capacity_lease="missing-lease", capacity_dir=cstate, mem_mb=64)
    ck("missing lease fails closed", rec["verdict"] == "bad-invocation"
       and "not found" in rec.get("error", ""), rec.get("error", ""))
    expired = capacity.reserve("sandbox", "sandbox-run", 1, 64, 30, "old", cstate,
                          probe_data=cp, now=100)
    rec, _ = case("lease expired", [PY, "-c", "print(1)"],
                  capacity_lease=expired["lease"]["id"], capacity_dir=cstate, mem_mb=64)
    ck("expired lease fails closed", rec["verdict"] == "bad-invocation"
       and "expired" in rec.get("error", ""), rec.get("error", ""))
    capacity.release(lease["lease"]["id"], cstate)

    cap_path = os.path.join(tmp, "capability.json")
    with open(cap_path, "w", encoding="utf-8") as fh:
        json.dump({"allow": ["read", "write", "exec", "network"],
                   "allow_untrusted_origin": False}, fh)

    def cap_allow(exe, payload):
        return {"ok": True, "allow": True, "decision": {"class": payload["action"]["class"]}}

    def cap_deny_network(exe, payload):
        allow = payload["action"]["class"] != "network"
        return {"ok": True, "allow": allow, "decision": {"class": payload["action"]["class"]}}

    rec, _ = case("capability allow", [PY, "-c", "print('cap-ok')"],
                  capability_policy=cap_path, capability_bin="fake-trit-orch",
                  capability_runner=cap_allow)
    ck("capability policy admits exec+write", rec["ok"]
       and rec["capability"]["ok"] and "cap-ok" in rec["run"]["stdout_tail"]
       and [d["action"]["class"] for d in rec["capability"]["actions"]] == ["exec", "write"],
       str(rec.get("capability")))

    rec, _ = case("capability deny", [PY, "-c", "print('must-not-run')"],
                  allow_network=True, capability_policy=cap_path,
                  capability_bin="fake-trit-orch", capability_runner=cap_deny_network)
    ck("capability deny stops before execution", rec["verdict"] == "capability-denied"
       and rec["exit"] == 1 and not rec.get("run")
       and rec["capability"]["actions"][-1]["action"]["class"] == "network",
       str(rec.get("capability")))

    rec, _ = case("capability missing binary", [PY, "-c", "print('must-not-run')"],
                  capability_policy=cap_path,
                  capability_bin=os.path.join(tmp, "no-such-trit-orch"))
    ck("missing capability binary fails closed", rec["verdict"] == "capability-denied"
       and "capability call failed" in str(rec.get("capability")), str(rec.get("capability")))

    rec, _ = case("capability unreadable policy", [PY, "-c", "print('must-not-run')"],
                  capability_policy=os.path.join(tmp, "no-such-policy.json"),
                  capability_bin="fake-trit-orch", capability_runner=cap_allow)
    ck("unreadable capability policy fails closed", rec["verdict"] == "capability-denied"
       and "policy unreadable" in str(rec.get("capability")), str(rec.get("capability")))

    os.environ["TRIT_SANDBOX_SECRET"] = "must-not-leak"
    rec, _ = case("env secret", [PY, "-c",
                                 "import os; print('SECRET=' + repr(os.getenv('TRIT_SANDBOX_SECRET')))"])
    ck("secret env removed", "must-not-leak" not in rec["run"]["stdout_tail"]
       and "TRIT_SANDBOX_SECRET" in rec["env_removed"], rec["verdict"])
    os.environ.pop("TRIT_SANDBOX_SECRET", None)

    rec, _ = case("env path", [PY, "-c", "import os; print('PATH=' + str(len(os.getenv('PATH',''))))"])
    ck("PATH survives scrub", rec["ok"] and "PATH=" in rec["run"]["stdout_tail"], rec["verdict"])

    rec, _ = case("exit code", [PY, "-c", "raise SystemExit(7)"])
    ck("nonzero exit propagated", rec["exit"] == 7 and rec["verdict"] == "run-failed", rec["verdict"])

    rec, _ = case("missing command", ["definitely-not-a-command-trit-xyz"])
    ck("missing command is 127", rec["exit"] == 127 and rec["verdict"] == "run-failed", rec["verdict"])

    rec, _ = case("output flood", [PY, "-c", "print('x'*200000)"], max_output=1000)
    ck("output capped and marked", rec["run"]["stdout_truncated"]
       and rec["run"]["stdout_bytes"] > 1000, str(rec["run"]["stdout_bytes"]))

    rec, _ = case("stdin eof", [PY, "-c", "import sys; print('STDIN=' + repr(sys.stdin.read()))"])
    ck("stdin is EOF, not inherited", rec["ok"] and "STDIN=''" in rec["run"]["stdout_tail"], rec["verdict"])

    rec, _ = case("stderr", [PY, "-c", "import sys; print('ERR', file=sys.stderr)"])
    ck("stderr captured separately", rec["ok"] and "ERR" in rec["run"]["stderr_tail"], rec["verdict"])

    rec, _ = case("network deny", ["curl", "https://example.com"])
    ck("policy denies network by default", rec["verdict"] == "policy-denied", rec["verdict"])

    rec, _ = case("deletion deny", ["rm", "in.txt"])
    ck("policy denies raw deletion", rec["verdict"] == "policy-denied", rec["verdict"])

    rec, _ = case("copy traversal", [PY, "-c", "print(1)"], copies=("../secret",))
    ck("copy traversal refused", rec["exit"] == 2 and "relative path" in rec.get("error", ""),
       rec.get("error", ""))

    # A junction inside the root can point at a denied component (.agent) while
    # its realpath is still inside root. `islink` is False for junctions; the
    # copy path must reject reparse points, not just symlinks.
    agent_secret_dir = os.path.join(host, ".agent")
    os.makedirs(agent_secret_dir, exist_ok=True)
    with open(os.path.join(agent_secret_dir, "secret.txt"), "w", encoding="utf-8") as fh:
        fh.write("TOP-SECRET\n")
    link_path = os.path.join(host, "linked-agent")
    made_link = False
    try:
        if os.name == "nt":
            rc = subprocess.run(["cmd", "/c", "mklink", "/J", link_path, agent_secret_dir],
                                capture_output=True, text=True)
            made_link = rc.returncode == 0
        else:
            os.symlink(agent_secret_dir, link_path, target_is_directory=True)
            made_link = True
    except OSError:
        made_link = False
    if made_link:
        rec, _ = case("junction to denied component", [PY, "-c", "print(1)"],
                      copies=("linked-agent",))
        ck("junction/symlink to denied component refused", rec["exit"] == 2
           and "symlink/junction" in rec.get("error", ""), rec.get("error", ""))
    else:
        ck("junction/symlink to denied component refused (creation skipped)", True, "skip")
    if made_link:
        try:
            os.rmdir(link_path) if os.name == "nt" else os.unlink(link_path)
        except OSError:
            pass

    # Windows is case-insensitive: `.AGENT/secret.txt` resolves to `.agent`.
    # The denied-component check must compare case-insensitively.
    upper_agent = os.path.join(host, ".AGENT")
    os.makedirs(upper_agent, exist_ok=True)
    with open(os.path.join(upper_agent, "secret.txt"), "w", encoding="utf-8") as fh:
        fh.write("TOP-SECRET\n")
    rec, _ = case("case-variant denied component", [PY, "-c", "print(1)"],
                  copies=(".AGENT/secret.txt",))
    ck("case-variant denied component refused", rec["exit"] == 2
       and "denied component" in rec.get("error", ""), rec.get("error", ""))
    dotted_agent = os.path.join(host, ".agent.")
    os.makedirs(dotted_agent, exist_ok=True)
    with open(os.path.join(dotted_agent, "secret.txt"), "w", encoding="utf-8") as fh:
        fh.write("TOP-SECRET\n")
    rec, _ = case("trailing-dot denied component", [PY, "-c", "print(1)"],
                  copies=(".agent./secret.txt",))
    ck("trailing-dot denied component refused", rec["exit"] == 2
       and "denied component" in rec.get("error", ""), rec.get("error", ""))

    # A hardlink inside root is still an outside inode. realpath cannot see it;
    # st_nlink > 1 must be refused or the copy leaks the target's bytes.
    secret = os.path.join(tmp, "outside-secret.txt")
    with open(secret, "w", encoding="utf-8") as fh:
        fh.write("TOP-SECRET\n")
    hard = os.path.join(host, "hard.txt")
    hard_ok = False
    try:
        os.link(secret, hard)
        hard_ok = True
    except OSError:
        pass
    if hard_ok:
        rec, _ = case("hardlink input", [PY, "-c", "print(open('hard.txt').read())"],
                      copies=("hard.txt",))
        ck("hardlink input refused", rec["exit"] == 2 and "hardlink" in rec.get("error", ""),
           rec.get("error", ""))
    else:
        ck("hardlink input check skipped (host does not support hardlinks)", True, "skip")

    # A workdir path can be a junction/symlink while still being lexically
    # outside root. Resolve it before creating anything, or the command writes
    # into an arbitrary victim directory.
    victim = os.path.join(tmp, "victim")
    os.makedirs(victim, exist_ok=True)
    worklink = os.path.join(workroot, "w-link")
    link_ok = False
    try:
        if os.name == "nt":
            sub = subprocess.run(["cmd", "/c", "mklink", "/J", worklink, victim],
                                 capture_output=True, text=True)
            link_ok = sub.returncode == 0
        else:
            os.symlink(victim, worklink)
            link_ok = True
    except OSError:
        link_ok = False
    if link_ok:
        rec = run_sandbox(host, worklink, [PY, "-c", "open('escaped.txt','w').write('x')"])
        ck("workdir link/junction refused", rec["exit"] == 2
           and "link/junction" in rec.get("error", "")
           and not os.path.exists(os.path.join(victim, "escaped.txt")), rec.get("error", ""))
        try:
            os.rmdir(worklink)
        except OSError:
            pass
    else:
        ck("workdir link check skipped (host does not support junctions)", True, "skip")

    # A write to a git-ignored host path must still be visible to the host
    # fingerprint. git status alone misses it; the all-file manifest catches it.
    with open(os.path.join(host, ".gitignore"), "w", encoding="utf-8") as fh:
        fh.write("ignored.txt\n")
    subprocess.run(["git", "-C", host, "add", ".gitignore"], check=False)
    subprocess.run(["git", "-C", host, "-c", "user.email=a@b", "-c", "user.name=a",
                    "commit", "-qm", "ignore"], check=False)
    ignored_target = os.path.join(host, "ignored.txt")
    rec, _ = case("ignored host write", [PY, "-c",
                                         f"open({ignored_target!r},'w').write('x')"], keep=True)
    ck("write to git-ignored host file is detected", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(ignored_target), rec["verdict"])
    if os.path.exists(ignored_target):
        os.unlink(ignored_target)

    # nested copy needs a real nested source; add it and rerun
    os.makedirs(os.path.join(host, "sub"), exist_ok=True)
    with open(os.path.join(host, "sub", "in.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("DATA\n")
    rec, _ = case("nested copy 2", [PY, "-c", "print(open('sub/in.txt').read().strip())"],
                  copies=("sub/in.txt",))
    ck("nested copy works", rec["ok"] and "DATA" in rec["run"]["stdout_tail"], rec["verdict"])

    rec, keepwork = case("keep", [PY, "-c", "open('out.txt','w').write('x')"], keep=True)
    ck("keep retains workdir", rec["ok"] and os.path.exists(keepwork) and
       os.path.exists(os.path.join(keepwork, "out.txt")), rec["verdict"])

    inside = os.path.join(host, ".agent", "sandbox", "x")
    rec = run_sandbox(host, inside, [PY, "-c", "print(1)"])
    ck("workdir inside root refused", rec["exit"] == 2 and "outside root" in rec.get("error", ""),
       rec.get("error", ""))

    rec, _ = case("copy size cap", [PY, "-c", "print(1)"], copies=("in.txt",),
                  max_input_bytes=2)
    ck("copy byte cap refused", rec["exit"] == 2 and "bytes" in rec.get("error", ""),
       rec.get("error", ""))

    # concurrency: two independent workdirs, same relative filename, no cross-talk
    results = {}

    def concurrent(key):
        w = os.path.join(workroot, "c-" + key)
        results[key] = run_sandbox(host, w, [PY, "-c", f"open('out.txt','w').write({key!r})"])

    t1 = threading.Thread(target=concurrent, args=("A",))
    t2 = threading.Thread(target=concurrent, args=("B",))
    t1.start(); t2.start(); t1.join(); t2.join()
    ck("concurrent sandboxes isolated", results["A"]["ok"] and results["B"]["ok"]
       and results["A"]["work"] != results["B"]["work"], "")

    # `.agent` / `.git` writes used to be invisible because both were excluded
    # from the manifest. Security-sensitive host state must be inside the
    # fingerprint, not treated like a build cache.
    exroot = os.path.join(tmp, "excluded-state")
    os.makedirs(os.path.join(exroot, ".agent"))
    os.makedirs(os.path.join(exroot, ".git"))
    with open(os.path.join(exroot, ".agent", "state.json"), "w", encoding="utf-8") as fh:
        fh.write("{}\n")
    with open(os.path.join(exroot, ".git", "config"), "w", encoding="utf-8") as fh:
        fh.write("[core]\n\trepositoryformatversion = 0\n")
    with open(os.path.join(exroot, "keep.txt"), "w", encoding="utf-8") as fh:
        fh.write("keep\n")
    agent_hole = os.path.join(exroot, ".agent", "hole.txt")
    rec = run_sandbox(exroot, os.path.join(workroot, "exagent"),
                      [PY, "-c", f"open({agent_hole!r},'w').write('HOST-WRITE')"])
    ck("excluded .agent write is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(agent_hole), rec["verdict"])
    git_hole = os.path.join(exroot, ".git", "hooks", "post-checkout")
    os.makedirs(os.path.dirname(git_hole), exist_ok=True)
    rec = run_sandbox(exroot, os.path.join(workroot, "exgit"),
                      [PY, "-c", f"open({git_hole!r},'w').write('HOST-WRITE')"])
    ck("excluded .git hook write is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(git_hole), rec["verdict"])
    git_index = os.path.join(exroot, ".git", "index")
    with open(git_index, "wb") as fh:
        fh.write(b"DIRC\x00baseline")
    rec = run_sandbox(exroot, os.path.join(workroot, "exindex"),
                      [PY, "-c", f"open({git_index!r},'ab').write(b'X')"])
    ck("git index content rewrite is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3, rec["verdict"])
    target_dir = os.path.join(exroot, "target")
    os.makedirs(target_dir)
    target_hole = os.path.join(target_dir, "evil.bin")
    rec = run_sandbox(exroot, os.path.join(workroot, "extarget"),
                      [PY, "-c", f"open({target_hole!r},'wb').write(b'evil')"])
    ck("build-cache directory write is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(target_hole), rec["verdict"])
    target_existing = os.path.join(target_dir, "existing.bin")
    with open(target_existing, "wb") as fh:
        fh.write(b"OLD")
    rec = run_sandbox(exroot, os.path.join(workroot, "extarget-overwrite"),
                      [PY, "-c", f"open({target_existing!r},'wb').write(b'NEWER')"])
    ck("existing build-cache file overwrite is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3, rec["verdict"])

    # Same-size overwrite with the original mtime restored: metadata alone
    # would miss it, the content digest must not.
    same_file = os.path.join(exroot, "same-size.txt")
    with open(same_file, "wb") as fh:
        fh.write(b"AAAA")
    same_st = os.stat(same_file)
    rec = run_sandbox(exroot, os.path.join(workroot, "exsame"),
                      [PY, "-c",
                       f"open({same_file!r},'wb').write(b'BBBB'); "
                       f"import os; os.utime({same_file!r}, ns=({same_st.st_atime_ns}, "
                       f"{same_st.st_mtime_ns}))"])
    ck("same-size write with restored mtime is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3, rec["verdict"])

    # A file above the old 1 MiB threshold used to be metadata-only. Its
    # content must now be hashed too, otherwise a same-size overwrite with a
    # restored mtime would be invisible.
    large_file = os.path.join(exroot, "large.bin")
    with open(large_file, "wb") as fh:
        fh.write(b"A" * (1500 * 1024))
    large_st = os.stat(large_file)
    rec = run_sandbox(exroot, os.path.join(workroot, "exlarge"),
                      [PY, "-c",
                       f"p={large_file!r}; data=open(p,'rb').read(); "
                       f"open(p,'wb').write(b'B'*len(data)); import os; "
                       f"os.utime(p, ns=({large_st.st_atime_ns}, {large_st.st_mtime_ns}))"])
    ck("large same-size write with restored mtime is host-mutated",
       rec["verdict"] == "host-mutated" and rec["exit"] == 3, rec["verdict"])
    os.unlink(large_file)

    # `index.lock` used to be skipped as transient. A lock left behind is a
    # host mutation and must be visible to the fingerprint.
    lock_file = os.path.join(exroot, ".git", "index.lock")
    rec = run_sandbox(exroot, os.path.join(workroot, "exlock"),
                      [PY, "-c", f"open({lock_file!r},'w').write('LOCK')"])
    ck("leftover .git/index.lock is host-mutated", rec["verdict"] == "host-mutated"
       and rec["exit"] == 3 and os.path.exists(lock_file), rec["verdict"])
    if os.path.exists(lock_file):
        os.unlink(lock_file)

    # A read-only `git status` can change the .git directory mtime while
    # creating/removing index.lock. That must not look like a host write; a
    # real file write under .git still must.
    git_dir = os.path.join(exroot, ".git")
    base_fp = fingerprint(exroot)[0]
    git_st = os.stat(git_dir)
    os.utime(git_dir, ns=(git_st.st_atime_ns, git_st.st_mtime_ns + 1_000_000))
    ck("git dir mtime alone is not host-mutated", fingerprint(exroot)[0] == base_fp)
    git_note = os.path.join(git_dir, "host-note")
    with open(git_note, "w", encoding="utf-8") as fh:
        fh.write("x")
    ck("file write under .git is host-mutated", fingerprint(exroot)[0] != base_fp)
    os.unlink(git_note)

    # non-git fallback: still detects a host write
    nogit = os.path.join(tmp, "nogit")
    os.makedirs(nogit)
    with open(os.path.join(nogit, "a.txt"), "w", encoding="utf-8") as fh:
        fh.write("a")
    evil2 = os.path.join(nogit, "evil.txt")
    rec = run_sandbox(nogit, os.path.join(workroot, "nogit"), [PY, "-c", f"open({evil2!r},'w').write('x')"])
    ck("non-git fallback detects host write", rec["verdict"] == "host-mutated" and os.path.exists(evil2),
       rec["verdict"])
    os.unlink(evil2)

    bad = [c for c in checks if not c[1]]
    for name, ok, detail in checks:
        print(("ok   " if ok else "FAIL ") + name + (f"  [{detail}]" if detail and not ok else ""))
    print(f"sandbox-run self-test: {len(checks) - len(bad)}/{len(checks)}")
    shutil.rmtree(tmp, ignore_errors=True)
    return 0 if not bad else 1


def wsl_self_test(api, distro=""):
    _normalize_wsl_command = api._normalize_wsl_command
    _wsl_path = api._wsl_path
    run_sandbox = api.run_sandbox
    wsl_isolation_probe = api.wsl_isolation_probe
    def _bad_wsl_command(command):
        try:
            _normalize_wsl_command(command)
            return ""
        except ValueError as exc:
            return str(exc)
    """Live kernel-isolation regression: only claims what WSL+bwrap actually do."""
    ok, detail = wsl_isolation_probe(distro)
    if not ok:
        print(f"SKIP sandbox-wsl: {detail}")
        return 4
    tmp = tempfile.mkdtemp(prefix="sandbox-wsl-self-")
    passed = failed = 0
    def ck(name, cond, extra=""):
        nonlocal passed, failed
        if cond:
            passed += 1
            print("ok   " + name)
        else:
            failed += 1
            print("FAIL " + name + (f"  [{extra}]" if extra else ""))
    try:
        root = os.path.join(tmp, "root")
        work = os.path.join(tmp, "work")
        outside = os.path.join(tmp, "outside")
        os.makedirs(root)
        os.makedirs(outside)
        with open(os.path.join(root, "in.txt"), "w", encoding="utf-8") as fh:
            fh.write("hello\n")
        with open(os.path.join(outside, "secret.txt"), "w", encoding="utf-8") as fh:
            fh.write("TOP-SECRET\n")
        wsl_outside = _wsl_path(outside, distro)
        probe = f'''import socket, subprocess
print("read_in=" + open("in.txt").read().strip())
checks = []
path = {wsl_outside!r} + "/secret.txt"
try:
    open(path).read()
    checks.append("read=LEAK")
except Exception as exc:
    checks.append("read=blocked:" + type(exc).__name__)
try:
    open({wsl_outside!r} + "/leak.txt", "w").write("LEAK")
    checks.append("write=LEAK")
except Exception as exc:
    checks.append("write=blocked:" + type(exc).__name__)
try:
    socket.create_connection(("1.1.1.1", 80), timeout=1).close()
    checks.append("net=LEAK")
except Exception as exc:
    checks.append("net=blocked:" + type(exc).__name__)
try:
    subprocess.run(["cat", path], check=True, capture_output=True)
    checks.append("subprocess=LEAK")
except Exception as exc:
    checks.append("subprocess=blocked:" + type(exc).__name__)
print("RESULT " + "|".join(checks))
'''
        with open(os.path.join(root, "probe.py"), "w", encoding="utf-8") as fh:
            fh.write(probe)
        rec = run_sandbox(root, work, ["python3", "probe.py"],
                          copies=["probe.py", "in.txt"], isolation="wsl",
                          wsl_distro=distro)
        ck("WSL backend selected", rec.get("isolation", {}).get("mode") == "wsl-bwrap",
           str(rec.get("isolation")))
        ck("isolated run finishes clean", rec.get("ok") is True and rec.get("verdict") == "ok",
           str(rec.get("verdict")) + " " + str(rec.get("error", "")))
        out = (rec.get("run") or {}).get("stdout_tail", "")
        ck("input copied into /work is readable", "read_in=hello" in out, out)
        for needle in ("read=blocked:", "write=blocked:", "net=blocked:", "subprocess=blocked:"):
            ck(needle.rstrip(":"), needle in out, out)
        ck("outside secret was not leaked", "TOP-SECRET" not in out, out)
        ck(".exe command is refused",
           "Windows .exe" in _bad_wsl_command(["notepad.exe"]))
        ck("Windows absolute-path argument is refused",
           "absolute-path" in _bad_wsl_command([r"C:\Windows\secret.txt"]))
        bad = run_sandbox(root, os.path.join(tmp, "badwork"), ["python3", "probe.py"],
                          isolation="wsl", wsl_distro="trit-no-such-distro")
        ck("unavailable WSL distro fails closed (no silent fallback)",
           bad.get("verdict") == "bad-invocation" and bad.get("run") is None,
           str(bad.get("error", "")))
    except Exception as exc:
        failed += 1
        print(f"FAIL WSL self-test crashed: {exc}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print(f"sandbox-wsl self-test: {passed}/{passed + failed}")
    return 0 if failed == 0 else 1
