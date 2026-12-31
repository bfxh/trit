# High-risk gate policy: concurrency / memory (stricter than rustc, but tiered by design)

> Gate script: `scripts/hazard_gate.py` (CI runs `--self-test` + `--strict` on every commit).
> This document is the **design rationale** for that script: why these rules exist, why things on the allowlist
> may pass, why anything off the list is always red.

## Principle: dangerous capabilities are tiered by "does it raise the ceiling and is it guarded"

rustc provides the memory-safety floor; clippy provides style and common errors. Above that, this repo has some
**intentional** high-risk primitives — they are not oversights, they are the source of capability ceilings. So the policy is not
"stricter is better", but three tiers:

| Tier | Criterion | Examples |
|---|---|---|
| **Allow** | Raises the capability ceiling + has documented guards + registered design rationale | `trit-ops` raw-pointer SIMD GEMV (15.8× f32), `Ptr<T>`'s `unsafe impl Send/Sync` |
| **Conditional** | Usable, but must carry documented invariants (`# Safety` / SAFETY comments) (gate: `scripts/hazard_gate.py`) | `from_raw_parts`, `target_feature`, `Ordering::Relaxed` |
| **Forbidden** | High risk that brings no ceiling benefit (gate: `scripts/hazard_gate.py`) | `static mut`, `transmute` |

To decide which tier a high-risk usage falls into, ask three questions:
1. **Can you achieve the same capability without it?** Yes (just convenience) → forbidden tier. (gate: `scripts/hazard_gate.py`)
2. **Are its danger surfaces documented as invariants?** No → conditional tier turns red; write the docs first.
3. **How much does it speed up a critical path?** Significant (e.g. 15.8×) → allow tier, register in the ALLOW table.

## Current rules (nine)

