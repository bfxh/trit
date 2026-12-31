# Packed ternary representation enters real paths: frame decoding directly consumes tryte/two planes + `TriVec` F₃ linear interface

Status: `[B]` local benchmark readings (2026-12-22); `[D]` boundaries at the end. Follows the remaining bottleneck of
[`TRIT-FRAME.md`](TRIT-FRAME.md): the previous round only changed frame checksum and hex,
and `decode_line` still went through `Trytes::to_trits()` to expand `Vec<Trit>` + per-block scalar decoding.
This round advances the packed representation into frame decoding and the `TriVec` public API, and measures real F₃ linear workloads with same input,
same output; implementations without positive gain are not kept.

## Question and methodology

- **Same input, same output**: frame line format, error-correction/rejection semantics, and exception reasons are all unchanged; all single-error positions
  self-heal, same-block double errors deterministically reject, single-block 3/4-error disguise silently gives 0, double-block residual bound, malformed-line rejection, etc. all
  original tests continue to pass. `TriVec::sum_mod3` / `dot_mod3` are compared with the scalar reference for every length and seed,
  including `Unknown = 2` planes and all-zero planes.
- **Environment**: Windows 11 Pro, Intel Core Ultra 7 270K Plus, rustc 1.100.1,
  `x86_64-pc-windows-gnu`, release default optimizations, no core pinning. Frame benchmark takes the median of 5 rounds per tier,
  then the median of three independent runs; `TriVec` benchmark uses the same methodology.
- **Boundary upfront**: still bit operations on a binary CPU, not native ternary hardware; the gain comes from
  "data starts in two bit planes / tryte packing, and decoding and linear forms consume it directly".

## Changes

1. **Frame decoding directly consumes the packed representation (`crates/trit-ops/src/frame/decode.rs`, new module)**
   - New `BlockReader`: each byte's tryte code looks up a 243-entry table to get two 5-bit planes; a 64-bit buffer across bytes
     directly slices out each ECC block's `(one, two)` bit planes; no longer calls
     `Trytes::to_trits()`, and no longer allocates `Vec<Trit>`.
   - The corrected message is written directly back to two `u64` bit planes (`put_planes`), then uses compile-time precomputed
     6-way m-sequence **word-phase weight planes** (`91` 64-bit word phases × 6 ways) for `popcount`
     linear checksum, and finally restores bytes from the bit planes at 6 trits/byte.
   - `frame.rs` drops from 397 lines to 360 (budget 397 → tightened to 360); frame format and error semantics
     unchanged.
2. **ECC two-plane decoding (`crates/trit-ops/src/ecc_packed.rs`, new module)**
   - `Golay11::decode_planes`: 11-bit `(one,two)` looks up 6+5 chunk syndrome tables, returning the verdict and
     the corrected 6-bit message planes; all `3^11 = 177,147` legal words in the full space are compared one by one against scalar
     `decode_into`.
   - `PackedHamming` (reused inside frames, constructed once): derives per-row two-plane masks from `HammingCode` columns,
     computes the syndrome with two `popcount`s per row; the extended-bit parity is also obtained from the two-plane popcount.
     H13/H41 frame paths directly consume two planes; 4000 random cases × r=3/4 (0–3 error injection) compared with scalar
     `ExtendedHamming`.
