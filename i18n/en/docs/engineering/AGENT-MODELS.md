# AGENT-MODELS: Role-Based Model Routing for Subagents

> Positioning: choose models for the "one main agent with multiple subagents" scenario. Different roles (writing docs, changing code, reviewing,
> sandbox experiments, frontend dashboards, backend engineering) can land on different models, no need for the whole chain to share one model.
> Boundary: the router only solves "choose whom + record whom was chosen", not "who is smarter"; latter must rely on evaluation and receipts.
> Status: **working end-to-end** (`tools/model_router.py --self-test` 19/19; dispatcher
> `tools/subagent_dispatch.py --self-test` 27/27). Local `probe` only prints
> `env* env-present` (proves env var exists, not authentication): 2026-11-22's real `deepseek-chat`
> call returned **HTTP 401 invalid api key**, so real external calls have not yet succeeded; do not take `probe`
> as proof of auth/quota/model name.

## 1. Why Routing Separately

- The optimal model for writing docs and changing code is often not the same: long context/style, tool calls, code correctness,
  cost — four axes differ; one model doing everything averages down every axis.
- Subagents' prompts, tool permissions, and sandbox policies also differ; model choice must bind to role for a reproducible
  "this role uses this model" convention. (gate: `tools/model_router.py`)
- "Can connect" does not equal "good quality". The router only probes availability (command present, env var present),
  does not send network requests at routing stage, nor pass off character count as tokens.

## 2. Configuration

Defaults to reading `<仓库>/.agent/models.json` (local config, gitignored); template at
`tools/models.example.json`. Write only env var names, **no secret literals**:

```json
{
  "version": 1,
  "models": [
    {
      "id": "deepseek-chat",
      "provider": "openai-chat",
      "base_url": "https://api.deepseek.com/v1",
      "model": "deepseek-chat",
      "api_key_env": "DEEPSEEK_API_KEY",
      "roles": ["docs", "code", "sandbox"],
      "priority": 10,
      "context": 65536,
      "cost": "paid",
      "capabilities": ["text"],
      "enabled": true
    },
    {
      "id": "deepseek-reasoner",
      "provider": "openai-chat",
      "base_url": "https://api.deepseek.com/v1",
      "model": "deepseek-reasoner",
      "api_key_env": "DEEPSEEK_API_KEY",
      "roles": ["review", "docs"],
      "priority": 20,
      "context": 65536,
      "cost": "paid",
      "capabilities": ["text"],
      "enabled": true
    }
  ],
  "routes": {
    "default": ["deepseek-chat"],
    "docs": ["deepseek-chat"],
    "code": ["deepseek-chat"],
    "review": ["deepseek-reasoner"],
    "sandbox": ["deepseek-chat"]
  }
}
```

- `provider=openai-chat`: POST `<base_url>/chat/completions` (if base_url already ends with
  `/chat/completions` do not append again); `api_key_env` points to env var.
- `provider=command`: local CLI, stdin receives prompt, or place `{prompt}` / `{prompt_file}` /
  `{role}` / `{model}` placeholders in argv. Suits installed codex/claude-like CLIs; command inherits
  current environment (does not scrub keys), wrap untrusted prompts with `tools/sandbox_run.py`.
- `routes` is **human policy**, tried in list order; `--prefer cost|priority|context` only reorders
  available candidates, does not change "refuse when none available".

## 3. Commands

```powershell
python tools/model_router.py validate --json
python tools/model_router.py probe
python tools/model_router.py route --role docs --json
python tools/model_router.py route --role review --require text --prefer cost
python tools/model_router.py call --role docs --prompt-file task.md `
  --out draft.md --receipt .agent/model-receipt-docs.json
```

- `route` exits 2 when no available model can be selected, and lists each candidate's unavailable reason; no silent fallback to some paid model.
- `call` output writes to `--out`, receipt writes to `--receipt`: `model`, `provider`, `prompt_sha256`,
  `output_sha256`, `seconds`, `usage` (record if API has it, else null), `error`.
- `call` HTTP failure/command failure/timeout all exit 2, receipt `ok=false`; error pages are not taken as model output.

## 4. Subagent Dispatch (Real Parallelism, Not Just Routing)

`tools/subagent_dispatch.py` is the execution surface of "models by role", not just printing `route` metadata:

```powershell
python tools/subagent_dispatch.py --plan tasks.json --root . --parallel 3 `
  --receipt .agent/subagent-dispatch.json
```

```json
{
  "version": 1,
  "tasks": [
    {"id": "doc-readme", "role": "docs", "prompt_file": "tasks/doc.md", "out": "docs/README.md"},
    {"id": "code-fix", "role": "code", "prompt": "修这个 bug", "out": "src/fix.patch", "max_tokens": 2048}
  ]
}
```

- Each task uses the same `model_router` config to choose model; if none chosen only that task fails (`no-model`),
  no silent switch to default model. Different tasks can land on different models, `--parallel N` really parallel.
- High concurrency first passes capacity admission: default `--capacity auto` requests worker/memory/GPU/disk/IO lease from
  `tools/capacity_lease.py` when `--parallel > 2`, failure refuses whole batch;
  `--capacity enforce` requests for any parallelism. After approval writes five budget classes/deadline as
  CAPACITY CONTRACT injected into prompt, heartbeat renews during run, stop then release at end.
  See `AGENT-CAPACITY.md`.
