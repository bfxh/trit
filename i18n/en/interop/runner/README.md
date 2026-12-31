# Interop conformance runner

Independent Cargo workspace. Existing profiles are independent implementations of `interop/spec/v0.md`; only the newly added bulk profile depends on the actual `trit-core`, to compare Lean's view with the main repo's readings.

## Run

```bash
cd interop/runner
cargo run --release
# 或指定向量目录
cargo run --release -- --vectors ../vectors
```

Reads `../vectors` by default; outputs each file's passed/total and grand total. Any failure prints the vector `id` and expected/actual, and exits with code `1`.

## Coverage

- `k3` / `k3_bitplane`
- `kgate`
- `pack5`
- `belnap4` / `belnap4_bitplane`
- `bulk` (bitplane): `view` calls `TriVec::get` element by element, out-of-bounds calls `try_get`; input conventions and reproduction commands in [refinement doc](../../docs/specs/TRIVEC-REFINEMENT.md).

## Boundaries

- Bulk three-way check: Rust result, golden from hand rules, and Lean records must agree. Comparing only two texts can't catch both sides being synchronized to a wrong value.
- This crate is an independent workspace, not part of the main Cargo workspace, and is run independently by the `conformance` workflow.