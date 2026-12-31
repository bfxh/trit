# TriVec bulk: Boundary Between Semantics, Word-Level Model, and Main Library

**A Lean theorem does not equal a correct Rust `TriVec` implementation.** This bridge proves an executable Lean encode/read-back property and reaches the real `trit-core` with the same input, without equating objects or runtimes of the two languages. Task: [S+ card](S-PLUS-TRIVEC-BRIDGE.md); machine evidence: [card receipt](S-PLUS-TRIVEC-BRIDGE.evidence.json).

## Proven in Lean

1. The existing anchor is actually named `TritFormal.fromTernary_view` in source (not under the `Bulk` sub-namespace): a `TVec` constructed from a scalar list equals the original scalars at valid indices; `fromTernary_wf` guarantees the two planes are mutually exclusive within the logical length. The definition of `wf` is unchanged.
2. New main theorem `TritFormal.Bulk.bulkBridge_view`: for **any finite** `v.len : Nat`, `wf v`, and `i < v.len`, `read (encode v) i = .ok (view v i)`. `encode` really creates `ceil(len/64)` pairs of `BitVec 64`; each word is built from 64 low-bit-first Bools, zero-padded beyond the logical length. `read` looks up the word, takes bit `i % 64`, then calls fallible `K3.ofBits`, without returning `view` directly. The proof uses LSB list indexing, `64*(i/64)+i%64=i`, and `bits_of_wf`; it covers 0..130 and beyond, not relying on length or 4-bit enumeration.
3. `bulkBridge_overlap`: if both bits are set at any in-range position, reading back **that position** reports `invalid_bitplane`; `bulkBridge_outOfRange`: any wire at `i ≥ len` reports `index_out_of_range`. An empty vector has no valid indices; `get 0` on it is a substantive counterexample. All are in `TritFormal.Bulk`. `lake env lean AuditBulk.lean` measured the main theorem and overlap depending on `[propext, Quot.sound]`, out-of-range and the original scalar anchor depending on `[propext]`; this change declares no new axioms.

## Proven in Verus (Existing Anchors, Not Full Program Verification of Production Source)

| Code | Proven contract | Not in contract |
|---|---|---|
| `verus/src/bulk.rs`、`bulk/b3_ops.rs`、`bulk/padding.rs`、`bulk/proofs.rs`、`bulk/proofs/b3_proofs.rs` | Under the `wf` premise of both planes' word counts and intra-word mutual exclusion, `not_view_equiv`, `and_view_equiv`, `or_view_equiv` and both B3 binary versions equal scalar semantics at `i<len`; per-word exec computes the specified plane formula with `last_mask`/`mask_of` masks, and proves both output planes remain `padded` (zero outside `len`) when input is `padded`. | Not a word-for-word refinement of the main library `crates/trit-core/src/bulk.rs` function bodies; `wf` itself does not require tail bits to be 0, `padded` is an extra input premise and output conclusion; padding zeroing in the main library implementation is still covered by `tests/bridge_bulk.rs` cross-checks. |
| `verus/src/point.rs`、`point/from_ternary.rs`、`point/proofs.rs` | Under `wf` and valid indices, `get_at` implements `get_at_spec`; `from_ternary_planes` produces `wf` planes and `view == values`; `set_planes` preserves `wf`, replaces the specified point, leaves other points unchanged. | Not running Verus on the original `crates/trit-core/src/bulk.rs` function bodies; does not promise main-library lazy allocation, physical buffers, or all error paths. |

Rerun with the repository-pinned Verus/Z3 and Rust 1.100.0: whole repo **2354 verified, 0 errors** (not 2354 new items); `bridge_bulk` 4/4 and `bridge_point` 3/3 are tests executing the main library, not the proofs above.

## JSONL and Independent Differential

Fixed data: [bulk.json](../../interop/vectors/bulk.json), experiment profile `bulk`, `encoding: bitplane`, does not change the contract of the original four profiles. Each input has `len`, `ones`, `unknowns`; both arrays increment from zero in word order, each word is a **16-digit lowercase hexadecimal string** (avoiding JSON number precision differences), and bit 0 in a word corresponds to the smallest index. Both arrays must each have `ceil(len/64)` words, tail padding must be zero, overlapping bits are an error. `view` outputs an index-sorted `F/U/T` array; `get` also carries `index` and returns a single value or out-of-range error. Records use `{id,expected}` or `{id,error}`, not mixed; the error field name in golden files is `expect_error`.

