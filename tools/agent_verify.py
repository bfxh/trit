#!/usr/bin/env python3
"""agent-verify: the single entry point that chains preflight -> policy -> run -> journal.

    agent_verify.py -Root D:\\proj -Changed src/a.rs -Lang rust -Profile workspace-write
    agent_verify.py -Root D:\\proj -Changed pkg/core.py -Lang python -DryRun

Why one entry point: four scripts that each do one thing correctly still fail as a system if
the caller has to remember the order. The order IS the safety property --

    memory-brief  (what this project already knows)
    timeline-due  (which temporary problems have come due)
    preflight     (nothing is broken before we start)
    budget gate   (declared-empty budget suspends BEFORE run -- see below)
    affected      (the subset, only if it carries a proof)
    policy        (we are allowed to run this at all)
    constraints   (this change is allowed at all)
    alignment     (goal -> requirement -> artifact/evidence/change graph)
    journal-begin (we can prove and undo what it writes)
    run           (only now; with --caps each command is wrapped by run_caps.py)
    journal-end   (what it actually wrote)
    alignment-post (actual writes still match the declared graph; no drift)
    memory-note   (a durable, evidenced trace)
    timeline-record (a failure is a problem with a timestamp)

Budget gate (declaration-based, honestly): the tool layer CANNOT measure model-side
token usage, so --budget-token N is the caller's declared remaining budget. A declared
value <= 0 suspends the whole run before anything executes (verdict "suspended (budget)
before run"), records the session as censored in resume.py -- censoring is not failure
-- and prints the continuation block. The gate fires only when the flag is given.

Cost accounting (the chain is a ledger CLIENT, never a meter): after journal-end every
run command's wall-clock is appended to <Store>/cost-ledger.json under a command-level
key (+ --agent-id when given), plus one overhead entry so ledger totals equal chain
wall. Tokens are recorded only when the caller declares them (--spent-token N = model
side usage the harness measured; the tool layer cannot measure it). The budget gate
then reads the same ledger: remaining = declared - recorded tokens of this session
scope (task-id or agent-id); with no token records the gate stays pure declaration --
recorded wall never substitutes for tokens (ledger.py keeps the two columns apart on
purpose). costprobe keeps its own measurement surface (measure-in-place, fail-closed,
one-mtime, derived totals); the chain does not call it and does not alter it -- the
chain is only another ledger WRITER, same accounting rule: totals derived, never
accumulated.

Chain lock: the chain takes <Root>/.journal/chain.lock (O_CREAT|O_EXCL) for its whole
life. A second chain on the same root refuses (fail-closed, verdict "refused by chain
lock") instead of racing journal-begin. The lock is released via atexit on every
normal exit; a killed process leaves it behind ON PURPOSE -- the leftover lock plus
the surviving .journal snapshot is the dirty-state marker the next run diagnoses.

Compact receipt (--compact, opt-in -- full stays the default and the audit artifact):
a single-line machine JSON with the routing fields (verdict/exit/proven), one entry
per step (step, verdict, exit), one per run command (command, exit), plus budget
numbers / cost / agent_id / changes count. Free-text evidence is dropped, which is
where the order of magnitude goes; subagents each pass --agent-id and get their own
compact receipt and their own ledger lines.

Prefix-stable serialization (industry prompt caching: MLSys'24 Prompt Cache
arXiv:2311.04934, EuroSys'25 CacheBlend -- providers discount cached input 50-90%
and agentic deployments report 41-80% API-cost savings, but a hit depends on the
ARTIFACT's prefix stability). So both receipt modes are written deterministic and
prefix-stable: fixed key order, stable fields first, and every per-run volatile
value (timestamp, wall clocks, per-step/per-run seconds, budget/attest/cost state)
re-homed into one tail `volatile` segment -- nothing is dropped, fields only move
(步骤/命令判定信息一个不删). Two consecutive runs of the same task then share the
longest possible byte prefix, and bench_orchestration.py measures that LCP share.
Honest boundary: the tool layer builds the cacheable prefix; whether the provider
honors it with a discount is the provider's decision and cannot be measured locally.
Task-identity fields (root/changed/agent_id) are stable across a task's runs and
stay in the stable head; the volatile segment is the per-run machine state.

Parallel gates (--parallel-gates, opt-in -- serial stays the default): affected, policy
and constraints are read-only classifiers with no shared state, so they run
concurrently (policy also fans out per command); receipt steps are recorded in chain
order and refusals are evaluated in chain order, so verdict, exit and receipt shape
match the serial run exactly. The write side (journal-begin, run, journal-end) is
NEVER parallel. Deliberately not parallelized: preflight/budget/checks (order
semantics), and any gate that ever grows shared state must go back to serial.

Caps (--caps): each run command executes under run_caps.py kernel-level resource caps
(memory / process count on Windows, RLIMIT_AS on POSIX). That is a runaway limiter, NOT
a security boundary: no filesystem/network isolation, no defense against deliberate
escape. policy pre-classifies commands to stop misuse; run-caps bounds the damage if a
permitted command runs away. One gates, the other contains.

A run command that fails with --task-id records itself unproven and suspends the
session (reason=manual); the verdict stays "command failed" and the receipt only gains
appended fields.

If a caller skips one, no individual script can tell. So the chain is the deliverable, and
every step's decision is written into one receipt that can be audited afterwards.

The receipt is written last and in pure ASCII: a machine artifact must survive any reader,
including one that decodes bytes as ANSI.

Exit codes: 0 all good; 1 a guard refused or the command failed; 2 bad invocation.

Ported from agent-verify.ps1. Steps now call the python implementations directly (one less
process spawn, and no dependency on whichever PowerShell is on PATH).
"""


