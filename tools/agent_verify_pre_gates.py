"""Pre-run gate checks for agent_verify: memory, timeline, preflight, security,
coordination, budget, task cards and recorded checks.

Each gate records its step on the shared context and returns a process exit code
when the chain must stop, or None when the chain may continue.
"""

import json
import os

import attest
import ledger

from agent_verify_io import (
    json_tail,
    repo_relative,
    session_file,
    skipped,
    step,
)
from agent_verify_receipt import file_hash
from agent_verify_spec import (
    BUDGET_NOTE,
    CLAIMS,
    HANDOFF,
    RESUME,
    SECURITY,
    TASK_CARD_LINT,
    TASK_EVIDENCE,
    TOOLS,
)
from agent_verify_store import cost_scope, ledger_tokens_for


def run_early_steps(ctx):
    """Memory brief, due timeline items and preflight before any gate can write."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 0. memory brief: what this project already knows ------------------------------
    mem_init = os.path.exists(os.path.join(root, ".agent", "memory", "meta.json"))
    ctx.mem_init = mem_init
    mb = (step([os.path.join(TOOLS, "memory.py"), "-Mode", "brief", "-Root", root])
          if mem_init else skipped("memory: 未初始化（项目没有 .agent/memory），跳过"))
    add("memory-brief", mb, "ok" if mem_init else "skipped")
    for ln in mb["out"]:
        print(ln)

    # --- 1. timeline due: temporary problems come due -----------------------------------
    tl_init = os.path.exists(os.path.join(root, ".agent", "timeline.json"))
    ctx.tl_init = tl_init
    td = (step([os.path.join(TOOLS, "timeline.py"), "-Mode", "due", "-Root", root])
          if tl_init else skipped("timeline: 未初始化，跳过"))
    add("timeline-due", td, "due" if td["code"] == 1 else ("ok" if tl_init else "skipped"))
    if td["code"] == 1:
        for ln in td["out"]:
            print("  " + ln)

    # --- 2. preflight: nothing is broken before we start -------------------------------
    pf = step([os.path.join(TOOLS, "refactor_guard.py"), "-Mode", "preflight", "-Repo", root])
    add("preflight", pf, "ok" if pf["code"] == 0 else "refused")
    if pf["code"] != 0:
        for ln in pf["out"]:
            print(ln)
        print("agent-verify: 拒绝 -- preflight 判红，坏代码不要落到磁盘上")
        return finish("refused by preflight", 1)
    return None


def run_security_gate(ctx):
    """Static/dynamic/runtime evidence gate, opt-in via --security or settings."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 2.1 security gate: static/dynamic/runtime evidence before any write ----------
    # Opt-in through --security or settings.security.enabled; the default is
    # OFF so existing chains/tests keep their timing.  A high/critical finding
    # or a required scanner gap refuses; the report path/hash travels in the
    # receipt so agent_audit can verify the same evidence later.
    if a.get("security"):
        mode = str(a.get("security_mode", "") or
                   ctx.effective.get("security", {}).get("mode", "quick")).lower()
        timeout_s = float(ctx.effective.get("security", {}).get("timeout_s", 900)) + 30
        report_rel = os.path.join("target", "agent-security", "security-gate.json")
        report_abs = os.path.join(root, report_rel)
        sec_args = [SECURITY, "--root", root, "--mode", mode, "--out", report_abs, "--json"]
        if str(a.get("settings", "")).strip():
            sec_args += ["--settings", os.path.abspath(str(a["settings"]).strip())]
        sr = step(sec_args, timeout=timeout_s)
        sdoc = json_tail(sr) or {}
        sverdict = str(sdoc.get("verdict", "")).lower()
        doc["security"] = {"verdict": sverdict or "unreadable",
                           "exit": sr["code"], "mode": mode,
                           "findings": (sdoc.get("summary") or {}).get("findings", 0),
                           "blocking": (sdoc.get("summary") or {}).get("blocking", 0),
                           "gaps": len(sdoc.get("gaps") or []),
                           "report": report_rel.replace("\\", "/")}
        if os.path.isfile(report_abs):
            doc["security"]["sha256"] = file_hash(report_abs)
        add("security-gate", sr, "ok" if sr["code"] == 0 and sverdict == "pass" else "refused")
        if sr["code"] != 0 or sverdict != "pass":
            for ln in sr["out"][-8:]:
                print(ln)
            print("agent-verify: 拒绝 -- security gate 未通过（高危/关键发现或必需扫描器缺口；"
                  "报告在 target/agent-security/security-gate.json）")
            return finish("refused by security gate", 1)
    return None


