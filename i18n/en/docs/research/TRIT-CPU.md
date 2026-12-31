# Ternary Golay syndrome and streaming mod-3 checksum: CPU feasibility evidence

Status: `[B]` local benchmark readings (2026-12-21); `[D]` boundaries at the end. Follows
the `[A]` query-complexity separation of [`TRIT-LINEAR.md`](TRIT-LINEAR.md): this round does not look at abstract probe counts,
but at whether there is any exploitable time difference on an ordinary binary CPU with **the same input and same output**.

## Question and methodology

[`TRIT-LINEAR.md`](TRIT-LINEAR.md) proves that `L_a(x)=Σ aᵢxᵢ (mod 3)` takes 1 measurement with native F₃,
and with only binary bit queries requires at least `k+1` adaptive / `2k` fixed queries to determine a row supporting `k`.
It did not answer whether this can be realized on a CPU — CPUs are still binary, and every implementation ultimately compiles to bit operations, lookup tables, and `popcount`.

This round picks two real workloads from the repository; every path produces the same value for the same batch of inputs:

1. **Golay `[11,6,5]` syndrome**: `11 trit → 5 trit` state index (base-3 `0..243`), corresponding to
   `crates/trit-ops/src/golay.rs`'s `Golay11::syndrome`, which is also the entry point of `decode_into`.
2. **Streaming weighted mod-3 check**: `n = 2²⁰ = 1,048,576` trits, even positions weight `1`, odd positions weight `2`,
   corresponding to checksum/streaming-check scenarios.

The binary baseline has two layers: first, pack the input at 2 bit/trit and decode with a byte LUT or scalar (same task, same output);
second, bit-plane `popcount` (same task, same output). Two negative controls are also kept: packing bit-planes on the fly from `&[Trit]`
(no allocation / repacking via `TriVec`).

## Implementation and production changes

- Add `crates/trit-ops/benches/f3_linear.rs`, registered in `crates/trit-ops/Cargo.toml` as
  `[[bench]] name = "f3_linear" harness = false`. The program first asserts correctness, then times:
  - Golay: exhaust all `3¹¹ = 177,147` legal trit words; the old scalar reference, the repository's
    `Golay11::syndrome`, the independent bit-plane implementation, and the chunked lookup reference all agree one by one.
  - Streaming: `want=2`; scalar, prepacked bit-plane, single-pass packed bit-plane, packed via `TriVec`, 2-bit scalar,
    and 2-bit byte LUT all agree one by one.
- `crates/trit-ops/src/golay_syn.rs` moves the 6+5 chunk tables out of `golay.rs` (module budget cap 382 lines):
  the first 6-trit table has 729 entries and the last 5-trit table has 243 entries; each entry is the `(one, two)` two-plane form of a 5-way F₃ syndrome;
  `add_planes` performs 5-way mod-3 addition bitwise; the 1024-entry `pack` table converts to a base-3 index.
  `Golay11::new()` builds the tables once at construction; `Golay11::syndrome` only does two chunk lookups + two-plane addition + packing.
  The old scalar implementation `syndrome_of` remains only for building the 243-entry error table at construction.
- Production code uses chunked lookup tables; the bit-plane `popcount` is kept in the benchmark as an independent control, not as a replacement for `Golay11`.

## Result: Golay `[11,6,5]` syndrome

Environment: Windows 11 Pro 10.0.28000, Intel Core Ultra 7 270K Plus, rustc 1.100.1
(`x86_64-pc-windows-gnu`), release default optimizations; no core pinning. `iters=100_000, rounds=25`,
median per batch; the table reports the median of three independent runs (each varies ≤0.1 ns).

| Implementation | ns/call | Relative to old scalar |
|---|---:|---:|
| Old scalar weighted linear form (frozen reference, corresponding to `Golay11::syndrome` before the change) | 41.15 | 1.00× |
| Repository's current `Golay11::syndrome` (6+5 chunk lookup + 5-way F₃ plane addition) | **5.63** | **7.31×** |
| Independent bit-plane implementation (`&[Trit]` → `(pos, neg)` two planes + runtime-mask `popcount`) | 8.82 | 4.66× |
| Bit-plane kernel (prepacked `u16` two planes, fixed-mask `popcount`) | 4.25 | 9.68× |
| Independent chunked lookup reference (same algorithm, tables built at runtime) | 5.45 | 7.55× |

How to read:

