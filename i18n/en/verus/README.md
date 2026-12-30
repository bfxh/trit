# trit-verified: verification anchor for the main library's ternary semantics

`trit-verified` uses [Verus](https://github.com/verus-lang/verus) to establish machine-checked specifications and proofs for `trit-core`'s ternary semantics
(K3 / Ł3 / B3) and `trit-belnap`'s four-valued semantics (B4: N/F/T/B). It is a **verification anchor**, not a runtime dependency:
the main library's `cargo build/test` does not build it; verification is driven separately by `scripts/verify.py`, and CI runs
`.github/workflows/verus.yml`.

## Verification chain

```text
K3:  trit-core::value::Ternary        ≡  k3_impl.rs  （scripts/check_k3_impl.py，函数体逐字）
     k3_impl.rs                      ≡  spec        （src/k3.rs，Verus ensures）
     trit-core::value::Ternary        ≡  table.rs    （tests/bridge.rs，3×3，冗余检查）
Ł3:  trit-core::algebra::Lukasiewicz  ≡  l3.rs       （tests/bridge_algebra.rs，3×3）
B3:  trit-core::algebra::Bochvar      ≡  b3.rs       （tests/bridge_algebra.rs，3×3）
B4:  trit-belnap::B4                  ≡  b4.rs       （tests/bridge_algebra.rs，4×4）
BITS: trit-core::bits::TriBit          ≡  bits.rs     （spec/exec + Verus 逐位证明 + 8×8×64 对拍）
BULK: trit-core::bulk::TriVec          ≡  bulk.rs     （spec/exec + Verus 整向量证明 + tests/bridge_bulk.rs）
POINT: trit-core::bulk::TriVec 单点     ≡  point.rs    （get/set/from_ternary 视图等价 + tests/bridge_point.rs）
每行：执行版 ≡ spec（src/*.rs 的 Verus ensures）
```

- `src/table.rs`: encoded truth tables for `NOT` / `AND` / `OR` / `EQ` / `XOR` (0=F, 1=U, 2=T),
  a single source shared by ordinary tests and Verus specifications.
- `src/k3.rs`: `spec fn knot/tand/tor/teq/tne/rank`, algebraic law proofs (double negation,
  commutativity, De Morgan, `teq` reflexivity, `rank` injectivity), `table_*_matches_spec`,
  and exec refinements (`knot_exec` etc. with `ensures`).
- `src/k3_impl.rs`: the K3 operator implementation body of the main library's `value.rs` (sync-gate checked, verbatim).
- `tests/bridge.rs`: cross-checks `trit-core`'s `!`/`&`/`|`/`^` and `index()`/`from_index()`.
- `src/l3.rs`: Ł3 specs (doubled scale `0/1/2` expressing `0/0.5/1` exactly), algebraic laws, exec.
- `src/b3.rs`: B3 poison absorption, De Morgan, `U ⇒ U = U`, exec.
- `src/b4.rs`: Belnap four-valued dual-rail `bool` representation, De Morgan/associativity/distributivity/absorption,
  `xor = ¬equiv`, knowledge-order consensus/gullibility/conjugation and exec.
- `tests/bridge_algebra.rs`: cross-checks `Algebra::{Lukasiewicz, Bochvar}` and `trit_belnap::B4`.
- `src/bits.rs`: per-bit `TriBit` spec/exec (`not` / `and` / `or`), consistent with the main library's bit-plane formulas;
- `src/bits/proofs.rs`: bit-level parameterized lemmas and bitwise equivalence proofs for `not` / `and` / `or`.
- `tests/bridge_bits.rs`: 8 groups of boundary planes × 64 bits × 3 algebras, bitwise cross-check of `TriBit` against scalar `Ternary`.
- `src/bulk.rs`: bit-sliced vector `TriVec` spec/exec (`not` / `and` / `or` with K3·Ł3 lattice order and B3 poison),
  plus the structural invariant `wf` (the two planes are mutually exclusive within `len` bits);
- `src/bulk/proofs.rs`: whole-vector equivalence proofs — the result view equals scalar `knot` / `tand` / `tor` /
  `poison_and` / `poison_or` bit by bit;
- `src/point.rs`: single-point `get_at` / `set_planes` spec/exec and the view specification
  `set_at_spec` (mask `mask_word` explicitly parameterized);
- `src/point/from_ternary.rs`: `from_ternary_planes` pointwise packing + `prefix` loop invariant;
- `src/point/wf_lemmas.rs`: `wf` preservation lemmas (`set_word_wf` / `wf_none`);
- `src/point/proofs.rs`: bit-level lemmas for single-point write (`mask_bit_at` / `bit_self` /
  `tri_of_word_ext` / ternary forms for hit and miss) and `set_view_equiv`;
- `tests/bridge_bulk.rs`: boundary lengths (0/1/63/64/65/130) × three algebras, cross-checking the main library's `tri_core::TriVec`
  against scalar `Ternary`, and covering padding masks and binary/unknown mixtures;
- `tests/bridge_point.rs`: get / try_get / try_set / from_ternary bitwise cross-check against scalars,
  including out-of-bounds errors, `unknowns()` normalization, and padding.

## Local run

```bash
# 1) 安装 Verus（固定版本 + 官方 SHA-256 校验）
python scripts/verify.py --install          # 下载 Linux/Windows release 到 ~/tools/verus

# 2) 验证
python scripts/verify.py                    # 同步门 + 检查工具链 + cargo-verus verify + cargo test
python scripts/verify.py --only sync        # 只跑实现体同步门（不需要 Verus）
python scripts/verify.py --json             # 机器可读报告
```

`scripts/verify.py` reads:

- `TRIT_VERUS_DIR`: Verus extraction directory (default `~/tools/verus-x86-linux`);
- `TRIT_Z3_DIR`: Z3 4.16.0 extraction directory (default `~/tools/z3-4.16.0-x64-glibc-2.39`);
- `TRIT_VERUS_TOOLCHAIN`: rustup toolchain (default `1.100.0-x86_64-unknown-linux-gnu`).

## Scope and limitations

Verified (finite-domain exhaustion + Verus, currently 188 verified in `cargo-verus verify`):

- K3: `!` involution, `&`/`|` commutativity and De Morgan, `teq` reflexivity/complementarity, `rank` injectivity;
- Ł3: lattice order `∧/∨`, strong-add/strong-conjunction commutativity, `U⊕U=T`, `U⊗U=F`, `U⇒U=T`, De Morgan, equivalence reflexivity;
- B3: poison absorption (any `U` → `U`), `∧/∨` commutativity, De Morgan, `U⇒U=U`;
- B4: dual-rail round-trip, negation involution, De Morgan, associativity/distributivity/absorption, `xor=¬equiv`,
  consensus/gullibility commutativity, conflation involution and knowledge-order De Morgan;
- Bit-plane `TriBit`: Verus bitwise equivalence for `not` / `and` / `or` (the 8×8×64 cross-check is kept as a regression);
- Bit-sliced vector `TriVec`: whole-vector equivalence for `not` / `and` / `or` (K3·Ł3 lattice order + B3 poison),
  i.e. `view(len, out_planes, unknowns) == Seq::new(len, |i| scalar_op(a[i], b[i]))`;
  these execs also mask the final-word padding and prove that when the input is `padded`, the two output planes remain `padded`;
- Bit-sliced vector single-point operations: `get_at` (reading one bit == `tri_at`), `set_planes` (view after writing one bit ==
  `set_at_spec`, including the branch "clearing the last `Unknown` normalizes to `None`"),
  `from_ternary_planes` (pointwise write == scalar sequence), and all three execs preserve the structural invariant
  `wf` (the two planes are mutually exclusive within `len` bits; `point/wf_lemmas.rs::set_word_wf` / `wf_none`), cross-checked against the main library by `tests/bridge_point.rs`
  (including out-of-bounds errors and `unknowns()` normalization).

**Unverified** (explicit gaps, not treated as complete):

- The function bodies in the main library's `crates/trit-core/src/bulk.rs` are not handed to Verus refine verbatim: Verus-side
  `bulk.rs` / `bulk/b3_ops.rs` use the same `last_mask` / `mask_of` to clear final-word padding as the main library,
  and prove the output is `padded` under the assumption that the input is `padded` (`bulk/padding.rs`); the main library implementation itself is still checked bitwise by
  `tests/bridge_point.rs` / `tests/bridge_bulk.rs`;
- Any concurrency or `unsafe` code;
- Verus itself's soundness, the z3 model, and the Rust compiler's trusted base.

## Why a separate workspace

`verus/` is a separate workspace (`publish = false`) and is not merged into the main library's `Cargo.toml`:

- The main library's stable/MSRV build does not introduce `vstd` and does not change the main `Cargo.lock`;
- Verification is driven by `scripts/verify.py` and a separate CI job, so it does not slow down `cargo test --workspace`;
- Downstream projects get the same guarantee by depending on the main library's `trit-core` (the same code);
  for local re-checking, reuse `scripts/verify.py`.