def run_handoff_gate(ctx):
    """Tree-identity gate for an opt-in handoff packet."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 2.2 handoff gate: is this the same tree the previous agent handed over? ------
    # trit-orch::handoff_gate's tri-state table, host-side. Unknown is NOT permission:
    # an expired/moved/unprovable state must be reconciled first, not waved through.
    if a.get("handoff"):
        hr = step([HANDOFF, "gate", "-Root", root, "-Packet", a["handoff"], "--json"])
        hdoc = json_tail(hr) or {}
        hverdict = str(hdoc.get("verdict", "")).lower()
        add("handoff", hr, "ok" if hverdict == "true" else "refused")
        doc["handoff"] = {"packet": os.path.basename(str(a["handoff"])),
                          "id": hdoc.get("id"), "verdict": hdoc.get("verdict"),
                          "reason": hdoc.get("reason"),
                          "base_commit": hdoc.get("base_commit"),
                          "state_hash": hdoc.get("state_hash")}
        if hverdict != "true":
            for ln in hr["out"]:
                print(ln)
            print("agent-verify: 拒绝 -- 交接包与本树对不上（unknown 不是通行证，"
                  "先对账或用 handoff.py 重写包）")
            return finish("refused by handoff", 1)
    return None


def run_claim_gate(ctx):
    """Multi-agent coordination gate: changed paths must be fully claimed by --claim-who."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 2.25 claim gate: am I allowed to write these paths? ---------------------------
    # The ledger is a coordination file, not an ACL; but "not claimed" is Unknown and
    # Unknown refuses -- an unclaimed path is not a default permission.
    if a.get("claim_gate"):
        who = str(a["claim_who"]).strip()
        paths, outside = repo_relative(root, a["changed"])
        claims_ledger = str(a.get("claims_ledger", "")).strip()
        if claims_ledger:
            rel = os.path.relpath(os.path.abspath(claims_ledger), root)
            label = rel.replace("\\", "/") if not rel.startswith(os.pardir) else os.path.basename(claims_ledger)
        else:
            label = "default"
        doc["claim"] = {"who": who, "paths": paths, "ledger": label}
        if outside:
            cr = {"out": [f"claim-gate: changed path outside -Root is unclaimable: {outside}"],
                  "code": 1, "seconds": 0}
            cverdict, creason = "unknown", "changed path outside -Root"
        else:
            args = [CLAIMS, "gate", "--who", who, "--paths", *paths, "--json"]
            if claims_ledger:
                args += ["--claims", claims_ledger]
            cr = step(args)
            cdoc = json_tail(cr) or {}
            cverdict = str(cdoc.get("verdict", "")).lower()
            creason = ("" if cverdict == "true"
                       else "path held by another active claim" if cverdict == "false"
                       else "paths are not fully claimed by this owner")
            if cverdict == "true" and cdoc.get("claims") is not None:
                doc["claim"]["ledger_claims"] = cdoc.get("claims")
        add("claim-gate", cr, "ok" if cverdict == "true" else "refused")
        doc["claim"]["verdict"] = cverdict or "unreadable"
        if cverdict != "true":
            for ln in cr["out"]:
                print(ln)
            print(f"agent-verify: 拒绝 -- 认领门不通过（{creason or 'gate unreadable'}）："
                  f"先 `python scripts/agent_claims.py claim --who {who} --repo <o/r> "
                  f"--paths {' '.join(paths) or '<paths>'} --plan <方案>`；"
                  f"重叠时 compare 后由败方 release/收窄")
            return finish("refused by claim gate", 1)
    return None


