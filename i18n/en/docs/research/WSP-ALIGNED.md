# Threshold-aligned single-layer / two-layer comparison

## Why align

Two networks are not comparable under a fixed threshold: single layer's favorable region is 0.3, two layers 0.5. Select the threshold by "highest baseline accuracy on valid",
then compare `edit_fixed` / `keep_broken` on test—putting both networks on the same ruler.

## Protocol

- 872 pairs split by index: first 30% valid (262 pairs), last 70% test (610 pairs);
- Threshold grid 0.01–0.95, pick the threshold with highest baseline accuracy on valid;
- Report `edit_fixed` / `keep_broken` on test at that threshold;
- Single layer = ternary `query` (384→384), two layers = ternary `intermediate.dense` + `output.dense`.

```bash
cargo run --release -p trit-wspace --example editset_aligned -- \
  --pairs sts-bench-full.json --safetensors model.safetensors \
  --tuned tuned.safetensors --arch ffn --valid-ratio 0.3
```

## Readings (seed 7)

| arch | best valid threshold | valid accuracy | test baseline | test after | edit_fixed | keep_broken |
|---|---|---:|---|---|---:|---:|
| single (query) | 0.35 | 95.8% | 510 / 100 | 532 / 78 | **22** | **0** |
| ffn (two layers) | 0.27 | 92.7% | 521 / 89 | 464 / 146 | 0 | **57** |

`changed`: single layer 32,838 trits, two layers 397,523 trits (about 12×).

## Conclusion: reversed after alignment

| Methodology | Single layer | Two layers |
|---|---|---|
| Fixed threshold 0.5 | fixed 0 / broken 31 | **fixed 127 / broken 0** |
| Threshold aligned (selected on valid) | **fixed 22 / broken 0** | fixed 0 / broken 57 |

**"Two layers is better" is threshold selection bias**: two layers' 127 fixes use the 0.5 threshold on test, while its own
valid-optimal threshold is 0.27; at 0.27 it instead breaks 57 keep samples.

This shows: comparing network scales must align thresholds first, otherwise the conclusion flips with the threshold.

## Multi-seed recheck (5 single-layer + 3 two-layer seeds)

The previous alignment only used seed 7. Run alignment once per seed with the existing tuned weights:

| arch | seeds | threshold | valid accuracy | test baseline | edit_fixed | keep_broken |
|---|---|---|---|---|---|---|
| single | 5 | 0.35 (all identical) | 95.8% | 510 / 100 | **20.6** (18–22, sd 1.50) | **0** (all 0) |
| ffn | 3 | 0.27 (all identical) | 92.7% | 521 / 89 | **0** (all 0) | **43.33** (29–57, sd 11.44) |

How to read:

1. Threshold is **identical** across seeds (0.35 / 0.27)—valid threshold selection doesn't fluctuate with seed;
2. All 5 single-layer seeds fix 18–22, break 0: stable positive;
3. All 3 two-layer seeds fix 0, break 29–57: same direction but larger magnitude variation (sd 11.44);
4. **"Single layer is better" is not a seed-7 accident**.

## Randomized split (sentence-level grouping, 5 repeats)

Previously split by pairs index; the same sentence could cross valid/test. Here group by sentence-vector hash (union-find),
randomly assign groups to valid/test, repeat 5 times (split-seed 1..5):

| arch | edit_fixed (5 runs) | keep_broken (5 runs) | threshold |
|---|---|---|---|
| single | 8 / 0 / 7 / 0 / 4 (mean **3.8**, sd 3.37) | 0 / 10 / 0 / 1 / 0 (mean **2.2**, sd 3.92) | 0.38–0.43 |
| ffn | 0 / 0 / 0 / 0 / 0 | 29 / 46 / 50 / 37 / 47 (mean **41.8**, sd 7.73) | 0.24–0.28 |

How to read:

1. Single layer's "fix 20.6, break 0" under random splits **drops to fix 3.8 (0–8), break 2.2 (0–10)**—
   index splitting indeed amplified single layer's gain (topic/distribution leakage);
2. Two layers' direction unchanged: fix 0, break 29–50; "two layers is harmful at valid-optimal threshold" is stable;
3. So "single layer is better" can only be weakened to "single layer is slightly better than two layers under random splits, but the edge is tiny and unstable".

## 5 seeds × 5 splits (25 runs)

Previous round only used seed 7 tuned weights. Here use 5 single-layer seeds × 5 random splits (split-seed 1..5):

| Item | Value |
|---|---|
| edit_fixed | mean **2.48** (0–12, sd 3.68) |
| keep_broken | mean **3.44** (0–15, sd 4.52) |
| threshold | 0.38–0.43 |
| valid accuracy | 0.884–0.929 |

Split by tuned seed:

| seed | edit_fixed | keep_broken |
|---|---|---|
| 7 | 3.8 (0–8) | 2.2 (0–10) |
| 13 | 6.0 (0–12) | 3.2 (0–12) |
| 29 | 0.2 (0–1) | 4.2 (0–10) |
| 43 | 0.2 (0–1) | 5.2 (0–15) |
| 61 | 2.2 (0–6) | 2.4 (0–9) |

How to read:

1. 25-run mean fix 2.48, break 3.44: **net value near zero (even negative)**;
2. Seed variation (0.2–6.0) is larger than split variation: single layer's "slightly better" is only obvious on seed 13;
3. The previous seed-7 3.8 / 2.2 is still optimistic; the true 25-run range is 0–12 / 0–15.

Conclusion: single-layer edit gain under random splits + multiple seeds **cannot be called positive**; only "near zero, fluctuating with seed".

## Unproven section

- Threshold grid 0.01, valid 262 pairs; selected thresholds have ±0.01-level noise;
- valid/test split by index (not random); topic correlation exists between sentence pairs;
- Rechecked with 5 single-layer + 3 two-layer seeds; two-layer `keep_broken` sd 11.44 is still large;
- Two layers' `changed` is 12× single layer's; edit magnitude itself differs;
- Training is still protocol-level (sentence vectors → ternary forward), not end-to-end HF fine-tuning.

## Interface

- `examples/editset_aligned.rs`: `--arch single|ffn`, `--valid-ratio`, automatic threshold selection,
  outputs `threshold` / `valid_accuracy` / `delta.test_*` and two `KeepReport`s.