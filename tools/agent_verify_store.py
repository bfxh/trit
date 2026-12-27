"""Cost-ledger accounting and the per-root chain lock for agent_verify."""

import hashlib
import json
import os
from datetime import datetime

import ledger


def sha8(text):
    return hashlib.sha256(text.encode("utf-8", "replace")).hexdigest()[:8]


def cost_scope(task_id, agent_id):
    """Ledger task tag for this chain run: the session the spend belongs to.

    task-id wins (the resume session), agent-id is the subagent fallback; with neither
    there is no session scope -- entries still land (task=av|anon) but the budget gate
    will not subtract them (an anonymous scope shared by unrelated runs must never
    silently shrink anyone's declared budget).
    """
    if task_id:
        return f"av|{task_id}"
    if agent_id:
        return f"av|{agent_id}"
    return "av|anon"


def ledger_tokens_for(entries, scope):
    """Sum of token values recorded under this scope, or None when there are none.

    Wall-only entries do not count -- subtracting seconds from a token budget is the
    category error ledger.py exists to prevent.
    """
    vals = [float(e["tokens"]) for e in entries
            if e.get("task") == scope and e.get("tokens") is not None]
    return round(sum(vals), 2) if vals else None


def append_cost_entries(ledger_path, scope, agent_id, runid, run_log, overhead_s,
                        spent_token):
    """Append this run's actual consumption to the cost ledger. Returns (ok, error).

    Entries: one per run command (command-level key: runid + index + content hash, so a
    re-run of the same command is a new entry, never a dedup hit), one overhead entry
    (ledger wall totals equal chain wall), one tokens entry when the caller declares
    --spent-token. Uses ledger.py's own load/save so the file shape and the
    derived-totals accounting rule stay single-homed.
    """
    try:
        entries = ledger.load(ledger_path)
        if entries is None:
            return False, "ledger corrupt -- refusing to append (fail-closed)"
        ts = datetime.now().astimezone().isoformat(timespec="microseconds")
        for idx, l in enumerate(run_log, start=1):
            e = {"task": scope, "key": f"av|{runid}|cmd{idx}|{sha8(l['command'])}",
                 "tokens": None, "wall_s": l["seconds"], "at": ts}
            if agent_id:
                e["agent_id"] = agent_id
            entries.append(e)
        ov = {"task": scope, "key": f"av|{runid}|overhead", "tokens": None,
              "wall_s": overhead_s, "at": ts}
        if agent_id:
            ov["agent_id"] = agent_id
        entries.append(ov)
        if spent_token is not None:
            sp = {"task": scope, "key": f"av|{runid}|spent", "tokens": spent_token,
                  "wall_s": None, "at": ts}
            if agent_id:
                sp["agent_id"] = agent_id
            entries.append(sp)
        ledger.save(ledger_path, entries)
        return True, ""
    except OSError as e:
        return False, f"ledger write failed: {e}"


def acquire_chain_lock(root):
    """(lock_path, None) on success; (None, held_info) when another chain holds it.

    The lock lives in <Root>/.journal (journal.py's SKIP set keeps it out of every
    snapshot and every diff). Released via atexit; a killed process leaves it behind
    on purpose -- that leftover is the dirty-state marker, not garbage.
    """
    lock_dir = os.path.join(root, ".journal")
    lock_path = os.path.join(lock_dir, "chain.lock")
    try:
        os.makedirs(lock_dir, exist_ok=True)
        fd = os.open(lock_path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
        try:
            os.write(fd, json.dumps({
                "pid": os.getpid(), "root": root,
                "at": datetime.now().astimezone().isoformat(timespec="microseconds"),
            }).encode("ascii"))
        finally:
            os.close(fd)
    except FileExistsError:
        held = {"lock": ".journal/chain.lock"}
        try:
            with open(lock_path, "r", encoding="utf-8-sig") as fh:
                held.update(json.load(fh))
        except (OSError, ValueError):
            held["content"] = "unreadable"
        return None, held
    except OSError as e:
        # Only a filesystem that cannot host the lock gets here; say so loudly and run
        # unguarded rather than refuse every dry-run on a read-only root.
        return f"warn:{e}", None
    return lock_path, None


def release_chain_lock(lock_path):
    if not lock_path or lock_path == "warn":
        return
    try:
        os.remove(lock_path)
    except OSError:
        pass
