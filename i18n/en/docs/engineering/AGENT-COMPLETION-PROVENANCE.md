# Agent Completion Receipts: From "Snapshot Claims Passed" to "Trusted Executor Receipt"

> Status: implemented (library layer + CLI default fail-closed + regression, evidence in §3)
> Scope: `trit-orch`'s `finish` completion gate; does not cover communication receipt `DeliveryReceipt`, nor capacity leases
> Last review: 2026-11-22

## 1. Problem

`Progress::finish` originally only read `Option<CheckReport>` from `Snapshot.observations[*].evidence`.
`CheckReport` is a structure directly writable from JSON:

```json
{"epoch": 0, "checks": 2, "result": "Passed"}
```

`Observation` did not store executor `Receipt`, and the completion gate did not check receipts. So the model or host only needs to write
`Passed` in the snapshot, and `finish` reports complete, without any executor really running assertions.

This is an **orchestration hallucination** gap, not an executor gap: the executor may never have been called, or failed,
yet the completion claim can still be green.

## 2. Fix

- Library layer adds `Progress::finish_with_receipts(tasks, snapshot, receipts, spec)`:
  1. First reject `pending` / `in_flight` / `inconclusive` / `conflicts` per original logic;
  2. For each `Proved` / `Refuted` task, require a same-task `Receipt` in `receipts`;
  3. Recompute `CheckReport` with `receipt.report(&spec)`, compare `epoch` / `checks` / `result`;
  4. Missing receipt → `UnattestedEvidence { count, tasks }`;
  5. Mismatch → `ReceiptMismatch { task }`.
- The same completion gate also tightened authorization: `Settled` tasks require `authorization == True`; `False` / `Unknown`
  both count as `inconclusive`, cannot reverse-infer "authorized complete" from a `Passed`. Reproduction experiment:
  `authorization:"False"` + valid receipt returned `ok:true` before the fix, after the fix returns
  `kind:"incomplete"`, `inconclusive:1`.
- Old `Progress::finish` kept as legacy library entry, marked `deprecated`: it only counts facts from snapshot,
  no receipt needed; new callers should use `finish_with_receipts`.
- CLI `finish` adds `receipts` mapping; `min_assertions` is optional global floor, absent means fully use
  each `TaskSpec.policy.min_assertions` (old JSON without this field defaults to 1); receipts required by default.
- `trit-orch finish --allow-unattested` is an explicit legacy escape hatch, accepts only old snapshots without receipts;
  formal completion claims should not use it.
- Error kinds fixed as `unattested_evidence` / `receipt_mismatch`, convenient for host and tests to judge by kind.

## 3. Evidence

Regression anchors:

| Test | Assertion |
|---|---|
| `crates/trit-orch/tests/finish.rs::finish_refuses_incomplete_plans_and_reports_complete_ones` | Completion with receipt passes; forged `Passed` without receipt returns `unattested_evidence` |
| `crates/trit-orch/tests/finish.rs::legacy_allow_unattested_is_explicit_only` | `--allow-unattested` accepts old snapshot only when explicitly given |
| `crates/trit-orch/tests/finish_receipts.rs::finish_with_receipts_requires_matching_executor_receipt` | Matching receipt passes; missing receipt → `UnattestedEvidence`; receipt inconsistent with evidence → `ReceiptMismatch` |
| `crates/trit-orch/tests/finish_receipts.rs::finish_with_receipts_rejects_failed_receipt_for_passed_claim` | Failed receipt cannot support `Passed` claim |
| `crates/trit-orch/tests/receipt_plan.rs::receipt_without_plan_binding_is_refused` | Missing `plan` binding → `receipt_observation_mismatch`, `field=plan` |
| `crates/trit-orch/tests/receipt_plan.rs::receipt_from_another_revision_is_refused` | Receipt revision differs from snapshot → `field=revision` |
| `crates/trit-orch/tests/receipt_plan.rs::changed_task_definition_invalidates_the_receipt` | Same-name task definition changed (`max_tokens += 1`) → `field=acceptance_digest` |
| `crates/trit-orch/tests/receipt_plan.rs::self_reported_receipt_is_refused_by_default` | Self-reported receipt refused by default; only `--allow-self-reported` escape pod accepts |
| `crates/trit-orch/tests/receipt_threshold.rs::receipt_measured_with_other_threshold_is_refused` | Measured with 2 assertions, completion uses 1 → `field=acceptance_digest` |
| `crates/trit-orch/tests/receipt_threshold.rs::receipt_and_threshold_must_both_match` | Same threshold + same task definition only then allowed |
| `crates/trit-orch/tests/receipt_task_threshold.rs::task_floor_raises_above_global_floor` | Task requires 3, global 1 → effective threshold 3, receipt passes at 3 |
| `crates/trit-orch/tests/receipt_task_threshold.rs::global_floor_can_raise_but_not_lower_task_floor` | Global 4 raised makes receipt mismatch; global 0 cannot lower task floor |
| `crates/trit-orch/tests/receipt_task_threshold.rs::legacy_task_json_without_policy_still_gets_min_one` | Old `TaskSpec` JSON missing `min_assertions` → defaults 1, top-level `epoch` still parses |
| `crates/trit-orch/tests/finish_threshold.rs::task_min_assertions_is_authoritative_in_cli_finish` | CLI without global threshold judges by task 3, 2-assertion receipt refused |
| `crates/trit-orch/tests/unauthorized_finish.rs::finish_with_receipts_rejects_unauthorized_settled_task` | settled task with `authorization=False` cannot report complete |