def run_budget_gate(ctx):
    """Declaration-based budget gate, consuming verified attest/cost ledger balances."""
    a, root, task_id, agent_id, store = ctx.a, ctx.root, ctx.task_id, ctx.agent_id, ctx.store
    doc, add, finish = ctx.doc, ctx.add, ctx.finish

    # --- 2.5 budget gate: suspend before run when the declared budget is empty ----------
    # Honest by construction: no tool can measure the model's remaining tokens, so this
    # gate acts only on the caller's declaration (BUDGET_NOTE travels in the receipt).
    # A declared value <= 0 means "do not even start": the session is suspended with
    # reason=budget -- censoring, which is not failure -- and the continuation block is
    # printed for whoever picks the task up in a fresh session.
    # Book-of-record precedence: when an attest chain exists for this store it IS the
    # spend book (tamper-evident, dedup-enforced); the gate consumes its verified
    # balance for the scope. No chain -> the old cost-ledger/declaration behavior,
    # labeled declared-only (the recorded numbers there are caller declarations).
    # Either book corrupt or broken refuses the gate outright -- a gate that cannot
    # trust its own books must not silently degrade to a weaker mode. Wall-only
    # records do NOT count (seconds are not tokens).
    if "budget-token" in a:
        try:
            budget = int(a["budget-token"])
        except ValueError:
            print("agent-verify: --budget-token must be an integer")
            return 2
        scope = cost_scope(task_id, agent_id)
        recorded = None
        budget_source = "declared-only"
        attest_path = os.path.join(store, "attest-ledger.jsonl")
        if os.path.exists(attest_path):
            entries, err = attest.load_chain(attest_path)
            ok, reason = (attest.verify_chain(entries) if entries is not None
                          else (False, err))
            if not ok:
                print(f"agent-verify: 拒绝 -- attest 链损坏且无法信任（{reason}），"
                      f"认证余额无法核算，fail-closed")
                return finish("refused by attest ledger", 1)
            recorded = attest.spent_net_for(entries, task_id, agent_id)
            budget_source = "attest-chain"
        elif scope != "av|anon":
            cost_ledger_path = os.path.join(store, "cost-ledger.json")
            prev_entries = ledger.load(cost_ledger_path)
            if prev_entries is None:
                print(f"agent-verify: 拒绝 -- 预算台账损坏且无法读取（{os.path.basename(store)}/cost-ledger.json），"
                      f"剩余预算无法核算，fail-closed")
                return finish("refused by budget ledger", 1)
            recorded = ledger_tokens_for(prev_entries, scope)
        remaining = budget if recorded is None else round(budget - recorded, 2)
        doc["budget"] = {"declared": budget, "gate": BUDGET_NOTE,
                         "recorded_tokens": recorded, "remaining": remaining,
                         "source": budget_source}
        if remaining <= 0:
            why = (f"declared {budget} <= 0" if recorded is None
                   else f"declared {budget} - recorded {recorded} = {remaining} <= 0")
            print(f"agent-verify: budget gate -- {why}, suspend before run")
            if task_id:
                if not os.path.exists(session_file(root, task_id)):
                    # The session records what this run observed: nothing yet, budget 0.
                    step([RESUME, "begin", task_id, "--budget-token", str(max(budget, 0)),
                          "-Root", root])
                sr = step([RESUME, "suspend", task_id, "--reason", "budget", "-Root", root])
                rr = step([RESUME, "resume", task_id, "-Root", root])
                doc["resume"] = {"task": task_id, "reason": "budget",
                                 "suspend": sr["code"], "output": (sr["out"] + rr["out"])[-12:]}
                for ln in sr["out"] + rr["out"]:
                    print(ln)
            print("agent-verify: suspended (budget) before run -- censored is not a failure")
            return finish("suspended (budget) before run", 1)
    return None


def _task_cards_in(repo):
    found = []
    for base in ("docs/AGENT-TASKS", "docs/specs"):
        directory = os.path.join(repo, base)
        if not os.path.isdir(directory):
            continue
        for name in sorted(os.listdir(directory)):
            upper = name.upper()
            if "TEMPLATE" in upper:
                continue
            if name.endswith("-TASK.md") or (name.startswith("S-") and name.endswith(".md")):
                found.append(os.path.join(directory, name))
    return found


def _task_rel(repo, path):
    absolute = os.path.abspath(path if os.path.isabs(path) else os.path.join(repo, path))
    rel = os.path.relpath(absolute, repo).replace("\\", "/")
    if rel == ".." or rel.startswith("../"):
        return None
    if not rel.startswith(("docs/AGENT-TASKS/", "docs/specs/")):
        return None
    return rel


