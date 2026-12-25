"""Static CLI contract for agent_verify: limits, tool paths, honest-scope notes and HELP."""

import os
import re
import sys

LANGS = {"rust", "python", "node", "go"}
PROFILES = {"read-only", "workspace-write", "full"}

# The receipt may be committed with the repo, so the same shapes privacy_scan hunts for
# are refused at the door of the one field a caller types by hand.
MACHINE_PATH_RX = re.compile(
    r"[A-Za-z]:[\\/]|/Users/[A-Za-z0-9._-]+/|/home/[A-Za-z0-9._-]+/|/mnt/[a-z]/")

TOOLS = os.path.dirname(os.path.abspath(__file__))
PY = sys.executable
RESUME = os.path.join(TOOLS, "resume.py")
HANDOFF = os.path.join(TOOLS, "handoff.py")
CLAIMS = os.path.join(os.path.dirname(TOOLS), "scripts", "agent_claims.py")
RUN_CAPS = os.path.join(TOOLS, "run_caps.py")
SECURITY = os.path.join(TOOLS, "security_gate.py")
ALIGNMENT = os.path.join(TOOLS, "alignment_gate.py")
STABILITY = os.path.join(TOOLS, "stability_probe.py")
TASK_CARD_LINT = os.path.join(os.path.dirname(TOOLS), "scripts", "task_card_lint.py")
TASK_EVIDENCE = os.path.join(TOOLS, "task_evidence.py")

BUDGET_NOTE = ("declaration-based gate: the tool layer cannot measure model-side token "
               "usage; --budget-token is the caller's declared remaining budget "
               "(continuation of the ENTRY-README boundary #3: honest scope statements "
               "travel with the tool)")
CAPS_NOTE = ("kernel-level resource caps (memory and process count enforced by the "
             "Windows job object, RLIMIT_AS on POSIX); NOT a security boundary: no "
             "filesystem/network isolation, no defense against deliberate escape; "
             "complements policy -- policy pre-classifies commands to stop misuse, "
             "run-caps bounds the damage if a permitted command runs away")
COST_NOTE = ("wall is tool-measured per command; tokens are caller-declared (--spent-token) "
             "or harness-written ledger entries -- the tool layer cannot measure model-side "
             "token usage")
CLAIMS_NOTE = ("model statements are audited against recorded evidence (receipts, disk, "
               "cited artifacts), not believed; VERIFIED/UNVERIFIED/FABRICATED per claim, "
               "FABRICATED refuses the whole chain -- what the model says carries zero "
               "evidential weight on its own; --second-opinion re-derives the same claims "
               "through two independent evidence paths (freshest receipt vs disk + cost "
               "ledger run records), dual-source upgrade or FABRICATED downgrade; "
               "--derivations (default on) re-executes number-claim derivation graphs in "
               "exact rational arithmetic (tools/mre.py): a REJECTED re-execution refuses "
               "the chain as 'rejected: derivation mismatch' with the first mismatching "
               "step, --no-derivations restores the legacy single-source shape")
ATTEST_NOTE = ("--spent-token also lands on the attest hash chain (<Store>/attest-ledger.jsonl): "
               "tamper-evident bookkeeping and dedup (a repeated spend is structurally "
               "impossible), NOT model-side ground truth -- claimed_tokens stay a declaration; "
               "the budget gate consumes the chain balance when it exists, stays "
               "declaration-based (labeled declared-only) when it does not")

