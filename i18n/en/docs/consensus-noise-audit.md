# Independence-assumption audit of voting/arbitration in orchestration and the network layer

Status: read-only audit (document). Baseline `bfxh/trit@69b92776`, audit date 2026-12-18.
Reference rule: `docs/NOISE-STABILITY.md` in the external repo `bfxh/trit-engine`. <!-- stale-ref-ok: 外部仓 trit-engine -->
Scope: decision, arbitration, voting, retry, and fallback points in `crates/trit-orch` and `crates/trit-net/src/netsec`;
actual voting in `trit-evidence`, `trit-graph`, `trit-machines`, and `trit-wspace` is outside these two areas and
is registered in `docs/noise-model-register.md` (N18, N21–N23).

## One-page conclusion

- **`trit-orch`: no majority voting and no quorum.** It makes evidence a monotonic dual rail (for/against accumulated separately),
  forces conflicts to create an adjudication obligation; the side-effect ledger uses a single-writer fence and "reconcile first when the outcome is unknown" to prevent duplicate execution. The failure model is
  correlated/malicious/stale, not independent random, so no independence assumption is needed.
- **`netsec`: no voting, no ensemble, no quorum.** Decisions are a single model's single-point authoritative three-valued output (including abstention),
  thresholds come from training-set quantile calibration, plus a fail-closed drift gate. It does not claim Byzantine fault tolerance.
- **No code or document was found arguing "independent random failures" as Byzantine fault tolerance.**
- **Items to downgrade (wording, not functionality)**: `effects/persist/backup.rs`'s fixed `.bak` is a same-disk fallback and can only count as
  an atomic-replace fallback, not multi-replica or disaster-recovery backup; when the optional anchor in `trace_store/anchor.rs` is missing it degrades silently,
  and cannot provide a guarantee against whole-file rewriting.

## `trit-orch` decision points

| ID | Location and decision structure | Failure model | What it buys over single-point authority | Independent-random / Byzantine judgment | Disposition |
|---|---|---|---|---|---|
| O1 | `crates/trit-orch/src/rails.rs`: dual-rail evidence ledger. For/against accumulate monotonically separately; no majority voting and no quorum | Conflicting evidence, late arrivals, correlated errors, a single counter-evidence being overwritten | Keeps both counter-evidence and for sides; `3:1` is still a conflict and cannot be suppressed by majority or last write; forcibly exposed as pending adjudication | **Explicitly anti-majority-voting**; does not assume independent randomness, nor treat statistical majority as Byzantine fault tolerance | Keep |
| O2 | `crates/trit-orch/src/invariants.rs`: `conflict_without_adjudication` gate; `selection/gates.rs` conflicts go to adjudication | Conflicts quietly smoothed over by "test again" or majority vote | Turns "hand to a human/independent adjudicator" into an invariant; missing adjudication obligation fails red | Deterministic invariant, does not rely on independence | Keep |
| O3 | `crates/trit-orch/src/effects.rs`, `effects/dispatch.rs`, `receipt/`: side-effect ledger + monotonic fence + reconciliation | Crashes, duplicate delivery, old executor committing out of turn, unknown outcome | Prevents duplicate external side effects; when the outcome is unknown it does not blindly retry, and an old fence cannot commit; this is single-writer authority, not voting | Correlated/malicious (stale executor); **does not rely on independent randomness** | Keep |
| O4 | `crates/trit-orch/src/effects/persist/backup.rs`, `load.rs`: fall back to a fixed `.bak` when target is corrupt/missing | Crash in the atomic-replace window, target file corruption; does not protect against whole-disk loss | Only protects against interruption in the file-replace window: when the main file is corrupt, falls back to the previous ledger to restore service | Same directory, same disk; primary and backup are highly correlated on disk failure (`rho≈1`, untested); **no independence gain** | **Downgrade wording**: keep the transaction-fallback functionality, but do not call it backup/multi-replica or list it as disaster recovery |
| O5 | `crates/trit-orch/src/io_atomic.rs`: bounded retry when a Windows file is occupied (20 × 10ms) | Transient sharing violation; persistent occupation exhausts retries | Reduces false failures from transient occupation; if still failing, fails closed and leaves the original target untouched | Time-correlated operational failure; does not assume independent randomness or make reliability probability claims | Keep (bounded) |
| O6 | `crates/trit-orch/src/tritdb_backend.rs`: limited retry on persistence conflicts (at most 8) | Concurrent writer conflicts | Improves commit success under contention; correctness relies on chain hash/anchor checks, not retry count | Contention-correlated; not independent-random redundancy | Keep (optimistic concurrency) |
| O7 | `crates/trit-orch/src/trace_store/lock.rs`: single-writer lock and bounded wait | Concurrent writer contention, stale locks | Guarantees single-writer mutual exclusion; timeout fails closed | Single-point authority; does not rely on independence | Keep |
| O8 | `crates/trit-orch/src/trace_store/anchor.rs`, `write.rs`, `recover.rs`: hash chain + HMAC external anchor + half-line recovery | Malicious whole-file rewrite (only `required` anchors with key isolation); crash half-line | Hash chain proves internal file consistency; external anchor prevents an adversary from recomputing the whole chain; half-line recovery preserves the complete prefix | Cryptographic adversarial model; does not rely on statistical independence. When `required=false`, a missing anchor is allowed directly and provides no anti-rewrite guarantee | Keep; trusted boundary requires `required`, optional mode is compatibility only |
| O9 | `crates/trit-orch/src/selection/gates.rs`, `delivery/`, `claim/`: dependency gates, delivery receipts, and leases (fence) | Dependency unmet, duplicate delivery, expired lease | Single-point authoritative state machine: do not advance when unmet, receipt state is monotonic, expired/stale fence cannot change state | Deterministic protocol, does not rely on independence | Keep |