def run_task_gate(ctx):
    """Lint S/S+ task cards and bind an optional named card to its evidence bundle."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 2.9 task gate: S/S+ cards and their evidence are machine-checkable ---------
    # frontier_design is the CI surface; this is the local chain surface.  A repo with
    # task cards cannot pass the chain while any card is prose-only or vendor-coupled.
    # A named card additionally binds this run to its exact evidence bundle.  The
    # gate never executes evidence commands -- it validates declarations and hashes.
    task_card = str(a.get("task_card", "")).strip()
    task_evidence = str(a.get("task_evidence", "")).strip()
    task_source = "flags" if task_card or task_evidence else "repo"
    manifest = os.path.join(root, ".agent", "task.json")
    if not task_card and not task_evidence and os.path.isfile(manifest):
        try:
            with open(manifest, "r", encoding="utf-8-sig") as handle:
                data = json.load(handle)
            if not isinstance(data, dict):
                raise ValueError("root must be an object")
            task_card = str(data.get("card", "")).strip()
            task_evidence = str(data.get("evidence", "")).strip()
            task_source = "manifest"
        except (OSError, ValueError) as exc:
            print(f"agent-verify: 拒绝 -- .agent/task.json 不可读（{exc}）")
            return finish("refused by task gate", 1)

    cards = _task_cards_in(root)
    if cards or task_card:
        tc = step([TASK_CARD_LINT, "--root", root])
        add("task-card-lint", tc, "ok" if tc["code"] == 0 else "refused")
        if tc["code"] != 0:
            for ln in tc["out"]:
                print(ln)
            print("agent-verify: 拒绝 -- 任务卡 lint 判红（S/S+ 卡不能靠散文过门）")
            return finish("refused by task gate", 1)

    if task_card or task_evidence or task_source == "manifest":
        if not (task_card and task_evidence):
            print("agent-verify: 拒绝 -- --task-card 与 --task-evidence 必须成对给出"
                  "（.agent/task.json 也必须同时含 card/evidence）")
            return finish("refused by task gate", 1)
        card_rel = _task_rel(root, task_card)
        evidence_rel = _task_rel(root, task_evidence)
        if not card_rel or not evidence_rel:
            print("agent-verify: 拒绝 -- 任务卡/证据包必须位于本仓 docs/AGENT-TASKS 或 docs/specs")
            return finish("refused by task gate", 1)
        doc["task_gate"] = {"mode": task_source, "card": card_rel, "evidence": evidence_rel}
        te = step([TASK_EVIDENCE, "--task", card_rel, "--evidence", evidence_rel,
                   "--root", root])
    else:
        doc["task_gate"] = {"mode": "repo", "cards": len(cards)}
        te = step([TASK_EVIDENCE, "--all", "--root", root])
    add("task-evidence", te, "ok" if te["code"] == 0 else "refused")
    if te["code"] != 0:
        for ln in te["out"]:
            print(ln)
        print("agent-verify: 拒绝 -- 证据包校验判红（声明、退出码、哈希或路由回执不一致）")
        return finish("refused by task gate", 1)
    return None


def run_checks_gate(ctx):
    """Fast tier of the project's recorded checks, before any write."""
    root, add, finish = ctx.root, ctx.add, ctx.finish

    # --- 3. checks: the project's recorded problems still cannot recur ------------------
    # Runs fast tier only: forbid/require are text scans (milliseconds), so _not_ closing
    # this gate costs nothing. A red here means a rule the project already paid for is
    # broken now -- it is refused before anything runs, same as preflight.
    ch_init = os.path.exists(os.path.join(root, ".agent", "checks", "registry.json"))
    chk = (step([os.path.join(TOOLS, "checks.py"), "run", "-Root", root, "-Tier", "fast"])
           if ch_init else skipped("checks: 未初始化（没有 .agent/checks/registry.json），跳过"))
    add("checks", chk, ("ok" if ch_init else "skipped") if chk["code"] == 0 else "refused")
    if chk["code"] != 0:
        for ln in chk["out"]:
            print(ln)
        print("agent-verify: 拒绝 -- 已固化的检查判红，这条缺陷又回来了")
        return finish("refused by checks", 1)
    return None
