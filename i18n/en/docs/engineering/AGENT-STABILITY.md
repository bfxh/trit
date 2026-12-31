# Agent Stability/Jitter Probe (flaky / nondeterministic / jittery)

## Why Add This Layer

"This run passed" is often read by agents directly as "this thing is stable". But in a development project at least four different things
are masked by the same exit 0:

- Same test passes this time, fails next time (flaky test);
- Passes every time, but output differs every time (nondeterministic);
- Same output every time, but duration fast/slow (jitter);
- Fails every time, but failure code/output still changing (not flaky, but a more unstable failure).

Running once, or recording one exit code, cannot separate "stable pass" from "accidental pass".
`tools/stability_probe.py` makes this an **observer that repeats execution, is recomputable, and does not let unknown through**:
manifest declares what to probe, tool repeats runs per command, report keeps each run's exit code, duration, and
output SHA-256, finally classifies by fixed rules.

It does not judge "whether this test semantically tests the right requirement" — that is
[`AGENT-ALIGNMENT.md`](AGENT-ALIGNMENT.md)'s v3 run-bound evidence to answer.
It only answers: **same command repeated, is the result stable.**

## Manifest Format `stability/1`

```json
{
  "schema": "stability/1",
  "repeat": 3,
  "warmup": 1,
  "timeout_s": 120,
  "max_duration_ratio": 3.0,
  "require_identical_output": true,
  "commands": [
    {
      "id": "T1",
      "command": "python -m pytest tests/test_a.py -q",
      "repeat": 5,
      "timeout_s": 60,
      "max_duration_ratio": 3.0
    },
    {
      "id": "T2",
      "command": "cargo test -p trit-orch --test ledger_cross_process",
      "repeat": 3
    }
  ]
}
```

Top-level fields:

| Field | Default | Description |
| --- | --- | --- |
| `schema` | required | fixed `stability/1` |
| `repeat` | `3` | repeat count per command, `2..50`; `repeat=1` directly unknown |
| `warmup` | `0` | warmup runs before formal measurement, `0..5`; warmup exit codes count toward flaky, duration/output fingerprint excluded |
| `timeout_s` | `120` | per-run timeout seconds, `0.1..3600` |
| `max_duration_ratio` | `3.0` | per-run max/min duration ratio threshold, `1..100` |
| `require_identical_output` | `true` | whether repeated runs require same stdout+stderr fingerprint |
| `commands` | required | non-empty array; each item has unique `id` and non-empty `command` |

Each command can override `repeat` / `warmup` / `timeout_s` / `max_duration_ratio` /
`require_identical_output`; CLI `--repeat`, `--warmup`, `--timeout-s`,
`--max-duration-ratio`, `--lenient-output` override the whole manifest. Commands run via shell,
working directory fixed to `--root`; manifest path must stay inside root, absolute path/`..` escape
refused as `manifest-outside-root` (gate: `tools/stability_probe.py`).

`warmup` exists to remove "first compile/cold start" from duration judgment, not to make failures disappear:
if warmup run times out or fails to start, overall still `unknown`; if warmup run non-zero but formal measurement
all passes, overall still `flaky`. Warmup only affects duration and output fingerprint statistics.

## Classification Rules

Each command classified independently; overall report takes most severe status.

| Classification | Observation | Meaning |
| --- | --- | --- |
| `stable-pass` | all exit 0; output fingerprint same (or explicitly allow drift); duration ratio within threshold | this batch of repeated runs passes stably |
| `stable-fail` | all non-zero; output fingerprint same | deterministic failure; not flaky, but also not pass |
| `flaky` | same command has both exit 0 and non-zero | most common flaky test / timing jitter |
| `nondeterministic` | all exit 0, but output fingerprints differ | passes but result not reproducible |
| `jittery` | all exit 0, output same, `max/min` duration exceeds threshold (and fastest run ≥ 1 ms) | duration jitter |
| `unstable-fail` | all non-zero, but exit code or output still changing | unstable failure, not deterministic failure |
| `unknown` | any timeout or failed start | cannot judge; treat as fail-closed |

Classification looks at all exit codes (including warmup): warmup fail + formal pass is still `flaky`; `jittery` /
`nondeterministic` only look at formal measurement duration and output fingerprint, avoiding first compile counted as jitter.

Overall status:

| Status | Exit code | Condition |
| --- | --- | --- |
| `stable` | `0` | all commands `stable-pass` |
| `failed` | `1` | any `stable-fail`, and no more severe instability |
| `unstable` | `1` | any `flaky` / `nondeterministic` / `jittery` / `unstable-fail` |
| `unknown` | `3` | manifest missing/bad JSON/invalid structure, or any command timeout/failed start |
| bad invocation | `2` | CLI args out of range (e.g. `repeat<2`) |

`unknown` is never pass: manifest unreadable, wrong schema, command timeout, process won't start all
`exit 3`. Only all `stable-pass` is `exit 0`.

## Usage

```bash
python tools/stability_probe.py \
  --root . --manifest .agent/stability.json

python tools/stability_probe.py \
  --root . --manifest .agent/stability.json --json

python tools/stability_probe.py \
  --root . --manifest .agent/stability.json \
  --repeat 5 --warmup 1 --timeout-s 60 --out target/stability.json

python tools/stability_probe.py self-test
```

`--out` writes an ASCII JSON report; each command in report records:

- `classification`, `exit_codes`, `passes` / `failures`;
- `warmup`, `warmup_exit_codes`, `warmup_failures` / `warmup_runs`;
- `duration_ms`, `duration_min_ms` / `duration_max_ms`, `duration_ratio`;
- `distinct_outputs`, each run's `output_sha` and `output_bytes`;
- each run's `timeout` / `error` (if any).

Tool does not save raw stdout/stderr, only SHA-256 and byte count, avoiding writing sensitive info in test logs
into report; to see raw text rerun one command.

## Thresholds and Boundaries

- **Repeat count is not proof.** `repeat=5` all pass only says "these 5 runs did not wobble", not proof the 6th
  won't fail. To catch low-frequency flaky, raise `repeat`, or use CI rerun history as external evidence.
- **Duration ratio is relative.** Default `max_duration_ratio=3.0`; commands with large startup overhead dilute
  real jitter. For slow-startup but short-execution commands, explicitly lower threshold or change to absolute duration
  cap; the latter not yet modeled by this tool.
- **Warmup only removes cold start, does not prove later stability.** `warmup=1` excludes first compile/cache fill
  duration from `duration_ratio`; it cannot remove later lock contention, GC, disk jitter.
  Warmup exit codes still count toward flaky, cannot be used to "wash away" first failure.
- **Output fingerprint is byte-level.** CRLF/LF, timestamps, random IDs, concurrent log order all make
  `distinct_outputs` grow; this may be real nondeterminism, or just log noise.
  Manifest can explicitly set `require_identical_output=false`, but report still records
  `distinct_outputs`, cannot pretend output is identical.
- **Timeout kills process tree.** Shared implementation mouth is `tools/proc_tree.py` (Windows
  `taskkill /PID x /T /F`, POSIX new session + `killpg`), this tool's timeout path shared with
  `checks.py`/`cmd_driver.py`/`security_gate.py`/`sandbox_run.py`/`agent_verify.py`/
  `lsp_registry.py`/`simchain.py`/`subagent_dispatch.py`/`agent_bench.py`/
  `model_router.py`/`capacity_lease.py`/`scripts/depth_sweep.py`.
  `subprocess.run(..., timeout=N)` itself only kills direct child, grandchildren keep occupying temp dirs and
  capacity leases — this promise previously only this tool kept. Two other **equivalent but independent** implementations not merged:
  `scripts/mutation_check.py::kill_tree` (mutation gate's own, plus a `proc_gone` zombie criterion,
  moving would disturb its mutation registry baseline) and `tools/run_caps.py` (own `os.setsid()` then kills by process group).
  Boundary: a grandchild that actively leaves process group with a second `setsid()`, `killpg` cannot hit
  (Windows `/T` goes by parent-child relation, still hits).
- **Command is a trust boundary.** Manifest `command` is executed by shell; when wired into `agent_verify`
  first passes `tools/policy.py`, but policy allow does not equal side-effect safety. Only run on trusted repo/manifest,
  do not stitch external input directly into manifest. Report records `command` verbatim, do not write token/
  password into command, use env vars or external credentials.
- **No auto-fix.** Probe only classifies and preserves evidence, no rerun-until-green, no modifying tests, no judging
  "whether this jitter is acceptable"; whether to block merge is caller/CI's decision.

## Integration with `agent_verify`

Probe already wired into `agent_verify` chain, located after `alignment`, before `journal-begin`:

- Runs automatically when project has `.agent/stability.json` and `settings.stability.enabled=true` (default);
- `--stability <manifest>` forces manifest, `--no-stability` disables this auto-discovery;
- Each `command` in manifest first batch-classified by same `profile`'s `policy.py`, **refused before probe execution**,
  manifest cannot bypass command policy;
- Only probe `exit 0` and `status=stable` pass; `flaky` / `nondeterministic` /
  `jittery` / `stable-fail` / `unknown` all refused before `run`, receipt `verdict` is
  `refused by stability` or `refused by stability policy`;
- Receipt `stability` section records `status`, `exit`, `commands`, `runs`, `warmup_runs`,
  each classification count, failed command ids and report path/hash; `target/agent-stability/stability-gate.json`
  is full report;
- Probe commands execute before `journal-begin`, so **write temp dirs/git-ignored paths**;
  they do not belong to this task's journal changes. `policy` pass does not equal side-effect safety.

Standalone run still available, suitable for manually probing one command before commit:

```bash
python tools/stability_probe.py \
  --root . --manifest .agent/stability.json --repeat 5 --warmup 1
```

## Relationship with Existing Capabilities

- `tools/agent_bench.py -Repeat N` is pass^k stability reading of bench fixtures;
  it only covers bench tasks, not general project command flaky probe.
- `tools/agent_verify.py`'s `alignment-post` proves "declared run command actually succeeded",
  but does not repeat execution, nor compare exit codes/output/duration across runs.
- CI rerun history can catch cross-job flaky, but needs external API/logs; this tool is a local,
  offline, recomputable supplement, not replacing CI history.
- Merge waiter's "rerun once on capacity incident" (`scripts/gitflow.py`'s `rerun_capacity_runs`) and this probe are two things:
  probe judges "same command repeated is it consistent", rerun only handles readings where **it never finished** (`cancelled`/`timed_out`).
  Boundary must hold: `fail` never reruns — washing flaky green via rerun is exactly what this file opposes.

Probe is an optional default gate of `agent_verify` (opens only with manifest), not unconditional full repetition; projects without
manifest pay zero. If an agent wants to claim "stable", receipt should contain `stability.status=stable`
and `runs>0`, not just cite one `exit 0`.

## Tests and Readings

- `python tools/stability_probe.py self-test`: 38/38, covering stable-pass,
  stable-fail, flaky, unstable-fail, nondeterministic, jittery, warmup removing cold start,
  warmup failure not whitewashed, timeout/unknown, bad manifest, manifest outside root,
  `require_identical_output=false` etc. Cold start/warmup branch directly constructs run samples fed to
  `_classify`, not relying on real sleep timing; real probe execution covered by ST2-ST6.
- `tools/selftest.ps1`'s `ST1`: wires probe self-test into full repo self-test (currently 38 items);
  `ST1b`: `tools/proc_tree.py --self-test` (7 items, including grandchild heartbeat stop and same-group child criteria);
  `ST2-ST6`: stable pass enters run, deterministic failure refused, flaky refused, `--no-stability`
  skips, manifest command refused by policy does not execute probe. Full repo currently **721 items: measured locally 718 passed /
  3 failed / 0 skipped** (Python full repo; those 3 are AT1/AT2/AU2 XLSX tasks, local machine lacks
  `openpyxl` ⇒ `tools/work_bench.py` raises RuntimeError directly, CI provides via `pip install openpyxl==3.1.5`;
  this step adds `SU1` (`scripts/self_update.py` review then apply), `SV1` (`scripts/gitflow.py` merge evidence gate,
  itself 262 items), `SV2` (`scripts/merge_gate.py` criterion itself, 55 items) and `SV3`
  (`scripts/release.py` release/sign tag, 25 items) — these four in full repo's 721 each count as 1,
  counts in parentheses are output of the invoked module's own `--self-test`, not constituents of 721;
  DeliveryReceipt's 6 items run separately in
  `cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check`).

## What It Does Not Do

- Does not treat `stable-fail` as flaky: deterministic failure is "broken", not "occasionally broken".
- Does not treat `unknown` as pass: timeout/start failure has no conclusion, must fail-closed (gate: `tools/stability_probe.py`).
- Does not use single exit 0 to pass off stability; nor write repeat-5-all-pass as "proven stable".
- Does not replace semantic alignment, code review, CI history analysis; it only adds "same command repeated is it stable"
  this layer of observation.