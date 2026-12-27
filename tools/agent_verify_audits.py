"""Pre-run audit gates for agent_verify: alignment, stability and claim audits."""

import json
import os
import re

from agent_verify_classifiers import policy_batch
from agent_verify_io import (
    alignment_probe,
    alignment_summary,
    skipped,
    stability_commands,
    stability_summary,
    step,
)
from agent_verify_receipt import file_hash
from agent_verify_spec import STABILITY, TOOLS


def run_alignment_gate(ctx):
    """Goal -> requirement -> artifact/evidence/change graph, before any write."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish
    effective = ctx.effective

    # --- 5.25 alignment: does the change still mean what the goal says? --------------
    # The gate is a graph, not a prose check: each requirement must name its parent
    # goal, its artifacts, its evidence and (optionally) the changed paths it owns.
    # Missing must-evidence, dangling ids, hash/locator mismatches, unlinked changes
    # and declared non-goal changes refuse before journal-begin.  A project opts in
    # by creating .agent/alignment.json; --alignment overrides the path.  Unknown
    # (missing/unreadable manifest) is not a pass.
    alignment_manifest = str(a.get("alignment", "")).strip()
    align_cfg = effective.get("alignment", {}) if isinstance(effective, dict) else {}
    if not isinstance(align_cfg, dict):
        align_cfg = {}
    if not alignment_manifest and align_cfg.get("enabled", True):
        candidate = os.path.join(root, str(align_cfg.get("manifest", ".agent/alignment.json")))
        if os.path.isfile(candidate):
            alignment_manifest = candidate
    if alignment_manifest:
        if not os.path.isabs(alignment_manifest):
            alignment_manifest = os.path.join(root, alignment_manifest)
        ar, adoc = alignment_probe(
            root, alignment_manifest, a["changed"],
            a.get("alignment_lenient") or not align_cfg.get("strict", True))
        astatus = str(adoc.get("status", "")).lower()
        doc["alignment"] = alignment_summary(adoc, root, alignment_manifest)
        add("alignment", ar, "ok" if ar["code"] == 0 and astatus == "aligned" else "refused")
        if ar["code"] != 0 or astatus != "aligned":
            for ln in ar["out"][-10:]:
                print(ln)
            print("agent-verify: 拒绝 -- alignment gate 未通过（目标/需求/产物/证据/变更没有对齐；"
                  "unknown 不是通行证，先补清单或修引用）")
            ctx.alignment_manifest, ctx.align_cfg = alignment_manifest, align_cfg
            return finish("refused by alignment", 1)
    ctx.alignment_manifest, ctx.align_cfg = alignment_manifest, align_cfg
    return None


def run_stability_gate(ctx):
    """Opt-in repeated-command stability probe, classified through policy first."""
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish
    effective = ctx.effective
    deadlines = ctx.deadlines

    # --- 5.3 stability: one pass is not proof that a command is stable ----------------
    # A project opts in with .agent/stability.json; --stability forces a path and
    # --no-stability disables auto-detection.  The probe itself decides per command;
    # this gate accepts exactly exit 0 + status stable, so flaky / jittery /
    # nondeterministic / stable-fail / unknown all refuse before journal-begin.
    # Probe commands must use temp/ignored paths: they run before the journal starts.
    stability_manifest = str(a.get("stability", "")).strip()
    stab_cfg = effective.get("stability", {}) if isinstance(effective, dict) else {}
    if not isinstance(stab_cfg, dict):
        stab_cfg = {}
    if a.get("no_stability"):
        stability_manifest = ""
    elif not stability_manifest and stab_cfg.get("enabled", True):
        candidate = os.path.join(root, str(stab_cfg.get("manifest", ".agent/stability.json")))
        if os.path.isfile(candidate):
            stability_manifest = candidate
    if stability_manifest:
        if not os.path.isabs(stability_manifest):
            stability_manifest = os.path.join(root, stability_manifest)
        try:
            stability_timeout = float(stab_cfg.get("timeout_s", 1800))
        except (TypeError, ValueError):
            print("agent-verify: settings.stability.timeout_s 不是数字")
            return 2
        report_rel = os.path.join("target", "agent-stability", "stability-gate.json")
        report_abs = os.path.join(root, report_rel)
        stab_commands = stability_commands(stability_manifest)
        if stab_commands is None:
            pr = {"out": ["stability-policy: 清单不可读或没有 commands，拒绝在执行前放行"],
                  "code": 1, "seconds": 0}
        else:
            pr = policy_batch(a, root, ctx.profile, stab_commands, deadlines["policy"])
        add("stability-policy", pr, "ok" if pr["code"] == 0 else "refused")
        if pr["code"] != 0:
            for ln in pr["out"][-8:]:
                print(ln)
            print("agent-verify: 拒绝 -- stability 清单里的命令没有通过 policy（"
                  "探针执行前先按同一 profile 分类，避免清单绕过命令策略）")
            return finish("refused by stability policy", 1)
        sr = step([STABILITY, "--root", root, "--manifest", stability_manifest,
                   "--out", report_abs], timeout=stability_timeout)
        try:
            with open(report_abs, "r", encoding="utf-8-sig") as fh:
                sdoc = json.load(fh)
        except (OSError, ValueError, UnicodeDecodeError):
            sdoc = {}
        sstatus = str(sdoc.get("status", "")).lower()
        doc["stability"] = stability_summary(sdoc, root, stability_manifest)
        doc["stability"]["report"] = report_rel.replace("\\", "/")
        if os.path.isfile(report_abs):
            doc["stability"]["sha256"] = file_hash(report_abs)
        add("stability", sr, "ok" if sr["code"] == 0 and sstatus == "stable" else "refused")
        if sr["code"] != 0 or sstatus != "stable":
            for ln in sr["out"][-10:]:
                print(ln)
            print("agent-verify: 拒绝 -- stability gate 未通过（一次通过不等于稳定；"
                  "flaky/nondeterministic/jittery/stable-fail/unknown 都不放行）")
            return finish("refused by stability", 1)
    else:
        add("stability", skipped("stability: 未发现清单或已禁用，跳过"), "skipped")
    return None


def _run_claim_audit(ctx):
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish

    # --- 5.5 claim audit: model statements are checked against reality -----------------
    # After constraints, before journal-begin: a run does not get to start on top of
    # claims that contradict reality. UNVERIFIED claims pass but are recorded (they
    # must not be taken as true); FABRICATED claims refuse the whole chain -- the
    # loudest alarm this chain has. A claims file that cannot be audited (bad line,
    # machine path) refuses too: nothing is believed from a half-readable claim set.
    if a.get("claims_file"):
        ca_args = [os.path.join(TOOLS, "claim_audit.py"), "-Claims", a["claims_file"],
                   "-Root", root]
        if a.get("no_derivations"):
            ca_args.append("-NoDerivations")
        for g in a.get("claims_receipts", []):
            ca_args += ["-Receipts", g]
        ca = step(ca_args)
        ca_text = "\n".join(ca["out"])
        add("claim-audit", ca, {0: "ok", 1: "unverified", 2: "fabricated",
                                3: "refused"}.get(ca["code"], "refused"))
        m = re.search(r"summary: total=(\d+) verified=(\d+) unverified=(\d+) "
                      r"fabricated=(\d+)", ca_text)
        if m:
            doc["claims"] = {"file": os.path.basename(a["claims_file"]),
                             "total": int(m.group(1)), "verified": int(m.group(2)),
                             "unverified": int(m.group(3)), "fabricated": int(m.group(4))}
        # decomposition pass-through, appended fields only: an aggregate-heavy claims
        # set shows in the receipt how many sentences were decomposed into how many
        # atoms (the aggregate verdict itself is computed inside claim_audit)
        ma = re.search(r"summary: aggregates=(\d+) atoms=(\d+)", ca_text)
        if ma and "claims" in doc:
            doc["claims"]["aggregates"] = int(ma.group(1))
            doc["claims"]["atoms"] = int(ma.group(2))
        # derivation pass-through, appended fields only: derivation-bearing number
        # claims show how many re-executions matched and how many contradicted
        md = re.search(r"summary: derivations verified=(\d+) rejected=(\d+)", ca_text)
        if md and "claims" in doc:
            doc["claims"]["derivations"] = {"verified": int(md.group(1)),
                                            "rejected": int(md.group(2))}
        if ca["code"] in (2, 3):
            for ln in ca["out"]:
                print(ln)
            if ca["code"] == 2:
                if re.search(r"derivation REJECTED", ca_text):
                    print("agent-verify: 拒绝 -- 推导重执行与现实矛盾（derivation REJECTED）："
                          "附推导的数字声明算不出它声称的结果")
                    return finish("rejected: derivation mismatch", 1)
                print("agent-verify: 拒绝 -- 声明与现实矛盾（FABRICATED）：模型说什么不算什么")
                return finish("rejected: fabricated claims", 1)
            print("agent-verify: 拒绝 -- claims 文件不可审计（fail-closed）")
            return finish("refused by claims", 1)
    return None


def _run_second_opinion(ctx):
    a, root, doc, add, finish = ctx.a, ctx.root, ctx.doc, ctx.add, ctx.finish
    store = ctx.store

    # --- 5.6 second opinion (opt-in --second-opinion): the claims step runs both sources
    # The same claims set is re-derived independently: src1 = the freshest receipt alone,
    # src2 = disk reality + the store's cost ledger run records. VERIFIED only survives
    # as dual-source when BOTH paths walk through; a contradiction downgrades to
    # FABRICATED and refuses the chain exactly like the primary audit does. UNVERIFIED
    # claims pass but are recorded (they must not be taken as true).
    if a.get("second_opinion"):
        so_args = [os.path.join(TOOLS, "claim_audit.py"), "second-opinion",
                   "-Claims", a["claims_file"], "-Root", root,
                   "-Ledger", os.path.join(store, "cost-ledger.json")]
        for g in a.get("claims_receipts", []):
            so_args += ["-Receipts", g]
        so = step(so_args)
        add("claim-second-opinion", so, {0: "ok", 1: "unverified", 2: "fabricated",
                                        3: "refused"}.get(so["code"], "refused"))
        so_text = "\n".join(so["out"])
        m2 = re.search(r"summary: total=(\d+) verified=(\d+) unverified=(\d+) "
                       r"fabricated=(\d+)", so_text)
        if m2 and "claims" in doc:
            doc["claims"]["second"] = {"total": int(m2.group(1)),
                                       "verified": int(m2.group(2)),
                                       "unverified": int(m2.group(3)),
                                       "fabricated": int(m2.group(4))}
            m3 = re.search(r"dual-source=(\d+)", so_text)
            if m3:
                doc["claims"]["second"]["dual_source"] = int(m3.group(1))
        md2 = re.search(r"summary: derivations verified=(\d+) rejected=(\d+)", so_text)
        if md2 and "claims" in doc and "second" in doc["claims"]:
            doc["claims"]["second"]["derivations"] = {"verified": int(md2.group(1)),
                                                      "rejected": int(md2.group(2))}
        if so["code"] in (2, 3):
            for ln in so["out"]:
                print(ln)
            if so["code"] == 2:
                if re.search(r"derivation REJECTED", so_text):
                    print("agent-verify: 拒绝 -- 独立复核抓到推导重执行矛盾（derivation REJECTED）")
                    return finish("rejected: derivation mismatch (second opinion)", 1)
                print("agent-verify: 拒绝 -- 独立复核与现实矛盾（second opinion FABRICATED）")
                return finish("rejected: fabricated claims (second opinion)", 1)
            print("agent-verify: 拒绝 -- 独立复核不可审计（fail-closed）")
            return finish("refused by claims (second opinion)", 1)
    return None


def run_claims_gates(ctx):
    """Primary claim audit followed by the optional independent second opinion."""
    code = _run_claim_audit(ctx)
    if code is not None:
        return code
    return _run_second_opinion(ctx)