HELP = f"""agent-verify: chain preflight -> policy -> constraints -> alignment -> stability -> run -> journal -> alignment-post, one audited receipt.

  agent-verify.sh -Root <dir> -Changed <files> -Lang rust|python|node|go
                    [-Profile read-only|workspace-write|full] [-DryRun]
                    [-Receipt out.json] [-Store <dir>] [-Plan plan.json]
  budget gate:  --budget-token N --task-id <id>
  caps:         --caps [--caps-mem-mb N] [--caps-procs N] [--caps-seconds S]
  subagent:     --agent-id <id>
  cost:         [--spent-token N]   (declared model-side tokens of this run)
  claims:       [--claims-file f.jsonl] [--claims-receipts glob]... [--second-opinion]
                [--derivations (default on) | --no-derivations]  (audit model statements;
                number claims carrying derivations are re-executed by mre, REJECTED refuses)
  coordination: [--claim-gate --claim-who <host:session> [--claims-ledger <CLAIMS.md>]]
                [--handoff <packet.json>]
                (multi-agent gate: the changed paths must be fully claimed by --claim-who
                (false or unknown refuses); a handoff packet's base_commit/state_hash must
                match this tree (unknown or false refuses). Both are opt-in; no flag means
                the chain is exactly what it was.)
  task gate:    [--task-card <card.md> --task-evidence <bundle.json>]
                (S/S+ cards are linted on every chain where cards exist; a named card
                additionally requires its exact evidence bundle. .agent/task.json may
                name the same pair, and then the chain uses it automatically.)
  receipt:      [--compact] [--model-receipt <path>] [--settings <file>]
                (settings resolve builtin < user < project .agent/settings.json
                < explicit file; explicit CLI flags win; full receipt stays the
                audit artifact; --model-receipt writes a compact routing view)
  brief:        [--brief]           (stdout lists only failed commands; full receipt
                still records every command and its output tail)
  security:     [--security [--security-mode quick|static|dynamic|runtime|all]]
                (static/dynamic/runtime gate; high/critical or a required scanner
                gap refuses before any write; report path+hash go in the receipt;
                off unless the flag or settings.security.enabled says otherwise)
  alignment:    [--alignment <manifest>] [--alignment-lenient]
                (goal -> requirement -> artifact/evidence/change explicit graph;
                alignment/1 single goal, alignment/2 one-root goal tree, or
                alignment/3 evidence bound to an actual successful run command;
                missing manifests, orphan requirements, missing evidence, dangling
                refs, hash/locator mismatch, unlinked changes and non-goal changes
                refuse before any write. Auto-runs when the project has
                .agent/alignment.json and settings.alignment.enabled is true;
                --alignment overrides the path, --alignment-lenient downgrades
                should-requirement gaps to warnings. must gaps always refuse.
                After the run, journal-end's actual changed paths are fed back
                through the same gate (alignment-post); alignment/3 run commands
                are matched against the actual successful run[] entries. A run
                that writes outside the declared graph, or whose evidence command
                never ran, ends as "unaligned after run", not a pass.)
  stability:    [--stability <manifest>] [--no-stability]
                (repeat a declared command list and classify stable-pass / stable-fail /
                flaky / nondeterministic / jittery / unstable-fail / unknown; a gate
                passes only when the probe exits 0 and status is stable, so unknown,
                flaky, jittery and deterministic failure all refuse before journal-begin.
                Auto-runs when .agent/stability.json exists and settings.stability.enabled
                is true; --stability forces a path, --no-stability disables auto-detection.
                The manifest's commands are policy-classified before the probe executes
                them (a manifest cannot bypass the command policy). Probe commands must
                use temp/ignored paths: they run before journal-begin, so their writes are
                outside the task journal.)
  delta:        [--delta --against <prev-receipt>] [--delta-full <path>]
                (subagent chains: only changed fields + hash refs for unchanged ones;
                --rebuild <delta> --against <prev> [--out <full.json>] reconstructs
                the receipt byte-identically -- lossless, hash-verified, fail-closed)
  gates:        [--parallel-gates]  (affected/policy/constraints concurrent; opt-in)
  watchdog:     [--gate-deadline-affected S] [--gate-deadline-policy S]
                [--gate-deadline-constraints S]   (default 600s each)
                affected timeout -> sound fallback: full run, unproven (not a skip);
                policy/constraints timeout -> fail-closed refusal naming the gate

Subagent usage: a subagent running a task passes its own id (--agent-id sub-7). The id is
recorded in the receipt (top level and every run[] line, appended fields only -- old
receipt fields untouched) and, via `ledger.py add --agent-id`, on each cost line. With no
flag the receipt is exactly what it always was.

Budget gate (honest scope): the tool layer cannot measure model-side token usage.
--budget-token N is a DECLARATION by the caller. A declared value <= 0 refuses before
run, suspends the session (reason=budget, censored -- not a failure) and prints the
continuation block. No flag, no gate. When the session's cost ledger already carries
token records (--spent-token from earlier runs of the same task-id/agent-id scope), the
gate subtracts them: remaining = declared - recorded. With no token records the gate
stays pure declaration -- recorded WALL never substitutes for tokens.

Cost accounting (honest scope): {COST_NOTE}. Entries land in <Store>/cost-ledger.json
(command-level key + agent-id) and the verdict tail gains one appended `cost:` line.
Additionally --spent-token appends one spend entry to the attest hash chain
(<Store>/attest-ledger.jsonl, {ATTEST_NOTE}). The budget gate consumes the ATTEST
CHAIN BALANCE when the chain exists (remaining = declared - chain spent_net for the
scope); with no chain it keeps the old cost-ledger/declaration behavior, labeled
declared-only in the receipt budget.source. A chain that fails verify refuses the
gate outright (fail-closed). `attest.py import --from-ledger` brings old cost-ledger
spent entries onto the chain so already-recorded spend is neither lost nor counted
twice (identity derivation is shared: task-id, or agent-id, or anon -- same rule in
both writers).

Claim audit (--claims-file, honest scope): {CLAIMS_NOTE}
The audit runs after constraints and before journal-begin: a run is not allowed to
even start on top of claims that contradict reality.

Coordination gates (multi-agent, opt-in; honest scope): --claim-gate answers "am I
allowed to write these paths?" with the same tri-state table as trit-orch's ClaimStore
(true = every changed path is covered by my live claim; false = another owner overlaps;
unknown = not claimed / only partly covered / ledger unreadable). False and unknown
both refuse -- an unclaimed path is not a permission. --handoff answers "is this the
same tree the previous agent handed over?" with trit-orch::handoff_gate's table
(true = valid, unexpired, base_commit and state_hash match; unknown = moved/expired/
state unprovable; false = malformed). Both gates are host-side checks before run;
they are not a security boundary (the claim ledger is a coordination file, not an ACL).

Caps (honest scope): {CAPS_NOTE}
Defaults when --caps is given without parameters: mem 2048 MB, 64 procs, 1800 s.

Delta receipt (--delta --against <prev-receipt>, opt-in; subagent chains): the receipt
is diffed field-by-field against the previous receipt of the same task -- changed
fields travel in full, unchanged fields as bare uppercase sha256 refs (the same
digest family/format as the journal manifest, so any hash can be pulled with
`journal.py get -Hash <hex>`). Lossless by construction: `--rebuild <delta>
--against <prev> -Out <full>` reconstructs the receipt byte-identically (the delta
records the new key order; every unchanged ref is hash-verified at rebuild and a
mismatch refuses). --delta-full <path> additionally writes the full-shape receipt
of this run (audit companion). Diff granularity: two levels -- an unchanged
top-level key is one hash ref; a changed dict key (e.g. `volatile`) is diffed one
level deeper so its stable sub-fields also become refs.

Receipt shape note: steps entries carry step/verdict/exit/output and run entries
command/exit/tail(/caps/agent_id); the per-step and per-run walls live in
volatile.steps_seconds / volatile.run_seconds, index-aligned with those arrays.

出处 (usage provenance, for the prefix-stable work): industry prompt caching --
Prompt Cache (MLSys'24, arXiv:2311.04934), CacheBlend (EuroSys'25); provider
cached-input discounts 50-90%; measured agentic savings 41-80%. The cacheable
prefix is manufactured here deterministically; provider hit rate is not locally
measurable and is claimed nowhere.

Exit codes: 0 all good; 1 a guard refused or the command failed; 2 bad invocation.
"""