3. **`TriVec`'s F₃ linear interface (`crates/trit-core/src/f3.rs`, new module)**
   - `TriVec::sum_mod3(&self) -> Ternary`: `Σ x_i mod 3` (convention `False=0, True=1,
     Unknown=2`），`ones` / `unknowns` 两张 `u64` 平面直接 `popcount` reduces.
   - `TriVec::dot_mod3(&self, weights: &Self) -> Ternary`: bitwise F₃ dot product/weighted sum,
     per 64-bit word combining `(1,1)/(2,2)` and `(1,2)/(2,1)` into two `popcount`s respectively;
     weights are also packed as a `TriVec` two-plane. Unequal lengths panic directly with a clear message.
   - Only two public methods added; `bulk.rs` line count unchanged; the existing 21 pub methods' responsibility surface of `TriVec`
     unchanged; new `f3.rs::impl::TriVec` registers 2.
4. **New benchmark `crates/trit-ops/benches/packed_f3.rs` (registered in `Cargo.toml`)**
   - `mdd_mod3`: exact sum mod 3 of 65536 ternary symbols (corresponds to
     `trit-mdd/examples/mod3_parity.rs`'s residue/planes workload).
   - `f3_sketch`: 32-row F₃ linear sketch over 16384 trits, comparing `TriVec::dot_mod3`,
     elementwise `u8` scalar, and 2-bit/trit byte LUT (binary-CPU-style baseline); each item first asserts all three
     implementations produce exactly the same output.

## Result 1: frame decoding end-to-end (`decode_line`, ns/call, median of three after-change runs)

Before values are the median of three runs from `TRIT-FRAME.md` on `main` (same machine, same payload batch).

| Code | Payload B | dec before | dec after | Decode ratio | After throughput MB/s |
|---|---:|---:|---:|---:|---:|
| G11 | 64 | 1684 | 875 | 1.92× | 73.1 |
| G11 | 413 | 10088 | 4671 | 2.16× | 88.5 |
| G11 | 4096 | 154862 | 80654 | 1.92× | 50.8 |
| G11 | 65536 | 2456950 | 1492270 | 1.65× | 43.9 |
| H13 | 64 | 2733 | 782 | 3.49× | 81.9 |
| H13 | 413 | 16978 | 4217 | 4.03× | 98.1 |
| H13 | 4096 | 188163 | 63100 | 2.98× | 64.9 |
| H13 | 65536 | 3263470 | 1215000 | 2.69× | 53.9 |
| H41 | 64 | 3348 | 567 | 5.90× | 112.9 |
| H41 | 413 | 20339 | 2716 | 7.49× | 152.0 |
| H41 | 4096 | 213160 | 27815 | 7.66× | 147.3 |
| H41 | 65536 | 3731100 | 853890 | 4.37× | 76.7 |

How to read:

- Default `G11 413 B` decoding **10.1 → 4.67 µs (2.16×)**; `H41 413 B` 20.3 →
  2.72 µs (7.49×). `encode_line` is unchanged; its three-run median stays at the same level as before (within noise).
- Differences across codes fit the algorithm structure: Golay blocks are short (k=6, 414 blocks), and each block still looks up the 6+5 chunk
  table once; Hamming blocks are long (k=10/36, about 249 / 69 blocks), so the per-row `popcount` two-plane
  gain more easily amortizes the fixed costs of tryte unpacking and hex decoding. G11 64 KiB still has 1.65×,
  but absolute throughput is lower than small payloads; the boundary is not extrapolated to large frame lengths.
- This round is still a binary CPU implementation; the gain over before comes from "directly consuming the packed representation", and the
  generic hex decoding (changed in the previous round) is not counted again as this round's gain.

## Result 2: `TriVec` F₃ linear interface (median of three, ns/call or ns/full probe)

| Workload | Scale | `TriVec` interface | Byte scalar | 2-bit LUT baseline | Relative to scalar | Relative to LUT |
|---|---:|---:|---:|---:|---:|---:|
| `mdd_mod3` (sum mod 3) | n=65536 | 659 ns | 3050 ns | — | 4.63× | — |
| `f3_sketch` (32-row dot product) | n=16384 × 32 | 7961 ns | 41450 ns | 34896 ns | 5.21× | 4.38× |

How to read:

- As long as the vector **already stays** in `TriVec` two bit planes, both exact MDD mod-3 parity sums and F₃ linear sketches
  have stable positive gains; the linear sketch also has 4.38× over the 2-bit/trit byte LUT.
- If every round packs an existing 1 B/trit `&[Trit]` into `TriVec` on the fly, the 0.14–0.15× negative result from the previous round
  [`TRIT-CPU.md`](TRIT-CPU.md) still holds; this round did not repackage that path
  as a gain; the interface documentation also explicitly requires prepacked data.

## Real-workload scan results (written honestly)

- **Frame ECC (`golay.rs` / `gf3.rs` / `frame.rs`)**: suitable for the packed ternary representation; this round has integrated it
  and kept the positive gains (see table above).
- **MDD reduction (`trit-mdd/examples/mod3_parity.rs`)**: this example already had a hand-written two-plane
  `planes(x)` formula; this round promotes this F₃ linear interface to `TriVec::sum_mod3`, and the benchmark
  `mdd_mod3` directly measures its gain over elementwise scalar; the example file itself is unchanged, preserving readability.
- **Linear sketch**: the repository currently has no independent linear-sketch production module; `f3_sketch` uses the public
  `TriVec::dot_mod3` in a real call pattern (32 weight rows, row-by-row dot product) measured against binary-style baselines,
  without claiming a new unwired production consumer.
- The remaining `% 3` hotspots found by search are codec/encoding conversions or small-scale sampling logic, with no block of F₃
  weighted linear forms to replace; no second production path that should be forcibly rewritten was found; no negative-gain implementation
  kept merely to showcase ternary.

## How to reproduce

```bash
cargo test --locked -p trit-core --lib -- --test-threads=1
cargo test --locked -p trit-ops -- --test-threads=1
cargo bench --locked -p trit-ops --bench frame_codec
cargo bench --locked -p trit-ops --bench packed_f3
```

Each tier of `frame_codec` first asserts clean-frame round-trip; each item of `packed_f3` first asserts that the `TriVec` interface,
byte scalar, and 2-bit LUT outputs are exactly identical, panicking on any mismatch.

## Boundaries and unproven section

- `[B]` covers only this machine, this rustc version, this deterministic xorshift payload batch, and four frame lengths;
  no core pinning, no cross-CPU-architecture / repeated multi-day runs. The `TriVec` benchmark does not include on-the-fly
  packing from `&[Trit]` (that cost already has a negative result).
- Frame lengths >64 KiB and error-frame-dense workloads were not separately throughput-scanned; error-correction path throughput
  has extra branches beyond clean frames, but error-frame verdict order and reasons match before the change.
- There is no Lean refinement proof that the Rust bit-plane/table implementation equals mathematical ECC/linear forms; correctness evidence is
  full-space Golay comparison, Hamming random error comparison, full frame regression tests, and pre-benchmark assertions.
- New `frame/decode.rs` (370 lines), `ecc_packed.rs` (392 lines), `trit-core/f3.rs`
  (136 lines), and `packed_f3.rs` (193 lines) are registered in the module budget; `frame.rs` tightened from 397 to
  360; `frame/tests.rs` and `trit-ops/src/lib.rs` did not raise any cap. The responsibility ledger adds
  `f3.rs::impl::TriVec = 2` and 0-count entries for 5 new modules, without raising any old cap.