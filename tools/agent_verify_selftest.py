"""Self-test assertions for agent_verify's pure helpers."""

import hashlib
import json
import os
import tempfile

from agent_verify_io import int_or, journal_changes, repo_relative
from agent_verify_receipt import (
    canon,
    compact_view,
    diff_views,
    file_hash,
    policy_evidence,
    rebuild_from_delta,
    receipt_view,
    value_hash,
    write_view,
)


def run_selftest():
    passed = 0
    def ck(name, cond, detail=""):
        nonlocal passed
        if cond:
            passed += 1
            print(f"ok   {name}")
        else:
            print(f"FAIL {name}: {detail}")

    ck("int_or distinguishes empty from zero",
       int_or("", 7) == 7 and int_or("0", 7) == 0)
    with tempfile.TemporaryDirectory() as td:
        root = os.path.join(td, "root")
        os.makedirs(root)
        rel, bad = repo_relative(root, [
            "a.txt", os.path.join(root, "sub", "b.py"),
            os.path.join(td, "outside.txt")])
        ck("repo_relative normalizes and flags outside paths",
           rel == ["a.txt", "sub/b.py"] and len(bad) == 1)
        changes = journal_changes([
            "noise", "journal: added a.txt", "journal: modified sub/b.py"])
        ck("journal_changes extracts changed paths",
           changes == ["a.txt", "sub/b.py"])
        view = {"x": "中文", "b": 2, "a": 1}
        path = os.path.join(td, "view.json")
        write_view(path, view, False)
        raw = open(path, "rb").read()
        ck("write_view stays pure ASCII and round-trips",
           all(b < 128 for b in raw)
           and json.loads(raw.decode("ascii")) == view)
        compact_path = os.path.join(td, "compact.json")
        write_view(compact_path, view, True)
        ck("compact write is exactly one line",
           open(compact_path, "rb").read().count(b"\n") == 1)
        ck("canon is sorted and ASCII-escaped",
           canon(view) == "{\"a\":1,\"b\":2,\"x\":\"\\u4e2d\\u6587\"}")
        ck("value_hash matches canonical digest",
           value_hash(view)
           == hashlib.sha256(canon(view).encode()).hexdigest().upper())

    allow_lines = [
        "policy: OK allowed: command reads or executes",
        "policy: allow (workspace-write, network=off)",
        "policy: WARN write allowed inside workspace",
    ]
    kept = policy_evidence(allow_lines, 0)
    ck("policy_evidence drops allow boilerplate",
       kept == [allow_lines[2]])
    kept2 = policy_evidence(allow_lines + ["policy: DENY deletion"], 1)
    ck("policy_evidence keeps evidence on non-zero",
       "policy: DENY deletion" in kept2 and len(kept2) == 3)

    doc = {
        "root": "/r", "lang": "python", "profile": "workspace-write",
        "verdict": "ok", "exit": 0, "changes": [],
        "steps": [{"step": "s1", "verdict": "ok", "exit": 0,
                   "seconds": 0.1, "output": "x"}],
        "run": [{"command": "c", "exit": 0, "seconds": 0.2, "tail": "t"}],
        "budget": {"declared": 10, "gate": "ok", "source": "flag",
                   "recorded_tokens": 1, "remaining": 9},
        "at": "t1",
    }
    v1 = receipt_view(doc)
    v2 = receipt_view(dict(doc, at="t2"))
    s1 = json.dumps(v1, ensure_ascii=True, separators=(",", ":"))
    s2 = json.dumps(v2, ensure_ascii=True, separators=(",", ":"))
    common = len(os.path.commonprefix([s1, s2]))
    ck("receipt keeps stable head before volatile tail",
       list(v1.keys())[0] == "root" and list(v1.keys())[-1] == "volatile"
       and "seconds" not in v1["steps"][0]
       and v1["volatile"]["steps_seconds"] == [0.1])
    head_end = s1.index(',"volatile":')
    ck("volatile change stays behind the stable head",
       s1[:head_end] == s2[:head_end] and common > head_end)
    compact = compact_view(doc, doc["steps"])
    ck("compact view keeps routing and drops evidence",
       "verdict" in compact and "output" not in compact["steps"][0]
       and compact["run"] == [{"command": "c", "exit": 0}])

    with tempfile.TemporaryDirectory() as td:
        prev = {"root": "r", "settings": {"a": 1, "b": 2},
                "same": "x", "gone": "g"}
        new = {"root": "r", "settings": {"a": 1, "b": 3, "c": 4},
               "same": "x", "at": "t"}
        prev_path = os.path.join(td, "prev.json")
        write_view(prev_path, prev, False)
        digest = file_hash(prev_path)
        delta = diff_views(prev, new)
        delta.update({"delta": True, "schema": "av-delta/1", "mode": "full",
                      "against": digest, "key_order": list(new.keys())})
        rebuilt = rebuild_from_delta(delta, prev, digest)
        ck("delta rebuild reconstructs the new view",
           canon(rebuilt) == canon(new))
        ok = False
        try:
            rebuild_from_delta(dict(delta, against="0" * 64), prev, digest)
        except ValueError:
            ok = True
        ck("delta rejects a wrong base digest", ok)
        bad_delta = json.loads(json.dumps(delta))
        bad_delta["unchanged"]["same"] = "0" * 64
        ok2 = False
        try:
            rebuild_from_delta(bad_delta, prev, digest)
        except ValueError:
            ok2 = True
        ck("delta rejects a tampered unchanged hash", ok2)

    total = 15
    print(f"agent-verify self-test: {passed}/{total}")
    return 0 if passed == total else 1
