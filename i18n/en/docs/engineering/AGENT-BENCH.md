# AGENT-BENCH: Real-Task Benchmarks and the External Benchmark Lineage

> Positioning: answer "can agent orchestration actually run through on real tasks", not just look at receipt fields.
> This document records the coverage lineage of external benchmarks, this repo's local slices, task format, readings, and boundaries.
> Status: `agent_bench.py -SelfTest` **331/331**; `-Run` **28 tasks / 53 runs**;
> `-Repeat 2` **106 runs / 28 tasks × 2 all pass**; AR1 + AS1 wired into `tools/selftest.ps1`.

## 1. Why Not Another Batch of Synthetic Receipts

`agent_metrics.py` can count receipts, but receipts are output of the orchestration chain; it cannot prove:

- whether a real code task's gold patch can be executed and pass `agent_verify`;
- whether a behaviorally wrong negative patch is blocked by tests and the orchestration chain together;
- whether non-happy-path branches like policy, budget, dry-run, compact really follow semantics;
- whether repeating the same task gives stable results (pass^k), not a one-off accidental pass.

`agent_bench` turns these four things into rerunnable real-task fixtures: each patch task has
initial code, gold patch, negative patch, real `unittest` command; each task runs `agent_verify` in an
isolated temporary directory, reads receipt to judge class/exit/run/step/落盘内容.

## 2. External Benchmark Lineage and This Repo's Slices

Only select benchmarks directly related to "code/terminal/workflow/reliability"; web, GUI, DB, ML training are
explicitly not reproduced, kept only as coverage boundaries.

| Benchmark | What it tests | Corresponding local slice in this repo | Not reproduced |
|---|---|---|---|
| SWE-bench / Verified (arXiv:2310.06770; swebench.com/verified) | Real GitHub issue + PR patch + tests | 19 Python bugfix/feature/refactor/etc. fixtures, gold/negative dual patch | GitHub issue corpus, real PRs, LLM-generated patches |
| Terminal-Bench (arXiv:2601.11868; OpenReview a7Qa4CcHak) | Real terminal tasks, Docker environment, human-verified tests | CLI/off-by-one/security/policy/receipt scenarios, real command execution | Docker containers, 89 official tasks, human grading |
| AgentBench (arXiv:2308.03688) | 8 interactive environments: OS/DB/KG/game/web/household | Code, CSV, CLI, policy four classes of local tasks | OS/DB/KG/web/game environments |
| τ-bench (arXiv:2406.12045; taubench.com) | Simulated user + API + domain policy + pass^k | policy refusal, budget suspension, `-Repeat`'s pass^2 | Simulated user, retail/airline/telecom API databases |
| TheAgentCompany (arXiv:2412.14161) | Simulated company browsing/coding/communication/long-horizon tasks | Small workflow tasks like ledger/config | Company intranet, colleague simulation, 175 official tasks |
| OSWorld / WebArena / WorkArena (arXiv:2404.07972 / 2307.13854 / 2403.07718) | GUI operation on real OS, web, enterprise SaaS | Boundary only, no GUI | Browser, desktop, ServiceNow |
| GAIA (arXiv:2311.12983) | General assistant questions with multimodality, web, tool use | Boundary only | Web retrieval, multimodality, private answers |
| MLE-bench / RE-Bench (arXiv:2410.07095 / 2411.15114) | Kaggle ML engineering, AI R&D long-horizon tasks | Boundary only | Training, GPU, Kaggle environments |
| Spider2-V (spider2-v.github.io) | Data science/engineering workflows, CLI+GUI | One CSV aggregation slice `py-csv-average` | 20 enterprise apps, GUI, 494 tasks |
| Agent evaluation survey (arXiv:2507.21504) | Consistency/robustness/cost/safety dimensions | Include pass^k, negative, refusal, budget in local report | Do not treat survey as local conclusion |

Beyond references, do not copy "public benchmark numbers" into this repo; local fixtures are **independent implementations**, not a subset of any
upstream dataset.

## 3. Local Task Matrix

Task file `testdata/agent-bench/tasks.json` (schema 1), 28 tasks:

| Group | Tasks |
|---|---|
| bugfix (10) | `py-sum-offbyone` `py-json-schema-email` `py-multifile-key` `py-date-inclusive` `py-ledger-balance` `py-dedupe-order` `py-retry-backoff` `py-priority-max` `py-word-count-punct` `py-compact-sum` |
| feature (3) | `py-cli-upper-flag` `py-person-fullname` `py-config-fallback` |
| refactor/data/security (3) | `py-normalize-refactor` `py-csv-average` `py-path-traversal` |
| text/finance/cli (3) | `py-text-wrap` `py-money-cents` `py-cli-exitcode` |
| multi-language (6) | Node: `js-array-sum` `js-slug-normalize`; Go: `go-max` `go-dedupe-order`; Rust: `rs-sum-offbyone` `rs-normalize-lower` |
| non-happy-path (3) | `sec-policy-refuse` `agent-budget-suspend` `agent-dry-run` |

