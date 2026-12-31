# Ternary interop

This directory is `trit`'s **cross-language interoperability spec and golden vectors**. The goal is not to define another semantics, but to let Rust, Go, assembly verification, and future C/C++/Lean 4/Java implementations fail each other with the same vector set.

Status: **v0.1.0 frozen**. Only backward-compatible additions allowed; breaking changes go through a new major or new profile.

## Directory

| Path | Contents |
|---|---|
| [`spec/v0.md`](spec/v0.md) | Spec body: semantics, encoding, errors, and version rules for K3, KGate, pack5, Belnap4 |
| [`schema/vector.schema.json`](schema/vector.schema.json) | JSON Schema for vector files (draft 2020-12) |
| [`runner/`](runner/) | Rust runner (independent implementation of the stable profile; bulk uses the real `TriVec`) |
| [`lean/`](lean/) | Lean 4 formalization: core theorems for K3/KGate/Belnap4/pack5 |
| [`vectors/k3.json`](vectors/k3.json) | K3 NOT/AND/OR semantic vectors (21) |
| [`vectors/k3_bitplane.json`](vectors/k3_bitplane.json) | K3 bit-plane encode/decode and `(1,1)` invalid (7) |
| [`vectors/kgate.json`](vectors/kgate.json) | `KGate` 3×3 admission table (9) |
| [`vectors/pack5.json`](vectors/pack5.json) | pack5 all combinations, trailing, unpack, errors (657) |
| [`vectors/belnap4.json`](vectors/belnap4.json) | Belnap4 NOT/AND/OR (36) |
| [`vectors/belnap4_bitplane.json`](vectors/belnap4_bitplane.json) | Belnap4 bit-plane encode/decode (8) |

The stable/original profile's **738** entries are unchanged; plus 30 [bulk data bridge](vectors/bulk.json) entries. IDs globally unique.

## Conformance rules

1. An implementation claiming a profile MUST pass all vectors of that profile; must not skip failing items.
2. Error vectors MUST return a structured error category (`invalid_bitplane` / `invalid_byte` / `short_input` / `invalid_trit`), must not panic, clamp, or return defaults.
3. `expected` is compared by JSON deep equality; array order must match.
4. Unknown `op` MUST be rejected, not ignored.
5. Vectors are the **normative source**: do not use the implementation under test to generate expected values for self-proof; new vectors must be recomputable from spec truth tables/formulas.
6. Hand-written exhaustive small sets (K3/KGate/Belnap4/pack5) are normative; future random long vectors can only be regression tests, not replace exhaustion.

## Current conformance status

- **Rust runner**: 738/738 (`interop/runner`, independent implementation of spec).
- **Language ports**: per-vector file coverage, per-entry `skipped`, and gap reasons for C / Go / asm / asm-arm64 / Lean 4 are authoritative in each `port.json`; summary table in
  [other-languages/README.md](../other-languages/README.md); `python3 scripts/other_languages_gate.py`
  checks coverage counts agree with `port.json`, golden vectors, and the generated table. This file no longer copies drift-prone numbers.
- **Execution evidence**: ARM64 NEON / AVX-512 CI readings in [other-languages/asm/README.md](../other-languages/asm/README.md).

## How each implementation connects

- **Rust**: `interop/runner` independently implements the original profile and calls the main repo's `TriVec` for bulk; `cd interop/runner && cargo run --release` (defaults to reading `../vectors`).
- **Go**: `other-languages/go/conformance_test.go` reads the same JSON set, does not copy expected values; coverage in `other-languages/go/port.json`.
- **C**: `other-languages/c` is a header-only core slice; `make test` + `--bridge ... --profiles k3,kgate,pack5`.
- **Assembly verification**: `other-languages/asm` uses `--conformance`; the 15 skipped error vectors are registered entry by entry in `other-languages/asm/port.json`.
- **Lean 4**: `interop/lean` is the formal semantics anchor; `cd interop/lean && lake build`; data bridge `lake exe tritLean > /tmp/lean-vectors.jsonl` + `cd interop/runner && cargo run --release -- --bridge /tmp/lean-vectors.jsonl`.
- **Future languages**: create a directory per [CONTRACT.md](../other-languages/CONTRACT.md), write `port.json`, wire CI; implement spec semantics and pack5 first, then run vectors; don't optimize first.

## Versions and new vectors

- `spec_version` currently `0.1.0`; every vector file must match the spec version.
- New vectors: patch/minor version; existing vector `id`, input, expected value MUST NOT change.
- Breaking changes: new major or new profile id; must not silently change semantics.
- New ideas (Belnap 5/9 values, sparse ternary, compressed streams, zero-copy FFI layout) MUST use a new `profile` id under `experimental/`, must not pollute stable core.

## Reference priority

1. **Lean 4** (formal semantics target; takes priority once landed)
2. **This spec + golden vectors**
3. **Rust reference implementation**

Before Lean 4 lands, when spec and Rust disagree, spec wins: fix Rust and add a regression vector; after Lean 4 lands, Lean 4's semantic definition is authoritative.

## Next steps

- Lean: `openai/math` external evaluation integrated (pinned commit + catalogue audit 208 `main_results`; Comparator dynamic not run).
- C: core profile integrated; C++ adapters etc. later when there is a clear consumer.
- A non-default `conformance` workflow is added (runner + Go + C + asm + Lean); later include in branch protection as needed.
- Cross-process container v0.2 (magic/version/profile/trit_count/payload_len/CRC32C); not claimed supported until vectors are complete.

## License

Same as repo: MIT or Apache-2.0.