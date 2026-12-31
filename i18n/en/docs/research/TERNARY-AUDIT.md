# Ternary focused audit: codec reversibility, bitwise consistency and lossy quantization (2026-11-23)

> Scope: an **independent review** of `trit-codec`'s 10 encoder classes, the only lossy `quantize`, and `trit-export`'s
> GGUF v3 container — not "the encoder decodes back consistently", but writing a separate minimal implementation and comparing bit by bit
> with library output. Who should read: people changing codec/container/quantization, people about to cite "codec reversible" "quantization error bounded".
>
> Problem it solves: the repo says in many places "most encoders are lossless", "GGUF round-trip bit-identical with trit-codec",
> "quantization error small"; these sentences previously had only scattered unit tests, no one reconciliation that runs in one go and turns red on failure.

## Boundaries

- **Audit reversibility and bit-level consistency**: round-trip, independent oracle, most basic invariants of error correction/detection, invalid input rejection.
- **Audit lossy quantization error bounds**: `quantize` cannot be audited by round-trip; audit "per-element error upper bound" and
  "reconstruction error readings at the same bit budget", and explicitly classify as `[B]`, not passed off as `[A]`.
- **Audit golden corpus consumers**: `--corpus` reads CSV produced by `ternary_corpus`, rechecked with the independent recomputation in the evaluation tool;
  proving the corpus can be consumed does not equal a third-party language implementation having run.
- **No performance audit**: no throughput, no compression-ratio verdict; discussing speed needs a separate same-machine binary baseline.
- **No training-effect audit**: quantized model accuracy, convergence, downstream task benefit out of scope.
- **No hardware/device audit**: this repo does no native ternary device simulation, this evaluation also contains no "native dividend" claim.
- **Does not replace**: unit tests, `tests/stress.rs`, `trit-fuzz` each cover their own surface; this evaluation only does the cross-reconciliation they left undone.

## 1. Caliber: what counts as "independent review"

Three criteria, missing one is not a review:

1. **Round-trip**: `encode → decode` restores bit by bit (including empty input and length boundaries).
2. **Independent oracle**: write another minimal implementation inside the evaluation tool, **bit-wise compare** with library output —
   bit-level packing (`byte = Σ trit[i]·3^i`), balanced ternary text parsing, mod 3 delta restoration, sparse COO reconstruction,
   ternary truth-table recomputation. This guards against "encoder and decoder share the same bug, round-trip still self-consistent".
3. **Invariants and rejection**: Hamming single-symbol error must be corrected and its position reported; CRC-3 single-symbol error must be detected;
   illegal bytes / out-of-range indices / bad block length / zero run-length must error explicitly, no guessing.