import atexit
import json
import os
import sys
import time
from datetime import datetime

# tools/signal.py shadows the stdlib `signal` module when this script is run as
# `python tools/agent_verify.py`. Load stdlib signal and subprocess with the
# script dir off sys.path, then restore it for the local tool modules. Without
# this, POSIX timeout/kill paths resolve tools/signal.py and crash on SIGKILL.
_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if sys.path and os.path.abspath(sys.path[0]) == _SCRIPT_DIR:
    del sys.path[0]
import signal as _stdlib_signal  # noqa: F401 - shadow guard, keeps stdlib in sys.modules
import subprocess
if _SCRIPT_DIR not in sys.path:
    sys.path.insert(0, _SCRIPT_DIR)

import agent_settings  # same tools directory; user/project settings resolution
from agent_verify_audits import run_alignment_gate, run_claims_gates, run_stability_gate
from agent_verify_classifiers import run_classifiers
from agent_verify_context import VerifyContext
from agent_verify_execution import execute_chain, run_dry_run
from agent_verify_io import int_or
from agent_verify_pre_gates import (
    run_budget_gate,
    run_checks_gate,
    run_claim_gate,
    run_early_steps,
    run_handoff_gate,
    run_security_gate,
    run_task_gate,
)
from agent_verify_receipt import emit_receipt, rebuild_receipts
from agent_verify_selftest import run_selftest
from agent_verify_spec import CAPS_NOTE, HELP, LANGS, MACHINE_PATH_RX, PROFILES
from agent_verify_store import acquire_chain_lock, release_chain_lock


