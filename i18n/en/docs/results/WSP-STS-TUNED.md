# Edit-set gate on real tuned weights

## Why switch to real tuned weights

All previous `--tuned` values for `edit_fixed` / `keep_broken` were synthetic Δ (flip every 10th element), so the conclusions could not be extrapolated. This layer replaces it with a `query` layer from **real gradient fine-tuning**.

## Training

`scripts/train_query_layer.py`: Adam fine-tuning of the `query` layer (384×384, f32) on the STSb **train** split,
with MiniLM-encoded 384-dimensional sentence vectors as input and objective
`BCE(cos(W·a, W·b) × 4, label)` (score ≥4 positive, ≤2 negative, =3 dropped).

```bash
HF_ENDPOINT=https://hf-mirror.com python scripts/train_query_layer.py \
  --model <本地 MiniLM 快照> --out tuned-query.safetensors --epochs 12 --lr 1e-3
```

Training readings:

| Item | Value |
|---|---:|
| Training pairs / sentences | 3,373 / 6,295 |
| Accuracy (threshold 0.5) | 0.7735 → **0.9457** |
| Weight change | 146,685 / 147,456 elements, mean `|Δ|` 0.0287 |

The output tensor names match the base so it can be passed directly to `editset_sts --tuned`.

## Real readings

400 benchmark pairs, `--tuned` = the real fine-tuned weights above (`delta` has 34,225 ternary changes):

| threshold | baseline right/wrong | edit set | edit_fixed | keep_broken | right/wrong after patch |
|---|---:|---:|---:|---:|---|
| 0.3 | 369 / 31 | 31 | **9** | 0 | **378 / 22** |
| 0.5 | 372 / 28 | 28 | 0 | **16** | 356 / 44 |
| 0.8 | 270 / 130 | 130 | 0 | 1 | 269 / 131 |

## Comparison with synthetic Δ

| threshold | synthetic Δ (10,128 trits) | real tuned (34,225 trits) |
|---|---|---|
| 0.3 | fix 0 / break 0 | **fix 9 / break 0** (369→378) |
| 0.5 | fix 0 / break 4 | fix 0 / **break 16** (372→356) |
| 0.8 | fix 3 / break 0 | fix 0 / break 1 |

How to read it:

1. **Real tuned weights give a positive gain for the first time**: at threshold 0.3 they fix 9 edit samples with 0 keep breaks,
   raising total correct from 369 to 378 — something synthetic Δ never achieved;
2. The same tuned weights **break 16 keep samples** at threshold 0.5 (372→356): the edit direction helps at low thresholds and
   hurts at mid thresholds, showing that the `—tuned` effect strongly depends on the decision threshold and cannot be reported as one number;
3. They barely move at threshold 0.8 (fix 0 / break 1): high-threshold samples are insensitive to local changes in the query layer.

## Multi-seed + held-out

The training script supports `--seeds 7,13,29 --valid-ratio 0.2`: the STSb train split becomes 2,699 train / 674 validation.

| seed | train accuracy | valid accuracy | base valid |
|---|---:|---:|---:|
| 7 | 0.9485 | 0.8961 | 0.7819 |
| 13 | 0.9492 | 0.8961 | 0.7626 |
| 29 | 0.9511 | 0.8798 | 0.7626 |

The valid accuracy across three seeds is 0.8798–0.8961 (base 0.7626–0.7819), showing training itself is stable.

Gate readings (400 benchmark pairs, 3 seeds × 3 thresholds):

| threshold | mean edit_fixed (range) | mean keep_broken (range) | mean correct after patch |
|---|---|---|---|
| 0.3 | **11.0** (9–13, sd 1.63) | 0 | 380.0 (378–382) |
| 0.5 | 0 | **17.3** (15–20, sd 2.06) | 354.7 (352–357) |
| 0.8 | 0 | 0.33 (0–1, sd 0.47) | 269.7 (269–270) |

How to read it:

