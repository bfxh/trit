# End-to-end optimization of the ECC frame path: precomputed m-sequence check weights and hex fast path

Status: `[B]` local benchmark readings (2026-12-21); `[D]` boundaries at the end. Follows the next step from
[`TRIT-CPU.md`](TRIT-CPU.md), bringing algebraic-kernel gains into the repository's real consumption path:
`crates/trit-ops/src/frame.rs`'s `encode_line` / `decode_line` (`trit-orch`'s
`TraceEventStore` optional `--ecc` line format `TRE1 <tag> <len> <hex>`).

## Question and methodology

- **Same input, same output**: the same batch of deterministic xorshift payloads; encoded lines are byte-identical to before the change;
  single-error self-healing, double-error rejection, malformed-line rejection, single-block disguise rejection, and double-block residual upper bound all reuse the original tests.
- **End-to-end timing**: new `crates/trit-ops/benches/frame_codec.rs`, covering three code tiers
  (`G11` Golay `[11,6,5]`, `H13` extended Hamming `[14,10,4]`, `H41` `[41,36,4]`)
  and four payload sizes 64 / 413 / 4096 / 65536 bytes; each tier is timed in batches of 5 rounds taking the median, with three independent
  runs then taking the median. Throughput is computed as payload bytes / single-call time.
- **Environment**: Windows 11 Pro 10.0.28000, Intel Core Ultra 7 270K Plus,
  rustc 1.100.1 (`x86_64-pc-windows-gnu`), release default optimizations, no core pinning.
- **Boundary upfront**: this round is still an implementation on a binary CPU; the optimization splits into two parts — precomputed-weight accumulation
  for the ternary m-sequence check, and a generic fast path for frame-line hex encoding/decoding. Together these
  form this round's end-to-end readings, and cannot all be credited to "ternary algorithms beating binary".

## Changes

1. **`crates/trit-ops/src/frame/checksum.rs` (new module)**: moves `frame.rs::checksum`
   out to stay within the 401-line budget cap, and replaces per-trit `(i+j) % 728` and per-item `% 3` with:
   - compile-time precomputed `CHECK_WEIGHTS: [[u8; 6]; 728]` (6 m-sequence weights per phase);
   - using the fact that `Trit`'s balanced values `{-1,0,1}` are congruent mod 3 to standard bits `{0,1,2}`, the inner loop directly accumulates
     signed trits with six unrolled accumulators;
   - every 728 trits (the m-sequence period), reduce once with `rem_euclid(3)`, both removing per-trit modulo
     and guaranteeing `i32` does not overflow at any length.
   Semantics equivalence tests are in `crates/trit-ops/src/frame/checksum/tests.rs`: exhaustive lengths 0..=8
   compared against the old reference implementation, plus cycle-boundary random inputs 727/728/729/1455/1456/1457/5000;
   `checksum_on_six_trits_is_a_bijection` exhausts all 729 inputs of a 6-trit window to verify no collisions.
2. **`crates/trit-ops/src/frame.rs`**: `hex_encode` changes from per-byte `format!` (one temporary allocation per byte)
   to nibble lookup; `hex_decode` uses a standard nibble fast path, falling back to the old `from_str_radix` path for non-standard input,
   preserving permissive input semantics such as `"+a"`. `hex_tests.rs`
   cross-checks all single bytes 0..=255, upper/lower case, and permissive inputs.
3. **`crates/trit-ops/benches/frame_codec.rs` (new benchmark, registered in `Cargo.toml`)**:
   each tier first asserts clean-frame round-trip before outputting encode/decode/total time and throughput. Error semantics
   are unchanged; all original `frame/tests.rs` correction and residual tests continue to pass.

## Result: end-to-end frame encode/decode (ns/call, median of three runs)