def parse_args(argv):
    out = {"root": "", "changed": [], "lang": "", "profile": "workspace-write",
           "settings": "", "allow_network": False, "dry_run": False, "receipt": "",
           "store": "", "plan": "", "allow": [], "agent_id": "", "spent_token": "",
           "compact": False, "brief": False, "model_receipt": "",
           "security": False, "security_mode": "",
           "alignment": "", "alignment_lenient": False,
           "stability": "", "no_stability": False,
           "parallel_gates": False, "claims_file": "", "claims_receipts": [],
           "claim_gate": False, "claim_who": "", "claims_ledger": "", "handoff": "",
           "task_card": "", "task_evidence": "",
           "second_opinion": False, "no_derivations": False, "delta": False,
           "against": "", "rebuild": "", "delta_full": "", "out": "",
           "gate_deadline_affected": "600", "gate_deadline_policy": "600",
           "gate_deadline_constraints": "600", "_given": set()}
    i = 0
    while i < len(argv):
        a = argv[i]
        if not a.startswith("-"):
            i += 1
            continue
        name = a.lstrip("-").lower()
        # Boolean flags must be listed here: a bool flag that falls through to the
        # value-branch swallows the NEXT argument as its value (--caps -Root ... would
        # parse -Root as the caps value).
        if name in ("brief", "security"):
            out["brief" if name == "brief" else "security"] = True
            out["_given"].add(name)
            i += 1
            continue
        if name in ("dryrun", "allownetwork", "caps", "compact", "secondopinion",
                    "second-opinion", "derivations", "noderivations", "no-derivations",
                    "delta", "claimgate", "claim-gate"):
            # --derivations is the default-on no-op; --no-derivations opts out of the
            # mre re-execution pass (legacy single-source shape).
            out["no_derivations"] = name in ("noderivations", "no-derivations")
            out["dry_run" if name == "dryrun"
                else "allow_network" if name == "allownetwork"
                else "caps" if name == "caps"
                else "compact" if name == "compact"
                else "delta" if name == "delta"
                else "claim_gate" if name in ("claimgate", "claim-gate")
                else "second_opinion"] = True
            out["_given"].add("compact" if name == "compact" else name)
            i += 1
            continue
        if name == "parallelgates" or name == "parallel-gates":
            out["parallel_gates"] = True
            out["_given"].add("parallel_gates")
            i += 1
            continue
        if name in ("alignment-lenient", "alignmentlenient"):
            out["alignment_lenient"] = True
            out["_given"].add("alignment_lenient")
            i += 1
            continue
        if name in ("no-stability", "nostability"):
            out["no_stability"] = True
            out["_given"].add("no_stability")
            i += 1
            continue
        val = argv[i + 1] if i + 1 < len(argv) else ""
        if name == "changed":
            out["changed"].extend([x for x in val.split(",") if x.strip()])
        elif name == "allow":
            out["allow"].extend([x for x in val.replace(",", " ").split() if x])
        elif name in ("claims-receipts", "claimsreceipts"):
            out["claims_receipts"].extend([x for x in val.split(",") if x.strip()])
        else:
            key = {"root": "root", "lang": "lang", "profile": "profile", "receipt": "receipt",
                   "store": "store", "plan": "plan", "agent-id": "agent_id",
                   "agentid": "agent_id", "spent-token": "spent_token",
                   "spenttoken": "spent_token", "claims-file": "claims_file",
                   "claimsfile": "claims_file", "delta-full": "delta_full",
                   "deltafull": "delta_full", "claim-who": "claim_who",
                   "claimwho": "claim_who", "claims-ledger": "claims_ledger",
                   "claimsledger": "claims_ledger", "handoff": "handoff",
                   "task-card": "task_card", "taskcard": "task_card",
                   "task-evidence": "task_evidence", "taskevidence": "task_evidence",
                   "model-receipt": "model_receipt", "modelreceipt": "model_receipt",
                   "settings": "settings", "settings-file": "settings", "settingsfile": "settings",
                   "security-mode": "security_mode", "securitymode": "security_mode",
                   "alignment": "alignment", "stability": "stability",
                   "gate-deadline-affected": "gate_deadline_affected",
                   "gate-deadline-policy": "gate_deadline_policy",
                   "gate-deadline-constraints": "gate_deadline_constraints"}.get(name, name)
            out[key] = val
            out["_given"].add(key)
        i += 2
    return out

def self_test():
    return run_selftest()


