# Lean 4 formalization (interop v0 semantics)

This directory writes the core semantics of `interop/spec/v0.md` as Lean 4 theorems, as a **formal semantics anchor** alongside Rust/Go/assembly.

- Lean: `4.37.1` (pinned by `lean-toolchain`)
- Dependencies: Lean core only; no Mathlib
- Build: `cd interop/lean && lake build`
- Data bridge: `lake exe tritLean > /tmp/lean-vectors.jsonl`, then compare golden vectors via `interop/runner -- --bridge ...`
- CI: `conformance` workflow's `lean 4 semantics` job (passed 2026-11-08; includes 738/738 Lean→Rust data bridge)

## Files

| File | Contents |
|---|---|
| `Trit/K3.lean` | K3 NOT/AND/OR, commutativity/associativity, bit-plane encode/decode, `KGate` table and `gate U T ≠ implies U T` |
| `Trit/Belnap4.lean` | Belnap4 NOT/AND/OR, bit-plane formulas, key values like `N∧B=F`, `N∨B=T` |
| `Trit/Pack5.lean` | 5-trit `pack`/`unpack` round trip, trailing padding, error semantics, `pack < 243` |
| `Trit/Bulk.lean` | `TriVec` (bit-sliced ternary vector): `view`/`fromTernary`/`get`/`set` view laws, `wf` preservation, bit-plane formula ≡ scalar (K3 lattice order and B3 poison) |
| `Main.lean` | `tritLean` executable: original 738 JSONL entries plus 30 bulk entries; `--bulk-query` is a separate random-test entry |
| `openai_math/` | External corpus evaluation: pinned commit, sparse fetch, catalogue audit, manual Comparator entry |
| `Trit.lean` | Aggregate imports |

## Proven

- `K3.not_not`, `K3.and_comm`, `K3.or_comm`, `K3.and_assoc`, `K3.or_assoc`
- `K3.ofBits_toBits` (valid encoding round trip), `K3.ofBits_invalid` (`(1,1)` invalid)
- `K3.andBits_correct` / `orBits_correct` / `notBits_correct` (bit-plane formula = semantic operation)
- `K3.gate_F` / `gate_U` / `gate_T` (three rows of the admission table)
- `K3.gate_not_implies` (`required=U, verified=T` still `U`)
- `B4.not_involutive`, `B4.and_comm`, `B4.or_comm`, `B4.and_N_B`, `B4.or_N_B`
- `B4.andBits_correct` / `orBits_correct` / `notBits_correct`
- `Pack5.unpack_pack` (all 243 5-trit combinations covered), `Pack5.pack_lt_243`
- `Pack5.unpackGroup_packGroup1..5` (round trip of trailing 1–4 and full 5)
- `Pack5.unpackGroup_invalidByte`, `Pack5.unpackGroup_shortInput` (error semantics)
- `Pack5.ofInt_neg_one`, `Pack5.ofInt_two` (out-of-type entries for `invalid_trit`)
- `Bulk` (`Trit/Bulk.lean`, existing semantics theorems, corresponding to main repo `TriVec`):
  `fromTernary_wf` / `fromTernary_view` (packing round trip),
  `set_view_self` / `set_view_other` / `set_wf` (read-after-write and frame, invariant preservation),
  `get?_set?_same` / `get?_set?_other` / `set?_out_of_range` (`try_get`/`try_set` semantics),
  `andv_view` / `orv_view` / `notv_view` / `notv_ones_eq_code` (bit-plane formula ≡ scalar),
  `andvB3_view` / `orvB3_view` (Bochvar poison)

> `Pack5`'s finite enumeration proofs have been switched from `native_decide` to kernel checking; `pack`/`unpack` and `pack < 243` use `decide`; `Except` equalities use `rfl` because the core library has no `DecidableEq` instance; no `sorry`.

## Lean→Rust data bridge

- Lean side: `lake exe tritLean` outputs 768 JSONL entries by golden vector `id` (`expected` or `error`).
- Rust side: `interop/runner -- --bridge <file>` compares entry by entry with `interop/vectors`; missing, extra, or mismatched values all fail.
- This is a **data-level** bridge: Rust invokes the Lean executable artifact and compares; not Lean runtime FFI, which is still undone.

## Not covered

- Cross-process container v0.2, Belnap 5/9 values, SAT/BDD/ATPG: out of scope here.
- Lean runtime FFI (Rust calling Lean-compiled artifacts directly): not done; currently a data-level conformance bridge.
- Lean has proven valid read-back for finite `BitVec 64` word lists; it has not verified main repo `Vec<u64>` allocation, tail masks, or all `usize` machine behavior. See [proven vs assumed comparison](../../docs/specs/TRIVEC-REFINEMENT.md).

## Relation to `openai/math`

The Lean side remains **Mathlib-free** to keep CI reproducible; `openai/math` is integrated as an **external evaluation corpus**, not a dependency of this directory, and is not mixed with the 4.34.1 + Mathlib Lake project.

- Entry: [`openai_math/`](openai_math/) (pinned commit `4eaee87`, Lean 4.34.1).
- Catalogue audit (A, measured): 176 sources, 208 `main_results`, 192 unique comparator configs; files/modules/theorem names/dependency pins all self-consistent; baseline in [`results/2026-11-08-4eaee87.json`](openai_math/results/2026-11-08-4eaee87.json).
- Comparator dynamic verification: scripts prepared (Linux + `landrun`/`lean4export`), **not run**, not claimed to pass.
- Upstream README's 300/719 (~42%) coverage is a B-grade figure and not interchangeable with the catalogue's 208 `main_results`.