Current round measurements:

```text
cargo check -p trit-orch --all-targets      -> ok
cargo test -p trit-orch --test cli          -> 18 passed / 0 failed
cargo test -p trit-orch --test finish       -> 4 passed / 0 failed
cargo test -p trit-orch --test finish_receipts -> 3 passed / 0 failed
cargo test -p trit-orch --test receipt_plan -> 4 passed / 0 failed
cargo test -p trit-orch --test receipt_threshold -> 2 passed / 0 failed
cargo test -p trit-orch --test receipt_task_threshold -> 3 passed / 0 failed
cargo test -p trit-orch --test finish_threshold -> 1 passed / 0 failed
cargo test -p trit-orch --test unauthorized_finish -> 1 passed / 0 failed
cargo test -p trit-orch --test progress     -> 8 passed / 0 failed
cargo clippy -p trit-orch --all-targets -- -D warnings -> ok
```

Reproduction command (after fix, should fail on a clean worktree):

```bash
printf '%s' '{"tasks":[{"task":{"id":"a","priority":0,"duration":1,"deps":[]},
"requirements":{"cpu":1,"memory":1},"max_tokens":100,"epoch":0}],
"snapshot":{"revision":1,"observations":{"a":{"phase":"Settled","epoch":0,
"authorization":"True","freshness":"True","evidence":{"epoch":0,"checks":2,
"result":"Passed"},"usage":{"fresh":10,"cached":0,"output":5}}}}}' \
  | trit-orch finish
# 期望：exit 1, kind = unattested_evidence
```

## 4. Honest Boundaries

- `Receipt` is only **executor self-reported** exit/assertion counts, not a cryptographic signature. A malicious host can forge a receipt;
  this layer solves the class of hallucination "model only writes CheckReport, no execution receipt", not "host itself untrusted".
- `finish_with_receipts`'s default `HostMeasuredOnly` path already requires each decisive receipt to carry
  `plan`: `revision` equals `snapshot.revision`, `acceptance_digest` equals
  `acceptance_digest(spec, effective_threshold)` (see `crates/trit-orch/src/progress/finish/check.rs`).
  `effective_threshold = max(TaskSpec.policy.min_assertions, 调用方全局下限)`; missing binding/mismatch returns
  `receipt_observation_mismatch`, `field` is `plan` / `revision` /
  `acceptance_digest`; explicit `--allow-self-reported` escape pod skips `plan` binding.
- `acceptance_digest` fixes `TaskSpec`'s `serde_json` bytes (now including
  `policy.min_assertions`) plus the effective threshold this time, a structural equivalence rather than a cross-language semantic canonical hash;
  it prevents "change threshold after measurement", but does not prove the threshold itself is reasonable.
- `min_assertions` is already given by `TaskSpec.policy` (default 1, compatible with old JSON); CLI can only act as global floor
  to **raise**, not lower task floor. Thus this layer can guarantee "task-declared minimum coverage" matches
  "measurement/completion threshold", but still cannot prove the number is sufficient for the task.
- Only covers decisive results `Proved` / `Refuted`; `inconclusive` / `conflicts` still directly refuse completion.
- `min_assertions` default 1 is a conservative floor, not a task-sufficiency proof; real task thresholds should be written in `TaskSpec`.
- Does not replace `tools/claim_audit.py`: `claim_audit` audits model text claims, this gate audits consistency between
  completion claim and execution receipt; the two can be chained, but are not automatically chained yet.

## 5. Follow-up TODOs

- Whether to add host-side HMAC / signature to `Receipt`, distinguishing "executor self-reported" from "host-verifiable";
- Whether to upgrade `acceptance_digest` to cross-language canonical encoding, dropping `serde_json` byte-order dependence;
- Whether to wire `claim_audit.py`'s `test-pass` / `number` / `aggregate` conclusions as a second evidence link into the completion gate.