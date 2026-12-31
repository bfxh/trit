# Real-activation calibration: MiniLM layer 0's three linear segments

Replace `bias_e2e`'s input from `uniform(-1, 1)` with the **real input activations** of MiniLM layer 0's three linear layers,
answering a more specific question: do random inputs underestimate or overestimate quantization error.

## 1. Protocol

- Model: `sentence-transformers/all-MiniLM-L6-v2`, layer 0's three segments:
  `attention.self.query` (384×384), `intermediate.dense` (1536×384),
  `output.dense` (384×1536).
- Text: first 512 sentences of `mteb/stsbenchmark-sts` test (alternating sentence1/sentence2).
- Activations: tokenizer + model forward, hook the three linear layers' inputs; shuffle valid token vectors and take
  **256** (seed 7). Exported as `WSPACT1` (8-byte magic + u32 rows + u32 cols + f32le).
- Random control: same weights, same count, `uniform(-1, 1)`, seed 7.
- Reference: f32 weights + f64 accumulation; candidates: absmean row-wise ternarization + `zero`/`trit`/`f32` three bias modes.

Export script (alignment baseline only, not delivered):

```bash
TRIT_DATA=<数据根> HF_HUB_OFFLINE=1 \
  python crates/trit-wspace/examples/export_bias_activations.py \
  "$TRIT_DATA/miniLM-e2e-activations" 256
```

Reproduce:

```bash
cargo run --release -p trit-wspace --example bias_e2e -- \
  --file "$HF_HOME/hub/models--sentence-transformers--all-MiniLM-L6-v2/snapshots/1110a243fdf4706b3f48f1d95db1a4f5529b4d41/model.safetensors" \
  --layer 0 --inputs 256 \
  --activations-dir "$TRIT_DATA/miniLM-e2e-activations"
```

## 2. Readings

`rel_l2` / `cosine`; `ratio` = real activations / random input.

| Segment | bias | random rel_l2 | random cos | real rel_l2 | real cos | ratio l2 | ratio cos |
|---|---|---:|---:|---:|---:|---:|---:|
| query | zero | 0.5771 | 0.8451 | 0.5935 | 0.8431 | 1.028 | 0.998 |
| query | trit | 0.5527 | 0.8657 | 0.5633 | 0.8699 | 1.019 | 1.005 |
| query | f32 | 0.4943 | 0.8908 | **0.4845** | **0.9020** | 0.980 | 1.012 |
| intermediate | zero | 0.5505 | 0.8632 | 0.4975 | 0.9187 | 0.904 | 1.064 |
| intermediate | trit | 0.5353 | 0.8750 | 0.4818 | 0.9217 | 0.900 | 1.053 |
| intermediate | f32 | 0.5110 | 0.8846 | **0.4464** | **0.9291** | 0.874 | 1.050 |
| output | zero | 0.5799 | 0.8454 | 0.9952 | 0.1002 | 1.716 | 0.119 |
| output | trit | 0.5777 | 0.8472 | 0.9950 | 0.1033 | 1.722 | 0.122 |
| output | f32 | 0.5755 | 0.8481 | **0.9946** | **0.1080** | 1.728 | 0.127 |

## 3. How to read

1. **query segment: random input did not underestimate**. Real `rel_l2` is almost the same as random (1.02 / 1.02 / 0.98),
   cosine also within ±1.5%. Input distribution is insensitive to ternarization error for this segment.
2. **intermediate segment: random input actually overestimated error by 10–13%** (ratio 0.90 / 0.90 / 0.87).
   Under real activations cosine is also 5–6% higher.
3. **output segment: random input clearly underestimates**. Real `rel_l2` **0.995** vs random **0.58** (1.72×),
   cosine drops from random's 0.85 to real's 0.10. The output segment's input is post-GELU 1536-dim activations,
   far more heavy-tailed/sparse than `uniform(-1, 1)`; uniform input averages away ternary accumulation error.
4. **Conclusion: the roadmap's "random input underestimates 1.5–3×" only holds for the output segment, not universally across layers.**
   When reporting `bias_e2e` readings in the future, state which segment and input distribution; random readings for query/intermediate
   cannot be extrapolated to real activations.

Real-activation gain of f32 bias:

| Segment | zero → f32 `rel_l2` | Relative gain | Relative gain under random input |
|---|---|---:|---:|
| query | 0.5935 → 0.4845 | **−18.4%** | −14.4% |
| intermediate | 0.4975 → 0.4464 | **−10.3%** | −7.2% |
| output | 0.9952 → 0.9946 | −0.06% | −0.8% |

Under real activations, f32 bias gain on query/intermediate is larger than under random input; the output segment still has no discrimination—
consistent with the old conclusion "the smaller the bias magnitude, the closer the gain to zero".

## 4. Unproven section

- Still **three linear segments**, no attention / LayerNorm / GELU / residual; cascading readings still use the random chain,
  cannot treat `cosine ~0.44` as real transformer end-to-end accuracy.
- Only tested layer 0; not the following 5 layers.
- Only STS sentences, no task head; cannot convert `rel_l2` directly into retrieval/classification point drops.
- Only tested absmean row-wise ternarization; no GPTQ / per-group / residual sidecar.
- Real activations are token-level (at most 64 tokens per sentence), not sentence vectors; 256 samples.
- Export script depends on Python/transformers, alignment baseline only; Rust side only reads `WSPACT1`.

## 5. Interface

- `examples/export_bias_activations.py`: exports the three segments' real activations + `manifest.json` (sha256/shape);
- `crates/trit-wspace/src/activations.rs`: `read_matrix` reads `WSPACT1`, checks magic/length/limit;
- `examples/bias_e2e/main.rs`: `--activations-dir` replaces per-layer input, outputs
  `readouts_real` and `real_vs_random`.