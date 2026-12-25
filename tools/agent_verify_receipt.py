"""Prefix-stable receipt views, compact/delta/rebuild serialization and policy evidence shaping."""

import hashlib
import json
import re

# The policy allow path emits the same two boilerplate lines for every command.
# They are useful when printed once, but repeating them per command makes the full
# receipt (and every model that reads it) pay for the same text N times.  Keep the
# per-command decision and every WARN/DENY/special-note line; drop only these two
# generic lines from allow results.
# The policy allow path emits the same two boilerplate lines for every command.
# They are useful when printed once, but repeating them per command makes the full
# receipt (and every model that reads it) pay for the same text N times.  Keep the
# per-command decision and every WARN/DENY/special-note line; drop only these two
# generic lines from allow results.
POLICY_GENERIC_ALLOW_RX = re.compile(
    r"^policy: OK\s+allowed: .* reads or executes$"
)
POLICY_ALLOW_TAIL_RX = re.compile(
    r"^policy: allow \([A-Za-z0-9_-]+(?:-[A-Za-z0-9_-]+)*, network=(?:on|off)\)$"
)

STABLE_HEAD = ("root", "lang", "profile", "changed", "settings", "security", "agent_id", "handoff", "claim",
               "alignment", "stability", "caps", "plan",
               "policy", "steps", "run", "changes", "claims", "watchdog",
               "verdict", "exit")
VOLATILE_ORDER = ("budget", "cost", "wall_s", "steps_seconds", "run_seconds",
                  "resume", "resume_checkpoint", "attest", "dirty", "at")
BUDGET_ORDER = ("declared", "gate", "source", "recorded_tokens", "remaining")
COST_ORDER = ("note", "scope", "tokens", "recorded", "wall_s", "overhead_s")
STEP_STABLE = ("step", "verdict", "exit", "output")
RUN_STABLE = ("command", "exit", "tail", "caps", "agent_id")


def ordered_dict(d, order):
    out = {k: d[k] for k in order if k in d}
    for k in d:
        if k not in out:
            out[k] = d[k]
    return out


def receipt_view(doc):
    """Prefix-stable full receipt: stable head first, one tail volatile segment.

    Same fields as always, re-homed only: the per-step and per-run walls move into
    volatile.steps_seconds / volatile.run_seconds (index-aligned), and every per-run
    value (timestamp, wall_s, budget/attest/cost/resume/dirty state) moves into the
    tail segment. Inside the volatile segment the order is chosen for the LCP metric
    too: static text (cost/budget notes, declared budget, scope) first, the wall
    clocks and the timestamp last -- everything that changes every run sits at the
    very end of the receipt. Consecutive runs of one task then share the longest
    byte prefix, which is what provider prompt caches key on.
    """
    view = {}
    for k in STABLE_HEAD:
        if k in doc:
            view[k] = doc[k]
    volatile = {}
    for k in VOLATILE_ORDER:
        if k not in doc:
            continue
        if k == "budget":
            volatile[k] = ordered_dict(doc[k], BUDGET_ORDER)
        elif k == "cost":
            volatile[k] = ordered_dict(doc[k], COST_ORDER)
        else:
            volatile[k] = doc[k]
    if "steps" in doc:
        view["steps"] = [{k: e[k] for k in STEP_STABLE if k in e} for e in doc["steps"]]
        volatile["steps_seconds"] = [e.get("seconds") for e in doc["steps"]]
    if "run" in doc:
        view["run"] = [{k: e[k] for k in RUN_STABLE if k in e} for e in doc["run"]]
        volatile["run_seconds"] = [e.get("seconds") for e in doc["run"]]
    if volatile:
        view["volatile"] = volatile
    return view


