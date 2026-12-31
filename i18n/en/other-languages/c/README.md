# C reference implementation (header-only, core profile)

This directory is the C99 reference slice of `interop/spec/v0.md`: K3, `KGate`, pack5. Not the default implementation, not in the Cargo workspace, not depended on by any Rust crate.

## Scope

| Capability | API | Status |
|---|---|---|
| K3 NOT/AND/OR | `k3_not` / `k3_and` / `k3_or` | Implemented |
| KGate admission table | `k3_gate` | Implemented |
| K3 bitplanes | `k3_encode_bits` / `k3_decode_bits` | Implemented, `(1,1)` returns `invalid_bitplane` |
| 5 trits/byte | `trit_pack5` / `trit_unpack5` | Implemented, byte `>=243` returns `invalid_byte` |
| pack5 tail | `trit_pack5_tail` / `trit_unpack5_tail` | Implemented, missing positions filled with trit 0; `count>5` returns `short_input` |
| Illegal trit | `trit_pack5` / `trit_pack5_tail` | Returns `invalid_trit` |
| Belnap4 | — | Not implemented (opt-in profile, out of scope for this slice) |

- No allocation, no global state, no external dependencies; all functions are `static inline`, just include `trit.h`.
- Error classes match the spec: `invalid_bitplane` / `invalid_byte` / `short_input` / `invalid_trit`.
- No SAT/BDD/ATPG, container format or SIMD; no performance claims in this directory.

## Build and test

```sh
cd other-languages/c
make test          # K3 真值表、243 组 pack5、全部尾部、错误路径
make conformance   # 生成 build/c-vectors.jsonl（694 条 core 向量）
```

When `make` is absent on local Windows, directly:

```sh
gcc -std=c99 -O2 -Wall -Wextra -Werror -pedantic -o build/test_trit.exe test_trit.c
./build/test_trit.exe
gcc -std=c99 -O2 -Wall -Wextra -Werror -pedantic -o build/trit_conformance.exe conformance.c
./build/trit_conformance.exe > build/c-vectors.jsonl
```

## Conformance

```sh
cd interop/runner
cargo run --release -- --bridge ../../other-languages/c/build/c-vectors.jsonl --profiles k3,kgate,pack5
```

- Result: **694/694** (`k3` 21, `k3_bitplane` 7, `kgate` 9, `pack5` 657).
- `--profiles` must be declared explicitly; the bridge won't silently skip a missing profile, undeclared profiles don't participate in comparison.
- Coverage ledger in [`port.json`](port.json): `belnap4` / `belnap4_bitplane` / `bulk` are `out_of_scope`, not counted in the 694 above.

## Relation to Rust/Lean

- Semantics follow `interop/spec/v0.md`; the Rust runner is the reference implementation, Lean 4 is the formal semantics anchor.
- C is the minimal slice for **portable ABI / embedded / WASM entry points**; not a replacement for Rust, and makes no performance promises.
- On binary ISAs, pack5/K3 bitplanes belong to class B (binary simulation of ternary states); any performance claim must give a Rust/C baseline for the same algorithm.