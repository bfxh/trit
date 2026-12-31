# Lean 4 Proof Anchors: How a Small Repository Proves TriVec Directly

> Status: **model layer + data bridge both wired**. The zero-dependency `interop/lean` repository already proves
> `TriVec`'s single-point operations and bit-plane formulas; the code layer (real `u64` words and loops) is proved by
> `verus/` anchors, and both prove the same statement. The bulk data bridge has landed and passed 768/768 cross-checks (`docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json`).

## 1. One-sentence conclusion

`interop/lean` is **a small standalone Lake package** (pinned to Lean 4.37.1, zero Mathlib,
a `Trit` library + a `tritLean` executable, `Trit/Bulk.lean` around 330 lines). It does not need to move `trit-core` into Lean,
nor enumerate 2^n bit patterns, to prove for **all lengths, all indices** that:

```text
view (fromTernary xs) i        = xs[i]                      -- from_ternary 往返
view (set v i t) i             = t                          -- 写后读（同址）
view (set v i t) j             = view v j        (j ≠ i)     -- 写不影响他址
wf v                           ⇒ wf (set v i t)              -- 写维持结构不变式
view (andv a b) i              = K3.and (view a i) (view b i)
view (orv a b) i               = K3.or  (view a i) (view b i)
view (notv v) i                = K3.not (view v i)
view (andvB3 a b) i            = poisonAnd (view a i) (view b i)
view (orvB3 a b) i             = poisonOr  (view a i) (view b i)
```

This is the basis for "a small repository proves the project directly": **the three-valued semantic model is symbolic** — one
theorem of the form `∀ i, i < len → …` covers arbitrary length without samples; bit-plane formulas are equalities over
`Bool` that hold bit by bit. Only the part needing "real 64-bit words, loops, `Vec`/`Option` allocation" requires
code-level proof, and that is exactly the battlefield of the Verus anchors (Section 3).

## 2. Structure of the small repository

```text
interop/lean/               独立 Lake 包（lean-toolchain = 4.37.1）
├── lakefile.lean           lean_lib Trit + lean_exe tritLean
├── Trit/K3.lean            K3 语义、位平面 encode/decode、andBits/orBits/notBits
├── Trit/Belnap4.lean       Belnap 四值语义与位平面公式
├── Trit/Pack5.lean         5-trit pack/unpack 往返与错误语义
├── Trit/Bulk.lean          TriVec 模型：view/fromTernary/get/set + 平面公式
├── Trit/BulkEmit.lean      bulk 向量发射（含 --bulk-query 查询流）
├── Main.lean               tritLean：输出 738 条原语义 + 30 条 bulk = 768 条 JSONL
└── Trit.lean               汇总导入
```

The model in `Bulk.lean` has only three fields: `len : Nat`, `ones : Nat → Bool`,
`unk : Nat → Bool`. Bit index `i` is exactly the main library's `(ones[i / 64] >> (i % 64)) & 1`;
**64-bit word packing/masking is not modeled in Lean**; the Verus proof covers it (see the division of labor in §3).
`wf` is the property maintained by the main library's `from_ternary` / `try_set`: within the `len` bits the two planes are disjoint.

## 3. How the three anchors form one chain

```text
                      ┌──────────────────────────────┐
                      │  语义（K3 / Ł3 / B3 / B4）    │
                      └───────────┬──────────────────┘
              ┌───────────────────┴────────────────────┐
              │                                        │
   ┌──────────▼───────────┐                  ┌─────────▼──────────┐
   │ Lean（模型层，本文件）│                  │ Verus（代码层）     │
   │ Trit/Bulk.lean        │                  │ verus/src/bulk.rs  │
   │ 证：模型 ⊨ 规格       │                  │ 证：u64 代码 ⊨ 模型 │
   │ ∀ 长度、∀ 下标        │                  │ ∀ 字数、∀ 位         │
   └──────────┬───────────┘                  └─────────┬──────────┘
              │                                        │
              └───────────────┬────────────────────────┘
                              │
                   ┌──────────▼───────────┐
                   │ 数据桥（interop）     │
                   │ golden vectors 对拍   │
                   │ tritLean ↔ trit-core  │
                   └──────────────────────┘
```