The independent oracle and library share the **wire-format contract** (`trit-core`'s pack module docs), not implementation code.

Quantization has a separate caliber: **error bound** is a library invariant (provable), **reconstruction MSE** is an empirical reading (only valid for this corpus).

## 2. Corpus and seeds

- 9 shapes: all False / all True / all Unknown / 0-1 alternating / 0-X alternating / 1-X alternating / sparse (3% defined) /
  segmented (one segment per 5) / uniform random.
- 25 length tiers: 0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 24, 25, 26, 49, 50, 51, 127, 128, 129,
  255, 256, 257, 1024 (covering 5 trits/byte byte boundaries).
- Total 225 samples / 22,239 trits; seed `0x9e3779b97f4a7c15`, mixed with shape number and length, **same seed bit-wise reproducible**.
- GGUF side: all-shape matrices 1..6 rows × 1..20 cols, all-Unknown / all-True / all-False pathological tensors,
  33×129 large tensor, and scale bit-pattern-sensitive values (`-0.0`, smallest normal, smallest subnormal, NaN).
- Quantization side: 6 distributions (uniform / near-normal / sparse 3% / outliers / all positive / all zero) × 4 lengths
  (32, 257, 1024, 4096) × 4 beta (0.3, 0.5, 0.7, 0.9), total 96 datasets / 129,816 elements;
  derived from the same seed, **same seed same readings**.
- Golden corpus: `ternary_corpus` outputs `truth.csv` (171 rows, 3 algebras × 57 combinations) and
  `balanced.csv` (85 rows, boundaries + carry-dense + 64 random i64).

## 3. Readings

`codec_verify` passed: `cargo run -q -p trit-codec --features verify-tools --bin codec_verify -- --json`,
**17 checks / 58,323 cases / 0 failures** (corpus 225 samples / 22,239 trits, seed `0x9e3779b97f4a7c15`).

| check | cases | failed |
|---|---:|---:|
| pack.roundtrip | 675 | 0 |
| pack.independent_oracle | 5,427 | 0 |
| pack.rejects_illegal | 18 | 0 |
| balanced.roundtrip | 189 | 0 |
| balanced.independent_oracle | 226 | 0 |
| hamming.single_symbol_error | 90 | 0 |
| interleave.roundtrip | 138 | 0 |
| rle.roundtrip | 451 | 0 |
| rle.metrics_consistent | 450 | 0 |
| delta.roundtrip | 225 | 0 |
| delta.independent_oracle | 450 | 0 |
| gray.bijection | 9,844 | 0 |
| gray.adjacent_distance_one | 9,832 | 0 |
| sparse.roundtrip | 903 | 0 |
| sparse.independent_oracle | 225 | 0 |
| checksum.detects_single_symbol | 28,073 | 0 |
| plan.roundtrip | 1,107 | 0 |

`gguf_verify` passed: `cargo run -q -p trit-export --bin gguf_verify -- --json`,
**4 checks / 237 cases / 0 failures** (seed `0x2545f4914f6cdd1d`).

| check | cases | failed |
|---|---:|---:|
| gguf.roundtrip_all_shapes | 124 | 0 |
| gguf.metadata_and_determinism | 3 | 0 |
| gguf.rejects_bad_input | 6 | 0 |
| gguf.pack_bit_parity | 104 | 0 |

### 3.1 Lossy quantization (new)

| check | cases | failed |
|---|---:|---:|
| quantize.error_bound | 96 | 0 |
| quantize.idempotent | 96 | 0 |
| quantize.nan_policy | 1 | 0 |
| quantize.metrics_deterministic | 1 | 0 |

Error bound (per element, beta ∈ (0,1)): `|w − dequant(q(w))| ≤ scale·max(beta, 1−beta)`;
elements judged `Unknown` additionally satisfy `|w| ≤ beta·scale`. Measured `max(|err|/scale) = 0.899964`,
did not cross the theoretical upper bound at beta=0.9. Requantization idempotent: `quantize(dequantize(quantize(w)))` trit sequence unchanged, 96/96.

Reconstruction readings (96 datasets weighted by element count, 129,816 elements):

| Reading | Value |
|---|---:|
| Ternary MSE (dual-rail 2 bit/trit) | 0.922640 |
| 1-bit sign baseline MSE (1 bit/value) | 1,651.408428 |
| 2-bit four-level baseline MSE (2 bit/value) | 183.252992 |
| ternary / 2-bit baseline MSE ratio | 0.005035 |
| Normalized RMSE (RMSE/scale, averaged per dataset) | 0.212914 |
| Unknown fraction | 0.843702 |
| Ternary MSE / bit (dual-rail 2 bit) | 0.461320 |
| Ternary MSE / bit (packed 1.6 bit) | 0.576650 |
| 2-bit baseline MSE / bit (2 bit) | 91.626496 |

**Do not read this ratio set as "ternary quantization is generally more accurate"**: the corpus has outlier and sparse distributions, 2-bit uniform four-level
gets ruined by outlier scale, while ternary has an independent 0 level, naturally suited to "most near 0 + few large values".
This is a **data-dependent** reading, may reverse on another distribution, and 3 levels itself is still a design choice under `[B]`, not `[A]`.

### 3.2 Golden corpus fed back (new)

```bash
cargo run -q -p trit-codec --example ternary_corpus -- target/ternary-corpus
cargo run -q -p trit-codec --features verify-tools --bin codec_verify -- --corpus target/ternary-corpus
```

- `external.truth_corpus`: 171 truth-table rows rechecked row by row with the independent recomputation in the evaluation tool (3 algebras × 57 combinations);
- `external.truth_complete`: key set deduplicated + total 171, missing rows, duplicate rows both red;
- `external.balanced_corpus`: 85 rows pass all three: independent text parsing, library decoding, library re-encoding;
- With `--corpus` total **24 checks / 58,945 cases / 0 failures**; without 21 checks / 58,517 cases.

### 3.3 WSP model-level GGUF re-verification (new)

`gguf_verify` only audits `trit-export`'s synthetic tensors (export layer); the old model-level 67/103 account is re-verified by
`trit-wspace gguf-audit` (same all-MiniLM-L6-v2, 103 2D tensors):

```bash
trit-wspace gguf-audit <wsp1-dir> --out target/gguf-audit.json
```

| Reading | Value |
|---|---:|
| Tensors (imported / after round-trip) | 103 / 103 |
| Byte-identical `.wsp` | 67 / 103 |
| Semantic core consistent (trits / ternary bias / scale bit pattern) | 103 / 103 |
| `biasf` lost | 36 / 103 |
| manifest `vector` flag preserved | 0 / 63 |
| manifest `bias` flag preserved | 0 / 37 |
| GGUF bytes / effective tensor bytes | 4,772,288 / 4,762,066 |

`ok=true` only covers the semantic core; byte-identical 67/103 and 36 `biasf` losses are expected losses, the audit lists them in
`biasf_mismatches` instead of turning red. manifest `vector` / `bias` flags not written back is an import-side
metadata gap; cannot take "export layer 4 items all green" as model layer all green.

## 4. Classification and binary baseline (classify first per TERNARY-BOUNDARIES rules)

- **Round-trip / error correction / detection / boundary rejection / corpus integrity**: `[D]` radix-independent complexity — binary pays it too,
  these readings cannot be counted as "ternary dividend". GGUF model-level 67/103 byte-identical and `biasf` loss also `[D]`:
  this is a container expressiveness/host f32 attachment tradeoff, independent of radix; semantic core 103/103 is the behavioral caliber.
- **5 trits/byte's 1.6 bit/trit**: `[B]` encoding tax on a binary host, not a defect of ternary itself.
  Binary baseline: 1 bit/value; ternary 1.6 bit/trit, vs the information upper bound `log2(3) ≈ 1.58496 bit/trit`,
  attainment about **99.06%**. What is saved is **storage and bandwidth**, not instruction count.
- **`quantize`'s 3-level reconstruction**: `[B]`. Dual-rail ternary's actual budget is 2 bit/trit, same-budget binary
  four-level baseline readings listed side by side above; packed 1.6 bit/trit per-bit conversion also in the table. Quantization error itself
  is the design goal (lossy compression), not [A]; this time also no evidence "ternary weights train better than binary/four-valued".
- **No `[A]` claim**: no "native ternary device" evidence this time, nor B-class overhead passed off as A-class dividend.
- **No new `[C]`**: evaluation only reads existing APIs, introduces no second state representation.

## 5. Recompute

```bash
cargo run -q -p trit-codec --features verify-tools --bin codec_verify -- --json          # 全量（21 项 / 58,517 例）
cargo run -q -p trit-codec --features verify-tools --bin codec_verify -- --quick        # 快速档
cargo run -q -p trit-codec --features verify-tools --bin codec_verify -- --json --corpus target/ternary-corpus
cargo run -q -p trit-export --bin gguf_verify -- --json
```

Exit codes: 0 all green, 2 any failure (first counterexample in report), 64 argument/corpus error.

## Unproven column

- **Performance**: no throughput/latency measured, intentionally no numbers — without same-machine binary baseline it is not a conclusion.
- **Quantization corpus is synthetic**: 6 distributions × 4 lengths × 4 beta, not real model weights; real-weight
  distribution shift, per-layer scale, post-training accuracy benefit all unmeasured. beta only tested 4 points, no continuous sweep.
- **2-symbol errors**: Hamming `[4,2,3]` guarantees correcting only 1 symbol; double errors may be miscorrected instead of reported,
  this is determined by code distance; not tested and not claimed detectable.
- **CRC-3 multi-symbol/burst errors**: only single-symbol errors exhausted; detection rates for two-symbol and burst errors untested.
- **Long samples**: `checksum.detects_single_symbol` samples 16 positions for samples >300 long,
  not full exhaustion; larger scale (>1024 trit) has no dedicated corpus.
- **Cross-language diff only reaches "has consumer"**: `--corpus` rechecks CSV semantics and format, but third-party language
  implementations not yet actually wired for diff; still an external action, cannot count as comparison reading.
- **Container limits**: synthetic tensors audited only up to 33×129 (4,257 trit); model-level audited all-MiniLM-L6-v2's 103
  tensors (largest 30522×384), but larger models, 32-byte alignment boundaries and huge tensors still uncovered.