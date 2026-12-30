# Edit-set gate on a two-layer FFN

## Why switch from one layer to two

`editset_sts`'s student only has a single `query` layer (384→384); accuracy 55%–93% already makes the expressive-power ceiling obvious.
WSP1 already supports multiple layers (`Net::new` accepts multiple layers, `arch` outputs multiple dims), so **no format change needed** — just switch the student
to the real two-layer FFN from MiniLM:

| Tensor | Shape |
|---|---|
| `encoder.layer.0.intermediate.dense.weight` | 1536×384 |
| `encoder.layer.0.output.dense.weight` | 384×1536 |

384 → 1536 → 384, no attention. WSP1's `Layer` only has sign activation, no GELU / LayerNorm / residual.

## Training

`scripts/train_ffn.py`: protocol-level fine-tuning of two layers, forward uses STE ternarization:

```python
ste_sign(x @ ternarize(W1).T) @ ternarize(W2).T
# 目标：BCE(cos(y_a, y_b) × 4, label)
```

3 seeds (7,13,29), valid accuracy **0.8576 / 0.8739 / 0.8680** (base 0.7107 / 0.7240 / 0.7463).

## Readings (872 pairs, 3 seeds × 3 thresholds)

| threshold | Baseline right/wrong | edit_fixed mean (range, sd) | keep_broken mean (range, sd) | Correct after patch mean |
|---|---:|---|---|---|
| 0.3 | 755 / 117 | 0 | **41.0** (29–47, sd 8.49) | 714.0 (708–726) |
| 0.5 | 569 / 303 | **127.0** (117–133, sd 7.12) | 0 | 696.0 (686–702) |
| 0.8 | 534 / 338 | 4.33 (2–8, sd 2.62) | 0 | 538.33 (536–542) |

`delta` ternary-change mean **396,842** (layer 0 about 174k + layer 1 about 223k).

## Comparison with one layer: threshold shift

| threshold | Single-layer `query` (5 seeds) | Two-layer FFN (3 seeds) |
|---|---|---|
| 0.3 | fixed 51 / broke 0 | fixed 0 / broke 41 |
| 0.5 | fixed 0 / broke 31 | **fixed 127 / broke 0** |
| 0.8 | fixed 0.4 / broke 0.4 | fixed 4.3 / broke 0 |

How to read:

1. **Two layers push the "favorable interval" from 0.3 to 0.5**: at threshold 0.5 fixed 127, broke 0 (single layer fixed 0, broke 31);
2. But two layers at threshold 0.3 broke 41 (single layer 0) — **more expressive power ≠ better at all thresholds**; thresholds must be tuned with network capacity;
3. At threshold 0.8 two layers fixed 4.3 (single layer 0.4), slightly better at high thresholds too.

## Unproven

- WSP1's `Layer` only has sign activation, no GELU / LayerNorm / residual — this is the gap to a real FFN;
- Training is protocol-level (sentence embeddings → two-layer ternary forward), not HF end-to-end fine-tuning;
- 3 seeds, 872 pairs; `changed` about 397k trits, 39× the single-layer synthetic Δ;
- Only used `layer 0`'s two-layer FFN, didn't stack more layers;
- Threshold-to-network-capacity relation (threshold shift) only observed on two network scales.

## Interface

- `examples/editset_ffn.rs`: two-layer FFN gate, outputs the same `certificate` as `editset_sts`;
- `scripts/train_ffn.py`: protocol-level fine-tuning of two-layer FFN (STE ternarization).