| Code | Payload B | Line B | enc before | enc after | enc ratio | dec before | dec after | dec ratio | total before | total after | total ratio | After throughput enc/dec MB/s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| G11 | 64 | 298 | 8134 | 2573 | 3.16× | 3023 | 1684 | 1.80× | 11219 | 4263 | 2.63× | 24.9 / 38.0 |
| G11 | 413 | 1835 | 50202 | 15413 | 3.26× | 17968 | 10088 | 1.78× | 68254 | 25438 | 2.68× | 26.8 / 40.9 |
| G11 | 4096 | 18042 | 589075 | 196719 | 2.99× | 240476 | 154862 | 1.55× | 829551 | 350450 | 2.37× | 20.8 / 26.4 |
| G11 | 65536 | 288379 | 9384390 | 2748780 | 3.41× | 4139520 | 2456950 | 1.68× | 13523910 | 5205730 | 2.60× | 23.8 / 26.7 |
| H13 | 64 | 232 | 6722 | 2190 | 3.07× | 4081 | 2733 | 1.49× | 10810 | 4923 | 2.20× | 29.2 / 23.4 |
| H13 | 413 | 1409 | 41221 | 12825 | 3.21× | 24727 | 16978 | 1.46× | 66274 | 29753 | 2.23× | 32.2 / 24.3 |
| H13 | 4096 | 13786 | 467990 | 144658 | 3.24× | 282909 | 188163 | 1.50× | 750899 | 332821 | 2.26× | 28.3 / 21.8 |
| H13 | 65536 | 220225 | 7655890 | 2259950 | 3.39× | 4892390 | 3263470 | 1.50× | 12548280 | 5523420 | 2.27× | 29.0 / 20.1 |
| H41 | 64 | 194 | 6883 | 2959 | 2.33× | 4719 | 3348 | 1.41× | 11602 | 6308 | 1.84× | 21.6 / 19.1 |
| H41 | 413 | 1145 | 42400 | 17440 | 2.43× | 28911 | 20339 | 1.42× | 71634 | 37728 | 1.90× | 23.7 / 20.3 |
| H41 | 4096 | 11216 | 467673 | 179474 | 2.61× | 326782 | 213160 | 1.53× | 799947 | 387214 | 2.07× | 22.8 / 19.2 |
| H41 | 65536 | 179153 | 7668740 | 2851670 | 2.69× | 5494720 | 3731100 | 1.47× | 13163460 | 6559640 | 2.01× | 23.0 / 17.6 |

How to read:

- Default `G11` 413 B payload: `encode_line` **50.2 → 15.4 µs (3.26×)**,
  `decode_line` **18.0 → 10.1 µs (1.78×)**, total **68.3 → 25.4 µs (2.68×)**;
  after-change throughput: encoding 26.8 MB/s, decoding 40.9 MB/s.
- 64 KiB tier `G11` total 13.50 → 5.21 ms (2.60×); `H41` total 13.16 → 6.56 ms (2.01×).
- **Component attribution (single-round development comparison, not median of three)**: after replacing only the checksum, `G11 413 B`
  encode 50.0 → 42.7 µs (≈1.18×), decode 18.2 → 11.1 µs (≈1.64×); adding the hex
  encode/decode fast path drops it to 15.4 / 10.1 µs. In other words, the ternary m-sequence check really does bring
  a positive end-to-end gain (more visible in decode), while most of encode's gain comes from generic hex serialization
  eliminating per-byte `format!` allocation — both are kept, but accounted separately.
- **Error rate**: this round does not change error correction/rejection logic; `frame/tests.rs` all pass, including single-error self-healing at all positions,
  deterministic rejection of same-block double errors, silent 0 for single-block 3/4-error disguise, double-block residual ≤2% bound, and malformed-line rejection.
  Checksum equivalence is pinned by `checksum_matches_scalar_reference_exhaustively_for_short_words`
  and `checksum_matches_scalar_reference_across_period_boundaries` exhaustive/boundary comparisons.

## How to reproduce

```bash
cargo test --locked -p trit-ops -- --test-threads=1
cargo bench --locked -p trit-ops --bench frame_codec
cargo bench --locked -p trit-ops --bench ecc
```

Each tier of the `frame_codec` benchmark first asserts `decode_line(encode_line(payload)) == Clean(payload)`;
readings for the three code tiers and four lengths are printed by the program directly. The original `ecc` benchmark still keeps the frame-layer 413 B single-round median as
another reproduction reading.

## Boundaries and unproven section

- `[B]` covers only this machine, this rustc version, this batch of xorshift payloads, and these four lengths; no core pinning,
  no cross-CPU-architecture / LLVM-version / repeated multi-day runs, and not extrapolated to all trace payloads or all
  payload distributions. The actual write distribution of `TraceEventStore` was not sampled separately.
- It does not make "ternary" beat the best binary algorithm on a CPU: the implementation is still binary CPU code; the new
  `CHECK_WEIGHTS` is a 728×6 static read-only table (about 4.3 KiB) replacing per-trit modulo
  on the hot path. The generic hex fast path is unrelated to ternary and is attributed separately.
- Only frame checksum and hex serialization were changed; `Trytes` packing, Golay/Hamming block codec
  kernels, and frame format were not changed, so the remaining decode cost this round still mainly comes from per-block decoding and tryte conversion. A later
  round changed `decode_line` to consume trytes/two planes directly; see
  [`TRIT-PACKED-F3.md`](TRIT-PACKED-F3.md); this boundary describes only this round.
- There is no Lean formal proof that the Rust implementation equals the mathematical m-sequence check; correctness evidence is exhaustive short windows,
  cycle-boundary random comparisons, and existing frame error-correction tests, not a refinement proof.
- Negative results do not remain on main: this round kept no purely negative-gain on-the-fly repacking implementation; `frame.rs` is
  397 lines (budget 401), and the new logic was split into `frame/checksum.rs`, without raising the module budget.