# Formal Verification: Main Library Three-Valued Semantics (Verus)

> Status: **M2 anchor**. K3 / Ł3 / B3 three-valued and Belnap four-valued scalar operators already have machine-checked
> specs and proofs; bit-plane/bulk implementations, concurrency, and `unsafe` remain gaps (see the end).

## 1. Goals and boundaries

The main library's three-valued semantics is a stable API shared by all downstream users. Tests can only sample; Verus uses SMT to check the spec over
**all inputs**. Current coverage: `trit-core::value::Ternary` K3,
`trit-core::algebra` Ł3/B3, and scalar operators of `trit-belnap::B4`,
without changing runtime dependencies or the `cargo test --workspace` policy.

The verification anchor is `verus/` (independent workspace, `publish = false`):

```text
verus/
├── Cargo.toml        trit-verified：vstd + trit-core；独立 workspace
├── README.md         范围、运行方式、缺口
├── src/table.rs      K3 编码真值表（单一来源）
├── src/k3.rs         K3：Verus spec + 代数律 + exec
├── src/k3_impl.rs    主库 value.rs 的 K3 实现体（scripts/check_k3_impl.py 同步门）
├── src/l3.rs         Ł3：双倍刻度 spec + 代数律 + exec
├── src/b3.rs         B3：毒值吸收 spec + 代数律 + exec
├── src/b4.rs         Belnap 四值：双轨 bool spec + 代数律 + exec
├── src/bits.rs       位平面 TriBit 的 spec/exec（not/and/or）
├── src/lib.rs        模块出口
├── tests/bridge.rs   对拍 trit-core 的 K3
└── tests/bridge_algebra.rs  对拍 algebra 的 Ł3/B3 与 trit-belnap::B4
```

## 2. Trust chain

```text
K3:  trit-core::value::Ternary        ≡  k3_impl.rs  （scripts/check_k3_impl.py，函数体逐字）
     k3_impl.rs                      ≡  spec        （src/k3.rs，Verus ensures）
Ł3:  trit-core::algebra::Lukasiewicz  ≡  l3.rs       （3×3）
B3:  trit-core::algebra::Bochvar      ≡  b3.rs       （3×3）
B4:  trit-belnap::B4                  ≡  b4.rs       （4×4）
BITS: trit-core::bits::TriBit          ≡  bits.rs     （spec/exec + Verus 逐位证明 + 8×8×64 对拍）
BULK: trit-core::bulk::TriVec          ≡  bulk.rs     （spec/exec + Verus 整向量证明 + tests/bridge_bulk.rs）
POINT: trit-core::bulk::TriVec 单点     ≡  point.rs    （get/set/from_ternary 视图等价 + tests/bridge_point.rs）
LEAN:  bulk.rs                          ≡  interop/lean/Trit/Bulk.lean（同一句话的模型层独立证明）
每行：执行版 ≡ spec（Verus ensures）
```

- `bridge.rs` is exhaustive rather than sampled: three values only give 3×3 combinations.
- `table.rs` and the Verus spec share the same table, avoiding "proving one and running another".
- Verus's `exec` versions (`knot_exec` etc.) carry `ensures r == spec(...)`,
  proving the executable refinement matches the spec.

## 3. Running

### Local (WSL / Linux)

```bash
# 一次性：下载固定版本 Verus 0.2026.11.22.1ce6a59 + Z3 4.16.0（SHA-256 校验）
python scripts/verify.py --install

# 每次：检查工具链 → cargo-verus verify → bridge 对拍
python scripts/verify.py
python scripts/verify.py --report verify.json   # schema v1 报告（M4）
python scripts/verify.py --json                 # 同上，打到 stdout
python scripts/verify.py --only verify          # 只跑证明
python scripts/verify.py --engine verus         # 只跑 Verus
python scripts/verify.py --engine kani          # 只跑 Kani harness（Linux / macOS）
python scripts/verify.py --engine proptest      # 只跑三套代数的 proptest
python scripts/verify.py --engine all           # Verus + Kani + proptest
python scripts/verify_report_gate.py verify.json --strict  # 只读报告判红绿
```

Kani needs a separate install (officially only Linux / macOS are released):

```bash
cargo install --locked kani-verifier@0.69.0
cargo kani setup   # 下载 CBMC 6.11.0 + beta-2026-12-22（首个 Rust 1.102 beta），约 2 GB
```

Dependencies:

- `rustup toolchain 1.100.0-x86_64-unknown-linux-gnu` (checked by `scripts/verify.py`);
- `TRIT_VERUS_DIR` / `TRIT_Z3_DIR` / `TRIT_VERUS_TOOLCHAIN` can override the default paths.

Native Windows release needs the MSVC linker (Visual Studio Build Tools);
without it, run the same script inside WSL.

### CI

`.github/workflows/verus.yml`: ubuntu-latest, installs 1.100.0, downloads the pinned
Verus (SHA-256 verified), runs `scripts/verify.py --engine verus --report verus-report.json`
to write a schema v1 report, then `scripts/verify_report_gate.py --strict` judges red/green; the report is uploaded as an
artifact. The gate only reads the report and does not rerun engines; skipped `required` items also count as red (not run does not count as green).