Each patch task contains:

```json
{
  "id": "py-sum-offbyone",
  "kind": "patch",
  "files": {"calc.py": "...", "test_calc.py": "..."},
  "gold": {"calc.py": "..."},
  "negative": {"calc.py": "..."},
  "changed": ["calc.py"],
  "negative_changed": ["calc.py"],
  "commands": ["{py} -m unittest -q"],
  "expect": {"gold": "passed", "negative": "failed"}
}
```

- `{py}` is replaced with the current interpreter and quoted before execution.
- `kind=compact` uses the same gold/negative, plus passes `--compact`, and also checks receipt mode.
- `kind=policy/budget/dry_run` needs no gold patch, only checks the branch's verdict, run absence/budget fields.
- Task file contains no absolute paths, `..`, symlinks; each variant gets its own temporary root on execution.

## 4. Interface

```powershell
python tools/agent_bench.py -List
python tools/agent_bench.py -SelfTest
python tools/agent_bench.py -Run -Out bench.json
python tools/agent_bench.py -Run -Candidates target/agent-bench-solutions -Out target/agent-bench.json
python tools/agent_bench.py -Run -Repeat 2 -Out bench.json
```

- Default runs gold/reference + negative; with `-Candidates` runs the candidate file tree at
  `<task-id>/<相对路径>`, no longer using gold.
- `-Task` / `-Category` filter; `-Repeat N` produces pass^k stability readings.
- `-Strict` exits 1 on any unexpected result; default reports without blocking.
- `-Out` writes per-run results + `agent_metrics` aggregate metrics; `-Keep` keeps temporary root.
- `-Candidates` takes a "file tree", does not parse git diff; candidate puts all changed files under
  `<task-id>/`.

## 5. Readings

Full `tools/selftest.ps1`: **677 passed / 0 failed / 0 skipped** (including AR1 + AS1).

One `-Run` (local Windows, Python 3.13 + Node 22 + Go 1.27 + Rust 1.99, `-Timeout 120`):

```
tasks=28 runs=53
reference=25/25 passed
negative=25/25 detected, false_accept=0
special=3/3 passed
wall=32.66s
agent_metrics: receipts=53, steps=516, wall_p95=1.526s
```

One `-Repeat 2`:

```
tasks=28 runs=106
reference=50/50 passed
negative=50/50 detected
special=6/6 passed
repeat_all_ok=28/28
wall=64.21s
agent_metrics: receipts=106, steps=1032
```

Self-test:

```
agent-bench self-test: 331/331
```

331 items cover: suite structure (task count/category count/language count), gold/negative dual run, each run's
rc/class/mode/run presence/nonzero/patch persistence, policy refused+no run, budget
declared=0+no run, dry-run no run, compact receipt mode, metrics receipt count/bad receipts zero/strict_ok.

## 6. Boundaries (Honest)

- **Not an LLM capability score**. gold/negative are human-written reference patches; 19/19 proves "the orchestration chain can execute and is
  blocked by tests", not that any model can write these patches.
- **Not upstream dataset reproduction**. No SWE-bench/Terminal-Bench instances downloaded; tasks and code are all
  local independent fixtures; do not compare this repo's readings against public leaderboards.
- **Only four local runtimes**. Python/Node/Go/Rust test commands really execute in temp directories; no
  browser, desktop, database, ServiceNow, Docker, GPU, nor Java/C#/TypeScript projects.
  OSWorld/WebArena/WorkArena/GAIA/MLE-bench are only in the coverage table, not the execution surface.
- **No simulated user**. τ-bench's user simulator and multi-turn policy dialogue are not reproduced; here only
  policy static refusal and budget/refusal branches.
- **negative is not a security attack set**. negative is behaviorally wrong patches, not exploit or red-team corpus.
- **pass^k only proves deterministic fixtures are stable**. 22 tasks × 2 all pass does not equal reliability
  on real task distributions; real tasks still need separate statistics by task family, language, environment.
- **`agent_metrics` success rate cannot be read directly**. In benchmark reports negative deliberately fails,
  so overall `success_rate` is dragged down by negative; look at `reference`, `negative`, `special`
  three groups, not overall success_rate.