# Task: Search Evidence Aggregation Base (trit-evidence M0)

## Level and Equivalence

**S** (crosses five modules `claim` / `provenance` / `consensus` / `coverage` / `junk`; introduces two new abstractions, four-valued evidence aggregation and coverage ledger; independent oracle exhaustive; negative results allowed and encouraged). M0 estimated 2–3 days; M1–M3 (query planning, federated retrieval, answer assembly) are separate task packages.

## Starting Point

- Repository: `bfxh/trit`
- Branch: `feat/trit-evidence-m0`
- Start SHA: `origin/main` at `b3bc1dc8` (2026-11-30)
- Environment: Rust 1.89+; no network dependency; `trit-belnap` already provides `B4::{consensus,gullibility}` on main

## Required Reading (In Order)

- `docs/positioning/SCOPE.md` (product integration layer does not enter main library)
- `docs/positioning/LAYERS.md` (algo layer criteria)
- `docs/specs/FRONTIER.md` §1.4 (baseline / readings / negative results)
- `docs/AGENT-TASK-STANDARD.md` §2 (four S-level thresholds)
- `docs/positioning/TERNARY-BOUNDARIES.md` (ternary conclusions classified A/B/C/D)

## Goals (G1..G6)

| ID | Goal | Criterion (reproducible) |
|---|---|---|
| G1 | Four-valued stance and independent-group dedupe | Multiple sources in the same group contribute only one group weight; within a group use `gullibility` to preserve conflict; `tests/oracle.rs` exhaustively checks the 4×4 dual-rail truth table, DIFF 0 |
| G2 | Provenance weight | `Tier` prior 1000/900/600/400/300/100/50; measured reliability overrides prior and clamps at 1000; `Provenance::weight` does not overflow |
| G3 | PIC verdict | `T` requires `S≥θ`, `G_s≥k`, `S≥λR` simultaneously; `F` symmetric; `B` requires both sides `≥θ/2` and neither dominates; everything else `N`. Hand-computed table ≥8 cases asserted one by one |
| G4 | Coverage ledger | No adapters / all empty with blind spots → `N`; all empty without blind spots → `F`; hits exist but blind spots exist → `B`; no blind spots and ≥2 adapters hit → `T`; single-source hit → `B` |
| G5 | Junk source scorecard | Retraction / paper mill / predatory journal hard veto; otherwise `<200` discard, `<450` downweight, else keep; ≥1 example per each of six profiles |
| G6 | Gates and readings | `cargo test -p trit-evidence` ≥30 tests; `clippy -D warnings`; `layers.py` / `module_budget.py` / `frontier_design` / `god_object_surface` all green; performance readings recorded here |

## Acceptance (Reproducible)

```bash
cargo fmt --check
cargo test -p trit-evidence
cargo clippy -p trit-evidence --all-targets -- -D warnings
python scripts/layers.py
python scripts/module_budget.py
cargo test -p trit-policy --test frontier_design
cargo test -p trit-policy --test god_object_surface
```

Expected: all exit codes 0; `trit-evidence` test count ≥30; layers outputs `trit-evidence = algo` with no back edges; module budget has no `UNCAPPED/GREW/OVER`; both policy gates have no red.

## Independent Oracle

1. **Belnap dual-rail exhaustive**: recompute `consensus` and `gullibility` for each of the 16 `B4` combinations using `(t,f)` boolean rails, without calling the implementation under test as oracle.
2. **PIC hand-computed table**: hand-compute 8 boundary classes from `S/R/G_s/G_a` (exact θ, θ−1, 2:1, 3:1, 1:3, single group full weight, single source, B both sides).
3. **Group order exhaustive**: 3 stances, 4³ combinations × 6 permutations, verifying group merge does not depend on input order.

## Invariants and Ternary Properties

- `consensus` / `gullibility` commutativity, associativity, idempotence, identity (`B` / `N`);
- Knowledge-order De Morgan: `conflation(a ⊗ b) = conflation(a) ⊕ conflation(b)` (`not` only holds for truth-order `and/or`);
- Knowledge-order bounds: `a⊗b ≤ₖ a,b`, `a ≤ₖ a⊕b`;
- Aggregation layer: assertion order independence, duplicate assertion idempotence, `groups_total` counts only independent groups, `support ≤ 1000×G_s`, `refute ≤ 1000×G_a`;
- Abstention does not collapse: `N` is not treated as `F`, nor raised to `T` by a single source.