| Layer | File | What it proves | Coverage |
|---|---|---|---|
| Lean model | `interop/lean/Trit/Bulk.lean` | laws of `view/fromTernary/get/set`, plane formulas ≡ scalar, `wf` preservation | 38 theorems, ∀ `len`/`i` |
| Verus code | `verus/src/bulk.rs` + `bulk/proofs.rs` | result view of real `u64` planes and `Vec` loops ≡ scalar | see verified count in `verus/README.md` |
| Data bridge | `interop/lean/Main.lean` + `interop/runner` | executable outputs on both sides agree entry by entry (original 738 + 30 bulk) | 768/768 |

The three layers do not replace each other: Lean does not model `u64` packing or `Vec` allocation, Verus does not model
Lean's inductive definitions; the data bridge turns "both sides say the same thing" into an executable check.

## 4. Theorems added in this round (`Trit/Bulk.lean`, 38 total)

### 4.1 Representation and basics

`not_both_isT_isU`, `ofBitsView_encode`, `ofBitsView_toBits`, `ofBitsView_eq`,
`toBits_ofBits`, `bits_of_wf`.

`bits_of_wf` is the bridge: under `wf`, the raw bit pair at bit `i` is exactly
`toBits (view v i)`, and every later proof that "bit formula ≡ scalar" reuses it.

### 4.2 Single-point operations (corresponding to `from_ternary` / `try_get` / `try_set`)

| Theorem | Content |
|---|---|
| `fromTernary_wf` | the output of `from_ternary` satisfies `wf` |
| `fromTernary_view` | `view (fromTernary xs) i = xs[i]` (`i < len`) |
| `set_len` / `set_bits_self` | `set` does not change length; bit `i` after writing is exactly `toBits t` |
| `set_view_self` | read-after-write at the same index = written value |
| `set_view_other` | read-after-write at another index = original value (frame) |
| `set_wf` | writing under `wf` does not break disjointness |
| `set_view_fromTernary(_other/_out)` | three view laws for writes after `from_ternary` (including out-of-range read back as `F`) |
| `get?_set?_same` / `get?_set?_other` | bounds-checked versions (corresponding to `try_get`/`try_set`) |
| `set?_out_of_range` | out-of-range write returns `none` without changing state |

### 4.3 Bit-plane formulas ≡ scalar

