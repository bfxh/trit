"""Gate subprocess runner and thin adapters for agent_verify's sibling tools."""

import json
import os
import re
import subprocess
import time

import proc_tree
from agent_verify_spec import ALIGNMENT, PY, RESUME


def step(args, timeout=None):
    """Run one tool module and report (output lines, exit code, seconds).

    timeout (watchdog, L123): when the gate subprocess exceeds its deadline it is
    killed and reported as exit 124 -- the caller decides the fallback direction
    (affected -> sound unproven fallback; policy/constraints -> fail-closed refusal).
    """
    t0 = time.time()
    try:
        p = proc_tree.run([PY] + args, capture_output=True, text=True,
                          encoding="utf-8", errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"out": [f"watchdog: gate deadline {timeout}s exceeded, process killed"],
                "code": 124, "seconds": round(time.time() - t0, 2)}
    lines = ((p.stdout or "") + (p.stderr or "")).splitlines()
    return {"out": lines, "code": p.returncode, "seconds": round(time.time() - t0, 2)}


def skipped(msg):
    return {"out": [msg], "code": 0, "seconds": 0}


def json_tail(result):
    """Last parseable JSON object in a step's merged stdout/stderr.

    Gates print human lines before the machine line (or after), so scanning from the
    tail is deliberate; an unparseable gate result is None and the caller refuses.
    """
    for line in reversed(result["out"]):
        text = line.strip()
        if text.startswith("{") and text.endswith("}"):
            try:
                return json.loads(text)
            except ValueError:
                continue
    return None


def alignment_probe(root, manifest, changed, lenient, executed=None, changed_known=False):
    """Run alignment_gate.py and return (step result, parsed report)."""
    args = [ALIGNMENT, "--root", root, "--manifest", manifest, "--json"]
    if changed_known:
        args.append("--changed-set")
        if changed:
            args += ["--changed", ",".join(changed)]
    elif changed:
        args += ["--changed", ",".join(changed)]
    for command in executed or []:
        if str(command).strip():
            args += ["--run-command", str(command)]
    if lenient:
        args.append("--lenient")
    result = step(args, timeout=120)
    return result, (json_tail(result) or {})


def alignment_summary(adoc, root, manifest_path):
    """The receipt-facing view of one alignment report (preflight and post-run)."""
    astatus = str(adoc.get("status", "")).lower()
    acounts = adoc.get("counts", {}) if isinstance(adoc.get("counts"), dict) else {}
    acov = adoc.get("coverage", {}) if isinstance(adoc.get("coverage"), dict) else {}
    try:
        rel_manifest = os.path.relpath(manifest_path, root).replace("\\", "/")
        if rel_manifest.startswith("../"):
            rel_manifest = os.path.basename(manifest_path)
    except ValueError:
        rel_manifest = os.path.basename(manifest_path)
    return {
        "manifest": rel_manifest,
        "status": astatus or "unreadable",
        "score": adoc.get("score"),
        "must_score": adoc.get("must_score"),
        "counts": {k: acounts.get(k) for k in
                   ("goals", "requirements", "must", "artifacts", "evidence",
                    "provenance", "provenance_verified", "changed", "changed_known",
                    "linked_changes")},
        "coverage": {k: acov.get(k) for k in
                     ("goals_covered", "requirements_with_artifact",
                      "requirements_with_evidence", "requirements_with_provenance",
                      "requirements_provenance_verified", "requirements_with_changes",
                      "requirements_changes_realized", "requirements_full", "must_full")},
        "failures": len(adoc.get("failures", []) or []),
        "warnings": len(adoc.get("warnings", []) or []),
    }