| Rule | Surface | Tier | Matches |
|---|---|---|---|
| `static-mut` | memory | forbidden | `static mut` (zero allowances in product code) (gate: `scripts/hazard_gate.py`) |
| `transmute` | memory | forbidden | `mem::transmute` (type punning goes through dual rail/lookup table) (gate: `scripts/hazard_gate.py`) |
| `raw-memory-api` | memory | conditional | `from_raw_parts(_mut)` / `set_len` / `assume_init` / `mem::forget` / `Box::from_raw` |
| `unsafe-send-sync` | concurrency | conditional | `unsafe impl Send/Sync` (rustc only requires unsafe; this gate also requires documented invariants) |
| `target-feature` | concurrency | conditional | `#[target_feature]` (illegal instruction on machines without detection) |
| `relaxed-ordering` | concurrency | conditional | `Ordering::Relaxed` (only counters/config reads, never synchronization) (gate: `scripts/hazard_gate.py`) |
| `lock-unwrap` | concurrency | conditional | `.lock()/.read()/.write().unwrap()` (poisoning doesn't mean the value is corrupt; either use a recovering helper or document why fail-fast is required) (gate: `scripts/hazard_gate.py`) |
| `lock-poison-expect` | concurrency | conditional | `.lock()/.read()/.write().expect(..)` (same as above, and `.expect` upgrades panic into every subsequent call going red: only local locks whose poisoning doesn't cross calls deserve fail-fast) |
| `thread-spawn-panic` | concurrency | conditional | `std::thread::spawn(..)` / `thread::spawn(..)` (failure is panic not Err: in persistent services it can take down the accept loop too, and often leaves unreclaimed slots; always `Builder::spawn` + hand Err to caller; only one-shot worker threads where "failure means the whole operation fails with no degraded mode" may register fail-hard) (gate: `scripts/hazard_gate.py`) |

## Allowlist (current state and rationale)

| File | Rule | Rationale (why this "raises the ceiling") |
|---|---|---|
| `crates/trit-ops/src/gemv.rs` | raw-memory / target-feature | SIMD GEMV kernel, source of the 15.8× f32 streaming throughput ceiling; length invariants ensured by padded layout, SAFETY comment above every unsafe block |
| `crates/trit-ops/src/simd.rs` | raw-memory / target-feature | AVX row dot-product kernel; caller does `is_x86_feature_detected` runtime detection |
| `crates/trit-ops/src/bench.rs` | raw-memory | Kernel comparison benchmark: must reuse the same memory layout as the kernel, otherwise it doesn't measure the same path (allowance checked by the ALLOW table in `scripts/hazard_gate.py`) |
| `crates/trit-dot/src/lib.rs` | raw-memory / target-feature | POPCNT bit-parallel dot product; caller does runtime detection |
| `crates/trit-mmap/src/lib.rs` | raw-memory / unsafe-send-sync | Read-only mapping: the pointer in `from_raw_parts` comes from a successful `mmap`/`CreateFileMappingW`, length matches mapping, `Drop` releases exactly once; read-only view has no interior mutability, multi-thread sharing is equivalent to sharing `&[u8]`. External modification of the file after mapping is undefined behavior (fixed in crate docs) |
| `crates/trit-simd/src/lib.rs` | target-feature | popcount / XOR-popcount runtime dispatch: each `target_feature` function is only called after `is_x86_feature_detected!` (aarch64 has mandatory NEON); AVX512 module compiled by `build.rs` only for rustc ≥1.89 |
| `crates/trit-ops/src/pool.rs` | unsafe-send-sync / relaxed-ordering | `Ptr<T>`: row partitioning, non-overlapping writes, join barrier; Relaxed used for thread-count config and completion count (single variable, no synchronization dependency) |
| `crates/trit-build/src/parallel.rs` | lock-poison-expect | Scheduling lock inside `scope`: `shared` is local to this run, poisoning ends with the call; worker panics are rethrown by `thread::scope`, unpoisoning doesn't change any observable result |
| `crates/trit-immune/src/scheduler.rs` | lock-poison-expect | Same as above: `queue`/`handler` are both local to `run()`, poisoning cannot outlive the call |
| `crates/trit-count/examples/matching_alloc_probe.rs` | relaxed-ordering | Allocation-accounting probe (example, not product path): three `AtomicU64`s only accumulate alloc/free counts and bytes, readings depend only on `fetch_add`'s own atomicity and `main`'s single-thread order, not used for any cross-thread sync or visibility barrier |
| `crates/trit-data/src/rewrite/command_run.rs` | thread-spawn-panic | Rewrite command's stdin/stdout/stderr threads: if output can't be read the whole rewrite can't be accounted; caller exits as a whole on failure, no persistent service to degrade |
| `crates/trit-orch/src/bin/cli_finish/measure/core.rs` | thread-spawn-panic | CLI measurement pipe reader thread: one-shot job, if it can't start the whole measurement fails |
| `crates/trit-parts/src/bin/parts_guard.rs` | thread-spawn-panic | Watchdog tee thread: log mtime is the heartbeat source; if it can't start there's nothing to guard, fail directly |
| `crates/trit-procscan/src/collector.rs` | thread-spawn-panic | Child-process pipe reader thread: an unread pipe backpressures the child; prefer failing the whole collection over pretending it collected |

**Process for new high-risk usage**: answer the three questions above first; if it truly belongs to the allow tier → register in
the ALLOW table of `scripts/hazard_gate.py` (file + design rationale), then CI turns green;
conditional tier → write a SAFETY comment; forbidden tier → no backdoor.

## Boundaries (no guessing)

- This gate is a **source-level text gate**: strip comments/strings/char literals/raw strings before matching
  (doc examples and detection needles don't "resurrect" into matches — lesson from trit-redteam's self-audit);
- Not a type system, proves nothing; it supplements rustc / clippy / `trit-unsafe`,
  does not replace them — rustc can't police missing SAFETY docs, this gate can;
- After `#[cfg(test)]` and the `tests/` directory are drill zones: high-risk forms there are only counted, not blocked;
  product code (non-test regions of `crates/*/src`) is the gate.