def main(argv):
    t_chain_start = time.time()
    if "--self-test" in argv:
        return self_test()
    if "--help" in argv or "-h" in argv:
        print(HELP)
        return 0
    a = parse_args(argv)
    if a.get("rebuild"):
        if not a.get("against"):
            print("agent-verify: --rebuild needs --against <prev-receipt> (fail-closed: "
                  "a delta without its base cannot be verified)")
            return 2
        return rebuild_receipts(a["rebuild"], a["against"], a.get("out", ""))
    if a.get("against") and not a.get("delta"):
        print("agent-verify: --against only carries meaning with --delta or --rebuild")
        return 2
    if a.get("delta") and not a.get("against"):
        print("agent-verify: --delta needs --against <prev-receipt> (the diff base is "
              "not optional -- without it nothing is verifiable)")
        return 2
    root_in = a["root"].strip()
    if not root_in or not os.path.isdir(root_in):
        print("agent-verify: -Root 必须是已存在的目录")
        return 2
    # Settings are resolved before validation so a user/project profile can
    # supply defaults, but an explicit CLI flag always wins.  A malformed
    # settings file refuses the run: silently ignoring a typo in a security
    # switch is exactly the failure mode this layer exists to prevent.
    try:
        effective, settings_meta = agent_settings.load_settings(
            root_in, explicit=str(a.get("settings", "")).strip())
    except (OSError, ValueError) as e:
        print(f"agent-verify: 设置不可用（{e}）")
        return 2
    a["_effective_settings"] = effective
    a["_settings_meta"] = settings_meta
    if "profile" not in a["_given"]:
        a["profile"] = str(effective.get("policy_profile", a["profile"]))
    if "compact" not in a["_given"]:
        a["compact"] = bool(effective.get("receipt", {}).get("compact", False))
    if "brief" not in a["_given"]:
        a["brief"] = bool(effective.get("receipt", {}).get("brief", False))
    if "security" not in a["_given"]:
        a["security"] = bool(effective.get("security", {}).get("enabled", False))
    if "security_mode" not in a["_given"]:
        a["security_mode"] = str(effective.get("security", {}).get("mode", "quick"))
    if not a["changed"]:
        print("agent-verify: -Changed 至少要给一个文件")
        return 2
    model_receipt = str(a.get("model_receipt", "")).strip()
    if model_receipt and a.get("receipt") and os.path.abspath(model_receipt) == os.path.abspath(a["receipt"]):
        print("agent-verify: --model-receipt 不能和 -Receipt 同一个路径（审计原文与模型视图必须分开）")
        return 2
    if a["lang"].lower() not in LANGS:
        print(f"agent-verify: -Lang 必须是 {sorted(LANGS)} 之一")
        return 2
    if a["profile"].lower() not in PROFILES:
        print(f"agent-verify: -Profile 必须是 {sorted(PROFILES)} 之一")
        return 2
    agent_id = str(a.get("agent_id", "")).strip()
    if agent_id and MACHINE_PATH_RX.search(agent_id):
        print("agent-verify: --agent-id 带本机绝对路径 -- 回执可能随仓提交，请用仓库相对的 id")
        return 2
    spent_token = None
    if str(a.get("spent_token", "")).strip():
        try:
            spent_token = int(a["spent_token"])
        except ValueError:
            print("agent-verify: --spent-token must be an integer")
            return 2
        if spent_token < 0:
            print("agent-verify: --spent-token must be >= 0 (it is a declaration, not a measurement)")
            return 2
    if a.get("second_opinion") and not a.get("claims_file"):
        print("agent-verify: --second-opinion needs --claims-file (the two sources re-derive a claims set)")
        return 2
    if a.get("claim_gate"):
        claim_who = str(a.get("claim_who", "")).strip()
        if not claim_who:
            print("agent-verify: --claim-gate needs --claim-who <host:session> "
                  "(the claim ledger compares owners literally; --agent-id is a run label, not a claim owner)")
            return 2
        if MACHINE_PATH_RX.search(claim_who):
            print("agent-verify: --claim-who 带本机绝对路径 -- 用规范形 <host:session>（例 qoder:abc12345）")
            return 2
    elif a.get("claim_who") or a.get("claims_ledger"):
        print("agent-verify: --claim-who/--claims-ledger only carry meaning with --claim-gate")
        return 2
    if a.get("handoff"):
        packet = str(a["handoff"]).strip()
        if not os.path.isfile(packet):
            print(f"agent-verify: --handoff 包不存在或读不到：{packet}")
            return 2
    if a.get("no_stability") and str(a.get("stability", "")).strip():
        print("agent-verify: --no-stability 与 --stability 不能同时给（一个禁用自动发现，一个强制清单）")
        return 2

    root = os.path.abspath(root_in)
    lang = a["lang"].lower()
    profile = a["profile"].lower()
    task_id = str(a.get("task-id", "")).strip()
    store = a["store"].strip() or os.path.join(
        os.environ.get("LOCALAPPDATA", os.path.expanduser("~")), "agent-verify",
        root.replace("\\", "_").replace(":", "_"))

    # --- delta base: validated before the chain lock, fail-closed -----------------------
    delta_ctx = None
    if a.get("delta"):
        prev_path = a["against"]
        try:
            with open(prev_path, "rb") as fh:
                prev_doc = json.loads(fh.read().decode("utf-8-sig"))
        except (OSError, UnicodeDecodeError, ValueError) as e:
            print(f"agent-verify: --against 不可用（{e}）-- delta 没有可验证的基线就拒绝开跑")
            return 2
        if not isinstance(prev_doc, dict):
            print("agent-verify: --against 不是回执 JSON（delta 基线必须是上一次回执）")
            return 2
        # shape match: a compact view diffed against a full base (or the reverse) would
        # produce refs that can never verify at rebuild -- refuse at the door
        base_shape = ("full" if ("plan" in prev_doc and "proven" not in prev_doc)
                      else "compact" if ("proven" in prev_doc and "plan" not in prev_doc)
                      else None)
        want_shape = "compact" if a.get("compact") else "full"
        if base_shape is not None and base_shape != want_shape:
            print(f"agent-verify: 拒绝 -- --against 是 {base_shape} 形回执，本次 delta 是 "
                  f"{want_shape} 形（基线与本次回执必须同形，否则重建必然失配）")
            return 2
        delta_ctx = {"prev_path": prev_path, "compact": bool(a.get("compact")),
                     "full_path": a.get("delta_full", "")}

    # --- gate watchdog deadlines: validated up front (0/negative is a bad invocation) ---
    deadlines = {}
    try:
        for g in ("affected", "policy", "constraints"):
            deadlines[g] = float(a.get(f"gate_deadline_{g}", "600"))
    except ValueError:
        print("agent-verify: --gate-deadline-* values must be numbers (seconds)")
        return 2
    bad = [g for g, v in deadlines.items() if v <= 0]
    if bad:
        print(f"agent-verify: --gate-deadline-{bad[0]} must be > 0 seconds "
              f"(a deadline of 0 would hang every gate; lower it to a small "
              f"positive value instead)")
        return 2

    # --- chain lock: one chain per root, fail-closed ------------------------------------
    # Held for the chain's whole life; the leftover lock of a killed process is the
    # dirty-state marker the next run diagnoses (never auto-broken -- breaking a lock
    # you did not verify dead is how two chains race journal-begin).
    lock_path, held = acquire_chain_lock(root)
    if held is not None:
        print("agent-verify: 拒绝 -- 另一条 agent_verify 链正在占用此 root（fail-closed，不与它竞争 journal-begin）")
        print(f"  dirty-state evidence: {held.get('lock')} held by pid={held.get('pid')} "
              f"since {held.get('at')}")
        print("  a killed run leaves the lock AND its journal snapshot behind -- inspect with:")
        print("    python tools/journal.py status -Root <root>")
        print("    python tools/journal.py restore -Root <root>   # 把树放回快照")
        print("  then remove <root>/.journal/chain.lock and rerun")
        if a["receipt"]:
            emit_receipt(a["receipt"], {
                "root": root, "lang": lang, "profile": profile, "changed": a["changed"],
                "at": datetime.now().astimezone().isoformat(timespec="microseconds"),
                "agent_id": agent_id, "verdict": "refused by chain lock", "exit": 1,
                "dirty": held}, [], a.get("compact"))
        return 1
    if lock_path == "warn" or (isinstance(lock_path, str) and lock_path.startswith("warn:")):
        print(f"agent-verify: 警告 -- chain lock 不可用（{lock_path.split(':', 1)[1]}），"
              f"本次运行没有并发护栏（只影响并发竞争，不影响闸门语义）")
    else:
        atexit.register(release_chain_lock, lock_path)

    # --- caps: kernel-level resource caps around the run segment ------------------------
    # Validated up front (bad invocation exits 2 before anything runs) and recorded in
    # the receipt below, so the honesty statement travels with every audited run.
    caps = None
    if a.get("caps"):
        try:
            caps = {"mem_mb": int_or(a.get("caps-mem-mb"), 2048),
                    "procs": int_or(a.get("caps-procs"), 64),
                    "seconds": int_or(a.get("caps-seconds"), 1800)}
        except ValueError:
            print("agent-verify: --caps-mem-mb/--caps-procs/--caps-seconds must be integers")
            return 2
        if min(caps["mem_mb"], caps["procs"], caps["seconds"]) <= 0:
            print("agent-verify: caps values must be positive integers")
            return 2

    doc = {"root": root, "lang": lang, "profile": profile, "changed": a["changed"],
           "at": datetime.now().astimezone().isoformat(timespec="microseconds")}
    doc["settings"] = agent_settings.receipt_echo(effective, settings_meta)
    if agent_id:
        # appended field only: subagent participation recorded on the receipt; no flag, no key
        doc["agent_id"] = agent_id
    if caps:
        doc["caps"] = dict(caps, note=CAPS_NOTE)
    ctx = VerifyContext(a, root, lang, profile, task_id, store, agent_id, spent_token,
                        caps, delta_ctx, doc, effective, deadlines, t_chain_start)

    code = run_early_steps(ctx)
    if code is not None:
        return code
    for gate in (run_security_gate, run_handoff_gate, run_claim_gate, run_budget_gate,
                 run_task_gate, run_checks_gate):
        code = gate(ctx)
        if code is not None:
            return code
    code = run_classifiers(ctx)
    if code is not None:
        return code
    for gate in (run_alignment_gate, run_stability_gate, run_claims_gates):
        code = gate(ctx)
        if code is not None:
            return code
    code = run_dry_run(ctx)
    if code is not None:
        return code
    return execute_chain(ctx)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
