# AGENT-METRICS: agent_verify Receipt Metrics Surface

> Positioning: for people observing agent orchestration in this repo. It answers: across a pile of `agent_verify` receipts, how many passed/failed/refused/suspended,
> where they got stuck, where time and declared tokens went, and how different agent/lang/profile groups differ.
> Boundary: reads receipts only, does not run agent_verify, does not replace `bench_orchestration.py`, does not turn low pass rates into refusal;
> token counts use only caller-declared values, not model-side usage measurements.
> Status: **working** (`agent_metrics.py -SelfTest` **178/178**; AR1 is integrated into `tools/selftest.ps1`).

## 1. Why This Layer

`agent_verify` writes a receipt on every run, but a receipt is a single audit object, not an operational surface:

- with 100 receipts in a directory, the distribution of passed / command failed / refused by policy / suspended (budget) has to be counted by hand;
- whether refusal stuck at `preflight` or `policy` determines whether to fix the environment or change the command;
- receipt fields `steps_seconds`, `run_seconds`, `wall_s`, `cost` are scattered across full/compact shapes and the `volatile` section; raw `jq` reads them easily wrong;
- if bad JSON, delta receipts, or files missing verdict/steps/run are silently skipped, metrics look cleaner than the real data.

## 2. Interface

```powershell
python tools/agent_metrics.py -Receipts <file|dir|glob|comma-list> `
  [-Out metrics.json] [-Strict] [-Quiet]
python tools/agent_metrics.py -SelfTest
```

- `-Receipts`: one file, a directory, glob, or comma-separated mixed list.
- `-Out`: write JSON metrics object; without it only print a summary.
- `-Strict`: exit 1 on bad JSON or missing verdict/steps/run; by default only count without changing exit code.
- `-Quiet`: keep only errors/exit code, do not print summary.
- Reads both full receipts and `--compact` receipts; delta receipts (`against`/`delta` envelope) are counted separately as `delta_skipped`, not as complete runs.

## 3. Metrics Object

Top-level 14 sections: receipts / verdicts / quality / exit_codes / steps / run / changes / budget / cost / claims / timing / groups / integrity / schema.

- `receipts`: file count, valid, full, compact, malformed, delta, byte quantiles, compact ratio.
- `verdicts`: raw verdict counts/ratios; normalized into seven classes `passed / failed / refused / suspended / dry_run / rejected / other`.
- `quality`: runs, counts per class, success/failure/refusal/suspension rates.
- `exit_codes`: distribution of top-level exit in receipts.
- `steps`: total step count, per-step `count/exits/verdicts/failures/seconds`, first_failure distribution, min/max/mean/p50/p95/p99 across all step seconds, top-5 slow steps.
- `run`: command count, exit distribution, non-zero, command-second quantiles.
- `changes`: runs with changes, total changed lines, changed-count quantiles per run.
- `budget`: runs with budget, declared/remaining totals/means, gate distribution.
- `cost`: declared token total/mean/quantiles, overhead total/mean, bookkeeping failure count.
- `claims`: runs with claim/handoff, verdict distribution, total claim paths.
- `timing`: wall-second quantiles and total, sum of step/run seconds.
- `groups`: runs, seven-class counts, success_rate, wall_mean grouped by `agent_id` / `lang` / `profile`.
- `integrity`: malformed, delta_skipped, missing_verdict, missing_steps, missing_run, strict_ok.

Output tails, raw command text, claim text, and root paths are not written into metrics — metrics answer distributions only; when on-site evidence is needed, go back to the original receipt.

## 4. Evidence and Readings

Six **real** `agent_verify` receipts from a temporary fixture (dry-run, proven pass, command failed, refused by policy, suspended budget, compact pass):

```
files=6 valid=6 full=5 compact=1 malformed=0 delta=0
runs=6 passed=2 failed=1 refused=1 suspended=1 dry_run=1
steps=46 run=3
wall p50=0.04s p95=0.0875s p99=0.0895s
first_failure: policy=1 run=1
groups/python: runs=6 success_rate=0.3333
```

This metrics object expands to **289 leaf fields**. The numbers above are one observation on a temporary fixture, not an SLO and not an estimate of real-task success rate; changing task, machine, or command changes them.

- `agent_metrics.py -SelfTest` **178/178**:
  - 60 synthetic receipts (full/compact 30 each, passed/failed/refused/suspended/dry-run/rejected 10 each), checking class and mode one by one (120 items);
  - 5 bad receipts + 1 delta envelope, checking malformed/delta/missing counts;
  - 6 real `agent_verify` scenarios (dry-run / pass / command failed / policy refuse / budget suspend / compact), checking rc, receipt class, aggregate counts, and first_failure;
  - aggregate assertions cover verdict/exit, step/run seconds, cost/budget, claims, byte quantiles, per-agent/lang/profile, strict.
- AR1 in `tools/selftest.ps1` calls the same self-test, requiring `passed == total` and total ≥100; this branch's full selftest is **677 passed / 0 failed / 0 skipped**.

## 5. Boundaries (Honest)

- `cost.tokens` in receipts is the caller's `--spent-token` declaration, not model-side metering; without a declaration it is `null` and will not be filled with 0 to pretend "no cost".
- `wall_s` / `steps_seconds` / `run_seconds` are tool-layer wall clock; concurrency, cache, and machine load all change them; quantiles describe this batch of receipts only, not an SLO.
- `-Strict` rejects only bad input, not low `success_rate` — an observation surface is not a gate.
- Delta receipts are not complete runs; they count in `delta_skipped` and do not enter verdict/cost statistics.
- The metrics object contains no raw output/command text/root paths; return to the original receipt for review.