## Performance / Budget

- Budget: 10,000 assertions × 20 aggregation rounds, debug build < 2s; memory O(independent groups + sources), not allocated linearly with assertion count.
- Local M0 reading: **about 0.10s** (10,000 assertions ×20 rounds, including constructing 10k sources/assertions, debug test binary; budget 2s).
- Constraint: new crate does not degrade existing workspace throughput/memory by more than 10%; M0 only adds a crate and does not change existing paths.

## Negative Results (Must Archive)

### E1 Multi-Source Consensus (synthetic evidence field, dev 8 seeds ×800, test 12 seeds ×1500)

| Strategy | Hallucinated-claim rate | Can-take-stance rate | Note |
|---|---:|---:|---|
| Believe on sight of support | 35.53% | 98.16% | repost ballot stuffing |
| Trust only the most authoritative source | 7.86% | — | still high for a single source |
| Simple majority | 11.36% | — | worse than trusting the most authoritative |
| Weighted score | 4.83% | — | still not enough |
| Per-source B4 consensus | 2.02% | 19.04% | 80.96% abstain |
| B4 two-rail OR | 3.35% | — | conflict amplified |
| **Full PIC** | **0.23%** | **34.38%** | 52.40% abstain, 13.22% disputed, 98.58% stance precision |

Ablation: remove independent-group dedupe → 1.98% (×8.6); remove provenance weight → 0.71% (×3.1); remove both → 2.97%.

**Conclusion**: PIC trades 52.40% abstention for 0.23% hallucination; this is deliberate conservatism. If the product requires higher coverage, the product layer supplies retrieval/clarification, rather than forcing `N` into `T/F`.

### E2 Junk Source Scorecard (6 profiles ×400 papers +20% signal perturbation)

- Junk discard recall **96.19%**; leaked into main text **0.88%**;
- Normal source retention **95.00%**; normal source false discard **3.25%**.

**Boundary**: the scorecard only judges source-level signals, not "the paper's conclusion itself is wrong"; `Keep` does not equal true, only "allowed into the evidence pool".

### E3 Coverage Ledger (3 queries ×4 keyless sources, 12/12 HTTP 200)

| query | arXiv | OpenAlex | Crossref | GitHub |
|---|---:|---:|---:|---:|
| ternary weight quantization | 5 | 8,661 | 414,834 | 60 |
| three-valued logic retrieval | **0** | 211,232 | 1,434,093 | **0** |
| deep research agent citation grounding | **0** | 20,361 | 15,471,762 | 8 |

**Conclusion**: the same query gets 0 on arXiv and 210k on OpenAlex — a single source leads to the opposite conclusion; Crossref's self-reported 15 million is broad keyword matching and cannot count as coverage; GitHub's first hit may be completely irrelevant. The coverage ledger records per adapter separately, not merged into one "whole-web hit count".

## Non-Goals

- Do not do query planning, federated retrieval, web scraping, caching, answer generation, UI, or API key management;
- Do not do training, embedding models, or rerankers;
- Do not store body text; store only opaque `ClaimId` and source/group/stance;
- Do not implement a full search engine in the main library (SCOPE R1); product integration lives in `bfxh/trit-search` and depends on this crate via git pin.

## Forbidden

- Do not push to main; do not commit in a shared worktree;
- Do not change criterion meaning to fold `B` into `T` or `N` into `F`;
- Do not raise `module_budget` / `god_object_surface` ledgers;
- Do not touch existing semantics of `crates/trit-belnap` (call only, do not modify);
- Do not write E1–E3's synthetic/probe readings as "real whole-web recall".

## Failure Modes and Fallbacks

- Oracle and implementation disagree → change the implementation, not the oracle table;
- Group membership undecidable → each source forms its own group (conservative, prefer fewer `T`);
- Coverage uncertain → output `N`, not `F`;
- Performance over budget → profile first, then decide whether to replace `BTreeMap` with sorted Vec; do not relax the budget;
- Any boundary that cannot be done → write into this document's "Negative Results" and `CHANGELOG.md`, do not silently trim.