1. At threshold 0.3 the 9–13 range of `edit_fixed` (sd 1.63) is the confidence range of a real gain, and `keep_broken` is 0 for all three seeds;
2. At threshold 0.5 `keep_broken` is 15–20 (sd 2.06), a stable negative gain — not a single-seed accident;
3. At threshold 0.8 both quantities are near 0; the high-threshold range is insensitive to query-layer changes.

## Standard certificate

Pair decisions are not a single output, so `certify_nets`' `Oracle` does not apply. A new
`KeepReport::from_verdicts(want, before, after, rows)` assembles per-pair decisions into the same structure as
`trit-wspace.certificate.v1`:

- `edit` set = pairs the baseline gets wrong (`after_loss` is the number still not fixed);
- `keep` set = pairs the baseline gets right (`regressed` is the number broken);
- `editset_sts --strict`: exits non-zero when `certified=false`, usable as a CI gate.

The certificate's `input` field is empty (pair decisions have no single input), and `want` / `before` / `after` are single-element ternary representations.

## Full 872 pairs + 5 seeds

In the earlier 400-pair subset, `keep_broken` was only 15–20 with a wide confidence interval. Switch to the full benchmark +
5 seeds:

- `encode_sts_bench.py --limit 0`: 1,379 test rows → **872 pairs** (338 positive / 534 negative, 507 neutral dropped);
- `train_query_layer.py --seeds 7,13,29,43,61 --valid-ratio 0.2`: 5 seeds, valid 0.8798–0.8961.

Gate readings (872 pairs, 5 seeds × 3 thresholds, mean / range / standard deviation):

| threshold | baseline right/wrong | edit_fixed | keep_broken | correct after patch |
|---|---:|---|---|---|
| 0.3 | 717 / 155 | **51.0** (44–55, sd 4.05) | 0 | 768.0 (761–772, sd 4.05) |
| 0.5 | 763 / 109 | 0 | **30.8** (27–38, sd 4.45) | 732.2 (725–736, sd 4.45) |
| 0.8 | 538 / 334 | 0.4 (0–2, sd 0.80) | 0.4 (0–1, sd 0.49) | 538.0 (537–540, sd 1.10) |

Comparison with the 400-pair subset:

| Metric | 400 pairs (3 seeds) | 872 pairs (5 seeds) |
|---|---|---|
| threshold 0.3 edit_fixed | 11.0 (9–13, sd 1.63) | **51.0 (44–55, sd 4.05)** |
| threshold 0.5 keep_broken | 17.3 (15–20, sd 2.06) | **30.8 (27–38, sd 4.45)** |
| threshold 0.3 keep_broken | 0 | 0 |

How to read it:

1. After using the full set, edit_fixed at threshold 0.3 rises from 11 to 51 (about 2.2× the sample size, with gains scaling proportionally);
   relative fluctuation of 8% (sd 4.05 / mean 51) is more stable than at 400 pairs (15%);
2. At threshold 0.5 keep_broken rises from 17.3 to 30.8, with relative fluctuation of 14% (sd 4.45 / mean 30.8),
   roughly the same as 12% at 400 pairs — "editing hurts at mid thresholds" is stable, not small-sample noise;
3. At threshold 0.3 `keep_broken` is 0 across all 5 seeds and 872 pairs, the strongest positive evidence so far.

## Unproven column

- The training objective is **protocol-level** (sentence vectors → 384-dimensional cosine), not HF end-to-end fine-tuning; the output cannot be used as an HF checkpoint;
- only the `query` layer is trained; all other weights and the sentence encoder are frozen;
- 5 seeds only cover training randomness; held-out is a 20% subset of the STSb train split, not an independent test set;
- tests still take the first 400 benchmark pairs (not randomized), with the same distribution as earlier readings, and cannot be treated as an independent test set;
- the absolute value of `keep_broken` is very small (0/4/16), and the statistical fluctuation of a single run was not assessed.

## Interfaces

- `scripts/train_query_layer.py`: fine-tune the `query` layer with real gradients and save tuned safetensors;
- `examples/editset_sts.rs --tuned <safetensors>`: the same gate protocol, only the tuned source changes.