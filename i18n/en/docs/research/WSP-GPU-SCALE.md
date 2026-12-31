# Larger models and GPU landing points

Status: **M0 readings added**. Two parts:

1. `bias_e2e --layers N`: error accumulation readings on the real MiniLM 6 layers (18 linear segments).
2. `trit-gpu/examples/wspace_gpu.rs`: WF32 GPU vs CPU comparison/timing on real WSP1 weights.

## 1. 6-layer linear stack (real MiniLM)

- Model: all-MiniLM-L6-v2, `encoder.layer.0..5`, each layer's query / intermediate / output.
- Input: 256 sets of `uniform(-1,1)`, seed 7; per-layer readings use independent random input per segment, cascading uses the same 384-dim input set.
- Per-layer (18 segments): `rel_l2` in 0.49–0.58; f32 bias is consistently best (e.g. layer0.query
  0.5771→0.4943, layer5.intermediate 0.5223→0.5179).
- Cascading:

| bias | `rel_l2` | `cosine` | `mse` |
|---|---:|---:|---:|
| zero | 0.99997 | 0.1256 | 5,587,911 |
| trit | 0.99997 | 0.1305 | 5,587,886 |
| f32 | **0.99989** | **0.2901** | **5,586,936** |

Compared with layer 0's 3 segments (item 1): cascaded cosine 0.3768 / 0.3937 / 0.4419. After increasing from 3 segments to
18 segments, ternary-weight error accumulates almost completely, and f32 bias only pulls cosine from 0.13 to 0.29.

**Conclusion**: after removing LayerNorm / GELU / residual, quantization error in the linear chain grows rapidly with depth; ternary weights
cannot be stacked directly into a "larger model"—normalization and nonlinearity of a real transformer are necessary.

Reproduce:

```bash
cargo run --release -p trit-wspace --example bias_e2e -- \
  --file model.safetensors --layer 0 --layers 6 --inputs 256 --out bias6.json
```

## 2. GPU: real WSP1 weights

```bash
cargo run -p trit-gpu --features gpu --release --example wspace_gpu -- \
  --file query.weight.wsp --inputs 512
```

The wf32 kernel (ternary weights × f32 activations) is compared against CPU scalar, max absolute error **~2.5e-5** (f32 accumulation
order difference). Same-machine Windows / release readings:

| Layer | m×k | n | CPU ms | GPU ms | Speedup |
|---|---|---:|---:|---:|---:|
| query | 384×384 | 64 | 3.40 | 3.71 | 0.92× |
| query | 384×384 | 512 | 27.52 | 4.17 | **6.60×** |
| intermediate | 1536×384 | 64 | 14.01 | 3.43 | **4.09×** |

For small batches (9.4M MAC), upload/readback dominates end-to-end; above 75M MAC it is 4–6.6×. GPU time includes buffer creation,
upload, dispatch, and readback—it is end-to-end, not pure kernel.

## 3. Dependency boundaries

Both `trit-wspace` and `trit-gpu` are `publish = false` experimental layers, and `publish_graph.py` forbids
experimental layers from depending on each other. So the GPU example lives in `trit-gpu`'s **dev-dependencies** (the publish graph allows
dev-deps across experimental layers) and does not enter `trit-wspace`'s runtime.

Formally wiring GPU into `analyze` / `repair` candidate evaluation would require first making `trit-gpu` publishable (or moving the
WF32 kernel down into a publishable crate); that is a publish-surface decision, not done in this PR.

## 4. Unproven section

- Only 6 layers of linear triples were tested, without attention / LayerNorm / GELU / residual; **not** real transformer precision.
- Input is random vectors, not real tokenizer/activation statistics.
- GPU only tested WF32 (ternary weights × f32 activations), not ternary×ternary; no training/backward tested.
- Same-machine GPU readings; different backends/drivers will vary; CI does not enable the `gpu` feature by default and did not run it.
- GPU is not wired into `analyze` / `repair` candidate evaluation (dependency boundary + needs batch API).