# CMD-DRIVER: PTC-Style Command-Line Error Reduction

**In one sentence**: replace "the model sends one command per turn, waits for output, then retries" with "write an execution plan first, let the driver run it to completion, verify step by step, return only a summary". It does not weaken quality gates: any nonzero step, timeout, or failed verification makes the task red immediately; full logs stay in a local receipt.

## 1. Why

Command-line errors are rarely single-point problems; common chains are:

- misspelled command, wrong cwd, missing interpreter;
- disk full, insufficient permissions, timeout;
- after a write fails the model cannot see the real result and retries blindly, stacking errors into a loop;
- complete stdout/stderr of every step enters the next context, making history thicker and thicker;
- to "look successful" verification is skipped, and a bad artifact is delivered.

PTC (Programmatic Tool Calling) moves mechanical actions out of the model loop first: one plan, the driver executes continuously, and only a result summary returns to the model. Referring to a public video's claim, one case went from 2.91 million tokens to about 308,000, 70 steps to 3, and 198.4 seconds to 89.7 seconds. This repo does not reproduce those numbers; it only lands the same engineering discipline.

Reference: https://v.douyin.com/rwtJ39AJDT0/

## 2. Four-Stage Structure

```text
plan.json
  -> preflight（cwd/可执行文件/输出目录/剩余空间/plan schema）
  -> execute（argv 数组，不经过 shell；逐步超时）
  -> verify（stdout/regex/文件/JSON 字段/文件数）
  -> receipt（摘要进上下文，完整 stdout/stderr 留本地）
```

Plan example:

```json
{
  "schema": 1,
  "name": "example",
  "min_free_mb": 32,
  "steps": [
    {
      "id": "gen",
      "argv": ["python", "tools/build.py", "-Out", "${OUTDIR}/out.json"],
      "verify": [
        {"type": "file_exists", "path": "${OUTDIR}/out.json"},
        {"type": "json_field", "path": "${OUTDIR}/out.json", "field": "ok", "equals": true}
      ]
    }
  ]
}
```

`${ROOT}`, `${OUTDIR}`, `${PLAN_DIR}` are expanded by the driver. `argv` must be a string array; **the `shell` field, pipe strings, and `retry` field are not allowed**, eliminating quoting, escaping, and blind retries at the source. (Gate: tools/cmd_driver.py plan validation/self-test)

## 3. Failure Policy

- **Stop first**: any nonzero step, timeout, or failed verification skips later steps; there is never "the previous step failed but the next already changed files".
- **No blind retries**: `attempts` is always 1; a timeout is marked `uncertain`, verify first and then decide, never auto-rerun inside the driver.
- **Expected nonzero allowed**: `expect_rc: [5]` for negative/probe commands; expected nonzero is not a runtime error, but still must pass `verify`.
- **Verification is not optional decoration**: a `verify` failure changes the step state to `verify_failed` and exits 1 overall.
- **Keep full logs**: the summary contains only step count, quality gates, error class, and first-failure summary; full stdout/stderr, arguments, cwd, rc, and duration go to the receipt.

Error classes:

| Class | Trigger |
|---|---|
| `not_found` | Executable not in PATH / path does not exist |
| `bad_cwd` | cwd does not exist |
| `disk_low` / `disk_full` | Output directory free space below threshold / ENOSPC |
| `permission` | EPERM/EACCES/Access denied |
| `timeout` | Child process timed out, marked uncertain |
| `nonzero` | Exit code not in `expect_rc` |
| `verify_failed` | Command succeeded but artifact verification failed |
| `os_error` | Other OS errors |

## 4. Verification Types

`stdout_contains`、`stdout_not_contains`、`stdout_regex`、`stderr_contains`、`stderr_not_contains`、`file_exists`、`file_absent`、`file_nonempty`、`file_min_bytes`、`file_count`、`json_field`、`json_keys`.

## 5. Readings and Usage

```powershell
python tools/cmd_driver.py -SelfTest
python tools/cmd_driver.py -Plan testdata/work-bench/ptc-plan.json -Out target/agent-quality/ptc-receipt.json
python tools/cmd_driver.py -Plan <plan.json> -Out <receipt.json> -DryRun
```

`-DryRun` runs only preflight, not commands. `-Quiet` leaves only the exit code on success; failures still print the first-failure summary. Exit codes: `0` all pass/dry-run OK, `1` execution or verification failure, `2` invalid plan or preflight failure.

PTC and `agent_verify` share the same layering: full receipts/logs stay local, the model reads only summaries or compact model views. `agent_verify`'s `--model-receipt` (audit original + compact routing view) and `--brief` (success prints only summary) are described in `AGENT-GUARDRAILS.md`'s "how to read receipts".

Local measurement:

```text
cmd-driver self-test: 34/34
cmd-driver: 4/4 steps ok / quality-gates 13/13 / retries 0 / errors 0
            context 117B (local-detail 51172B) / wall 1.92s
```

Full repository self-test (`pwsh tools/selftest.ps1`): **685 passed / 0 failed / 0 skipped**, with new `AU1` (driver self-test) and `AU2` (work-bench one plan, 4 steps) both passing in the full run.

`ptc-plan.json` uses **one command** to complete work-bench preflight, `-SelfTest 182/182`, `-Run 81/81 + negative 20/20`, and `-Repeat 2` consistency; quality gates are not lowered, and the summary returns only 117B to the model while the 51KB report stays local.

## 6. Boundaries

- Not a shell: commands execute as an argv array (see `tools/cmd_driver.py`), with no pipes, redirection, or `&&`; when pipes are needed, write a script and invoke it via argv.
- Not a security sandbox: it only orchestrates execution and verifies; it does not isolate permissions; untrusted plans should still run in a sandbox/controlled account.
- A full receipt may contain sensitive output; put `-Out` in a controlled directory; keep receipts local, do not paste them directly into public docs.
- Disk preflight checks only the output directory; writes to other disks can still fail, classified as `disk_full` and stopped.
- This proves "command execution is more controllable and quality gates still apply", not "no task can ever fail"; failures are exposed earlier and more clearly instead of hidden by retries.