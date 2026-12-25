"""Read-only classifier gates for agent_verify: affected, policy and constraints."""

import json
import os
import uuid
from concurrent.futures import ThreadPoolExecutor

from agent_verify_io import skipped, step
from agent_verify_receipt import policy_evidence
from agent_verify_spec import TOOLS


def policy_batch(a, root, profile, cmds, timeout):
    """Classify one command batch through a single policy.py process."""
    b_path = os.path.join(os.environ.get("TEMP", "/tmp"),
                          f"av-policy-{uuid.uuid4().hex[:8]}.json")
    with open(b_path, "w", encoding="ascii", newline="\n") as fh:
        json.dump({"commands": cmds}, fh, ensure_ascii=True)
    pa = [os.path.join(TOOLS, "policy.py"), "-Profile", profile,
          "-Root", root, "-CommandsFile", b_path]
    if a["allow_network"]:
        pa.append("-AllowNetwork")
    try:
        return step(pa, timeout=timeout)
    finally:
        try:
            os.unlink(b_path)
        except OSError:
            pass


def run_classifiers(ctx):
    """Affected -> policy -> constraints, optionally running independent gates in parallel."""
    a, root, lang, profile = ctx.a, ctx.root, ctx.lang, ctx.profile
    doc, add, finish = ctx.doc, ctx.add, ctx.finish
    deadlines = ctx.deadlines

    # --- 4. affected + policy + constraints: the three read-only classifier gates -------
    # Serial is the historical shape and stays the default. --parallel-gates runs the
    # read-only classifiers concurrently where they have no shared state. The policy
    # gate itself is ONE batch call since L123: a single policy.py process classifies
    # the whole plan (-CommandsFile), per-command results identical to the old
    # one-subprocess-per-command walk (pinned by selftest) -- that spawn-per-command
    # walk was the dominant term of the guard overhead. Receipt steps are recorded in
    # CHAIN order, refusals evaluated in chain order -- same verdict, same exit, same
    # receipt shape. The write side (journal-begin, run, journal-end) is NEVER parallel.
    def affected_gate():
        if a["plan"]:
            # replaying a plan is allowed on purpose: it is how the chain is tested without
            # invoking a real build, and it keeps the run/journal steps observable.
            return skipped(f"affected: 使用给定 plan ({a['plan']})"), a["plan"]
        p_path = os.path.join(os.environ.get("TEMP", "/tmp"),
                              f"av-plan-{uuid.uuid4().hex[:8]}.json")
        ap = step([os.path.join(TOOLS, "affected.py"), "-Path", root,
                   "-Changed", ",".join(a["changed"]), "-Lang", lang, "-Out", p_path],
                  timeout=deadlines["affected"])
        return ap, p_path

    def policy_gate():
        return policy_batch(a, root, profile, commands, deadlines["policy"])

    def constraints_gate():
        c_init = os.path.exists(os.path.join(root, ".agent", "constraints.json"))
        return (step([os.path.join(TOOLS, "constraints.py"), "-Mode", "check", "-Root", root]
                     + (["-Allow", " , ".join(a["allow"])] if a["allow"] else []),
                     timeout=deadlines["constraints"])
                if c_init else skipped("constraints: 未初始化（没有 .agent/constraints.json），跳过"))

    pool = None
    ck_future = None
    if a.get("parallel_gates"):
        pool = ThreadPoolExecutor(max_workers=2)
        ck_future = pool.submit(constraints_gate)
    try:
        ap, plan_path = affected_gate()
        if ap["code"] == 124:
            # watchdog: the affected gate is a classifier, not evidence -- its timeout
            # falls back to the sound shape (full run, unproven), never to a skip.
            add("affected", ap, "timeout")
            doc.setdefault("watchdog", {})["affected"] = (
                f"deadline {deadlines['affected']}s exceeded -> sound fallback: "
                f"full run, unproven (fallback, not a skip)")
            print(f"agent-verify: affected 门看门狗超时（deadline {deadlines['affected']}s）"
                  f"-- sound 回退全量 unproven（不是跳过）")
            doc["plan"] = {"proven": False, "commands": [],
                           "unproven": [f"affected gate deadline exceeded "
                                        f"({deadlines['affected']}s) -- sound fallback to "
                                        f"full run, unproven"]}
            commands, proven = [], False
        else:
            add("affected", ap, "ok")
            plan = None
            if os.path.exists(plan_path):
                try:
                    with open(plan_path, "r", encoding="utf-8-sig") as fh:
                        plan = json.load(fh)
                except ValueError:
                    # a plan that cannot parse must not silently become an empty (hence
                    # all-pass) policy check -- that would be refuse-nothing and run-nothing
                    print("agent-verify: 拒绝 -- plan 文件无法解析（坏 JSON 不许静默变成空计划）")
                    return finish("refused by plan", 1)
            commands = plan.get("commands", []) if plan else []
            proven = bool(plan.get("proven")) if plan else False
            doc["plan"] = {"proven": proven, "commands": commands,
                           "unproven": plan.get("unproven", ["plan unavailable"]) if plan else ["plan unavailable"]}

        # --- 4. policy: are we even allowed to run it (one batch call) ------------------
        if not commands:
            # nothing to classify -- the gate is vacuously ok, same as the old walk over
            # an empty command list (the affected-watchdog fallback lands here)
            doc["policy"] = []
            add("policy", {"out": [], "code": 0, "seconds": 0}, "ok")
        else:
            pb = policy_gate()
            if pb["code"] == 124:
                add("policy", pb, "timeout")
                doc.setdefault("watchdog", {})["policy"] = (
                    f"deadline {deadlines['policy']}s exceeded -> fail-closed refusal "
                    f"(batch classification killed)")
                print(f"agent-verify: 拒绝 -- policy 门看门狗超时（deadline "
                      f"{deadlines['policy']}s），fail-closed 拒绝整链")
                return finish("refused by policy watchdog", 1)
            batch = None
            for ln in pb["out"]:
                s = ln.strip()
                if s.startswith("{") and s.endswith("}"):
                    try:
                        batch = json.loads(s)
                        break
                    except ValueError:
                        batch = None
            prs = batch.get("results") if isinstance(batch, dict) else None
            if not isinstance(prs, list):
                add("policy", pb, "refused")
                print("agent-verify: 拒绝 -- policy 批量分类结果不可解析（fail-closed，不许静默放行）")
                return finish("refused by policy", 1)
            policy_log = []
            for r in prs:
                evidence = policy_evidence(r.get("lines"), r.get("exit"))
                entry = {"command": r.get("command"), "exit": r.get("exit")}
                if evidence:
                    # empty output is the common allow case: omit the key instead of
                    # writing output=[] for every command in the audit receipt.
                    entry["output"] = evidence
                policy_log.append(entry)
            policy_ok = all(r.get("exit") == 0 for r in prs)
            doc["policy"] = policy_log
            add("policy", {"out": [], "code": 0 if policy_ok else 1, "seconds": pb["seconds"]},
                "ok" if policy_ok else "refused")
            if not policy_ok:
                print(f"agent-verify: 拒绝 -- 权限档 {profile} 不允许这些命令")
                return finish("refused by policy", 1)

        # --- 5. constraints: is this change allowed at all ------------------------------
        ck = ck_future.result() if ck_future is not None else constraints_gate()
        c_init = os.path.exists(os.path.join(root, ".agent", "constraints.json"))
        if ck["code"] == 124:
            add("constraints", ck, "timeout")
            doc.setdefault("watchdog", {})["constraints"] = (
                f"deadline {deadlines['constraints']}s exceeded -> fail-closed refusal "
                f"(check killed)")
            print(f"agent-verify: 拒绝 -- constraints 门看门狗超时（deadline "
                  f"{deadlines['constraints']}s），fail-closed 拒绝整链")
            return finish("refused by constraints watchdog", 1)
        ck_verdict = ("ok" if c_init else "skipped") if ck["code"] == 0 else "refused"
        add("constraints", ck, ck_verdict)
        if ck["code"] != 0:
            for ln in ck["out"]:
                print(ln)
            print("agent-verify: 拒绝 -- 改动触碰了本仓的禁止操作（见上）")
            return finish("refused by constraints", 1)
    finally:
        if pool is not None:
            pool.shutdown(wait=True)

    ctx.commands = commands
    ctx.proven = proven
    return None