def policy_evidence(lines, code):
    """Per-command policy evidence without the repeated allow boilerplate.

    The batch policy gate returns the exact lines a single invocation would print.
    For an allow, two of those lines are generic (``policy: OK ... reads or
    executes`` and ``policy: allow (<profile>, network=...)``).  They carry no
    per-command decision not already expressed by ``command`` + ``exit``.  WARN
    lines (advisory, exit 0), DENY lines, and special allow notes ("allowed by
    -Allow ...", "write allowed inside workspace", ...) are kept.

    This is an evidence-shape change, not a decision change: the full receipt
    keeps every command and exit; raw policy output remains available from
    policy.py when a caller needs it.
    """
    kept = []
    for line in list(lines or [])[-3:]:
        text = str(line).strip()
        if code == 0 and (POLICY_GENERIC_ALLOW_RX.match(text)
                          or POLICY_ALLOW_TAIL_RX.match(text)):
            continue
        kept.append(line)
    return kept


def compact_view(doc, steps):
    """Prefix-stable --compact shape: one line, routing fields first, volatile tail.

    Keeps every field a machine needs to route on the result (verdict/exit, per-step
    verdicts, per-command exit, proven, cost, budget numbers, agent_id); drops the
    free-text evidence (output tails, policy output, resume block text, notes) that
    makes the full receipt an audit artifact. Walls land in the volatile segment,
    index-aligned, exactly like the full shape.
    """
    c = {"root": doc["root"], "lang": doc["lang"], "profile": doc["profile"],
         "verdict": doc["verdict"], "exit": doc["exit"],
         "steps": [{"step": s["step"], "verdict": s["verdict"], "exit": s["exit"]}
                   for s in steps],
         "run": [{"command": r["command"], "exit": r["exit"]}
                 for r in doc.get("run", [])],
         "changes": len(doc.get("changes", []))}
    if "plan" in doc:
        c["proven"] = bool(doc["plan"].get("proven"))
    if "security" in doc:
        c["security"] = {k: doc["security"].get(k) for k in
                          ("verdict", "exit", "mode", "findings", "blocking", "gaps")}
    if "settings" in doc:
        # routing only: a compact reader needs to know which profile decided,
        # not the entire scanner configuration.
        c["settings"] = {k: doc["settings"].get(k)
                         for k in ("name", "source", "policy_profile")}
    if "agent_id" in doc:
        c["agent_id"] = doc["agent_id"]
    if "handoff" in doc:
        # routing only: id/verdict/hashes are small; reason is free text and stays in full
        c["handoff"] = {k: v for k, v in doc["handoff"].items()
                        if k in ("id", "verdict", "base_commit", "state_hash")}
    if "stability" in doc:
        c["stability"] = {k: doc["stability"].get(k) for k in
                          ("status", "exit", "commands", "runs", "warmup_runs",
                           "flaky", "nondeterministic", "jittery", "unknown",
                           "report", "sha256")}
    if "claim" in doc:
        # paths can be long; count + owner + verdict are the routing information
        c["claim"] = {"who": doc["claim"].get("who"),
                      "verdict": doc["claim"].get("verdict"),
                      "paths": len(doc["claim"].get("paths", [])),
                      "ledger": doc["claim"].get("ledger")}
    if "claims" in doc:
        c["claims"] = doc["claims"]
    volatile = {}
    if "budget" in doc:
        volatile["budget"] = ordered_dict({k: v for k, v in doc["budget"].items()
                                           if k != "gate"}, BUDGET_ORDER)
    if "cost" in doc:
        volatile["cost"] = ordered_dict({k: v for k, v in doc["cost"].items()
                                         if k != "note"}, COST_ORDER)
    if "wall_s" in doc:
        volatile["wall_s"] = doc["wall_s"]
    volatile["steps_seconds"] = [s["seconds"] for s in steps]
    volatile["run_seconds"] = [r["seconds"] for r in doc.get("run", [])]
    if "resume" in doc:
        volatile["resume"] = {k: v for k, v in doc["resume"].items() if k != "output"}
    for k in ("attest", "dirty"):
        if k in doc:
            volatile[k] = doc[k]
    volatile["at"] = doc["at"]
    c["volatile"] = volatile
    return c


