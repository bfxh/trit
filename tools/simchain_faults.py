"""simchain 的 corrupt / concurrent 故障族：注入损坏并验证各存储的 fail-closed 边界。"""

from __future__ import annotations

import json
import os
import subprocess
import threading


def build_faults(api):
    CORRUPT_MODES = api.CORRUPT_MODES
    CORRUPT_STORES = api.CORRUPT_STORES
    JOURNAL = api.JOURNAL
    RESUME = api.RESUME
    TASK = api.TASK
    attest_entries_of = api.attest_entries_of
    build_fixture = api.build_fixture
    chain = api.chain
    check_attest = api.check_attest
    check_changes = api.check_changes
    check_journal = api.check_journal
    check_ledger = api.check_ledger
    check_lock_recovery = api.check_lock_recovery
    check_receipt = api.check_receipt
    check_resume = api.check_resume
    combined = api.combined
    has_traceback = api.has_traceback
    load_json = api.load_json
    proc_tree = api.proc_tree
    quarantine_entries = api.quarantine_entries
    rng_for = api.rng_for
    tool = api.tool

    # ---------------------------------------------------------------- family: corrupt

    def flip_byte(data, pos):
        delta = (1, 2, 4, 8, 16, 32, 64)[data[pos] % 7]
        return data[:pos] + bytes([data[pos] ^ delta]) + data[pos + 1:]


    def structural_positions(data):
        return [i for i, b in enumerate(data) if b in b'{}[]:,"']


    def inject_corrupt(scen, target, mode, rng):
        """Apply the seeded corruption; return the fault descriptor. For the cost ledger's
        byte flip the flip targets structural bytes and walks them in a seeded order until
        the document actually breaks or a parsed value actually changes: a flip that is a
        parsed no-op (JSON whitespace) tests nothing, and this ledger has no hash chain to
        catch the rest -- the boundary the module docstring states."""
        paths = {"journal-manifest": scen["manifest"], "attest-chain": scen["attest_path"],
                 "cost-ledger": scen["ledger_path"], "resume-session": scen["session"]}
        path = paths[target]
        raw = open(path, "rb").read()
        if mode == "bad-json":
            open(path, "wb").write(b"{bad json\n")
            return {"store": target, "mode": mode, "note": "whole-file overwrite"}
        if mode == "half-line":
            if target == "attest-chain":
                open(path, "ab").write(b'{"seq": 9, "payl')
                return {"store": target, "mode": mode, "note": "partial jsonl tail, no newline"}
            cut = max(1, int(len(raw) * 0.55))
            open(path, "wb").write(raw[:cut])
            # dimensionless note: the absolute byte derives from file size, and file size
            # carries wall-clock digits (ledger wall_s) -- recording it would leak wall
            # noise into a report that must be byte-identical across same-seed runs
            return {"store": target, "mode": mode, "note": "truncated at 55% of bytes"}
        # bit-flip
        if target == "cost-ledger":
            pos_list = structural_positions(raw)
            rng.shuffle(pos_list)
            for pos in pos_list:
                trial = flip_byte(raw, pos)
                try:
                    doc = json.loads(trial.decode("utf-8-sig"))
                    entries = doc.get("entries") if isinstance(doc, dict) else None
                    old = json.loads(raw.decode("utf-8-sig")).get("entries")
                    if entries == old:
                        continue  # parsed no-op: try the next structural byte
                    open(path, "wb").write(trial)
                    return {"store": target, "mode": "bit-flip", "note": "value flip, still valid json"}
                except (ValueError, UnicodeDecodeError):
                    open(path, "wb").write(trial)
                    return {"store": target, "mode": "bit-flip", "note": "structural flip, breaks json"}
            return {"store": target, "mode": "bit-flip", "note": "no effective structural byte"}
        pos = rng.randrange(len(raw))
        open(path, "wb").write(flip_byte(raw, pos))
        return {"store": target, "mode": mode, "note": "byte flip applied (position in fault log only)"}


    def scen_corrupt(seed, base, violations):
        scen = build_fixture(base)
        rng = rng_for(seed, "corrupt")
        r = chain(scen, "rc-corrupt.json", scen["plan_fast"])
        if r[0] != 0:
            violations.append(f"setup-chain-failed:exit-{r[0]}")
            return {"store": "-", "mode": "-", "chain": "failed"}
        receipt = check_receipt(scen, "rc-corrupt.json", violations)
        # changes re-verification runs BEFORE the fault injection: the receipt's claims
        # were made against the pre-fault tree, and a resume-session corruption would
        # legitimately change the tree under -Root after this point
        check_changes(scen, "rc-corrupt.json", violations)
        pre_attest = attest_entries_of(scen["attest_path"]) or []
        pre_ledger = (load_json(scen["ledger_path"]) or {}).get("entries", [])
        fault = inject_corrupt(scen, rng.choice(CORRUPT_STORES), rng.choice(CORRUPT_MODES), rng)
        a = check_attest(scen, violations)
        j = check_journal(scen, violations)
        d = check_ledger(scen, violations)
        res = check_resume(scen, violations)
        lock = check_lock_recovery(scen, violations, scen["plan_fast"])
        if lock.get("lock_left"):
            violations.append("lock-left-after-clean-chain")

        # per-store expectations (fail-closed or verified-prefix, never silent)
        store, mode = fault["store"], fault["mode"]
        if store == "attest-chain":
            post = attest_entries_of(scen["attest_path"]) or []
            prefix = post == pre_attest[:len(post)]
            # prefix discipline: whatever the loader LEAVES BEHIND must be a prefix of the
            # pre-fault book. A bit flip that stays parseable is expected to CHANGE content
            # (that is what the fault is) -- the invariant there is an explicit refusal, so
            # prefix only binds when verify passed or the recovery scan repaired the tail.
            if not prefix and a.get("exit") == 0:
                violations.append("attest-prefix-broken")
            if a.get("recovered") and not prefix:
                violations.append("recovery-fabricated-entries")
            if mode == "bad-json" and a.get("exit") == 0:
                violations.append("attest-silent-bad-book")
            if mode == "bit-flip" and a.get("exit") == 0 and not a.get("recovered"):
                # the only legitimate pass-through is a flip that changed no parsed field
                if post != pre_attest:
                    violations.append("attest-silent-bad-book")
            if mode == "half-line" and not a.get("recovered"):
                violations.append("attest-tail-not-recovered")
            if a.get("recovered") and not quarantine_entries(scen):
                violations.append("attest-recovery-without-quarantine")
            outcome_attest = {"exit": a.get("exit"), "recovered": a.get("recovered", False),
                              "prefix_ok": prefix}
        else:
            outcome_attest = {"exit": a.get("exit"), "recovered": a.get("recovered", False)}

        if store == "cost-ledger":
            post_doc = load_json(scen["ledger_path"])
            post = (post_doc or {}).get("entries", [])
            prefix = post == pre_ledger[:len(post)]
            gap = None
            if post and not prefix and mode == "bit-flip":
                gap = "value-flip-undetected"  # documented boundary: no hash chain on this book
            if not prefix and gap is None:
                violations.append("ledger-prefix-broken")
            if mode == "bad-json" and d.get("exit") == 0:
                violations.append("ledger-silent-bad-book")
            if mode == "half-line" and d.get("exit") == 0 and not d.get("recovered"):
                violations.append("ledger-tail-not-recovered")
            if d.get("recovered") and not quarantine_entries(scen):
                violations.append("ledger-recovery-without-quarantine")
            outcome_ledger = {"exit": d.get("exit"), "recovered": d.get("recovered", False),
                              "prefix_ok": prefix, "gap": gap}
        else:
            outcome_ledger = {"exit": d.get("exit"), "recovered": d.get("recovered", False)}

        if store == "journal-manifest":
            if j["exit"] == 0:
                rr = tool([JOURNAL, "-Mode", "restore", "-Root", scen["root"],
                           "-Store", scen["store"]])
                if has_traceback(rr):
                    violations.append("restore-traceback")
                if rr[0] != 0:
                    violations.append(f"manifest-claims-ok-but-restore-exit:{rr[0]}")
                outcome_journal = {"exit": 0, "restore": rr[0]}
            else:
                outcome_journal = {"exit": j["exit"], "loss_reported": True}
        else:
            outcome_journal = {"exit": j["exit"]}

        if store == "resume-session":
            if res["exit"] == 2:
                rb = tool([RESUME, "begin", TASK, "-Root", scen["root"]])
                if rb[0] != 2 or has_traceback(rb):
                    violations.append(f"resume-begin-overwrote-corrupt:{rb[0]}")
            outcome_resume = {"exit": res["exit"]}
        else:
            outcome_resume = {"exit": res["exit"]}

        return {"store": store, "mode": mode, "note": fault["note"], "receipt": receipt,
                "attest": outcome_attest, "ledger": outcome_ledger,
                "journal": outcome_journal, "resume": outcome_resume}


    # ---------------------------------------------------------------- family: concurrent

    def scen_concurrent(seed, base, violations):
        scen = build_fixture(base)
        procs = {}
        def launch(idx):
            procs[idx] = chain(scen, f"rc-conc-{idx}.json", scen["plan_fast"], wait=False)
        t1 = threading.Thread(target=launch, args=(1,))
        t2 = threading.Thread(target=launch, args=(2,))
        t1.start(); t2.start(); t1.join(); t2.join()
        outs = {}
        for idx, p in procs.items():
            try:
                o, e = p.communicate(timeout=180)
            except subprocess.TimeoutExpired:
                # 卡住的 agent_verify 会带着一整串 gate 子进程；只 kill 直接子进程的话
                # 它们继续在台上跑，把后面场景的台账/锁状态一起搅脏。
                proc_tree.kill_tree(p)
                o, e = p.communicate()
                o = (o or "") + "\n[timeout after 180s, process tree killed]"
            outs[idx] = (p.returncode, o or "", e or "")
        codes = sorted(idx for idx, r in outs.items() if r[0] == 0)
        if len(codes) != 1:
            violations.append(f"concurrent-winners:{[r[0] for r in outs.values()]}")
        loser = next((idx for idx, r in outs.items() if r[0] != 0), None)
        winner = next((idx for idx, r in outs.items() if r[0] == 0), None)
        loser_refused = False
        if loser is not None:
            # the refusal names the dirty-state evidence on stdout; the verdict string
            # lives in the loser's receipt (agent_verify emits one even on refusal)
            ldoc = load_json(os.path.join(scen["base"], f"rc-conc-{loser}.json"))
            loser_refused = ("chain.lock" in combined(outs[loser])
                             and ldoc is not None
                             and ldoc.get("verdict") == "refused by chain lock")
            if not loser_refused:
                violations.append(f"loser-not-lock-refused:{outs[loser][0]}")
        wdoc = load_json(os.path.join(scen["base"], f"rc-conc-{winner}.json")) if winner else None
        if wdoc is None:
            violations.append("winner-receipt-missing-or-partial")
        if has_traceback(outs[1]) or has_traceback(outs[2]):
            violations.append("concurrent-traceback")
        a = check_attest(scen, violations)
        d = check_ledger(scen, violations)
        j = check_journal(scen, violations)
        check_resume(scen, violations)
        if os.path.exists(scen["lock"]):
            violations.append("lock-left-after-concurrent")
        if j["exit"] != 0:
            violations.append(f"concurrent-snapshot-lost:{j['exit']}")
        return {"one_winner": len(codes) == 1, "loser_refused": loser_refused,
                "winner_receipt": wdoc is not None, "attest": a["exit"],
                "ledger": d["exit"], "journal": j["exit"]}

    return {
        "flip_byte": flip_byte,
        "structural_positions": structural_positions,
        "inject_corrupt": inject_corrupt,
        "scen_corrupt": scen_corrupt,
        "scen_concurrent": scen_concurrent,
    }