def stability_commands(manifest_path):
    """Extract literal command strings from a stability/1 manifest.

    Returns None when the manifest cannot be read or has no command list, so the
    caller can fail closed before executing anything.  The probe re-validates the
    full schema; this is only the policy preflight's view.
    """
    try:
        with open(manifest_path, "r", encoding="utf-8-sig") as fh:
            doc = json.load(fh)
    except (OSError, ValueError, UnicodeDecodeError):
        return None
    commands = doc.get("commands") if isinstance(doc, dict) else None
    if not isinstance(commands, list) or not commands:
        return None
    out = []
    for cmd in commands:
        if not isinstance(cmd, dict):
            return None
        text = str(cmd.get("command", "")).strip()
        if not text:
            return None
        out.append(text)
    return out


def stability_summary(sdoc, root, manifest_path):
    """The receipt-facing view of one stability probe report."""
    status = str(sdoc.get("status", "")).lower()
    counts = sdoc.get("counts", {}) if isinstance(sdoc.get("counts"), dict) else {}
    try:
        rel_manifest = os.path.relpath(manifest_path, root).replace("\\", "/")
        if rel_manifest.startswith("../"):
            rel_manifest = os.path.basename(manifest_path)
    except ValueError:
        rel_manifest = os.path.basename(manifest_path)
    failed = []
    for cmd in sdoc.get("commands", []) or []:
        if not isinstance(cmd, dict):
            continue
        classification = str(cmd.get("classification", "")).lower()
        if classification and classification != "stable-pass":
            failed.append({
                "id": cmd.get("id"),
                "classification": classification,
                "passes": cmd.get("passes"),
                "repeat": cmd.get("repeat"),
                "warmup_failures": cmd.get("warmup_failures"),
                "distinct_outputs": cmd.get("distinct_outputs"),
                "duration_ratio": cmd.get("duration_ratio"),
            })
    return {
        "manifest": rel_manifest,
        "status": status or "unknown",
        "exit": sdoc.get("exit"),
        "commands": counts.get("commands"),
        "runs": counts.get("runs"),
        "warmup_runs": counts.get("warmup_runs"),
        "stable": counts.get("stable_pass"),
        "stable_fail": counts.get("stable_fail"),
        "flaky": counts.get("flaky"),
        "nondeterministic": counts.get("nondeterministic"),
        "jittery": counts.get("jittery"),
        "unstable_fail": counts.get("unstable_fail"),
        "unknown": counts.get("unknown"),
        "failures": len(sdoc.get("failures", []) or []),
        "failed_commands": failed[:10],
    }


def journal_changes(out):
    """Extract the repo-relative paths journal.py end reported as changed."""
    changed = []
    for line in out:
        m = re.match(r"journal:\s+(added|deleted|modified)\s+(.+)", line)
        if m:
            changed.append(m.group(2).strip().replace("\\", "/"))
    return changed


def repo_relative(root, paths):
    """Changed paths as claim keys. Absolute paths outside -Root are unclaimable."""
    out, bad = [], []
    for raw in paths:
        full = raw if os.path.isabs(raw) else os.path.join(root, raw)
        rel = os.path.relpath(os.path.abspath(full), root)
        if rel == os.pardir or rel.startswith(os.pardir + os.sep):
            bad.append(raw)
            continue
        out.append(rel.replace("\\", "/"))
    return out, bad


def int_or(val, default):
    """int(val) when a value was actually given; '' must NOT fall into the default."""
    s = str(val).strip() if val is not None else ""
    if not s:
        return default
    return int(s)


def resume_step(argv_tail, root):
    """One resume.py call; if the session does not exist yet, begin it first.

    resume.py itself is fail-closed and refuses to touch a missing session. The
    orchestrator owns the task-id lifecycle, so beginning an empty session here is not
    fabrication: it records exactly the state this run observed (no steps yet), and the
    next line suspends it. argv_tail[1] is always the task-id (progress/suspend shape).
    """
    r = step([RESUME] + argv_tail + ["-Root", root])
    if r["code"] == 2:
        b = step([RESUME, "begin", argv_tail[1], "-Root", root])
        r = step([RESUME] + argv_tail + ["-Root", root]) if b["code"] == 0 else b
    return r


def session_file(root, task_id):
    return os.path.join(root, ".agent", "resume", f"{task_id}.json")