- Each task by default passes `tools/context_guard.py` (`--guard enforce`) before provider call:
  prompt judged `quarantine` makes task `prompt-quarantined` before call, does not persist `out`;
  `--guard warn` only records `prompt_guard` and continues; `--guard off` disables. Receipt carries
  `guard` and per-task `prompt_guard` (verdict/max_severity/findings/input_sha256),
  does not record prompt raw text. See `AGENT-TEXT-GUARD.md`.
- Model output is also treated as untrusted data: under default `enforce`, if output judged `quarantine` or
  scan fails it is renamed to `<out>.quarantine[.N]`, original path left empty, task `output-quarantined`;
  under `warn` stays at original path and marked `output-flagged`; non-UTF-8 output first extracts printable segments and
  zip/tar text members then scans, only records `opaque` when no text can be extracted at all, not pretending scanned.
  Per-task receipt carries `output_guard` (verdict/max_severity/findings/input_sha256/bytes/
  binary/binary_view).
- Optional `--capability-policy <json>` passes action gate before provider call: `command` provider
  folded to Exec (command basename), HTTP provider folded to Network (`base_url` host);
  any decision not `True` marks task `capability-denied`, does not call provider, does not persist `out`.
  `--untrusted-origin` declares prompt comes from untrusted data, whether allowed is decided by policy's
  `allow_untrusted_origin`; binary located same as `sandbox_run`, missing means refuse.
  No policy = behavior unchanged.
- Output paths and task ids must be unique; `out` rejects absolute paths, `..`, `.git/.agent/node_modules/target`,
  existing by default refused, `--overwrite` or task `overwrite: true` allows overwrite (gate: `tools/subagent_dispatch.py`).
- Budget is **declared**: `budget_tokens<=0` refused before call; if budget declared but provider does not report `usage`
  (e.g. local CLI) => `budget-unmetered` failure; if `usage` reported then post-check, exceeded marked
  `budget-exceeded`. Prompt-side tokens unmeasurable before call, this is not passed off as "enforced".
- `--dry-run` only routes, no call, no output; receipt top level has `plan_sha256/config_sha256/models`
  and per-task `model/status/usage/output_sha256`. Capacity admission under `--dry-run` only simulates, persists no lease.
- Boundary: dispatcher does not replace `agent_verify`'s verification chain, nor automatically wrap `sandbox_run`; `command`
  provider is local CLI, trust rests with integrator (wrap sandbox for untrusted prompts).
  `--capability-policy` only judges which action provider call belongs to and whether policy allows, does not change
  where command actually runs. Capacity lease is probe estimate + coordination file, not cgroup/Job Object; bypassing dispatcher can still exceed.

## 5. Evidence and Boundaries

- Self-test coverage: config validation (duplicate id, dangling route, secret literal, non-http base_url), choose by role,
  `--prefer cost`, missing capability refused, unknown role falls back to default, HTTP stub call and usage, HTTP 500
  failure trace, command provider, command timeout, probe availability; 16 items total, all local fixtures, no real API requests.
- Local `probe`: `deepseek-chat`, `deepseek-reasoner` both available (only proves env vars exist, not that
  network/quota/model name valid; real call failure exposed by `call`'s exit 2 + receipt).
- Not a quality evaluator, does not auto "downgrade because cheaper"; `call` bills for real, tests use stub or `--model` choosing
  a free local provider.
- Config containing `api_key/token/secret` fields or `sk-...` shaped values is rejected by `validate`;
  env var values themselves are outside this tool's audit scope.

## 6. Not Implemented Yet

1. Model quality/cost evaluation matrix (same task compared across models, readings by role).
2. Failure retry and explicit degradation chain: currently fail = refuse, avoiding silent model switch; if wanted, plan must explicitly list fallback. (gate: `tools/model_router.py`)
3. Real external model connectivity: local DeepSeek credential returns 401; needs a valid credential, or a successfully configured
   `command` provider (`codex exec` exists but this round's call hung, not successfully configured).
4. Secret custody (currently only env vars; no keychain/secret manager integration).
5. Dispatcher auto-wrapping `sandbox_run`: currently command provider isolation explicitly wrapped by caller, not yet inlined.
6. Frontend/backend model duty list and human/agent surface contract: see
   [`AGENT-MODEL-MANIFEST.md`](AGENT-MODEL-MANIFEST.md); manifest is template, not connected to real frontend/backend models yet.

## 7. Frontend/Backend Model Manifest

Role-based model selection only solves "choose whom + record whom"; "what obligations this role takes on human surface and agent surface" is written separately in
[`AGENT-MODEL-MANIFEST.md`](AGENT-MODEL-MANIFEST.md) and
[`agent-model-manifest.json`](agent-model-manifest.json).

Minimal convention:

- Backend model defaults to code, complex engineering, high-risk engineering, math, failure paths; defaults to not human dashboard, chart narrative,
  paper layout, video editing. When a dashboard is needed deliver backend artifact + handoff, do not casually do frontend.
- Frontend model responsible for human dashboard, charts, paper-style layout and video; does not touch kernel semantics or backend core code.
- Human surface (README/dashboard) for humans; agent surface (JSON manifest/receipt/`GateReport`) for host to read. README is not machine contract.
- Human visual surface requires `text + image`; paper-style evidence requires `video`, without it mark `unrecorded`, not counted complete.
- Comparisons have figures; no data write `pending`, do not draw fake figures. Completion adjudication still belongs to `trit-orch`'s completion gate and trusted receipts.