- **Fixed**: the original 738 lines are byte-identical to the actual baseline program (SHA-256 `fbbe1bcc53a931adc9e0b79e15fd179a399dcc292d73c33e0e4198a349bc0c4e`). New 30/30: 18 normal results, 528 valid element readings; 7 out-of-range, 5 invalid overlaps, positions 0/63/64/128/129. Boundary lengths 0/1/63/64/65/130, including binary vectors with no U, cross-word sparse U/T. Lean constructs vectors from semantics, does not read golden answers; runner constructs a real `TriVec` from fixed bit-planes, calls `get` on valid positions and `try_get` out of range, and independently verifies golden. Fixed records **DIFF 0**.
- **Random**: Rust uses fixed seed `0xb017cafed15ca11e` to generate 10,000 scalar vector pairs and sends inputs (not answers) to the running Lean. Rust also goes through `TriVec::from_ternary` and `get`, and uses the original scalars to check every physical bit, tail padding, and `None` when no U. Actual **20,000 vectors, 131 lengths, 1,302,140 entries, of which 434,573 are U; DIFF 0**. Missing lines, wrong IDs, wrong lengths, extra trailing lines, and nonzero subprocess exit are all rejected.
- **Counterproofs**: deleting a line, inserting a new ID, duplicate IDs, changing U to F, changing both golden and Lean to F together, writing both `expected/error` on one line, tampering with intra-word bit order in sparse vectors — all seven mutations trigger runner rc 1. In particular "both answers wrong together" would pass if only the two files were compared; this bridge's real `TriVec::get` turns red.

## Still Assumed / Unproven, and Counterexample Search

| Assumption or gap | Search, counterexample, or why it cannot follow |
|---|---|
| Observation of Lean `BitVec 64` matches bit order/index of the main library's `Vec<u64>` on all program states. | The theorem quantifies over Lean objects; Rust does not import this proof, nor does Verus refine the main library source into Lean. Searches for errors with fixed sparse bits, word boundaries, full-length random and physical-bit assertions; production-implementation equivalence for arbitrary `usize` lengths is unproven. |
| Boundary specification accepts only normalized planes. | Concrete counterexample: length 1, `ones=8000000000000000` has dirty tail bits. Rust `from_binary` masks it per API, while the wire adapter rejects `nonzero_padding`. `(1,1)` falls to F in Lean's original total function `ofBitsView`, Verus `tri_at` prefers U, and the main library `try_get` fallback also falls to F; invalid values must not be interpreted from this. The bridge reports an error on invalid input and does not include it in `wf`. Rust validates the entire input at the boundary, while Lean's point theorem only talks about the read bit and does not claim the two validators are identical on arbitrary bad packets. |
| `None` and an all-zero unknown plane can correspond semantically, but physical representation, allocation, and padding cleanup are not uniquely determined by the view. | The main library already has OOB, clear-last-U, reallocation/normalization tests; random tests additionally check physical tail bits, invalid shapes/nonzero padding unit tests turn red. Different buffers can produce the same view; `view` cannot be pushed back to memory representation. |
| Parser, compiler, runtime execute faithfully; allocation can succeed, and host sizes are representable. | Word length and hex shape checks, heavy/missing/extra-line attacks, finite random real runs; these tests cannot prove the JSON parser or compiler error-free, nor simulate address-space exhaustion, `usize` on all platforms, or FFI. There is no runtime FFI and not all bulk operation combinations of the production library are verified. |

## Reproduction

```sh
(cd interop/lean && lake build && lake exe tritLean > /tmp/lean-vectors.jsonl && lake env lean AuditBulk.lean)
(cd interop/runner && cargo test --locked && cargo run --release --locked -- --bridge /tmp/lean-vectors.jsonl)
(cd interop/runner && cargo run --release --locked -- --bulk-random ../lean/.lake/build/bin/tritLean)
cargo test -p trit-core --lib bulk --locked
cargo test --manifest-path verus/Cargo.toml --locked --test bridge_point --test bridge_bulk
python -I scripts/verify.py --json  # 仓库固定的 Verus/Z3 工具链
python -I scripts/task_card_lint.py --root .
python -I scripts/module_budget.py
python -I scripts/task_evidence.py --all --root .
cargo test -p trit-policy --test frontier_design
```

**Budget**: main library implementation, original golden, and main workspace lockfile unchanged; old runner `main.rs` limit 574 → 442, only new Rust files registered with limits. Using the same 738 lines and explicit original four profiles, baseline/current release CLI interleaved 24 pairs: 20 processes per sample, wall-clock median 2.593 → 2.659 ms (+2.57%), independent `wait4` peak RSS median 3870 → 3952 KiB (+2.12%), below the 10% threshold locally. This is the old CLI workload, not a `TriVec` kernel speedup or general memory guarantee; per-pair original samples are in the machine evidence.