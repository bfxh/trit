# S / S+ task gate (machine-decidable)

> Standard text: `docs/AGENT-TASK-STANDARD.md`. This document only explains **how to run the gate**, not repeating the standard's rationale.
> S+ task card template: `docs/specs/S-PLUS-TASK-TEMPLATE.md`.
> Goal: task cards can't pass the gate via prose; evidence packages can't pass via "passed locally".

## 1. Task card gate

```bash
python scripts/task_card_lint.py --root .
python scripts/task_card_lint.py --root . --json
```

Criteria:

- S card: four-gate keywords + nonempty acceptance section.
- S+ card: filename `S-PLUS-*.md`; all seven fields of `## 元数据` present; all five fields of `## 形式化 / 独立 oracle`
  present; acceptance section has real command blocks and "expected"; no `<...>` / `TODO` / `TBD`.
- All task cards: vendor/model binding like `GPT / Claude / OpenAI / Anthropic / Gemini / Copilot / Qwen / DeepSeek`
  forbidden; only capabilities, roles and acceptance (gate: `scripts/task_card_lint.py`).

Schema: [`TASK-CARD.schema.json`](specs/TASK-CARD.schema.json).

## 2. Evidence package gate

```bash
python tools/task_evidence.py --task docs/AGENT-TASKS/S-PLUS-X.md \
  --evidence docs/AGENT-TASKS/S-PLUS-X.evidence.json --json
python tools/task_evidence.py --all --root .
```

Criteria:

- `task_id / level / task_card_sha256` match the task card.
- Every recorded command `exit=0`; test count ≥ 1; docs / module / frontier gates are 0.
- S+ must have `oracle.independent=true`, `reproduction.status`, at least one negative result. (gate: `tools/task_evidence.py`)
- S+ must have a `routing` receipt, with role / task_id / task-card sha / prompt sha matching the task card. (gate: `tools/task_evidence.py`)
- Lean evidence must have `build_exit=0`, `sorry=false`, explicit `axioms` list. (gate: `tools/task_evidence.py`)
- If benchmark exists: ≥5 raw samples, degradation ≤10%. (gate: `tools/task_evidence.py`)
- Artifact path must exist, sha256 must match. (gate: `tools/task_evidence.py`)

Schema: [`TASK-EVIDENCE.schema.json`](specs/TASK-EVIDENCE.schema.json).

## 3. model_router receipt binding

S+ tasks can't use "I ran the strongest model" as evidence; receipts must be hard-bound to the task card (gate: `tools/task_evidence.py`):

```bash
python tools/model_router.py call \
  --task-card docs/specs/S-PLUS-TRIVEC-BRIDGE.md \
  --out answer.md --receipt trit-task-evidence.json
```

- `--task-card` uses the task card's full text as prompt, routing by the card's `role`; `--prompt` / `--prompt-file`
  are mutually exclusive with it; explicit `--role` inconsistent with the card is rejected outright.
- The receipt writes `task_id`, `task_card_sha256`; `prompt_sha256` must equal the same card's hash. (gate: `tools/task_evidence.py`)
- The S+ evidence package's `routing` section must exist, with `role / task_id / task_card_sha256 / prompt_sha256`
  matching the task card; `ok=true`, `exit=0`, `model/provider/output_sha256` all present. (gate: `tools/task_evidence.py`)
- Here we still only verify **receipt claims**, not re-calling the model; model output quality still relies on oracle, counterexamples and review.

## 4. agent_verify in-chain hook

`tools/agent_verify.py` adds task gates after preflight / budget, before checks (step names
`task-card-lint`, `task-evidence`):

- If any S / S+ task card exists in the repo, the chain runs `scripts/task_card_lint.py --root .`;
  if any card is prose, placeholder, or vendor/model-bound, the whole chain refuses before journal-begin.
- When no task is named, the chain runs `tools/task_evidence.py --all --root .`; if any evidence package
  schema / hash / routing receipt mismatches, the whole chain refuses.
- When a task is named, `--task-card` and `--task-evidence` must be given as a pair, both under
  `docs/AGENT-TASKS` or `docs/specs`; `task_evidence.py` does exact validation on this pair (gate: `tools/task_evidence.py`).
- `.agent/task.json` can pin the current task to the chain; when present the chain reads it automatically, no need to
  repeat arguments each time, and it can't be half-written (it's local state, already in `.gitignore`):

```json
{
  "card": "docs/specs/S-PLUS-TRIVEC-BRIDGE.md",
  "evidence": "docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json"
}
```

There is no "skip task gate" switch. If the current task has no evidence package yet, the chain refuses — this is exactly
"S+ can't pass via prose" on the local execution surface; to pass, first produce a `trit-task-evidence/1` package.

## 5. CI integration

`crates/trit-policy/tests/frontier_design.rs` has added three tests:

- `task_card_linter_selftest_and_repo_pass`
- `task_evidence_validator_selftest_and_repo_pass`
- `model_router_binds_task_card`

So the following command runs both self-tests, the router self-test, and repo scans:

```bash
cargo test -p trit-policy --test frontier_design
```

Expected: 7/7 pass (4 existing + 3 new).

## 6. Boundaries (honest)

- This is a **declaration + hash** gate, not a sandbox: `task_evidence.py` does not execute commands in the evidence package.
- Evidence packages prove "what was recorded, whether artifacts changed", not "the command really produced that output at the time";
  the latter still needs journal / receipts / independent recomputation.
- Whether S+'s independent oracle is truly independent: the gate can only judge fields and hashes; quality still relies on review and negative results.
- `routing` only proves "the receipt was written for this card", not that the model actually executed this card at that time;
  execution logs still need journal / cost ledger / session records.
- `agent_verify`'s task gate only checks **cards and evidence in the current tree**; it can't prove the executor actually worked per the card,
  nor judge "missing evidence package" as "work not done" — it only refuses to pass.