- The repository's query path is about **7.3×** faster than before the change on the same input and output; this is a positive, currently reproducible reading.
- The bit-plane kernel's `9.7×` requires the caller to **already hold** `u16` two planes; packing 11 `Trit` values
  into two planes on the fly costs about 4 ns, dropping to the independent bit-plane's `4.7×`, still faster than the old scalar.
- Chunked lookup is slightly faster on the query side than on-the-fly bit-plane packing because the 6+5 tables compress 11 trit classifications
  into two index constructions; the cost is about 4 KB of tables per `Golay11` construction, and construction happens only once (`frame.rs` uses
  `OnceLock` to cache `FrameCodec`).

## Result: streaming weighted mod-3 check

`n = 2²⁰`, `rounds=101`, median of full-segment timings; input is prepared outside the loop, allocation not counted.

| Implementation | ns/round | Relative to scalar |
|---|---:|---:|
| Scalar `&[Trit]` (1 B/trit) | 102,500 | 1.00× |
| Bit-plane + `popcount` (prepacked, 2 bit/trit) | **23,000** | **4.46×** |
| Bit-plane single-pass packing from `&[Trit]` (no allocation) | 753,100 | 0.14× |
| Bit-plane repacking via `TriVec` | 664,000 | 0.15× |
| 2-bit packed scalar decoding (2 bit/trit) | 58,700 | 1.75× |
| 2-bit packed + byte LUT (4 trits per byte, 2 bit/trit) | **33,700** | **3.04×** |

How to read:

- As long as data **stays** in the 2 bit/trit packed representation, bit-plane `popcount` is 4.5× and the 2-bit byte LUT is 3.0× —
  genuine CPU gains for the same task and output.
- If the input is an existing 1 B/trit `&[Trit]` and must be repacked every round, both packing paths are only **0.14–0.15×**:
  the per-trit packing loop costs more than the mod-3 computation itself. This is a clear negative result; one cannot use "prepacked 4.5×" to
  claim that any `&[Trit]` stream is faster.
- End-to-end optimization of `frame.rs::checksum` and `encode_line` / `decode_line` is covered separately in
  [`TRIT-FRAME.md`](TRIT-FRAME.md); this round only measures the standalone streaming check kernel and `Golay11::syndrome`.
  Measurements of frame decoding directly consuming trytes/two planes and the `TriVec` F₃ linear interface are in
  [`TRIT-PACKED-F3.md`](TRIT-PACKED-F3.md); NTVM-1, which moves ternary from "emulated on binary CPUs" to
  a native ternary instruction set, is in [`TRIT-NATIVE-MACHINE.md`](TRIT-NATIVE-MACHINE.md).

## How to reproduce

```bash
cargo test --locked -p trit-ops -- --test-threads=1
cargo bench --locked -p trit-ops --bench f3_linear
```

Each benchmark run first asserts over the full space/all paths, and panics immediately on any inconsistency; the reported `ns/次`, `ns/轮`, and relative
multipliers are computed by the program itself. For the production-change regression gate see also
`full_space_up_to_two_errors_truth_table` in `crates/trit-ops/src/golay.rs` (exhausts `729×243=177,147` inputs).

## Boundaries and unproven section

- `[B]` covers only this machine, this rustc version, and these two workloads; no other CPU architectures, core pinning,
  P/E cores, power modes, or repeated multi-day runs, and not extrapolated to general F₃ linear forms or all streaming tasks.
- It is not proved that "ternary" beats the best binary algorithm on a CPU: all paths are binary CPU implementations, compared against
  the pre-change scalar implementation, the 2-bit packed baseline, and the bit-plane implementation; `TRIT-LINEAR`'s `[A]` separation is still in the query model,
  and a model-level victory requires native F₃ measurement/accumulation channels.
- There is no Lean proof that the Rust bit-operation/table-lookup implementation equals the mathematical syndrome; correctness evidence is the test exhausting all legal words of `3¹¹`
  plus benchmark assertions, not a formal refinement proof.
- `Golay11` construction memory increases from 0 to about 4 KB; cache/memory impact with many concurrent instances was not tested; the current repository caches only
  one `FrameCodec`.
- The streaming negative result only says "repacking on the fly from 1 B/trit is not worthwhile"; it does not deny the benefit of "storing at 2 bit/trit
  from the start"; the boundary between these two paths is the most important conclusion to retain from this round.