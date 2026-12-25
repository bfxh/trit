"""Dry-run, journaled execution and post-run accounting for agent_verify."""

import os
import re
import subprocess
import time
import uuid

import attest
from agent_verify_io import (
    alignment_probe,
    alignment_summary,
    journal_changes,
    resume_step,
    skipped,
    step,
)
from agent_verify_spec import COST_NOTE, PY, RUN_CAPS, TOOLS
from agent_verify_store import append_cost_entries, cost_scope


def run_dry_run(ctx):
    """Report the proven command plan and stop before any write; None means execute."""
    a, doc, add, finish = ctx.a, ctx.doc, ctx.add, ctx.finish
    proven, commands = ctx.proven, ctx.commands

    # --- dry-run: report and stop, before anything is written --------------------------
    if a["dry_run"]:
        print(f"agent-verify: dry-run -- proven={proven}, {len(commands)} command(s), policy ok")
        for cmd in commands:
            print(f"  would run: {cmd}")
        if not proven:
            print("  note: plan is unproven, so this is the full run")
        return finish("dry-run", 0)
    return None


def execute_chain(ctx):
    """Journal-begin -> capped/serial run -> journal-end -> post alignment and accounting."""
    a, root, store = ctx.a, ctx.root, ctx.store
    task_id, agent_id, spent_token = ctx.task_id, ctx.agent_id, ctx.spent_token
    caps, doc, add, finish = ctx.caps, ctx.doc, ctx.add, ctx.finish
    proven, commands = ctx.proven, ctx.commands
    alignment_manifest, align_cfg = ctx.alignment_manifest, ctx.align_cfg
    mem_init, tl_init = ctx.mem_init, ctx.tl_init
    t_chain_start = ctx.t_chain_start

    # --- 6. journal: so we can prove and undo what happens next -----------------------
    jm = step([os.path.join(TOOLS, "journal.py"), "-Mode", "begin", "-Root", root, "-Store", store])
    add("journal-begin", jm, "ok" if jm["code"] == 0 else "failed")
    if jm["code"] != 0:
        # journal-begin is a gate, not decoration: a run without a snapshot has no proof
        # of what it wrote and no undo. Proceeding used to produce exactly that -- a run
        # with no evidence chain, and journal-end then reading no manifest at all.
        for ln in jm["out"]:
            print(ln)
        print("agent-verify: 拒绝 -- journal 快照建不起来，没有证据链的 run 不许发生")
        return finish("refused by journal", 1)

    # --- 7. run ------------------------------------------------------------------------
    if caps:
        print(f"agent-verify: caps on -- mem={caps['mem_mb']}MB procs={caps['procs']} "
              f"seconds={caps['seconds']} (kernel caps, not a security boundary)")
    run_log, ran_ok = [], True
    for cmd in commands:
        if caps:
            # The caps wrap the runner itself: job membership is inherited, so the shell
            # and everything it spawns are inside the same job. Shell-picking (the L44
            # WSL-bash lesson) stays in exactly one place, _run.py.
            r = step([RUN_CAPS, "--mem-mb", str(caps["mem_mb"]),
                      "--procs", str(caps["procs"]), "--seconds", str(caps["seconds"]),
                      "--", PY, os.path.join(TOOLS, "_run.py"), "-Root", root,
                      "-Command", cmd])
        else:
            r = step([os.path.join(TOOLS, "_run.py"), "-Root", root, "-Command", cmd])
        entry = {"command": cmd, "exit": r["code"], "seconds": r["seconds"],
                 "tail": r["out"][-5:]}
        # Appended field only: the caps parameters are evidence, the old shape is untouched.
        if caps:
            entry["caps"] = dict(caps)
        if agent_id:
            entry["agent_id"] = agent_id
        run_log.append(entry)
        if r["code"] != 0:
            ran_ok = False
    doc["run"] = run_log
    total_run = round(sum(x["seconds"] for x in run_log), 2)
    add("run", {"out": [], "code": 0 if ran_ok else 1, "seconds": total_run},
        "ok" if ran_ok else "failed")

    # --- 7.5 failure checkpoint: a failed run suspends the session (reason=manual) ------
    # The verdict stays "command failed" -- the suspend is a checkpoint for whoever
    # continues, not a reclassification of the outcome.
    if not ran_ok and task_id:
        failed = [x for x in run_log if x["exit"] != 0]
        pr_rcs = []
        for idx, l in enumerate(failed, start=1):
            pr = resume_step(["progress", task_id, f"run:{idx}", "--unproven", "--note",
                              f"exit {l['exit']}: {l['command']}"[:120]], root)
            pr_rcs.append(pr["code"])
        sr = resume_step(["suspend", task_id, "--reason", "manual"], root)
        pr_ok = all(c == 0 for c in pr_rcs)
        add("resume-progress", {"out": [], "code": 0 if pr_ok else 1, "seconds": 0},
            "ok" if pr_ok else "failed")
        add("resume-suspend", sr, "ok" if sr["code"] == 0 else "failed")
        doc["resume"] = {"task": task_id, "reason": "manual",
                         "progress": pr_rcs, "suspend": sr["code"]}
        doc["resume_checkpoint"] = (f"task {task_id} suspended (manual) -- next session: "
                                    f"python tools/resume.py resume {task_id}")

    # --- 8. journal end: what did it actually write -----------------------------------
    je = step([os.path.join(TOOLS, "journal.py"), "-Mode", "end", "-Root", root, "-Store", store])
    changes = [ln for ln in je["out"] if re.search(r"journal:\s+(added|deleted|modified)", ln)]
    # Exit codes 0/1/else map to clean/changed/failed explicitly: journal.py exits 2 on
    # "no snapshot" and 2 on a corrupt manifest -- folding every non-zero into "changed"
    # classified a broken audit chain as a routine write (the receipt lied, L114).
    add("journal-end", je,
        "clean" if je["code"] == 0 else ("changed" if je["code"] == 1 else "failed"))
    doc["changes"] = changes
    doc["wall_s"] = total_run

    # --- 8.2 post-run alignment: did the run write what the manifest claimed? --------
    # Preflight proves the declaration before the run; this check proves the run did
    # not drift from it.  journal-end is the source of truth for actual paths, and the
    # gate re-hashes artifacts/evidence after the write.  A drift does not erase the
    # journal (cost/memory still record what happened), but the verdict cannot pass.
    post_failed = False
    if alignment_manifest:
        actual_changes = journal_changes(je["out"])
        # A caller may put the journal/cost store under -Root; those are bookkeeping
        # writes, not product changes the manifest should explain.  The default store
        # is outside the root, so this only protects an explicit in-root store.
        try:
            store_rel = os.path.relpath(store, root).replace("\\", "/")
        except ValueError:
            store_rel = ""
        if store_rel and store_rel != "." and not store_rel.startswith("../"):
            actual_changes = [p for p in actual_changes
                              if p != store_rel and not p.startswith(store_rel + "/")]
        post_lenient = a.get("alignment_lenient") or not align_cfg.get("strict", True)
        if je["code"] in (0, 1):
            executed = [r.get("command") for r in doc.get("run", [])
                        if isinstance(r, dict) and r.get("exit") == 0
                        and isinstance(r.get("command"), str) and r.get("command").strip()]
            par, padoc = alignment_probe(root, alignment_manifest, actual_changes, post_lenient,
                                        executed=executed, changed_known=True)
            post_status = str(padoc.get("status", "")).lower()
            doc["alignment"]["post"] = alignment_summary(padoc, root, alignment_manifest)
            post_ok = par["code"] == 0 and post_status == "aligned"
            add("alignment-post", par, "ok" if post_ok else "drifted")
            if not post_ok:
                post_failed = True
                for ln in par["out"][-10:]:
                    if not ln.strip().startswith("{"):
                        print(ln)
                print("agent-verify: 对齐漂移 -- run 后实际变更/产物/证据不再满足清单；"
                      "journal 已保留，回执记录 alignment.post 失败")
        else:
            post_failed = True
            doc["alignment"]["post"] = alignment_summary({}, root, alignment_manifest)
            doc["alignment"]["post"]["status"] = "unknown"
            doc["alignment"]["post"]["reason"] = "journal-end failed"
            add("alignment-post", skipped("journal-end failed; cannot prove post-run alignment"),
                "unknown")
            print("agent-verify: 对齐复核不可用 -- journal-end 失败，无法证明实际落盘；"
                  "按 drift 处理，不放行")

    # --- 8.5 cost recording: this run's actual consumption goes on the ledger ----------
    # journal-end 后、memory-note 前。失败也只记账面（cost 记账不是闸）：loud, not fatal.
    runid = uuid.uuid4().hex[:8]
    scope = cost_scope(task_id, agent_id)
    chain_wall = round(time.time() - t_chain_start, 2)
    overhead_s = max(0.0, round(chain_wall - total_run, 2))
    cost_ok, cost_err = append_cost_entries(
        os.path.join(store, "cost-ledger.json"), scope, agent_id, runid, run_log,
        overhead_s, spent_token)
    doc["cost"] = {"wall_s": total_run, "overhead_s": overhead_s,
                   "tokens": spent_token, "recorded": cost_ok, "scope": scope,
                   "note": COST_NOTE}
    if not cost_ok:
        doc["cost"]["error"] = cost_err
        print(f"agent-verify: cost 记账失败（{cost_err}）-- 消耗没上账，回执 cost 字段已标注")

    # --- 8.6 attest spend: the declared tokens land on the authentication chain -------
    # Identity derivation shared with attest import (L116): task-id, else agent-id,
    # else anon -- import reconstructs the same key from cost-ledger rows, so a
    # re-import skips what the live run already recorded instead of double counting.
    # Loud, not fatal (the run is done by now), but a failed append means the next
    # budget gate will UNDERCOUNT this run -- the receipt names it.
    if spent_token is not None:
        attest_task = task_id or agent_id or "anon"
        entry, attest_err = attest.append_entry(
            store, "spend", agent_id, attest_task, runid, spent_token,
            note=f"agent-verify run (task={task_id or '-'}, agent={agent_id or '-'})")
        doc["attest"] = {"appended": entry is not None,
                         "seq": entry["seq"] if entry else None,
                         "task_id": attest_task, "runid": runid}
        if entry is None:
            doc["attest"]["error"] = attest_err
            print(f"agent-verify: attest 记账失败（{attest_err}）-- 本次 spend 没上认证链，"
                  f"后续预算闸会少算这次消耗")

    verdict = ("command failed" if not ran_ok else
               ("unaligned after run" if post_failed else
                ("passed on full run (plan was unproven)" if not proven else "passed on proven subset")))

    # --- 9. memory note: leave a durable, evidenced trace of this run ------------------
    if mem_init and run_log:
        commit = subprocess.run(["git", "-C", root, "rev-parse", "--short", "HEAD"],
                                capture_output=True, text=True).stdout.strip()
        commit_txt = f"commit {commit}" if commit else "no git"
        for l in run_log:
            mn = step([os.path.join(TOOLS, "memory.py"), "-Mode", "note", "-Root", root,
                       "-Kind", "command",
                       "-Title", f"{l['command']} -> exit {l['exit']} in {l['seconds']}s",
                       "-Detail", f"由 agent-verify 记录；plan.proven={str(proven).lower()}；wall={l['seconds']}s",
                       "-Evidence", f"{l['command']} | exit {l['exit']} | {commit_txt}",
                       "-Tags", "agent-verify"])
            add("memory-note", mn, "ok" if mn["code"] == 0 else "refused")

    # --- 10. timeline record: a failed verification is a problem with a timestamp ------
    # Only failures create series entries. A green run does not close anything by itself:
    # closing needs someone to state why, with evidence, which is what `resolve` demands.
    # Auto-closing on green would be the tool lying on your behalf.
    if tl_init and not ran_ok and run_log:
        for l in run_log:
            if l["exit"] == 0:
                continue
            ev = f"{l['command']} | exit {l['exit']} | {l['seconds']}s"
            op = step([os.path.join(TOOLS, "timeline.py"), "-Mode", "open", "-Root", root,
                       "-Kind", "blocker", "-Title", f"验证失败：{l['command']}",
                       "-Detail", f"由 agent-verify 记录；plan.proven={str(proven).lower()}",
                       "-Evidence", ev])
            if op["code"] == 0:
                add("timeline-record", op, "opened")
                for ln in op["out"]:
                    print(ln)
                continue
            joined = " ".join(op["out"])
            m = re.search(r"已存在同标题条目 (\w+)", joined)
            if m:
                tc = step([os.path.join(TOOLS, "timeline.py"), "-Mode", "touch", "-Root", root,
                           "-Id", m.group(1), "-Evidence", ev])
                add("timeline-record", tc, "recurred")
                for ln in tc["out"]:
                    print(ln)
            else:
                add("timeline-record", op, "unknown")

    print(f"agent-verify: {verdict}  (proven={str(proven).lower()}, wall={total_run}s, "
          f"changed={len(changes)})")
    if a.get("brief"):
        failed = [l for l in run_log if l.get("exit") != 0]
        print(f"  commands: {len(run_log)} run, {len(failed)} failed")
        for l in failed:
            print(f"  FAIL {l['command']}  -> exit {l['exit']} in {l['seconds']}s")
    else:
        for l in run_log:
            print(f"  {l['command']}  -> exit {l['exit']} in {l['seconds']}s")
    if a.get("brief"):
        if changes:
            print(f"  changes: {len(changes)} (details in receipt)")
    else:
        for c in changes:
            print(f"  {c}")
    # Appended tail, appended receipt field only -- the existing output above is unchanged.
    if "resume_checkpoint" in doc:
        print(f"  resume checkpoint: {doc['resume_checkpoint']}")
    cost = doc.get("cost") or {}
    if cost:
        print(f"  cost: wall={cost.get('wall_s')}s +{cost.get('overhead_s')}s overhead "
              f"tokens={cost.get('tokens') if cost.get('tokens') is not None else '-'} "
              f"ledger={'recorded' if cost.get('recorded') else 'FAILED'} scope={cost.get('scope')}")
    return finish(verdict, 0 if ran_ok and not post_failed else 1)