def write_view(path, view, compact):
    # ensure_ascii=True is the point, not a detail: a reader that decodes UTF-8 as ANSI can
    # mangle Chinese and even break the closing quote, turning a valid receipt into garbage.
    with open(path, "w", encoding="ascii", newline="\n") as fh:
        if compact:
            json.dump(view, fh, ensure_ascii=True, separators=(",", ":"))
        else:
            json.dump(view, fh, ensure_ascii=True, indent=2)
        fh.write("\n")


def emit_receipt(path, doc, steps, compact):
    """One write surface for both receipt modes: full (indent=2) or compact (single
    line), both prefix-stable (stable head, tail volatile segment)."""
    if not path:
        return
    view = compact_view(doc, steps) if compact else receipt_view(doc)
    write_view(path, view, compact)


def canon(obj):
    return json.dumps(obj, ensure_ascii=True, sort_keys=True, separators=(",", ":"))


def value_hash(v):
    """Bare uppercase sha256 of the canonical JSON form -- the same digest family and
    format as the journal manifest's per-file sha256, so one retrieval surface
    (journal.py get -Hash <hex>) answers every hash a consumer may hold."""
    return hashlib.sha256(canon(v).encode("utf-8")).hexdigest().upper()


def file_hash(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest().upper()


def diff_views(prev, new):
    """Two-level field diff: an unchanged top-level key is one hash ref; a changed
    dict key is diffed one level deeper so its stable sub-fields also become refs.
    Returns the delta envelope body (added/changed/unchanged/removed/removed_sub/
    orders) -- lossless with the base receipt: rebuild replays key_order through
    these three maps, hash-verifying every ref."""
    added, changed, unchanged, removed, removed_sub, orders = {}, {}, {}, [], {}, {}
    for k, v in new.items():
        if k not in prev:
            added[k] = v
        elif canon(prev[k]) == canon(v):
            unchanged[k] = value_hash(prev[k])
        elif isinstance(v, dict) and isinstance(prev[k], dict):
            sc, sa, su = {}, {}, {}
            for sk, sv in v.items():
                if sk not in prev[k]:
                    sa[sk] = sv
                elif canon(prev[k][sk]) == canon(sv):
                    su[sk] = value_hash(prev[k][sk])
                else:
                    sc[sk] = sv
            sr = [sk for sk in prev[k] if sk not in v]
            changed[k] = sc
            orders[k] = list(v.keys())
            if su:
                unchanged[k] = su
            if sa:
                added[k] = sa
            if sr:
                removed_sub[k] = sr
        else:
            changed[k] = v
    removed = [k for k in prev if k not in new]
    return {"added": added, "changed": changed, "unchanged": unchanged,
            "removed": removed, "removed_sub": removed_sub, "orders": orders}


def delta_envelope(prev_path, new_view, mode):
    body = diff_views(json.loads(open(prev_path, "r", encoding="utf-8-sig").read()),
                      new_view)
    counts = {name: len(body[name]) for name in ("added", "changed", "unchanged",
                                                 "removed", "removed_sub", "orders")}
    env = {"delta": True, "schema": "av-delta/1", "mode": mode,
           "against": file_hash(prev_path),
           "verdict": new_view.get("verdict"), "exit": new_view.get("exit"),
           "counts": counts}
    env.update(body)
    env["key_order"] = list(new_view.keys())
    env["rebuild"] = ("python tools/agent_verify.py --rebuild <delta.json> "
                      "--against <prev-receipt> --out <full.json>")
    return env


def rebuild_from_delta(delta, base, base_digest):
    """Reconstruct the receipt the delta was computed from. Fail-closed: the base
    file must hash to delta['against'], every unchanged ref must hash-verify against
    the base, every key_order key must be covered, and removed keys must match."""
    if delta.get("schema") != "av-delta/1" or not delta.get("delta"):
        raise ValueError("not an av-delta/1 envelope")
    if delta.get("against") != base_digest:
        raise ValueError("base hash mismatch: --against is not the receipt this "
                         "delta was computed against")
    if not isinstance(delta.get("key_order"), list):
        raise ValueError("delta carries no key_order")
    added, changed, unchanged = delta.get("added", {}), delta.get("changed", {}), \
        delta.get("unchanged", {})
    orders = delta.get("orders", {})
    out = {}
    for k in delta["key_order"]:
        if k in changed and isinstance(changed[k], dict) and k in orders:
            base_seg = base.get(k)
            if not isinstance(base_seg, dict):
                raise ValueError(f"changed key '{k}' has no dict base to diff against")
            seg = {}
            for sk in orders[k]:
                if sk in changed[k]:
                    seg[sk] = changed[k][sk]
                elif sk in added.get(k, {}):
                    seg[sk] = added[k][sk]
                elif sk in unchanged.get(k, {}):
                    h = unchanged[k][sk]
                    if sk not in base_seg or value_hash(base_seg[sk]) != h:
                        raise ValueError(f"unchanged ref does not verify: {k}.{sk}")
                    seg[sk] = base_seg[sk]
                else:
                    raise ValueError(f"key_order sub-key not covered: {k}.{sk}")
            out[k] = seg
        elif k in unchanged and isinstance(unchanged[k], str):
            if k not in base or value_hash(base[k]) != unchanged[k]:
                raise ValueError(f"unchanged ref does not verify: {k}")
            out[k] = base[k]
        elif k in added:
            out[k] = added[k]
        elif k in changed:
            out[k] = changed[k]
        else:
            raise ValueError(f"key_order key not covered: {k}")
    extra = sorted(set(base) - set(delta["key_order"]))
    if extra != sorted(delta.get("removed", [])):
        raise ValueError("removed keys do not match the base")
    for k, subs in delta.get("removed_sub", {}).items():
        if k in out and isinstance(out[k], dict):
            still = sorted(set(base.get(k, {})) - set(out[k]))
            if still != sorted(subs):
                raise ValueError(f"removed sub-keys do not match the base: {k}")
    return out


def rebuild_receipts(delta_path, base_path, out_path):
    """--rebuild entry: delta + base receipt -> the original receipt, byte-identical."""
    try:
        base_bytes = open(base_path, "rb").read()
    except OSError as e:
        print(f"agent-verify: --against 不可读（{e}）")
        return 2
    try:
        base = json.loads(base_bytes.decode("utf-8-sig"))
    except (UnicodeDecodeError, ValueError) as e:
        print(f"agent-verify: --against 不是合法 JSON（{e}）")
        return 2
    try:
        delta = json.loads(open(delta_path, "r", encoding="utf-8-sig").read())
    except (OSError, UnicodeDecodeError, ValueError) as e:
        print(f"agent-verify: delta 回执不可读（{e}）")
        return 2
    try:
        view = rebuild_from_delta(delta, base,
                                  hashlib.sha256(base_bytes).hexdigest().upper())
    except ValueError as e:
        print(f"agent-verify: 拒绝 -- 重建失败（{e}）；fail-closed 不输出半份回执")
        return 1
    compact = delta.get("mode") == "compact"
    if out_path:
        write_view(out_path, view, compact)
    else:
        with open(1, "w", encoding="ascii", newline="\n") as fh:
            if compact:
                json.dump(view, fh, ensure_ascii=True, separators=(",", ":"))
            else:
                json.dump(view, fh, ensure_ascii=True, indent=2)
            fh.write("\n")
    return 0


def emit_delta(path, doc, steps, ctx):
    """--delta surface: the receipt diffed against the previous receipt. Writes the
    envelope to path; when ctx['full_path'] is set, also writes this run's plain
    view there (the audit companion the rebuild is checked against)."""
    mode = "compact" if ctx["compact"] else "full"
    view = compact_view(doc, steps) if ctx["compact"] else receipt_view(doc)
    if ctx["full_path"]:
        write_view(ctx["full_path"], view, ctx["compact"])
    if not path:
        return
    env = delta_envelope(ctx["prev_path"], view, mode)
    with open(path, "w", encoding="ascii", newline="\n") as fh:
        json.dump(env, fh, ensure_ascii=True, separators=(",", ":"))
        fh.write("\n")


def sha8(text):
    return hashlib.sha256(text.encode("utf-8", "replace")).hexdigest()[:8]
