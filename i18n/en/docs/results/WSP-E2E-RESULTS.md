# End-to-end bias readings on a real model (all-MiniLM-L6-v2 layer 0)

Treating f32 weights as the exact reference, this answers two questions: how much ternary weights lose, and how much keeping f32 bias recovers.
The reproduction entry point is `crates/trit-wspace/examples/bias_e2e.rs`; for compressed-container readings see
[`WSP3-RESULTS.md`](WSP3-RESULTS.md).

## 1. Setup

Model: `model.safetensors` of `sentence-transformers/all-MiniLM-L6-v2`, with the three linear weights of layer 0:

| Block | Tensors | Shape |
|---|---|---|
| query | `encoder.layer.0.attention.self.query.{weight,bias}` | 384 × 384 |
| intermediate | `encoder.layer.0.intermediate.dense.{weight,bias}` | 1536 × 384 |
| output | `encoder.layer.0.output.dense.{weight,bias}` | 384 × 1536 |

Weights are ternarized with `trit-learn::ternarize` (absmean, per-row scale `s_r`). Three bias modes:

- `zero`: `y_r = s_r · Σ t·x`;
- `trit`: `y_r = s_r · (Σ t·x + sign(b_r))`;
- `f32`: `y_r = s_r · Σ t·x + b_r` (keeps the original bias magnitude).

Input: 256 random vectors from `uniform(-1, 1)`, seed 7; the f32 reference also accumulates in f64. Metric definitions:

- `mse` / `rmse`: mean squared error between candidate and reference (summed over all samples and all output elements);
- `rel_l2`: `√(Σ‖y−ŷ‖² / Σ‖ŷ‖²)`;
- `cosine`: global cosine `Σ y·ŷ / (√Σ‖y‖² · √Σ‖ŷ‖²)`.

Reproduce:

```bash
cargo run --release -p trit-wspace --example bias_e2e -- \
  --file "$HOME/.cache/huggingface/hub/models--sentence-transformers--all-MiniLM-L6-v2/snapshots/1110a243fdf4706b3f48f1d95db1a4f5529b4d41/model.safetensors" \
  --layer 0 --inputs 256 --seed 7
```

Without `--file` it runs a synthetic three-layer chain (64→128→64) for a quick check that the readings reproduce.

## 2. Per-layer readings

Each layer is independent, with its own random input and its own f32 layer output as reference.

| Layer | `bias_abs_mean` | zero `rel_l2` | zero `cos` | trit `rel_l2` | trit `cos` | f32 `rel_l2` | f32 `cos` |
|---|---:|---:|---:|---:|---:|---:|---:|
| query | 0.2618 | 0.5771 | 0.8451 | 0.5527 | 0.8657 | **0.4943** | **0.8908** |
| intermediate | 0.1077 | 0.5505 | 0.8632 | 0.5353 | 0.8750 | **0.5110** | **0.8846** |
| output | 0.0590 | 0.5799 | 0.8454 | 0.5777 | 0.8472 | **0.5755** | **0.8481** |

Per-layer conclusions:

- Ternary weights themselves are the main error source: even with f32 bias, `rel_l2` stays at 0.49–0.58 and cosine at 0.85–0.89.
- The gain from f32 bias correlates with that layer's bias magnitude: query (`bias_abs_mean` 0.262) lowers `rel_l2` from
  0.5771 to 0.4943 (−14.4%), intermediate (0.108) −7.2%, and output (0.059) only −0.8%.
- Ternary bias recovers only part of the f32-bias gain: query gets a 4.2 percentage-point `rel_l2` improvement (f32 gets
  14.4), intermediate 2.8 (f32 7.2), output 0.4 (f32 0.8).
  "F32 bias is worth keeping" holds in these readings, but is only obvious in layers with larger bias magnitude.

## 3. End-to-end cascade

On the same 256 384-dimensional inputs, all three layers are forwarded in each candidate mode and compared with the
full f32 three-layer chain.

| bias | `mse` | `rel_l2` | `cosine` |
|---|---:|---:|---:|
| zero | 8.4128 | 0.9458 | 0.3768 |
| trit | 8.3474 | 0.9421 | 0.3937 |
| f32 | **8.0034** | **0.9225** | **0.4419** |

End-to-end conclusions:

- The three-layer linear cascade accumulates the single-layer `rel_l2` of ~0.5 to ~0.92: a linear chain has no error correction, so errors amplify layer by layer.
- F32 bias is still best: `cosine` rises from 0.3768 (zero) to 0.4419 (+17.3% relative), and `rel_l2`
  drops from 0.9458 to 0.9225 (−2.5%). But the absolute readings show that **the ternary-weight error itself dominates**;
  keeping f32 bias cannot bring cascade error back into a usable range.

## 4. Single-layer replacement

Ternarize only layer i while keeping the other two layers in f32, and compare the final output of the whole chain.

| Replaced layer | zero `rel_l2` | zero `cos` | trit `rel_l2` | trit `cos` | f32 `rel_l2` | f32 `cos` |
|---|---:|---:|---:|---:|---:|---:|
| query | 0.6232 | 0.8235 | 0.5811 | 0.8629 | **0.4498** | **0.9091** |
| intermediate | 0.6672 | 0.7783 | 0.6522 | 0.7942 | **0.6220** | **0.8146** |
| output | **0.8348** | **0.5633** | 0.8354 | 0.5624 | 0.8370 | 0.5600 |

Single-layer replacement conclusions:

- Under the same chained input, ternarizing the output block causes the largest cosine drop (0.56), and the query block the smallest (0.82–0.91);
  but this ordering only holds for the "random input + no LayerNorm/GELU/residual" chain and cannot be directly extrapolated to a real
  transformer.
- The three bias modes for the output block differ within ±0.5%, treated as indistinguishable. The f32-bias gain is not guaranteed on chained inputs —
  consistent with §2, where the output block has the smallest bias magnitude and the per-layer gain is already near zero.

## 5. Verdict

1. **F32 bias is worth keeping**: in layers with large bias magnitude (query) it lowers per-layer relative L2 by 14.4%,
   and improves the three-layer cascade cosine by 17.3% relative.
2. **Ternary bias alone recovers only part of the gain**; zero bias is worst.
3. **The gain has a ceiling**: ternary-weight error dominates, and f32 bias does not change the order of magnitude of "cascade cosine ~0.44".
   To put ternary weights into a real model next, first address weight quantization error (larger scale granularity,
   block/column scales, or learned compensation), rather than thickening the bias representation.
4. The current implementation's `Layer::bias_f32` only affects f32 readings and export; the behavioral criterion is still ternary bias;
   these readings are consistent with the existing semantics.

## 6. Unproven column

- The default input is random `uniform(-1, 1)`; for a comparison with real activations see
  [WSP-E2E-REAL-ACT.md](../research/WSP-E2E-REAL-ACT.md): query is not underestimated, intermediate is overestimated by 10–13%,
  output is underestimated by 1.72×. Random readings only represent operator-level quantization error.
- Only the three linear weights of layer 0 are measured; there is no attention, LayerNorm, GELU, residuals, or the remaining 5 layers;
  non-linearities and normalization in a real transformer may change how error accumulates.
- Only absmean per-row ternarization is measured; block/column scales, GPTQ-style calibration, or mixed precision are not compared.
- No real task metric (retrieval, classification, MATH-500, etc.) was measured; `cosine 0.44` cannot be directly converted into
  a task score drop.
- The single-layer replacement ordering relies on a random-input chain and was not re-measured with real activations.