`andBits_valid` / `orBits_valid` / `notBits_valid` (formula outputs are always valid encodings),
`falseBit_eq_or` (`falseBit = !(ones || unknowns)`, same value as the main library's `!(o | x)`),
`andv_view` / `orv_view` / `notv_view` / `notv_unk_eq` / `notv_ones_eq_code`,
`andvB3_view` / `orvB3_view`, plus four `wf` preservation theorems.

The `K3.andBits` formula is literally the same shape as
`o_out = o1 & o2`, `f_out = (!o1 & !x1) | (!o2 & !x2)`, `x_out = !(o_out | f_out)` in `crates/trit-core/src/bulk.rs`;
`notBits`'s `falseBit` has the same value as the main library's `!(ones | unknowns)` under `wf`
(`falseBit_eq_or` + `notv_ones_eq_code`). B3's `x_out = x1 | x2`,
`ones = (o1 & o2) & !x_out` is likewise literally the same shape.

## 5. Running and re-verifying

```bash
cd interop/lean
lake build                                   # Trit 库 + tritLean；无 sorry、无 Mathlib
lake exe tritLean > /tmp/lean-vectors.jsonl  # 768 条 conformance JSONL
cd ../runner && cargo run --release -- --bridge /tmp/lean-vectors.jsonl
cd ../runner && cargo run --release -- --bulk-random ../lean/.lake/build/bin/tritLean
```

CI: the `lean 4 semantics` job in `.github/workflows/conformance.yml`
(`leanprover/lean-action` → `lake build` → `lake exe tritLean` → `--bridge`).

Re-verifying "no extra axioms":

```bash
cd interop/lean
cat > /tmp/Audit.lean <<'EOF'
import Trit
#print axioms TritFormal.andv_view
#print axioms TritFormal.fromTernary_view
#print axioms TritFormal.set_wf
EOF
lake env lean /tmp/Audit.lean
```

Measured output (2026-12-18, local Lean 4.37.1):

```text
'TritFormal.andv_view' depends on axioms: [propext, Classical.choice]
'TritFormal.fromTernary_view' depends on axioms: [propext, Classical.choice]
'TritFormal.set_wf' depends on axioms: [propext, Classical.choice]
```

Compared with the 4.35.0 measurement (only `[propext]`), all three additionally pull in `Classical.choice`; there is no `sorryAx` and no `Quot.sound`.

## 6. Unproved / out of scope for this repository

- **The bulk data bridge has landed**: `Main.lean` appends 30 `TriVec` vectors after the 738 original semantic vectors,
  and `interop/vectors/bulk.json`, the schema's `bulk` profile, and the runner's `run_bulk` are all wired;
  `runner --bridge` measured `768/768 pass, 0 fail, 768 lines`, and `--bulk-random` 10,000 random samples gave
  `DIFF=0` (evidence in `docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json`).
- **`u64` packing, padding masks, `usize` overflow**: the Lean model works over infinite bit planes and
  does not model 64-bit windows or zeroing outside `len`; those are covered by `verus/` and `tests/bridge_bulk.rs`.
- **`Vec` / `Option` allocation and aliasing**: the model is purely functional and does not model
  `unknowns.get_or_insert_with` or the "clear then set `None`" representation normalization;
  the Verus side proves the view is preserved under `wf` (which allows `Some(全零)`).
- **Trusted base**: the Lean kernel, compiler, and `lake` builds; these and Verus's SMT/z3
  trusted base are two independent sets of assumptions, which is exactly the value of dual anchors.

## 7. Roadmap

1. ~~**Bulk data bridge**~~ (done): `vectors/bulk.json` + schema + runner + `Main.lean`, included in `conformance.yml`, 768/768.
2. **Axiom audit**: CI adds a `#print axioms` step so `sorryAx` cannot enter main (gate: `scripts/lean_axioms.py`).
3. **Alignment table**: write the mapping "Lean theorem name ↔ Verus proof name ↔ main-library function" as a
   three-column table in `docs/engineering/VERIFICATION.md` (maintained by hand, CI checks the names exist).
4. **SIMD**: see the scope breakdown in `VERIFICATION.md` §7 — bit-level masks are provable, floating-point
   AVX2 kernels are outside Lean/Verus capability; Kani 0.68 only closed `MASK_LUT`, the `hsum` order,
   empty/zero masks, and the short-row `row_dot_f32` tail path (FMA/F16C instructions unmodeled); the rest is covered by
   bit-exact hardware guardrails in `trit-ops/src/simd/tests_precision.rs` and `tests_f16.rs` (f16 exhaustive over all 65,536 bit patterns +
   fixed-seed random bit-pattern differential tests).
5. **Touch guard**: `docs/engineering/PROOF-TOUCH-GUARD.md` records verification that proof surfaces were not touched, audit logs/
   alerts, and developer authorization exceptions (generic guard `scripts/proof_touch_guard.py`, Lean domain verified by `lean.yml`).
6. **Engine semantic safety package**: `docs/engineering/ENGINE-PROOF-MATRIX.md` summarizes pure specs, refinement,
   reverse mutation, and axiom audits for engine hot paths; `scripts/lean_engine_matrix.py --verify` uses a reverse ratchet to prevent coverage regressions. Currently 49 items covered, 0 pending, covering `trit-eval` truth tables/equivalence/`Assignment` metadata and ID codecs, `trit-ir::enumerate` and `Ir::{from_expr, eval, to_expr}`, `trit-core::bulk::TriVec` construction/single-point/query contracts, `trit-core::pack` 5-trit/byte wire format and canonical padding, `trit-core::f3` dual bit-plane GF(3) `sum_mod3` / `dot_mod3`, `trit-core::limits` explicit-stack `check_expr` depth/node budget and `checked_pow3` / `check_vars`, `trit-core::tristate` tri-state conversion / high-impedance identity / multi-driver conflict collection and bus first conflict, `trit-eval::eval` / `simplify` (including derived APIs), `trit-ops::pack` and `MASK_LUT`, `trit-ir::passes` folding/CSE/simplification/pipeline orchestration, plus `trit-ir`'s `cert` / `emit` / `spec` checkers, `trit-machines`'s vm/CA/graded/SNN models, plus `trit-ir::skeleton` node-table views, `trit-ops::shape` shape guards, `trit-ops::quant` error reports, `trit-ops::pool` top-level control flow, plus this batch's `trit-ops::trit` balanced ternary scalars, `trit-ops::quant::{check, scale}` validation/quantization, `trit-ops::simd::{act, scalar}` activation/scalar fallback, plus `trit-ops::bench` bit conversion/nibble/weight rotation, `trit-ops::interval` interval arithmetic and `trit-ops::gemv` threshold dispatch/split-table equivalence, plus `trit-sat::encoder` dual-rail encoding/truth tables/binary fast path/size model and `trit-sat::symbolic` decoding/constraint appending/assumption literals/dual minimization, plus this batch's `trit-ops::frame` ECC frame protocol (tag/wire format/hex/6-trit byte/heal control flow), plus `trit-ops::pool/**` submodules (saturation sharding, backoff, nested marking, wait graph, worker start/stop, `worker_loop` pending decrement, row sharding and global/lock/thread key/job/run_lock helpers), plus this batch's `trit-ops::gf3` / `golay` / `golay_syn` / `ecc_packed` block codes (GF(3) scalar/Hamming/ExtendedHamming, ternary Golay `[11,6,5]` systematic encoding and leader lookup table, dual bit-plane 5-way addition and PackedHamming SECDED branch). All 49 entries have `rust_anchors` (`test` or `kani`) bound to real Rust assertions: 2 Kani bounded proofs in `crates/trit-ir/kani/proofs.rs`, 559 bounded syntax exhaustive differential checks in `crates/trit-ir/tests/ir_code_anchor.rs`, the new `crates/*/tests/lean_model_anchor.rs`, `crates/trit-core/tests/core_pack_anchor.rs`, `crates/trit-core/tests/core_f3_mod3_anchor.rs`, `crates/trit-core/tests/core_limits_anchor.rs` and `crates/trit-core/tests/core_tristate_anchor.rs`, `crates/trit-ir/tests/skeleton_anchor.rs` and `crates/trit-ops/tests/lean_{shape,quant,pool,trit,quant_scale,simd_scalar,bench,interval,gemv}_anchor.rs`, `crates/trit-sat/tests/lean_{encoder,symbolic}_anchor.rs`, `crates/trit-ops/tests/lean_frame_anchor.rs` code-level anchors, plus built-in full-space/control unit tests in `trit-ops/src/{gf3,golay,ecc_packed}.rs`, plus existing checker regression tests such as `cert_demo` / `emit_demo` / `spec_demo` / prove variable tables. All 54 source_paths of the engine proof matrix are included in `.github/lean-scope.txt` and trigger the Lean job on change; `.github/lean-pending.txt` currently has 0 entries (no known unproved gaps), `trit-eval` / `trit-ops` / `trit-sat` are marked `proven` in `.github/lean-crates.txt`, and `trit-ir/src/oracle.rs` and `trit-sat/src/cert.rs` are included in `lean-scope.txt` (`DratCert.lean` proves UNSAT certificate checking rule semantics, `tests/lean_unsat_anchor.rs` cross-checks the Rust checker case by case).