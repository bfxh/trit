# Task: TriVec bulk semantic bridge (Lean model ↔ Rust/Verus packing layer)

> Level **S+**; this is a real task card, not a template. The object of judgment is "the refinement interface between the Lean semantic model and the Rust
> `TriVec` packing layer", not "prove another obvious commutativity law".
> Starting point: `origin/main` at `337fb667`; recheck the actual tip before execution.

## Metadata
- task_id: trivec-bulk-bridge
- level: S+
- role: formal
- start_sha: 337fb667
- oracle: lean
- formal_scope: refinement interface from the TriVec semantic model (infinite bit-planes) to the u64 packing layer; lengths 0..130, crossing word boundaries
- reproduction_gap: Rust's u64 packing/masking/padding cannot be directly reproduced by Lean's infinite bit-plane model; Lean proves only the semantic layer, the packing layer is covered by Verus anchors and bridge_bulk.rs; theorem ≠ implementation correctness

## Level and Equivalence
S+; about 3–5 days; can be split into three parallel sub-lines: Lean semantics, Rust data bridge, and Verus packing layer.

## Starting Point
- Repository: `bfxh/trit`
- Branch: `feat/trivec-bulk-bridge`
- Start SHA: `337fb667`
- Environment: Lean `4.37.1` (pinned by `interop/lean/lean-toolchain`); Rust 1.89+; Verus per the existing toolchain in `verus/`.

## Required Reading (In Order)
- `interop/lean/Trit/Bulk.lean`: existing `TVec` semantic model and 35 theorems.
- `crates/trit-core/src/bulk.rs`: Rust `TriVec` bit-planes, `from_ternary` / `try_get` / `try_set`.
- `verus/src/bulk.rs`、`verus/tests/bridge_bulk.rs`: existing u64 packing-layer anchors and cross-checks.
- `docs/specs/FRONTIER.md` §3: negative results and the "theorem ≠ implementation" boundary.

## Goals
### G1 Lean-side data bridge
`interop/lean/Main.lean` outputs bulk vectors for `TriVec` (covering at least lengths 0 / 1 / 63 / 64 / 65 / 130),
with fields matching the JSONL contract of `interop/runner`; must not change the existing 738 K3/Belnap4/Pack5 outputs.

### G2 Rust-side cross-check
Add `interop/vectors/bulk.json` and a runner branch, comparing Lean `view` and Rust `TriVec::get` item by item;
`Unknown` must not collapse to `False`; missing items, extra items, and value mismatches all turn red.

### G3 Formal interface
Add and prove `bulkBridge_view` in `Trit/Bulk.lean`: for a valid `TVec`, bit `i` read through the data bridge
equals `view`; if only a finite length can be done, state the coverage domain explicitly, and do not pass a 4-bit exhaustive test off as 0..130.

### G4 Refinement gap
Write the three classes "Lean semantic layer proven / Verus packing layer proven / still assumed" item by item into
`docs/specs/TRIVEC-REFINEMENT.md`; every assumed item must give a counterexample search or why it is undecidable.

## Non-Goals
- Do not use a Lean theorem to directly claim the Rust `TriVec` implementation is correct; do not call the data-level bridge runtime FFI.
- Do not implement cross-process container v0.2, Belnap 5/9 values, SAT/BDD/ATPG.
- Do not relax `wf` (the two bit-planes are mutually exclusive) or legalize the `(1,1)` invalid state.

## Formalization / Independent Oracle
- Main theorem: `TritFormal.Bulk.fromTernary_view` (existing semantic anchor); new `TritFormal.Bulk.bulkBridge_view` (data bridge round-trip)
- Coverage domain: TriVec of length 0..130, crossing u64 word boundaries; random 10k + boundaries 0/1/63/64/65/130
- Second oracle: Rust `trit-core`'s `TriVec` and `interop/runner` compare the same `bulk.json` item by item; SAT only for finite bit patterns
- Counterexample search: random 10k pairs + boundary lengths + `(1,1)` invalid bit pair + out-of-range index
- Reproduction gap: u64 packing/masking/padding are not in the Lean model; Lean theorems reach only the semantic layer and cannot claim the Rust implementation is correct

## Acceptance
```bash
cd interop/lean && lake build
cd interop/lean && lake exe tritLean | tee "${TMPDIR:-/tmp}/lean-vectors.jsonl"
cargo test -p trit-core --lib bulk --locked
python -I scripts/task_card_lint.py --root .
python -I scripts/module_budget.py
```
Expected: Lake build rc 0 with no `sorry`; item-by-item Lean/Rust DIFF 0 on `bulk.json`; all `trit-core` bulk tests pass;
task card lint and module budget rc 0; negative results and assumed items recorded in `docs/specs/TRIVEC-REFINEMENT.md`.

## Forbidden
- Do not push to `main`; do not raise the `module_budget` ledger limit; do not change criterion meaning or test expectations.
- Do not pass gates with `sorry` / `axiom` / `native_decide` / `unsafe`.
- Do not write a Lean theorem as "the Rust kernel is correct"; keep the two separate.
- Do not add `docs/AGENT-TASKS/` files (the public-tree privacy gate disallows them); put task cards in `docs/specs/`.

## Failure Modes and Fallbacks
- Data bridge contract mismatch → write 5 minimal vectors first to pin field names and order, do not guess.
- Only finite length provable → state the `w=0..130` coverage domain and list it as an unproven generalization.
- Rust/Verus packing layer cannot refine → Lean-only, state the gap and existing `bridge_bulk.rs` coverage, do not upgrade to implementation correctness.
- Negative result → add to `docs/specs/TRIVEC-REFINEMENT.md` + `CHANGELOG.md`, with reproduction commands.

## Deliverables
- Lean module / data bridge / Rust cross-check / Verus gap note updated in all four places.
- `interop/vectors/bulk.json`, `docs/specs/TRIVEC-REFINEMENT.md`, `task-evidence.json` evidence package.
- PR description includes test count, `#print axioms`, DIFF count, benchmark (if any), and negative results.

## Self-Check List
- [ ] Each of the seven S+ thresholds has evidence
- [ ] `routing` receipt generated by `model_router.py --task-card`, with role/task_id/card sha matching the card
- [ ] `python scripts/task_card_lint.py --root .` passes
- [ ] `python tools/task_evidence.py --all --root .` passes
- [ ] `cargo test -p trit-policy --test frontier_design` passes
- [ ] One task package per PR, independently revertable