`.github/workflows/kani.yml`: ubuntu-latest installs `kani-verifier 0.69.0` + `cargo kani setup`,
runs `scripts/verify.py --engine kani --report kani-report.json` (each harness), judged by the same
`verify_report_gate.py --strict`. When Windows / macOS local lacks Kani, `--engine kani`
records `kani.toolchain` as `skip` with a reason, and the overall report is `ok=false` (not run does not count as green).
The Kani job was attempted to be promoted to required in M4.3, but `python scripts/gitflow.py branch protect --apply`
refused: the 12 open old PRs at that time (#1284–#1294, #1198) had no `kani.yml` in their head, making it required would
trap them forever "waiting for a check that never reports". So the list stays at 23 entries for now; once those PRs are cleared or each
is brought the workflow via `gitflow pr sync`, add `Kani proofs (trit-core)` and apply.

`.github/workflows/proptest.yml`: ubuntu-latest runs
`scripts/verify.py --engine proptest --report proptest-report.json`, three records correspond to
`kleene` / `lukasiewicz` / `bochvar` six laws each, judged by the same
`verify_report_gate.py --strict`. The proptest job does not enter the required list for now; once Kani's
old-PR queue issue is resolved, propose it together.

### Creusot (evaluated only, not wired)

The M4.4 conclusion is **not wired to run mandatorily**: no `--engine creusot`, no CI job, no
`creusot-std` dependency. Reasons and measured record in
[CREUSOT.md](CREUSOT.md): upstream only covers Linux / macOS; `./INSTALL` needs opam + Why3 +
four solvers, local cold start was about 35 minutes and still stuck in opam initialisation; the `Ternary` operators it would prove overlap with
propositions already covered by Verus / Kani / proptest. Re-evaluation triggers are in §5 of the same file.

## 4. How downstream inherits

- **Code**: downstream depends on the main library `trit-core`, getting the same implementation (re-verification entry `scripts/verify.py`);
  verification anchors do not enter runtime dependencies.
- **Re-verification**: downstream calls `python /path/to/trit/scripts/verify.py` in its own CI,
  or cites the `verus` workflow result in its PR template.
- **Release**: main-library tag CI must include `verus` and `lean` jobs (reusing the same proof workflows; no release if not passed); downstream pinning the main library version pins the verification conclusion. (Gate: `scripts/ci_integrity.py`)

"Everything depending on the main library depends on it" here means: **verification is done once, and the conclusion propagates with the main library version**,
rather than each downstream copying three-valued logic and proving it separately.

### 4.2 Point operations (`get` / `set` / `from_ternary`)

`verus/src/point.rs` adds three execs and matching specs (bit-level lemmas in `point/proofs.rs`):

| exec | Semantic policy | Proof location |
|------|----------|----------|
| `get_at(len, ones, unknowns, i)` | bit `i` == `tri_at(ones@, unknowns_view, i)` | `point.rs` (`bit_at_extract` aligns `(w >> b) & 1`) |
| `set_planes(len, ones, unknowns, i, v)` | result view == `set_at_spec`: bit `i` replaced by `v`, others unchanged | `point/proofs.rs::set_view_equiv` |
| `from_ternary_planes(values)` | result view == `values@` | `point/from_ternary.rs`: calls `set_planes` pointwise + `prefix` loop invariant |
| (structural invariant) | `wf` preserved: the two planes are disjoint within `len` bits | `point/wf_lemmas.rs::set_word_wf` + `wf_none` |

Key design: write the "mask of bit `i`" explicitly as a parameter
`mask_word(w, word, bit) = if w == word { bit } else { 0u64 }`,
so bit-level reasoning stays on `u64` (`int` shifts do not enter the bit-vector solver);
`mask_bit_at` proves `bit_at(mask_word(...), b) == (w == word && bit_at(bit, b))`,
`bit_self` proves that when `bit == 1 << s`, `bit_at(bit, b) == (b == s)`.

Structural invariant: `wf` (two planes disjoint) is now proved alongside point writes — `set_word_wf` (single-word write disjointness) and
`wf_none` (all-zero planes + `None`) support the `wf` ensures of `set_planes` / `from_ternary_planes`; `from_ternary`'s exec calls
`set_planes` pointwise instead of the main library's lazy `get_or_insert_with` (semantics identical, verification workspace does not chase performance);
point operations do not change bits outside `len` (padded input ⇒ padded output), covered by `tests/bridge_point.rs` cross-check with the main library.
Point operations also gained runtime cross-checks: `get`/`try_get` bit-by-bit equal to scalar and out-of-range errors;
after `try_set`, bit-by-bit equal, and when the last `Unknown` is cleared `unknowns()` normalises to `None`.

## 4.1 Lean anchor (`interop/lean`, model layer)

`interop/lean` is an independent Lake package pinned to Lean 4.37.1 with zero Mathlib. It does not take code from
`trit-core`, but proves the same batch of propositions in a symbolic model; its division of labour with Verus is
"model layer / code layer", details in [`LEAN.md`](LEAN.md).

- `Trit/Bulk.lean` (new this round, 35 theorems): view laws for `fromTernary`/`get`/`set` and `wf` preservation;
  view of `andv`/`orv`/`notv`/`andvB3`/`orvB3` bitwise equals
  the scalar operations. Bit-plane formulas are literally the same shape as `o_out/f_out/x_out` in `bulk.rs`.
- Proofs hold for `∀ len`, `∀ i`, not sampling; `lake build` 7 targets, no `sorry`.
- Data bridge `lake exe tritLean → interop/runner --bridge` currently covers
  K3/B4/Pack5 738 cases total; `TriVec`'s bulk profile is next round (`LEAN.md` §7).

**Why a small repo can prove directly**: the model of three-valued semantics is symbolic (3-element algebra + bit formulas),
one theorem of `∀ i < len` covers any length; parts needing 64-bit word packing, `Vec` allocation,
and padding masks fall to the code layer, handled by Verus and bridge cross-checks.

## 4.1.1 Rattle-inspired hardening: spec isolation, end-to-end refinement, and WSP typestates

- **Spec isolation**: add a pure-definition spec directory `lean/TritFormal/Spec/`, first registering `BulkSpec.lean` (`andScalar` / `Canonical` / `AndRefines`); specs added by the engine semantics safety package are in §4.1.2, all locked by `.github/lean-spec-files.txt`; `scripts/lean_proof_triple.py` structurally forbids proof or escape constructs such as `theorem` / `lemma` / `by` / `sorry` / `axiom` / `partial` / `unsafe` in spec files, and requires each spec to be imported by a non-umbrella proof module and covered by at least one `expect=reject` mutation.
- **Spec reverse mutation gate**: `scripts/lean_spec_mutants.json` registers `bulk-spec-bochvar-to-k3`、`bulk-spec-kleene-to-b3`、`bulk-proof-wrong-alg` three mutations; `python3 scripts/lean_proof_triple.py --spec-mutation` compiles the control group and each mutant; the control must pass and each mutant must be rejected.
- **Proof hygiene ratchet**: `scripts/lean_axioms.py` adds zero tolerance for `unsafe` and a per-file baseline for `partial` (`scripts/lean_partial_baseline.json`, currently 14 occurrences, only decreasing); the `native_decide` baseline is tightened in sync. `scripts/lean_choice_free.py` switches to per-target-file axiom allowlists: existing WSP proofs still allow only `{propext, Quot.sound}`, `BulkRefines` allows `{propext, Quot.sound, Classical.choice}` because it reuses the existing `BitVec.getLsbD` definition, and any custom axiom still fails red.
- **End-to-end refinement**: `lean/TritFormal/BulkRefines.lean` proves `trit-core::TriVec::and_assign`'s heap layout (`HeapVec` / `toPacked` / `andAssign`) refines to scalar semantics `BulkSpec.andScalar` (pure binary / K3 / Ł3 / B3), main theorem `BulkRefines.andAssign_refines`; the same file keeps counterexample anchor `andScalar_k3_ne_b3` and positive anchor `andScalar_eq_k3_of_binary`, checked by the proof triple gate.
- **WSP typestate**: `trit-wspace` adds four typestate entry points, moving repeated runtime checks forward into one-time state transitions:
  - `Patch::checked` → `CheckedPatch`: one whole validation per architecture, reused by same-architecture nets; `apply` does one O(layers) architecture comparison instead of per-item `validate_one`.
  - `Patch::apply_bound` / `Journal::bind` → `BoundJournal<'a>`: while exclusively borrowing `&mut Net` the net cannot be modified by another patch, `undo` writes back directly in reverse order, skipping architecture and checksum re-checks; `Journal::try_undo` keeps the original semantics.
  - `AuditLog::verify` → `VerifiedAuditLog<'a>`: after verifying the chain once, `replay_net` / `replay` can repeat on the same view, without recomputing the whole hash chain each time.
  - `ShardCursor::validate` → `ValidatedShardCursor`, plus `ShardReplay::try_resume` / `ShardReplay::resume`: when resuming a checkpoint or cursor, validate the oracle table and counts once; invalid checkpoints fail immediately; subsequent `push` on the valid path no longer does an O(oracle table) scan each time.
- Regression entry: `cargo test -p trit-wspace --test typestate` (4 integration tests) covers reused validation, bound-borrow undo, verified-chain replay, valid/invalid checkpoint and cursor state invariants.

### 4.1.2 Engine semantics safety package: from point proofs to surface guarantees

Promote Rattle-style "pure spec + refinement + reverse mutation + axiom audit" from `TriVec::and_assign`
to engine hot paths:

| Coverage item | Spec / proof | refinement main theorem | Key points |
|---|---|---|---|
| `TriVec::or_assign` | `Spec/BulkOrSpec.lean` / `BulkOrRefines.lean` | `orAssign_refines` | K3/Ł3 lattice-or, B3 poison-or, pure binary shortcut fully covered; counterexample `orScalar_k3_ne_b3` |
| `TriVec::not` | `Spec/BulkNotSpec.lean` / `BulkNotRefines.lean` | `not_refines` | word-level negation bitwise equals `Ternary.knot`, output preserves `HeapVec` / `Packed` well-formedness; positive involution, counterexample distinguishes true/false |
| `TriVec::{to_bools, count_unknowns, PartialEq}` | `Spec/BulkQuerySpec.lean` / `BulkQueryRefines.lean` | `query_refines` | end-to-end contract of query/equality interfaces under canonicality: `to_bools` returns `some` iff all valid bits are binary and length/bitwise values are correct; `count_unknowns` equals unknown count of valid bits; `PartialEq` compares by three-valued semantics, independent of representation differences `unknowns = none` / all-zero `some`; positive `query_positive_example`, counterexample `query_negative_unknown_ne_false` |
| `TriVec::{try_from_binary, from_bools, from_ternary, try_get, try_set, try_word}` | `Spec/BulkApiSpec.lean` / `BulkApiRefines.lean` | `bulkApi_refines` | constructor/point/error semantics converge: `try_from_binary` returns exactly `PlaneTooSmall` on insufficient words, and on success length, bitwise values, and tail zeroing are correct; `from_bools` / `from_ternary` preserve bitwise values, ternary construction is binary only without `Unknown` and can round-trip unpack; `try_get` / `try_set` / `try_word` out-of-range error branches, write-then-read/frame, and lane reads all align with the model; positive `bulkApi_positive`, counterexample `bulkApi_negative` |
| `trit-eval::eval_bitwise` | `Spec/EvalSpec.lean` / `EvalRefines.lean` | `evalBit_refines` | per-lane `TriBit` and/or/strong-add/implication/equivalence all align with `IrCert.evalOp`; arbitrary expression trees, arbitrary assignments, three algebras; counterexample `evalOp_k3_ne_l3_xor` |
| `trit-eval::eval / eval_within` + `Assignment` | `Spec/EvalEntrySpec.lean` / `EvalEntryRefines.lean` | `evalEntry_refines` | named-assignment environment and named-expression eval mirror the Rust scalar entry: `Assignment::set/get` satisfy same-key overwrite and different-key frame; `eval_within` returns the `eval` value when budget passes and an error when rejected; `evalNamed_toIndexed` proves translation success yields the same value as existing `EvalSpec.evalScalar`, connecting the scalar entry onto the `eval_bitwise` refinement chain; counterexample `evalEntry_negative` |
| `trit-ir::passes::Pipeline::{run, run_verified}` | `Spec/PipelineSpec.lean` / `PipelineRefines.lean` | `foldSimplifyPipeline_refines` | orchestration-layer contract: generic `pipeline_refines` proves any list of locally sound passes preserves semantics and keeps report count/name order consistent, `pipeline_reports_bounded` gives per-report bounds when locally node count does not increase; concrete `foldPass` / `simplifyPass` instantiated and chained; `run_verified` success path shares the node-table orchestration model with `run`, verifier covered by Kani/differential tests; positive `pipeline_positive`, counterexample `pipeline_negative` |
| `trit-eval::{truth_table, truth_table_within, equivalent, equivalent_within}` + `Assignment` index codec | `Spec/EvalEnumSpec.lean` / `EvalEnumRefines.lean` | `evalEnum_refines` | truth table and equivalence enumeration model: `truth_table_within` generates `3^n` rows from first-appearance variable table and checks depth/node/variable/row budgets; `equivalent_within` scans the first counterexample over the union of both sides' variables, giving `IsFirstMismatch` and decoding the counterexample environment; `Assignment`'s `try_assignment_index` / `assignment_index` implement ternary numbering in the `3^n ≤ u64` domain, `try_decode_assignment` / `decode_assignment` deduplicate and reject out-of-range; positive `evalEnum_positive`, counterexample `evalEnum_negative` |
| `trit-ir::enumerate::{truth_table, equivalent}` | `Spec/EnumerateSpec.lean` / `EnumerateRefines.lean` | `irEnumerate_refines` | enumeration verification-layer contract: generates `3^n`-row truth tables by the enumerator digit convention `0=False / 1=Unknown / 2=True`; variable count above `MAX_ENUM_VARS = 8` returns exact `TooManyVars { vars, limit }`; `equivalent` returns the first counterexample (with assignment and both sides' results) within budget iff not equivalent; positive `irEnumerate_positive`, counterexample `irEnumerate_negative` |
| `trit-ir` constant folding | `Spec/IrPassSpec.lean` / `IrPassRefines.lean` | `fold_refines` | folding preserves semantics and expression tree does not grow; counterexample `evalOp_k3_ne_b3_and` proves algebra dispatch cannot be omitted |
| `trit-ir` CSE | Same as above | `cse_refines` | CSE root reads equal the original expression, node table length ≤ original tree size |
| `trit-eval::simplify` | `Spec/SimplifySpec.lean` / `SimplifyRefines.lean` | `simplifyWith_refines` | recursive structural rewriting (double negation / constant folding / identity / idempotence / absorption / poison / commutativity normalisation / Kleene implication expansion) + semantic constant detection; semantics unchanged, tree does not grow under default options; counterexample `bochvar_no_absorption` |
| `trit-ir::passes::Simplify` | Same as above | `irSimplify_refines` | Rust pass delegates to `trit-eval::simplify_with` (default options), inherits the same refinement; node-table rebuild semantics carried by `compile_correct` |
| `trit-ir::Ir::from_expr` | `Spec/IrEvalSpec.lean` / `IrEvalRefines.lean` | `irCompile_refines` | compiled node table's root index lies within the table, node count equals expression tree size; model corresponds to `Ir::from_expr`'s arena construction |
| `trit-ir::Ir::eval` | Same as above | `irEval_refines` | converges `IrSemantics`'s `compile_correct` into an isolated contract: compile first then evaluate linearly by absolute index, root value equals original expression eval; counterexample `irEval_negative` |
| `trit-ops::pack::pack_row` | `Spec/PackRowSpec.lean` / `PackRowRefines.lean` | `packRow_refines` | 64-bit dual-rail bitwise refinement: by trit index writes `+1` / `-1` into `pos` / `neg` corresponding word bits, no extra bits, and words beyond `bpr` stay zero; positive `packRow_neg_only_pos_zero`, counterexample `packRow_pos_ne_neg` |
| `trit-ops::simd::MASK_LUT` | `Spec/MaskLutSpec.lean` / `MaskLutRefines.lean` | `maskLut_refines` | 256×8 byte mask lookup construction refinement: row `b < 256`, lane `k < 8` equals `-1` / `0` selected by `(b >> k) & 1`, outside table is zero; positive `maskLut_low_bit_is_neg`, counterexample `maskLut_bit_order_matters` |
| `trit-ops::pack::Rail::from_planes` | `Spec/RailSpec.lean` / `RailRefines.lean` | `fromPlanes_refines` | soundness+completeness of the three checks: dual-rail length matches allocated word count, word-wise `pos &&& neg = 0`, tail word bits above `len % 64` zeroed: `from_planes` returns `some` iff `RailFromPlanesRefines` holds; positive `fromPlanes_accepts_clean`, counterexample `fromPlanes_rejects_overlap` |
| `trit-ops::pack::Trytes` | `Spec/TrytesSpec.lean` / `TrytesRefines.lean` | `trytes_refines` | 5 trits per byte base-3 codec (low digit first `Σ(t_i+1)·3^i`): `from_trits` byte count `ceil(len/5)`, each byte `<243`, valid trits round-trip; `from_codes` accepts iff length is correct and each byte `<243`; positive `trytes_code_is_base3`, counterexample `trytes_rejects_out_of_range_code` |
| `trit-core::pack` 5-trit/byte wire format | `Spec/CorePackSpec.lean` / `CorePackRefines.lean` | `corePack_refines` | `pack` / `pack_into` wire format and length, `unpack` / `unpack_into` capacity check and first invalid byte rejection, `unpack_canonical` exact byte count and tail padding check, `Packed5` / `Packed5Vec` valid byte boundaries and index reads; positive `corePack_positive`, counterexample `corePack_negative` |
| `trit-core::f3` dual-plane GF(3) `sum_mod3` / `dot_mod3` | `Spec/F3Mod3Spec.lean` / `F3Mod3Refines.lean` | `f3Mod3_refines` | models `ones` / `unknowns` dual bit planes as `List Word64`: `sum_mod3`'s `(popcount(ones) + 2 * popcount(unknowns)) % 3` equals the word-wise bitwise GF(3) digit sum; `dot_mod3`'s `same` / `diff` product-plane popcount composition equals bitwise `digit(x) * digit(w)` scalar dot product, equal-length `ones` word sequence carries Rust's `assert_eq!(len)` precondition; positive `f3Mod3_positive`, counterexample `f3Mod3_negative` |
| `trit-core::limits` expression budget and enumeration limits | `Spec/LimitsSpec.lean` / `LimitsRefines.lean` | `limits_refines` | models `check_expr`'s explicit-stack traversal as 0-based depth offset + node count + sticky error state: succeeds iff depth and node count are within `Limits`, depth/node errors occur only on actual overrun, insufficient budget must return an error; `checked_pow3` proves `3^n ≤ u64::MAX ↔ n ≤ 40` and gives the overflow branch, `check_vars` decides variable budget by `variablesOf` dedup length, `Limits::default` pins 256 / 100000 / 12 / 1000000; positive `limits_positive`, counterexample `limits_negative` |
| `trit-core::tristate` tri-state bus and multi-driver resolution | `Spec/TriStateSpec.lean` / `TriStateRefines.lean` | `tristate_refines` | models `resolve` / `resolve_all` / char and ternary conversions / `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve` as a pure state machine: `HighZ` is the identity, opposing levels report left/right order precisely, multiple drivers judge conflict by non-high-Z count ≥2 (two same-value drivers also count) and collect in lane ascending order, bus checks width first then first conflict per lane ascending; positive `tristate_positive`, counterexample `tristate_negative` |
| `trit-ops::pack::Rail::from_trits / to_trits` | `Spec/RailBitsSpec.lean` / `RailBitsRefines.lean` | `railBits_refines` | models dual-rail codec as `fromTritsPos` / `fromTritsNeg` and per-bit `readAt`: `from_trits` word count equals `allocWords`, each trit lands by `+1` / `-1`, valid trits round-trip exactly through `from_trits` then `to_trits`; positive `railBits_roundtrip_example`, counterexample `toTrits_pos_ne_neg` |
| `trit-ops::pack::Rail::dot / dot_scalar` | `Spec/RailDotSpec.lean` / `RailDotRefines.lean` | `railDot_refines` | word-level `AND + popcount` dot-product model agrees with per-trit scalar dot-product model: for any valid dual rail, `dotWords = dotScalar`; includes unified model after the empty-rail `len = 0` tail-clean fix; positive `railDot_positive_example`, counterexample `railDot_pos_ne_neg` |
| `trit-ir::skeleton::skeleton` | `Spec/SkeletonSpec.lean` / `SkeletonRefines.lean` | `skeleton_refines` | node-table first row `nodes <count>`, `var`/`const`/`not` take token 3, other operators take token 4 and row output concatenation model; positive `skeleton_positive`, counterexample `skeleton_negative`; `skeleton_anchor.rs` cross-checks real node-table canonicalisation and lexical boundaries |
| `trit-ops::shape` | `Spec/ShapeSpec.lean` / `ShapeRefines.lean` | `shape_refines` | `gemv_f32` / `gemv_q4` shape guards (dimension limits, product limits, 32 alignment and weight length), `arg_usize`/`arg_pair` first-occurrence semantics and `check_bench_args` model; positive `shape_positive`, counterexample `shape_negative`; `lean_shape_anchor.rs` cross-checks real guard panics and argument parsing |
| `trit-ops::quant` | `Spec/QuantSpec.lean` / `QuantRefines.lean` | `quant_refines` | `quantize_with_report`'s residual square sum, original square sum, zero count, and `rel_err^2`/zero-ratio model, including empty input and zero-norm fallback; positive `quant_positive`, counterexample `quant_negative`; `lean_quant_anchor.rs` cross-checks the real report |
| `trit-ops::pool` | `Spec/PoolSpec.lean` / `PoolRefines.lean` | `pool_run_refines` | `Pool::new` thread clamping and `Pool::run` top-level state machine (single-thread direct call, dispatch 0..n-1, nested/residual job/main-thread/worker panic priority and state reset); positive `pool_positive`, counterexample `pool_negative`; `lean_pool_anchor.rs` cross-checks real dispatch and panic propagation |
| `trit-ops::trit` | `Spec/TritSpec.lean` / `TritRefines.lean` | `trit_refines` | balanced ternary `Tri` construction validation, clamping, negation, multiplication, saturated add, Kleene/Łukasiewicz operations, `sign_of` sign classification, and `Ternary` bijection; contract split into `TritCoreRefines` + `TritOrderRefines`; positive `trit_positive`, counterexample `trit_negative`; `lean_trit_anchor.rs` cross-checks truth tables and boundaries |
| `trit-ops::quant::{check, scale}` | `Spec/QuantScaleSpec.lean` / `QuantScaleRefines.lean` | `quant_scale_checked_refines` | `inverse_scale` f32 bit-pattern finite/positive judgement and error priority "invalid scale first, first non-finite index", `scale_for` three zero fallbacks (empty input `1.0`, others `1e-8`), `quantize` preserves sign/length for positive scale; positive `quant_scale_positive`, counterexample `quant_scale_negative`; `lean_quant_scale_anchor.rs` cross-checks real returns and values |
| `trit-ops::simd::{act, scalar}` | `Spec/SimdScalarSpec.lean` / `SimdScalarRefines.lean` | `simd_scalar_checked_refines` | `act::check` 32-alignment priority and first non-finite, `quantize_act_q8` output length/block-count coverage; f16 bit-field classification, 64-bit dual-rail mask dot product and `row_dot_mask2`, f32/f16 zip dot product, Q4_0 nibble offset and block-level product; contract split into `F16Refines` / `MaskDotRefines` / `Q4Refines`; positive `simd_scalar_positive`, counterexample `simd_scalar_negative`; `lean_simd_scalar_anchor.rs` cross-checks real kernels |
| `trit-ops::bench` | `Spec/BenchSpec.lean` / `BenchRefines.lean` | `bench_refines` | `to_f16` bit-field truncation and boundaries, Q4_0 nibble packing/block length, `ternary_weights` xorshift64 determinism, 7-kernel rotation `[0, 3, 6, 2, 5, 1, 4]`; positive `bench_positive`, counterexample `bench_negative`; `lean_bench_anchor.rs` cross-checks real bit conversion, block packing, weights, and `measure_rounds` |
| `trit-ops::interval` | `Spec/IntervalSpec.lean` / `IntervalRefines.lean` | `interval_refines` | `Interval::new` reversed/missing endpoints to Empty, arithmetic and sqrt Empty absorption/division-by-zero/negative-domain rejection, `finish` widens by 1 before overflow gate, point containment/subset, `widen_down`/`widen_up` ±0/±1/±Inf/NaN bit patterns; contract split into `IntervalCoreSpec` / `IntervalGuardSpec` / `IntervalSetSpec` / `WidenBitsSpec`; positive `interval_positive`, counterexample `interval_negative`; `lean_interval_anchor.rs` cross-checks construction, operations, and widening bit patterns |
| `trit-ops::gemv` | `Spec/GemvSpec.lean` / `GemvRefines.lean` | `gemv_refines` | threshold constants, `autoKernel` row/thread conditions and rail/tryte valid kernel dispatch, per-row 64-bit/5-trit storage size and table entry count, `encodeChunk` ternary little-endian encoding below `3^len`, `splitMap` low/high bytes and `% 9`/`/ 9` split-table lookup equivalence; contract split into `GemvConstantsSpec` / `GemvDispatchSpec` / `GemvPackingSpec` / `GemvSplitSpec`; positive `gemv_positive`, counterexample `gemv_negative`; `lean_gemv_anchor.rs` cross-checks real constants, shapes, dispatch panics, and bitwise split-table equality |
| `trit-sat::encoder` | `Spec/EncoderSpec.lean` / `EncoderRefines.lean` | `encoder_refines` | dual-rail disjointness and three-valued semantics, binary fast path AND/OR/IMPLIES/EQUIV/STRONG_ADD, row-by-row exactness of arbitrary unary/binary truth tables, `assert_unequal`/`assert_equal`, initial state/counts, and 8 `encoding_size` scale anchors; contract split into `GateSpec` / `CountSpec`; positive `encoder_positive`, counterexample `encoder_negative`; `lean_encoder_anchor.rs` cross-checks real encoding sizes and gate/truth-table semantics |
| `trit-sat::symbolic` | `Spec/SymbolicSpec.lean` / `SymbolicRefines.lean` | `symbolic_refines` | dual-rail model decoding, `satisfiable` / `premise_counterexample` constraining by appending, `assumptions` assumption-literal fixing, dual minimisation loop under `MonotoneDown` (result still unsatisfiable and retains every necessary variable) and `symbolicResult` marking; contract split into `DecodeSpec` / `ClauseSpec` / `AssumptionSpec` / `MinimizeSpec`; positive `symbolic_positive`, counterexample `symbolic_negative`; `lean_symbolic_anchor.rs` cross-checks real equivalence decision, counterexample sufficiency/minimality, satisfiable and premise counterexamples |

- **Pure spec isolation**: existing 44 Spec files (`BulkSpec` / `BulkOrSpec` / `BulkNotSpec` / `BulkQuerySpec` / `BulkApiSpec` / `EvalSpec` / `EvalEntrySpec` / `EvalEnumSpec` / `EnumerateSpec` / `IrPassSpec` / `SimplifySpec` / `IrEvalSpec` / `PipelineSpec` / `PackRowSpec` / `MaskLutSpec` / `RailSpec` / `TrytesSpec` / `RailBitsSpec` / `RailDotSpec` / `CorePackSpec` / `F3Mod3Spec` / `LimitsSpec` / `TriStateSpec` / `SkeletonSpec` / `ShapeSpec` / `QuantSpec` / `PoolSpec` / `PoolInternalsSpec` / `BlockCodesSpec` / `TritSpec` / `QuantScaleSpec` / `SimdScalarSpec` / `BenchSpec` / `IntervalSpec` / `GemvSpec` / `EncoderSpec` / `SymbolicSpec` / `FrameSpec` / `AssignmentMetaSpec` / `SimplifyDerivedSpec` / `IrRoundtripSpec` / `CheckerAnchorSpec` / `EmitSpec` / `SpecCheckerSpec`), containing only `def` / `structure` / `inductive`; `.github/lean-spec-files.txt` currently has 44 specs, all imported by real proof modules and having `expect=reject` spec mutations.
- **Reverse mutation**: `scripts/lean_spec_mutants.json` expanded to 99 entries, covering every spec (e.g. changing `orScalar`'s Bochvar to K3、 changing `notScalar` to identity、 removing symmetry from `bitEquiv`、 changing `FoldRefines.size_le` to strict less-than、 changing `IrCompileRefines.size_eq` to strict less-than、 flipping the option condition in `SimplifyRefines.size_le`、 reversing the proof direction of `IrEvalRefines.eval_eq`、 writing the wrong rail in `PackRowRefines.pos_set`、 inverting `MaskLutSpec.lutEntry` polarity、 filling one table row short in the proof、 loosening `RailSpec.noOverlap` to `True`、 changing `TrytesSpec.tryteStates` to 242、 filling `TrytesRefines`'s length lemma with `byteCount` itself、 writing the wrong sign in `RailBitsSpec.neg_bit`、 swapping `RailDotSpec.positiveWord` and `negativeWord`、 making `BulkQuerySpec.ToBoolsRefines.pointwise` constantly false、 adding one to `CountUnknownsRefines`、 weakening `EqRefines` to length-only、 dropping the `TailZero` parameter in the proof、 flipping `FromBinaryRefines.tail_zero` to `.True`、 reversing the `tryWord` lane equality、 making `lookup` hit still return `Unknown`、 making `eval_within` success value `Unknown`、 changing report count to `passes.length + 1`、 reversing the `trans` order of semantic preservation、 changing `EvalEnumSpec.digit`'s `False` to `1`、 making the truth-table success value empty、 adding one to the numbering accumulation initial value、 changing `maxEnumVars` to `9`、 making the enumeration truth-table success value empty、 replacing the enumeration lookup proof with a type-mismatched length lemma、 taking `AssignmentMetaSpec.variablesModel` as `Prod.snd`、 changing `SimplifyDerivedSpec.maxDepth` to 257、 changing the fingerprint byte's `False` to 49、 hard-wiring `IrRoundtripSpec.toExprModel` to `none`、 rewriting constant nodes as constant 0、 changing the IR certificate truth char `0` to `1`、 changing prove variable slot `x` to slot 1、 changing the modn alphabet sentinel `A` to 1、 making emit body start/end markers identical、 changing the spec variable limit to 9、 changing the assignment-count base to 2、 forcing `CorePackSpec.paddingOKBool` to true、 changing `tritsPerByte` to 4、 making `byteCount` round up one extra、 writing `CorePackRefines` negative proof as identity、 changing `F3Mod3Spec.bitWeight`'s weight 2 to 3、 changing `sumMod3Words`'s twos weight to 1、 mapping `residueToTernary` residue 1 to `Unknown`、 changing `sum_mod3_congr`'s congruence proof from mod 3 to mod 2、 changing `LimitsSpec.exprAllowed`'s conjunction to disjunction、 subtracting one from `stepCheck`'s depth judgement、 changing `checkVarsModel`'s `>` to `≥`、 wiring `LimitsRefines`'s success direction wrong、 swapping conflict left/right in `resolveModel`、 letting a disabled driver leak `drive`、 marking a single-driver lane as conflict wrongly、 wiring `busResolve_refines`'s proof to `resolveDrivers_refines`、 changing `sVar`'s `var` byte to `vas`、 reversing the Skeleton output direction、 changing `q4Bpr`'s 18 to 17、 removing the Shape negative contradiction、 changing the `Ratio` zero-denominator fallback to `⟨1, 0⟩`、 removing the `succ` from the zero-count upper-bound proof、 changing `threadsOf` lower clamp to `n + 1`、 forcing `workersOf` plus-one lemma with `rfl`、 changing `Tri.ofClamped` threshold to 2、 forcing multiplication commutativity with `rfl`、 changing empty-input scale to `⟨0, 1⟩`、 filling the invalid-scale proof with `rfl`、 changing the f16 exponent boundary to `0x1E`、 reversing `simd_act_refines` contract field order、 changing the f16 underflow boundary to strict less-than、 reversing BenchRefines contract field order、 deleting the finish widening、 reversing IntervalRefines fields、 changing the auto-kernel threshold to strictly greater、 reversing GemvRefines fields、 changing `encNew` clause initial value to 2、 reversing EncoderRefines fields、 flipping `satisfiableClauses`'s x polarity to positive、 reversing SymbolicRefines fields、 changing `tritsPerByte` to 5、 reversing FrameRefines block-code fields、 adding one to PoolInternalsSpec's `shardChunk`、 reversing `PoolInternalsRefines`'s top fields、 tightening `BlockCodesSpec.hammingNew`'s `r ≤ 4` to `r ≤ 3`、 replacing `BlockCodesRefines`'s bit-width proof with a bit-validity proof); `scripts/lean_proof_triple.py --spec-mutation` judges the control passing and mutants rejected by Lean.
- **Axiom audit**: `scripts/lean_choice_free.py`'s `TARGETS` expanded to 47 proof modules; the existing three WSP files still strictly allow only `{propext, Quot.sound}`, `BulkRefines` / `BulkOrRefines` / `BulkNotRefines` / `BulkQueryRefines` / `BulkApiRefines` / `PackRowRefines` / `MaskLutRefines` / `RailRefines` / `RailBitsRefines` / `RailDotRefines` / `TrytesRefines` / `CorePackRefines` / `F3Mod3Refines` / `LimitsRefines` / `TriStateRefines` / `SkeletonRefines` / `ShapeRefines` / `PoolRefines` / `PoolInternalsRefines` / `BlockCodesRefines` / `TritRefines` / `QuantScaleRefines` / `SimdScalarRefines` / `BenchRefines` / `IntervalRefines` / `GemvRefines` / `EncoderRefines` / `SymbolicRefines` / `FrameRefines` because they reuse `BitVec.getLsbD`, list/integer library lemmas, or if/decide branches, additionally allow only the inherited `Classical.choice` for `EvalRefines` / `EvalEntryRefines` / `EvalEnumRefines` / `EnumerateRefines` / `IrPassRefines` / `SimplifyRefines` / `IrEvalRefines` / `PipelineRefines` / `AssignmentMetaRefines` / `SimplifyDerivedRefines` / `IrRoundtripRefines` / `CheckerAnchorRefines` because they reuse `IrCert.evalOp` / `IrSemantics` / semantic constant selection; `QuantRefines` / `EmitRefines` / `SpecCheckerRefines` depend only on `{propext, Quot.sound}`, and any custom axiom or `native_decide` still fails red.
- **Proof coverage matrix and ratchet**: `scripts/lean_engine_matrix.json` binds each engine hot path's source path, Spec, proof module, refinement, triple, mutation, and axiom policy, and uses the optional `rust_anchors` field to connect entries to real Rust code-level anchors (`kind` is `test` or `kani`, checking that the validation file and `#[test]`/`#[kani::proof]` symbol exist; Kani harnesses must also be registered in the unified verification entry `verify.py`'s `KANI_HARNESSES`); `scripts/lean_engine_matrix.py --verify` checks matrix completeness, doc synchronisation (`docs/engineering/ENGINE-PROOF-MATRIX.md`), and the reverse ratchet (`scripts/lean_engine_matrix_baseline.json`: deleting entries/weakening theorem names/deleting mutations/deleting source/deleting `rust_anchors`/loosening axiom policy/adding pending gaps all fail red). Currently 49 coverage items, 0 pending; all entries bind `rust_anchors`: `crates/trit-ir/tests/ir_code_anchor.rs`'s bounded-syntax exhaustive differential (559 expressions × 3 algebras × 11 assignments), `crates/trit-ir/kani/proofs.rs`'s two Kani code-level anchors (`ir_eval_matches_lean_model` covers `Ir::eval`'s node dispatch, `eval_op_matches_lean_model` covers `ConstantFold`'s `eval_op` operator dispatch), `crates/{trit-core,trit-ops,trit-eval,trit-machines}/tests/lean_model_anchor.rs`、`crates/trit-core/tests/core_pack_anchor.rs`、`crates/trit-core/tests/core_f3_mod3_anchor.rs`、`crates/trit-core/tests/core_limits_anchor.rs`、`crates/trit-core/tests/core_tristate_anchor.rs`、`crates/trit-ir/tests/skeleton_anchor.rs`、`crates/trit-ops/tests/lean_{shape,quant,pool,trit,quant_scale,simd_scalar,bench,interval,gemv,frame}_anchor.rs`、`crates/trit-ops/src/pool/lean_pool_internals_anchor_tests.rs`、`crates/trit-ops/src/{gf3,golay,ecc_packed}.rs`'s full-space/dual-plane comparison `#[test]`s, `crates/trit-sat/tests/lean_{encoder,symbolic}_anchor.rs` and `trit-ops/src/simd.rs` code-level assertions, plus checker regression tests such as `cert_demo` / `emit_demo` / `spec_demo` and prove variable tables. The remaining entries continuously cover `crates/trit-eval/src/eval.rs`'s truth-table/equivalence enumeration and `Assignment` index codec/metadata, `crates/trit-ir/src/enumerate.rs`'s `MAX_ENUM_VARS = 8` enumeration check, `trit-ir::Ir::to_expr` round-trip, `trit-ops/src/pack.rs`, `trit-core::pack`'s 5-trit/byte wire format and canonical padding, `trit-core::f3`'s GF(3) `sum_mod3` / `dot_mod3`, `trit-core::limits`'s `check_expr` / `checked_pow3` / `check_vars` / default constants, `trit-core::tristate`'s tri-state conversions / multi-driver conflict collection and bus resolution, `trit-core::bulk::TriVec` construction/point/query and equality contracts, `trit-eval::eval` / `simplify` derived APIs and `Ir` simplification, `trit-ir::passes::Pipeline::{run, run_verified}`, `trit-machines`'s vm/CA/graded/SNN models, and `trit-ir`'s `cert` / `emit` / `spec` checkers; this round also filled in contracts and anchors for `trit-ops::bench`、`trit-ops::interval`、`trit-ops::gemv`、`trit-sat::encoder` / `trit-sat::symbolic`、`trit-ops::frame` ECC frame protocol (bytes/hex/checksum/zero-padding block split/block-level decode/frame-level control flow), and `trit-ops::gf3` / `golay` / `golay_syn` / `ecc_packed` block codes (GF(3) scalar, Hamming/ExtendedHamming, ternary Golay encode/syndrome/leader lookup, dual-plane 5-way add and PackedHamming SECDED control flow).
- **Boundaries**: Lean proves the model-layer refinement (`HeapVec` / `TriBit` / `Expr` model ↔ spec); Rust code-level evidence is carried by existing Verus anchors, Kani bounded code-level anchors (`trit-core` 3 + `trit-ops` 7 + `trit-ir` 2, all registered in `scripts/verify.py --engine kani` and run by CI `kani.yml`), `trit-sat`/`trit-bdd`/full-enumeration checks, and bridge tests. `SimplifyRefines`'s commutativity normalisation uses structural keys instead of string `to_infix` keys (covering only commutativity order), semantic constant detection is abstracted as `semanticConst?` (only proves folding is sound when a constant is detected); `IrEvalSpec` uses a variable-index list model instead of Rust string variable-name lookup and `check_expr` limits; `PackRowSpec` models the 64-bit bit-plane as `Nat → Word64`, Rust-side `Trit` validity, slice length, and `bpr` boundaries are carried by caller preconditions and unit tests; `RailSpec` models `Rail::from_planes`'s `Vec<u64>` as `List Word64`, not modelling allocators or `Vec` heap layout; `RailBitsSpec` / `RailDotSpec` model `from_trits` / `to_trits` and `dot` / `dot_scalar`'s `Vec<u64>` word sequence as `List Word64`, premised on `RailFromPlanesRefines` valid dual rails, not modelling allocators or SIMD issue order; `TrytesSpec` uses the `validTrits` precondition to carry Rust `Trit` value validity, and `encode`'s `code as u8` truncation is proved overflow-free by `encodeChunk_lt_states`; `CorePackSpec` models `trit-core::pack`'s wire format, error enum, sparse tail padding, and `Packed5` / `Packed5Vec` index semantics, not modelling `Vec` allocation or `EXPAND` lookup construction; `F3Mod3Spec` models `trit-core::f3`'s dual bit planes as `List Word64`, `sum_mod3`'s missing `unknowns` treated as zero plane, `dot_mod3` carries Rust `assert_eq!(len)` via `x1.length = w1.length`, not modelling `TriVec` allocation or `Vec` heap layout; `LimitsSpec` models `check_expr`'s explicit stack with 0-based depth offset and sticky error state, constraining only success/error classification and actual overrun reason, not treating stack pop order or whether depth or node count is reported first as semantics, `checkedPow3Model` only proves inevitable overflow for `n > u32::MAX` without modelling `u32::try_from` truncation, `check_vars`'s deduplicated variable count reuses `EvalEnumSpec.variablesOf`; `TriStateSpec` models the pure state machine of `resolve` / `resolve_all` / conversions / `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve`, not modelling `Display` / serde or `Vec` allocation, `resolve_drivers` judges conflict by whether non-high-Z count is ≥2 and distinguishes it from single `resolve`'s compatibility rule; `MaskLutSpec` models 256×8 `MASK_LUT` as a `Nat → Nat → Int` function table, row index kept within table by `& 0xFF`, not involving AVX2 floating-point accumulation order; `BulkQuerySpec` premised on `Canonical` (correct word count, two planes disjoint, tail zeroed), `to_bools` / `count_unknowns` whole-word checks and valid-bit policy align via `TailZero`, `heapEq` reads out-of-range words as 0 only as proof aid, not modelling `Vec` allocation or `&mut self`; `BulkApiSpec` uses the `Packed` bit-plane model to carry `try_from_binary` / `from_bools` / `from_ternary` / `try_get` / `try_set` / `try_word`, `Vec` capacity/growth allocation and panic entry (`unwrap`) are outside the model; `EvalEntrySpec` uses an ordered list to simulate `Assignment` string lookup/overwrite, `eval_within` only models depth/node-count budget without constraining `check_expr` traversal order; `PipelineSpec` only models pass orchestration and reporting on the success path, `run_verified`'s verifier and CSE node-table compression are covered by Kani/differential tests and `IrPassRefines.cse_refines` respectively; `EvalEnumSpec`'s `Assignment` digit convention is `F/T/U = 0/1/2`, `EncodeRefines` only covers the `u64` domain with `vars.length ≤ 40`, `truth_table` / `equivalent` models reuse the scalar `evalNamed` contract without reproving 64-way bit-parallelism; `EnumerateSpec`'s digit convention is the enumerator's `F/U/T = 0/1/2` (different from `trit-eval::Assignment`), `irEquivalentModel` only requires counterexample completeness within the `MAX_ENUM_VARS = 8` budget, and does not reprove `Ir::eval`; Rust truth-table enumeration completeness, variable budgets, and code-level IR implementations are handled by unit/differential tests. `CheckerAnchorSpec` / `EmitSpec` / `SpecCheckerSpec` fix the format sentinels of the IR cert/prove/modn checkers, the C/Lean artifact dialects, and the `.tspec` enumeration budget contract, without reproving the whole Rust parser; checker end-to-end behaviour is anchored by `cert_demo` / `emit_demo` / `spec_demo`, prove variable-table regression tests, and `scripts/{ir,prove}_align.py` cross-checks. `trit-machines`'s vm/CA/graded/SNN models cover the straight-line VM, CA rules/stepping, graded voting, and SNN threshold/divisibility statistics; assembler and CLI glue still follow the baseline waiver. `EncoderSpec` models dual-rail encoder state, truth tables and assertion clauses, and the `encoding_size` scale formula, not modelling `varisat` solver/variable string tables or real clause write order; `SymbolicSpec` models model decoding, constraint appending, assumption literals, and the dual minimisation loop under `MonotoneDown`, not modelling the SAT solver's incremental assumption state, model enumeration order, or memory allocation; these are handled by `lean_encoder_anchor.rs` / `lean_symbolic_anchor.rs` and existing `symbolic.rs` regression tests. `PoolInternalsSpec` models `shard::of` with `usizeMax = 2^64-1` saturating multiply-add, models the wait graph with a functional edge table and inductive `Path` (`remove` only clears counts, locked bits stick until edge deletion), models `backoff`/`nested`/`worker_loop`/`run_lock` as pure state machines, not modelling real thread scheduling, atomic memory order, loom interleavings, kernel reasons for spawn failure, or raw-pointer dereferences; these are carried by loom tests, unit tests, and caller `unsafe` contracts. `BlockCodesSpec` models GF(3) scalar operations, Hamming/ExtendedHamming, and ternary Golay's code zero-syndrome, single/double-error lookup, and SECDED control flow as pure definitions; Hamming table coverage, Golay 243-entry leader coverage, and single/double-error syndrome relations serve as `ValidHamming` / `Golay.ValidCode` interface preconditions, concrete column construction, full codeword space, and table bijection are anchored by full-space `#[test]`s in `gf3.rs` / `golay.rs`; `EccPacked` models dual-plane validity and GF(3) add/subtract, Golay 6+5 block lookup/packing, and PackedHamming row-wise syndrome and SECDED branching; block-table and scalar semantics consistency is pinned by comparison tests in `ecc_packed.rs`, without modelling Rust bit widths and memory layout beyond `u16`/`u64` masks. `DratCert` models `trit-sat`'s RUP/RAT/deletion rule semantics and proves `checkOK_sound` (checker accepts ⇒ active CNF is unsatisfiable), without modelling DRAT text parsing, `i32`/variable range checks, or budgets; this model is a rule-semantics proof, and the Rust checker is cross-checked case by case by `crates/trit-sat/tests/lean_unsat_anchor.rs`, not a code-level refinement.

## 4.2 Browser frontend (`playground/` / `trit-wasm`)

The frontend does not go through Lean/Verus proofs, but through "shared pure Rust API + real browser differential + reverse mutation gate":

- `crates/trit-wasm/src/api.rs` and `api_belnap.rs` are the sole implementation; `exports.rs` JS exports are only thin wrappers;
  `examples/frontend_oracle.rs` on the host target reuses the same API, ensuring native oracle and browser WASM error copy match;
- `node playground/verify/cli.mjs --repeat 2 --mutation` runs in real headless Edge/Chrome across the auto-discovered
  multi-browser matrix: 111 differential corpus cases, 600 fixed-seed fuzz cases, and 29 scenarios (explicit conditional waits, no fixed sleeps), including
  3 fixed-seed random interaction sequences' state-machine/LTL invariants, Tab focus/accessibility audits, CDP accessibility-tree audits, tab arrow/Home/End
  and roving tabindex and pure-keyboard end-to-end workflow, slow-load gate and pre-ready shortcut/early-interaction races, 6 responsive viewport layout invariants,
  WCAG 1.4.12 text-spacing enlargement overflow/clipping/overlap audits across 5 states, untrusted-input HTML/script payload plain-text rendering and zero DOM injection audit,
  4 inputs' IME composition state and Ctrl+Enter race audit simulated via CDP `Input.imeSetComposition`,
  print media (794×1123 A4) white-background dark-text theme, text contrast, long-result wrapping, screenshot brightness, and `Page.printToPDF` valid PDF audit,
  forced-colors high-contrast (CDP `forced-colors: active`) system-colour contrast, selected-tab bold/border non-colour cues, loading disabled buttons dashed and opaque,
  focus outline and screenshot pixel-diff audit,
  field-level error semantics (`aria-invalid`/`aria-describedby` precisely linked to the erroring field with CDP AX `invalid`/`description`, cleared on success and switch) audit,
  tab activation semantics (re-selecting current tab idempotently keeps draft and error state, real switch clears old meta/results without advancing seq) audit,
  result named live-region semantics (`role=region`/`aria-live=polite`/`aria-atomic=true`, CDP AX `live`/`atomic`, and `description` following meta) audit,
  WCAG text/focus contrast and screenshot non-blank/state-diff visual audit, performance budgets; core suite 2767 checks per round;
  then 59 single-point defect mutations (including exprB default defect caught only by random interaction, keyboard focus-outline defect, aria-hidden defect caught only by the accessibility tree,
  narrow-screen media-query defect caught only by responsive layout, placeholder/error-state/focus-ring low-contrast and rendered-overlay defects caught only by visual scenarios,
  tab keyboard/roving tabindex/error-focus defects caught only by pure-keyboard workflow, loading-state false-ready/pre-ready shortcut ungated/early-ready defects caught only by slow-load scenarios, glue-failure falsely reporting ready caught only by glue-failure scenario,
  fixed-height status-bar clipping/forced no-wrap truncation defects caught only by text-spacing scenario, status copy and exception message `innerHTML` injection defects caught only by untrusted-content scenario,
  composition unguarded/only intercepting `Process` keys/only guarding `exprA` defects caught only by IME scenario,
  print theme failure/result not wrapping/button dark background/selected-tab low-contrast defects caught only by print-media scenario,
  selected-tab degradation/distinguished by colour only/focus-outline disappearing/disabled-opacity dimming defects caught only by forced-colors scenario,
  missing invalid/missing describedby/assignment error marked on wrong field/leftover old markers defects caught only by field-error-semantics scenario,
  reselect resets draft/reselect clears error/old results linger after switch/old meta lingers after switch defects caught only by tab-activation scenario,
  missing aria-live/live=off/missing aria-atomic/not linked to meta/missing name/role not region defects caught only by result-live-region scenario) and
  2 oracle-tampering controls (one preset corpus, one fuzz corpus) for reverse proof, requiring all green again after restoring the original site;
- The page covers three-valued eval/truth table/equivalence, Belnap eval/truth table/equivalence (including counterexamples), and a netlist ATPG panel;
- The frontend has explicit states for load failure (`body[data-wasm="error"]` + disabled buttons): JS glue 404 shows "JS glue load failed: …"
  and does not request `.wasm`; `.wasm` 404 shows "WASM load failed: …", each verified by fault-injection scenarios;
- Coverage stops at interaction state-machine invariants, keyboard tabs and pure-keyboard workflow, local-loopback slow-load gate and pre-ready interaction gating, geometric/clipping invariants after WCAG text-spacing enlargement, untrusted-input plain-text rendering and DOM injection checks, CDP-simulated IME composition events and Ctrl+Enter race, CDP print-media emulation and valid PDF output, CDP forced-colors emulation and non-colour state cues, field-level error attributes and AX error-description linking, tab reselect idempotence and switch clearing stale output, result named live region and AX context linking, visual contrast/state styles/screenshot pixel presence and generous performance budgets; cross-platform pixel baselines,
  real screen readers, real IME candidate windows and input engines, real print drivers and paging details, real high-contrast theme switching and custom palettes, real bandwidth/packet loss and multi-tab races, high-concurrency stress are not included; browser-engine/WASM core soundness is the responsibility of specs and the repo's Lean/Verus anchors;
  details and paper basis in [`FRONTEND-VERIFICATION.md`](FRONTEND-VERIFICATION.md).

## 5. Coverage (proved / unproved)

Coverage (Verus side `scripts/verify.py` reports 188 verified (including point operations); Lean side
`interop/lean/Trit/Bulk.lean` adds 35 theorems):

- K3: `!` involution, `&`/`|` commutativity and De Morgan, `teq` reflexive/complementary, `rank` injective,
  `table` agrees with spec;
- Ł3: lattice `∧/∨`, strong-add/strong-conjunction commutativity, `U⊕U=T`、`U⊗U=F`、`U⇒U=T`, De Morgan,
  equivalence reflexivity;
- B3: poison absorption, `∧/∨` commutativity, De Morgan, `U⇒U=U`;
- B4: dual-rail round-trip, negation involution, De Morgan, associativity/distributivity/absorption, `xor=¬equiv`,
  consensus/gullibility commutativity, conflation involution and knowledge-order De Morgan;
- Bit-plane `TriBit`: Verus bitwise equivalence for `not`/`and`/`or` (`bits/proofs.rs`);
- Bit-sliced vector `TriVec`: whole-vector equivalence for `not`/`and`/`or` (K3·Ł3 lattice and B3 poison)
  (`bulk/proofs.rs` + `point/proofs.rs`, cumulative 188 verified) and `tests/bridge_bulk.rs`
  `tests/bridge_point.rs` cross-checks;
- Bit-sliced vector point operations: view equivalence of `get`/`set`/`from_ternary` (`point.rs`'s
  `set_at_spec` / `prefix`), plus cross-checks in `tests/bridge_point.rs` of get/set/from_ternary
  against the main library;

Unverified (explicit gaps):

- IR pass equivalence: `trit-sat` certificate path (varisat produces CNF+DRAT, handed to an independent RUP/RAT checker that does not call a SAT solver for item-by-item recomputation; `trit_ir::oracle::equivalent` externally returns a re-checkable certificate) + `trit-bdd` as the second solver oracle, plus `3^n` full-enumeration check for ≤8 variables;
  all three are code-level evidence; `Ir::eval` / `from_expr` model-layer refinement has entered the engine proof matrix via `IrSemantics` + `IrEvalRefines`, and has Rust code-level anchors: `crates/trit-ir/kani/proofs.rs`'s Kani bounded proofs (`Ir::eval` node dispatch and `eval_op` constant-folding operator dispatch) plus `crates/trit-ir/tests/ir_code_anchor.rs`'s 559-case bounded-syntax exhaustive differential (covering `from_expr`, `eval`, `ConstantFold`, `Cse`, `Simplify`); full heap paths of `String::clone` / `Vec` / `HashMap` have not entered Kani unbounded proofs;
- `.tspec` frontend: parses `algebra` / `circuit` / `assert equiv`, substitutes actual parameters for formal parameters then reuses the same IR
  path and full-enumeration check; the same spec can also generate C snippets and Lean theorems, and both targets **at generation time** read back the body,
  rebuild the IR, and enumerate again (no file written if not equivalent). Example `crates/trit-ir/examples/maj3.tspec`,
  `examples/tspec_emit.rs --check` actually compiles and proves locally when `cc` / `lean` exist;
  the artifacts' own trust still depends on the C compiler and Lean kernel, outside this repo's certificate scope;
- IR certificate (`trit ir cert` / `trit ir check`): the certificate text only contains **recomputable inputs** — variable table, each
  node's operator and child indices, root, `3^n` truth string; `check` rebuilds the DAG, validates arena invariants and the variable table,
  then recomputes the truth table bitwise and compares. It judges "certificate does not match / was modified relative to this DAG", **not** whether the generator
  computed something else wrong at the time, nor does it cover the C compiler and Lean kernel; path `-` reads from stdin through the same
  checking code, differing only in entry (skipping intermediate files, not affecting the verdict); multiple paths run the same code per file,
  just changing "pass/fail" to one line per file plus a summary at the end, any failure makes overall exit 1 — batching relaxes no single verdict;
  paths can also be written in a manifest (`--manifest`, one per line, `#` comments, relative paths resolved against the manifest directory);
  the manifest only expands to the same path list, and the same checking code still decides; CI runs it every PR via
  `scripts/cert_manifest_gate.py`: generate → write manifest → check via manifest → tampering one must make the whole batch exit 1;
  besides the three IR entries, all seven prove-side classes are in the manifest: integer expansion, mod-n expansion, integer refutation (`--int` exits 2 but still writes the
  certificate), assignment counterexample (`kind=witness`), normal form (`kind=rational-normal-form`), rational equivalence and rational
  inequivalence (`kind=rational-equivalence`); six tamper classes (expansion coefficient, coefficient named in refutation, counterexample assignment point,
  normal-form coefficient, equivalence term table, equivalence counterexample value) each make the whole batch exit 1 and name only the modified file;
  Lean anchor (`lean/TritFormal/IrCert.lean`) independently parses and recomputes only from certificate text; `scripts/ir_align.py`
  compares its output word for word with the Rust checker — the two implementations share no parsing code, so the same parsing bug cannot make both wrong together;
  comparison targets include both 11 fixed corpus files in the repo and 9 freshly written at runtime by `trit ir cert` (three algebras,
  parentheses and precedence, constants, unary/binary), the latter stress **the text printed by the writer**, which the corpus itself cannot reach;
  each certificate compares four columns: path, algebra, truth string, node-table view (`var:a;and:0,1`) — the last column is reordered by Lean
  from the **parsed structure**; if the truth values match but the structure understanding differs (e.g. treating `xor` as `and`), it also fails red;
- `trit prove`'s integer/rational expansion certificate (`kind=expansion`) also has a Lean anchor
  (`lean/TritFormal/ProveCert.lean`): the Lean side carries its own polynomial engine and statement parser, reading only the variable table, both-side statements, and two expansion tables
  from certificate text, re-expanding and comparing item by item with the certificate record; with division, cross-multiply rationally,
  `a/b ≡ c/d` compares `a*d` with `c*b`, and statements whose denominator is identically zero are rejected directly. `scripts/prove_align.py`
  uses `trit prove --cert` to freshly write 16 certificates (binary, parentheses and precedence, ternary, coefficients constants, nine-term expansion,
  `1/x+1/y`、`(x^2-1)/(x-1)`、`(x+1)/(x-1)`, subtraction, chained division, sparse variable `z+1`, `y*z+1`),
  normalises certificate tables and compares word for word with Lean output. Counter-proof: change any coefficient in a certificate ⇒ Lean judges "inconsistent after cross-multiplication", rc=1;
- The integer certificate's **variable table and strength** are also checked from this version on: `field.vars` and `certificate.vars` are only
  what the certificate writer claims; exponent-vector slots are fixed to `x=0 / y=1 / z=2`, and the variable table registers actually occurring variables by name,
  no longer reordering slots by list position (otherwise sparse variable certificates like `z+1` would mistake z for x).
  The checker recomputes using the same method as `int/judge.rs` (variables that appear after cross-multiplication of both sides, sorted by name),
  requiring both records to match it word for word; `strength` must be `integer` (there is no modulus on Z to weaken to; writing
  `modn`/`none` is not more conservative, it is meaningless). The same anchor in `ProveCert.lean` also reconciles:
  both sides' `vars` must be equal, `strength` must be `integer`, and every variable in `field.vars` must really appear in one side's expansion
  (extra variables amount to mislabeling exponent slots), only `x/y/z` allowed, no duplicates. Counter-proof: change
  `certificate.vars` to `["x","y","z"]` ⇒ "certificate.vars inconsistent with recomputed variable table: certificate ["x","y","z"] / recomputed ["x","y"]", Lean "certificate.vars inconsistent with field.vars";
  rename to `["x","w"]` ⇒ Rust same as above, Lean "unknown variable y"; change `strength` to `modn` ⇒ both report
  "should be integer"; sparse `z+1` / `y*z+1` certificates now also pass and are included in `scripts/prove_align.py`;
- Integer refutation certificate (`verdict=refuted`, `trit prove --int` exits 2 on refutation but still writes the certificate) from this version on
  also carries `certificate` (two expansion tables) and `counterexample = {kind, term, lhs, rhs}`: `--check`
  first recomputes the two tables item by item, then finds the first term with a different coefficient in exponent-vector lexicographic order, requiring it to be the term named in the certificate
  and both coefficients consistent with the record (previously such records lacked `certificate`, and `--check` directly judged "not a certificate").
  `ProveCert.lean`'s `parseRefuted`/`verifyRefuted` independently recompute with the same polynomial engine,
  and `scripts/prove_align.py` now freshly writes 4 (`(x+1)^2` vs `x^2+1`, `(x-y)^2` vs `x^2+y^2`,
  `1/x` vs `1/(x+1)`, `(x+y)^2` vs `x^2+y^2`). Counter-proof: change certificate coefficient `2→3` ⇒
  "left side inconsistent after cross-multiplication"; change `counterexample.term` to `[2,0,0]` ⇒
  "counterexample term inconsistent: recomputed 1,0,0 / certificate 2,0,0"; change only `counterexample.lhs` ⇒
  "counterexample left coefficient inconsistent: recomputed 2 / certificate 3";
- Mod-n certificate (`kind=modn-expansion`) has another Lean anchor (`lean/TritFormal/ModNCert.lean`):
  reads only the modulus, `form=cross`, variable table, and `[[指数...], "系数"]` term table; coefficients are decoded as base64url 6-bit
  variable-length encoding, missing exponents padded with zero; statements are cross-multiplied first, then expanded over `Z/nZ` and compared with the certificate record;
  when `--mod-n` proves, the certificate has only the left table; downgraded certificates must match both tables. Currently writes 8
  (including 2 with division, 1 with subtraction). Counter-proof: change a certificate coefficient `2` to `3` ⇒ "mod 7 cross-multiplied
  left side inconsistent"; change only `certificate.modulus` ⇒ "inconsistent with field.modulus";
- The mod-n certificate's **variable table and ring name** are also checked from this version on: mod-expansion table exponent slots are likewise fixed to
  `x=0 / y=1 / z=2`, `field.vars` registers actually occurring variables by name, no longer reordering slots by list position;
  `field.ring` is also assembled from the same variable table. The checker recomputes using the same method as `judge` (variables appearing after cross-multiplication
  of both sides, deduplicated, sorted), requiring `field.vars` to match it word for word; `field.ring` either writes only the modulus,
  or includes the same variable table too — if included it must be right. Single-mod proof, single-mod refutation, multi-mod proof paths share
  this one check. Counter-proof: change `field.vars` to `["x","y","z"]` ⇒ "field.vars inconsistent with recomputed variable table:
  certificate ["x", "y", "z"] / recomputed ["x", "y"]"; change `field.ring` to `Z/5Z[x,w]` ⇒ report
  `field.ring` inconsistent; multi-mod certificate changing `field.ring` to `Z/5Z×Z/7Z[x,w]` is likewise rejected;
  `ModNCert.lean`'s anchor also follows: `field.ring` must match the spelling assembled from "modulus + variable table",
  variable table allows only `x/y/z`, no duplicates, every name must actually be used in some table at its fixed slot, and slots used in tables
  must not exceed the variable table. Counter-proof: add a `z` to `field.vars` ⇒ "variable z appears in no table";
  change `field.ring` to `Z/5Z[x,w]` ⇒ "certificate field.ring inconsistent with variable table:
  Z/5Z[x,w]／recomputed Z/5Z[x,y]", multi-mod `Z/5Z×Z/7Z[x,w]` likewise (gate: `scripts/prove_align.py`);
- Mod-n refutation certificate (`verdict=refuted`, `--mod-n` and the automatic pipeline's mod prefilter share one shape)
  from this version on also carries `certificate`: two mod-expansion tables + `counterexample = {kind, modulus, term, lhs, rhs}`.
  `--check` first recomputes the two tables item by item (same cross-multiplication policy as proof), then finds the first coefficient-different term in exponent-vector lexicographic order,
  requiring it to be the term named in the certificate and both coefficients consistent with the record, and `counterexample.modulus`
  must equal `certificate.modulus`. `ModNCert.lean`'s `parseRefutedCert`/`verifyRefuted`
  independently recompute with the same engine; `scripts/prove_align.py` now freshly writes 4 (`(x+1)^3` vs `x^3+1` @7,
  `(x-y)^2` vs `x^2+y^2` @5, `1/x` vs `1/(x+1)` @7, `(x+y)^2` vs `x^2+y^2` @11).
  Counter-proof: change one coefficient in the left table `3→4` ⇒ "left expansion table in certificate inconsistent with recomputed result" /
  "mod 7 left expansion table inconsistent"; change `counterexample.term` to `[2,0,…]` ⇒
  "counterexample term inconsistent: recomputed 1,0,0 / certificate 2,0,0"; change only `counterexample.lhs` ⇒
  "counterexample left coefficient inconsistent: recomputed 3 / certificate 4";
- Multi-mod certificate (`kind=modn-multi`, `moduli` column + `lhs` as table array ordered by modulus) goes through the same
  Lean anchor: `certificate.moduli` and `field.moduli` must agree, table count must equal modulus count,
  each modulus recomputed once and compared against one table; statements with division likewise cross-multiply first then compare per modulus (currently writes 4 multi-mod, including 1 with division). Counter-proof:
  change second table coefficient `3→4` ⇒ "mod 7 cross-multiplied left side inconsistent" (gate: `scripts/prove_align.py`);
- Strength annotation (`certificate.integer_bound` and top-level `strength`) is also checked from this version on: single-mod by modulus,
  multi-mod by product of moduli to judge "small enough"; if the certificate records a bound, it must equal the checker's recomputed bound and `strength`
  written as `integer`; recording `null` (or omitting it) only counts as "equal under claimed modulus" — downgraded certificates land this way,
  not failing red. Lean-side `checkClaim` cannot see the expression tree shape (it only has the expanded polynomial), so it can only verify
  "recorded ≥ actual sum of 1-norm, and recorded < space": exactly what "integer identity" needs,
  overclaiming is rejected, conservative direction passes. Counter-proof: single-mod bound `8→9` ⇒ Rust "integer_bound inconsistent with recomputed bound";
  `strength` from `integer` to `modn` ⇒ "strength inconsistent with integer_bound";
  multi-mod bound `16→99` ⇒ Rust "inconsistent", Lean "integer_bound=99 not less than 35" (gate: `scripts/prove_align.py`);
- `lean/TritFormal/IrSemantics.lean` compiles tree-shaped `Expr` into a linear node table: `compileFrom` uses **absolute indices**
  producing appended table and root index, `run` evaluates with the same `IrCert.Node` / `IrCert.evalOp`, `compileFrom_correct`
  proves the root value identically equals `evalExpr` (for any algebra, any assignment, any existing prefix), `compile_correct` is
  the special case starting from an empty table. This theorem presses "compilation does not change semantics", complementing
  `IrCert.lean`'s "two implementations compute the same". Counter-proof: change `bin`'s root index to `ra` ⇒ main theorem fails at the `nth?` pivot.
- `lean/TritFormal/IrFold.lean` folds constants before compilation: `fold alg` bottom-up folds nodes "whose children are all constants"
  into constants; binary operators take truth tables by the passed algebra (k3, l3, b3 differ and cannot share one); `evalExpr_fold`
  proves folding preserves semantics, `compile_fold_correct` proves compiling after folding still has the same value as the original expression. `enc` and `code` are inverses
  putting truth back into `const`'s `0/1/2` encoding. Counter-proof: swap `bin`'s two children ⇒ helper lemmas all pass,
  main theorem's `bin` branch fails.
- `lean/TritFormal/IrCse.lean` does common-subexpression elimination: `go` carries a linear memo "expression → root index",
  reusing the already-emitted node on hit, appending only on miss; the `Sound` invariant requires every registered entry's index lies in the table and its read value
  equals that expression's value, `memo_go` / `memo_subset_go` guarantee every compiled expression is registered and the memo only grows,
  `go_correct` inducts on expressions (`bin` branch uses `getD_run_mono` to carry the left subtree's value into the table after compiling the right subtree),
  `compileCse_correct` closes from an empty table; `exprSize` counts tree nodes, `compileFrom_length` proves node-by-node expansion
  emits exactly `exprSize`, `go_length_le` proves `go` emits at most one per tree node (hits do not grow),
  `compileCse_length_le` closes "CSE table is no longer than node-by-node expansion". Counter-proof: write `bin`'s memo key as
  `bin op b a` (children swapped) ⇒ `memo_go`'s `bin` branch fails; semantically `implies T F` and `implies F T`
  would be merged into one index; change `addNode` to append two nodes at once ⇒ `addNode_root`'s
  `getD_append_singleton` immediately mismatches, and the length bound no longer holds — "one miss emits exactly one node" is the premise.
- Counterexample certificate (`kind=witness`, `trit prove` exits 2 on refutation but still writes the certificate) goes through
  `lean/TritFormal/WitnessCert.lean`: reads only point `{x,y,z}`, both-side statements, and the recorded **two raw strings**,
  substitutes the point and recomputes over rationals (numerator and denominator evaluated separately and reduced to lowest terms, denominator always positive), requiring the printed form of the recomputed value
  equal to the record word for word and the two sides truly unequal; the two records `certificate` and
  `counterexample` must also agree. Points are still integer lattice points; recorded values can be fractions
  (`1/2`, `-1/2`), so statements containing `/` can also yield counterexamples. `scripts/prove_align.py` now freshly writes 6 counterexamples
  (`(x+1)^2` vs `x^2+1`, `(x+y)^2` vs `x^2+y^2`, `(2*x+1)^2` vs `4*x^2+1`,
  `(x+2)^3` vs `x^3+8`, `1/x` vs `1/(x+1)`, `1/(x-2)` vs `1/(x-1)`),
  comparison scale reaches 16 integer/rational + 4 integer refutations + 9 single-mod + 4 single-mod refutations + 4 multi-mod + 6 counterexamples + 8 normal forms +
  13 equivalence = 64. Counter-proof:
  change any left recorded value ⇒ "certificate and counterexample record inconsistent"; change a fractional counterexample's left recorded value `1→2` ⇒
  "left value inconsistent: recomputed 1 / certificate 2"; change the point to make both sides equal ⇒
  "certificate claims counterexample, but after substitution both sides equal …";
- Normal-form certificate (`kind=rational-normal-form`, written by `trit prove --normalize`) also has a Lean anchor:
  `ProveCert.lean`'s `parseNormalize`/`verifyNormalize` only read `statement.lhs/rhs`,
  the top-level and `certificate` variable tables (only `x/y/z`, no duplicates, ≤3) and two sparse term tables from certificate text, check top-level
  duplicate fields agree with certificate, denominators non-zero, and use the same polynomial engine to verify `lhs*den = num*lhs.den`,
  `rhs*den = num*rhs.den`, and both sides' cross-multiplied identity. Variable slots are fixed `x=0 / y=1 / z=2`, `vars` is only
  an occurring-variable allowlist, not reordered by list position. `scripts/prove_align.py` now freshly writes 8 normal-form certificates
  (single-variable reduction, multi-variable reduction, integer content, coprime preservation, high-degree expansion, sparse `z+1`, `(z^2-y^2)/(z-y)`),
  compared word for word with Lean output; counter-proof: change a numerator table coefficient, change right normal-form text to `x + 999`, move the sparse
  certificate's z slot to the y slot, the Lean anchor must reject (`prove_align.py` automatically runs three reverse injections in the same round,
  any passing makes the whole gate red). Minimality (GCD fully reduced) is not recomputed on the Lean side, but guaranteed by Rust `--check` recomputing normal-form text and term table from the original
  expression — anchor scopes are written clearly on both sides; equality verification is not passed off as a normal-minimality proof;
- Two-expression equivalence certificate (`kind=rational-equivalence`, written by `trit prove --normalize LHS RHS`) gains
  a Lean anchor `lean/TritFormal/EquivCert.lean` + `lean/scripts/equiv_vectors.lean`: reads only certificate text,
  checks top-level and `certificate` `left_*`/`right_*` duplicate fields, `equal` agrees with `verdict`, and for both sides
  verifies original expression = normal-form term table and normal-form text = the same rational expression; `equivalent` requires both normal-form term tables to agree term by term,
  `different` requires the two term tables differ and substitutes a non-negative integer counterexample point into both original expressions, checking denominators non-zero,
  recorded values word-for-word equal and the two sides unequal. `scripts/prove_align.py` now freshly writes 13 equivalence certificates (7 equivalent, 6 inequivalent,
  including sparse `z+1` vs `y+1`, reduction, further reducible, `x*(x-1)*(x-2)` counterexample at `x=3`); reverse injection of three tampering cases
  (change one side's term table, change counterexample recorded value, turn equivalent into inequivalent) is all rejected by Lean. The two-side equivalence protocol and `--check`
  compare duplicate fields and counterexamples separately in `crates/trit-cli/src/prove/normalize_equiv.rs`;
- SIMD path vs scalar path equivalence (see §7 layered policy);
- Concurrency, `unsafe`, memory model;
- Verus itself, the z3 model, the Rust compiler's trusted base.

Cross-multiplication criterion: when a statement contains division, both sides' denominator mod-expansion must be a **nonzero polynomial** (zeros lie outside the domain,
`a/b = c/d` compares rational-function identity over `F_p(x)`), and the modulus must be prime. Measured `1/(x+1)=1/(x+1)` mod 5
exit code 0 (non-constant denominator still passes); `1/2=1/2` mod 6 exit code 1, message "cross-multiplication is only equivalent mod a prime;
6 is not prime"; a certificate with identically zero denominator (the generator does not produce `1/(x-x)`, make one by editing a normal certificate's statement) gives check exit code 1,
message "left denominator is identically zero mod 5, the certificate is meaningless, checking refused";
`1/2*(x+y)^2 = 1/2*(x^2+2xy+y^2)` mod 5 exit code 0, message "check passed: Z/5Z mod expansion, full table 3 entries".

## 6. Roadmap

1. **M1 (this document)**: K3 scalar anchor + bridge + CI.
2. **M2 (landed)**: Ł3 / B3 / Belnap four-valued specs, algebra laws, and bridge.
3. **M3 (landed)**: `verus/src/k3_impl.rs` copies the main library `value.rs`'s K3 implementation body,
   compared verbatim by `scripts/check_k3_impl.py`, then verified with Verus's `ensures`;
   the `table ≡ spec` bridge is downgraded to a redundant check. Bit-plane/bulk paths and point operations
   are complete (188 verified, reproduced by `python3 scripts/verify.py --only verify`);
   padding masks are modelled and proved by `verus/src/bulk/padding.rs` (input `padded` ⇒ output `padded`);
   remaining: SIMD policy (see §7).
4. **M3.5 (landed)**: Lean's second anchor — `interop/lean/Trit/Bulk.lean` proves point operations
   and plane formulas; the bulk data bridge (`vectors/bulk.json` + runner profile) and
   `#print axioms` axiom audit are next round.
5. **M3.6 (landed)**: Lean's `TritFormal.Ir`: `eval_compile` (`Expr → IR` preserves semantics) first cut has
   landed — `lean/TritFormal/IrSemantics.lean` compiles tree-shaped `Expr` into a linear node table (`compileFrom`,
   root index takes absolute index), `compileFrom_correct` proves the root value identically equals `evalExpr`; structural lemmas
   `run_length` / `run_append` / `getD_append_singleton` / `getD_append_of_lt` / `nth?_getD_eq` /
   `getD_run_mono` / `compileFrom_bounds` in the same file. Second cut `IrFold.lean` proves constant folding preserves semantics
   (`evalExpr_fold`、`compile_fold_correct`); third cut `IrCse.lean` proves CSE preserves semantics (`compileCse_correct`,
   memo reuses emitted nodes) and "table no longer" (`compileCse_length_le`). Counter-proof: change `bin` root index to `ra`,
   swap `bin` children, reverse `bin` memo key, append two nodes at once — each makes the corresponding theorem fail. M3.6 three cuts complete.
6. **M4 (in progress)**: unified entry `trit-verify`. M4.1 landed schema v1 report
   and `scripts/verify_report_gate.py`: each item carries
   `required/status/reason/metrics`, non-`pass` `required` and any `fail` judge red, `skip`
   must be registered in `.github/verify-skip-allow.txt`; M4.2 wired Kani:
   `crates/trit-core/kani/proofs.rs` three harnesses (`not_involution` / `and_commutes` /
   `de_morgan`, three algebras, inputs covered by `u8 % 3`), `crates/trit-ops/kani/proofs.rs`
   seven float/mask guards, `crates/trit-ir/kani/proofs.rs` two IR eval/constant-fold anchors;
   `--engine kani` runs item by item and writes the report;
   M4.3 wired proptest: `crates/trit-core/tests/proptest_algebra.rs` three modules with six laws each,
   `--engine proptest` writes three records by module; Kani required registration was refused by `branch protect --apply`
   because 12 old PRs lack `kani.yml`, add after the queue clears. M4.4 completed Creusot
   evaluation, conclusion is not wired to run mandatorily ([CREUSOT.md](CREUSOT.md)).
7. **M5** (long term): a stronger verifier for three-valued/bit-plane domains (not started now).

## 7. SIMD: policy split

"SIMD path equals scalar path" is not one proposition but three layers with different provability:

| Layer | Location | Provability | Means |
|---|---|---|---|
| in-register bit parallelism (SWAR) | `trit-core/src/bulk.rs`, `bits.rs` `u64` planes | **Provable**, and proved | Verus whole-vector/bitwise equivalence + `tests/bridge_bits/bulk.rs` |
| lookup/mask integer kernels | `crates/trit-ops/src/simd.rs` `MASK_LUT`, `crates/trit-ops/src/pack.rs` `pack_row` / `Rail::from_planes` / `Rail::from_trits` / `Rail::to_trits` / `Rail::dot` / `Rail::dot_scalar` / `Trytes` codec, `crates/trit-core/src/f3.rs` `sum_mod3` / `dot_mod3` | **Provable** (integer semantics); the above constructs are formalised at the model layer | `pack_row` in `Spec/PackRowSpec.lean` / `PackRowRefines.lean` (`packRow_refines`); `MASK_LUT` in `Spec/MaskLutSpec.lean` / `MaskLutRefines.lean` (`maskLut_refines`); `Rail::from_planes` in `Spec/RailSpec.lean` / `RailRefines.lean` (`fromPlanes_refines`); `Rail::from_trits` / `to_trits` in `Spec/RailBitsSpec.lean` / `RailBitsRefines.lean` (`railBits_refines`); `Rail::dot` / `dot_scalar` in `Spec/RailDotSpec.lean` / `RailDotRefines.lean` (`railDot_refines`); `Trytes` in `Spec/TrytesSpec.lean` / `TrytesRefines.lean` (`trytes_refines`); `sum_mod3` / `dot_mod3` in `Spec/F3Mod3Spec.lean` / `F3Mod3Refines.lean` (`f3Mod3_refines`); the rest such as `mask2_matches_single_bitwise` are code-level coverage |
| float AVX2 kernels | `trit-ops/src/simd.rs` `row_dot_mask`, FMA / F16C paths | **Not provable with Verus/Lean**: no IEEE-754 model, FMA rounding not commutative | **Kani 0.68 partial coverage**: `crates/trit-ops/kani/proofs.rs` proves the full 256×8 `MASK_LUT` table, `hsum` reduction order, empty/zero mask, short-row `row_dot_f32` tail path (n<32) and NaN/Inf/extremes, `quantize_act_q8` input checks; non-empty-mask `row_dot_mask` and whole FMA/F16C functions cannot be proved because Kani 0.68 does not model `simd_fma`/`simd_cast` and CBMC reports `simd_sub` overflow-check errors. Real-machine bit-exact guards in `crates/trit-ops/src/simd/tests_precision.rs` (weighted mask-space exhaustive 3^8, two-row version same-space exhaustive, f32/f16 boundary lengths and NaN/Inf/subnormal/MAX, q4 block boundaries and special scales) and `crates/trit-ops/src/simd/tests_f16.rs` (f16 all 65,536 bit-pattern exhaustive conversion/vector path + fixed-seed random bit-pattern differential) |

**SIMD Kani status (Kani 0.69.0 / CBMC 6.11.0; after the 2026-12-27 upgrade to 0.69.0 the same set of 12 still all pass in CI; readings below are 0.68.0 / 2026-12-24 measurements)**

- Closable (`python3 scripts/verify.py --engine kani` runs item by item, 12 total: trit-core 3 +
  trit-ops 7 + trit-ir 2): `mask_lut_matches_bits` (symbolic `b: u8, k < 8` covers the full 256×8 table),
  `hsum_concrete_lane_order`, `row_dot_mask_empty_and_zero`,
  `row_dot_f32_tail_lengths` (0/1/7/15/16/17/31 bitwise equal to scalar),
  `row_dot_f32_special_tail` (NaN / ±Inf / MAX / MIN_POSITIVE / subnormal / Inf×0),
  `quantize_rejects_nonfinite_all_bits` (all non-finite `u32` bit patterns),
  `quantize_rejects_unaligned`.
- Not closable: Kani 0.68 directly reports unsupported for `_mm256_fmadd_ps` (`simd_fma`) and `_mm256_cvtph_ps`
  (`simd_cast`), so after `row_dot_f32` enters the 32-element FMA block,
  and whole functions `row_dot_f16` / `row_dot_q4` cannot be verified; `row_dot_mask`'s non-empty-mask
  lookup brings arbitrary bit patterns into `_mm256_sub_ps`, and CBMC's float overflow check reports
  `attempt to compute simd_sub which would overflow` (`--no-overflow-checks` only turns off ordinary
  checks, not this intrinsic check). These paths are backed by the real-machine bit-exact guards below, and cannot be written as
  theorems.
- Bit-exact guards (`tests_precision.rs`, all require `f32::to_bits()` equality or NaN/±Inf
  class assertions): `mask_exhaustive_byte_weighted_bitwise` uses `x[k] = 2^k` to exhaust all
  3^8 disjoint bytes and stuffs NaN/±Inf/MAX/subnormal into inactive 56 lanes;
  `mask2_exhaustive_byte_bitwise` exhausts 3^8 for two rows simultaneously; `mask_two_words_high_low_exact`
  covers multi-word rows `base = b * 64`; `f32_prefix_lengths_bitwise_exact` scans n=0..129;
  `f16_prefix_lengths_bitwise_exact` scans n=0..65; `q4_block_boundaries_bitwise_exact`
  covers 0..4 blocks, non-18-byte-multiple tails, and empty rows; plus f32/f16/q4 special-value classification guards.
  `tests_f16.rs` exhausts all 65,536 binary16 bit patterns: F16C single-value conversion matches scalar decoding bitwise
  (NaN judged the same), each bit pattern in turn enters a 16-lane vector covering `_mm256_cvtph_ps`/FMA/horizontal sum,
  and uses fixed-seed SplitMix64 for 512 random bit-pattern row dot-product differentials; `avx2()` runtime detection now includes F16C.
- The guards incidentally fixed a scalar-fallback sign-bit fork: `scalar::row_dot_f32` / `row_dot_f16` previously used
  `.sum()`, returning `-0.0` for empty rows, while AVX2 `hsum(+0)` returns `+0.0`; now explicitly accumulates from `+0.0`
  (scalar implementation split into `crates/trit-ops/src/simd/scalar.rs`, also freeing `simd.rs` module budget).

Conclusion: only the first layer can prove "SIMD = scalar" as a theorem; in the second layer `pack_row`, `MASK_LUT`,
`Rail::from_planes`, `Rail::from_trits` / `to_trits`, `Rail::dot` / `dot_scalar`, `Trytes` codec and `trit-core::f3`'s `sum_mod3` / `dot_mod3` already have model-layer refinements, while the rest of the lookup kernels and float kernels still await formalisation or
Kani/differential tests; the third layer (float kernels), even with inputs restricted to `±1` and full-mask exhaustion, is only **differential
evidence**, not a theorem. Current Kani only covers non-FMA/F16C boundaries and lookup order, the rest is carried by real-machine
bit-exact guards; `trit-simd`'s popcount dispatch
(AVX512/POPCNT/NEON/Scalar) is "same integer result, different speed",
which can be covered by `popcount`'s bit-level definition + inter-backend differential.