### `trit-orch` arbitration summary

- Voting points: **0**. No majority vote, no quorum, no consensus value by replica count.
- Single-point authority points: O3, O7, O9 (ledger/fence/receipt/lock).
- The only point that could be misread as "multi-replica" is O4's `.bak`: it only protects the atomic-replace window and needs wording downgraded.
- "Test again" does not dissolve conflicts: O2 forces an adjudication obligation, which is this layer's most important anti-noise design.

## `netsec` (`crates/trit-net/src/netsec`) decision points

| ID | Location and decision structure | Failure model | What it buys over single-point authority | Independent-random / Byzantine judgment | Disposition |
|---|---|---|---|---|---|
| S1 | `crates/trit-net/src/netsec/decision.rs`: single-model three-valued verdict (`Benign` / `Malicious` / abstain `X`) | Model misjudgment, budget/evidence shortage causing uncertainty; real data distribution is correlated and may be adversarially crafted | **No redundancy gain** — it is itself single-point authority; what it buys is not voting but "allow abstention when uncertain", avoiding forcing ambiguity into a binary verdict | Does not assume independent randomness, nor claim Byzantine fault tolerance; no majority vote/quorum | Keep; wording states "single model + abstention", not packaged as ensemble voting |
| S2 | `crates/trit-net/src/netsec/calibrate.rs`: training-set quantile-band thresholds, benign-tail calibration, and repository calibration readings | Train/test same-distribution assumption, label noise, temporal drift; errors across samples highly correlated | Compared with hand-tuned thresholds, gives reproducible FPR/TPR/abstention curves; the benign tail anchors the dead zone in the benign distribution | Single-point calibration authority, no voting; does not assume samples are independent random — distribution drift is exactly the failure source | Keep; baseline must be committed with the repo and go through the drift gate |
| S3 | `crates/trit-net/src/netsec/drift/mod.rs`: per-band reconciliation of baseline vs current, fail-closed | Distribution drift or code regression after changing day/traffic | Turns "quietly getting worse" into a gate that fails red: FPR up, TPR down, abstention up, or structural omissions all fail red; only reports bad, does not guess causes | Single-point ledger check, does not rely on independence; does not claim Byzantine resistance | Keep; the drift gate cannot replace independent evaluation against real attacks |
| S4 | `crates/trit-net/src/netsec/probe.rs` etc.: rules/allowlist and budget limits | Target out-of-bounds, runtime bypass | Single-point permission boundary, not a consensus mechanism | Malicious adversary model (out-of-bounds/bypass); does not rely on statistical independence | Keep |

### `netsec` arbitration summary

- Voting points: **0**; quorums: **0**; retry loops: no retry used for verdicts was found within this `netsec` scope.
- The only verdict authority is model output + calibration thresholds + drift gate; there is no "multi-model voting" or "multi-node arbitration".
- Hence there is no premium issue of "majority voting is not worthwhile under independent random models"; the wording to uphold is: a single model's three-state
  abstention must not be described as ensemble/Byzantine fault tolerance.

## Anti-pattern checklist

1. **Treating independent randomness as Byzantine**: **0 occurrences** in both `trit-orch` and `netsec` in this audit. `trit-orch` explicitly rejects
   majority voting; `netsec` is a single model with single authority, with no voting.
2. **Treating same-disk fallback as multi-replica**: if `effects/persist/backup.rs`'s `.bak` is listed as "backup/disaster recovery", that is a
   wording anti-pattern; it has been marked for downgrade to "atomic-replace fallback".
3. **Treating an optional anchor as an integrity guarantee**: `trace_store/anchor.rs`'s `required=false` passes silently when the anchor is missing;
   the security boundary needs `required` explicitly enabled, otherwise it does not constitute protection against whole-file rewriting.

## Downgrade checklist

- `effects/persist/backup.rs` `.bak` fallback: keep functionality, downgrade the **wording** to transaction fallback, not listed under multi-replica/backup;
  if it is to serve as backup in the future, it must move to different media and have common-cause failure rates measured.
- `trace_store/anchor.rs` optional anchor: keep compatibility mode, but trusted deployments should default to `required`; otherwise documents and
  release notes must not claim protection against whole-file rewriting.