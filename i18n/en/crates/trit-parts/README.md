# trit-parts — parts plane head (Rust ternary GPU)

`publish = false`, experimental layer, not part of the stable API.

Per the hard rule in `D:\KF\AGENTS.md`: **the model belongs to this repo; training and inference are all Rust ternary**.
This crate is where that rule lands — weight loading, BN folding, and WGSL forward are all here,
no longer depending on the experimental directory under `.yanagent/`.

For delivered-model capabilities, metrics, limitations, and negative results see **[`docs/reference/MODEL-CARD.md`](../../docs/reference/MODEL-CARD.md)** (including id numbering constraints for swapped assemblies).

## Status (honest gap table)

| Capability | Status | Criterion |
|---|---|---|
| Weight loading (BN folded into weights and bias) | ✅ | Layer-by-layer cross-check with Python |
| WGSL conv 3×3 / 1×1 (ternary + f32 dual mode) | ✅ | `mid_a/b/c` diff ≤ 2.3e-5 |
| WGSL 2×2 max pooling / channel concat / ConvT(k=2,s=2) | ✅ | Same as above |
| **f32 forward overall** | ✅ | `max|Δlogit| = 2.6e-4`, plane argmax 100% (737280/737280) |
| **Ternary forward overall** | ✅ | vs PyTorch same quantization argmax 0.99969 (**all-pixel measure**) |
| Ternary on **part pixels** | ⚠️ | Plane accuracy **0.28–0.52** (f32 is 0.74–0.91) ⇒ post-hoc ternarization collapses; QAT is required |
| Backward kernels (conv/ConvT weight and input gradients, pooling, concat) | ✅ | GPU↔CPU (f64) max rel **≤ 2.1e-6**; all 3 mutations flagged red |
| STE: `E → latent / scale` | ✅ | Bit-identical to `trit-learn` (`trit-train` re-export)'s three STEs (single-step update cross-check) |
| Training loop (CE(5 planes) + BCE(valid) + Adam/SGD + accumulation + checkpoint) | ✅ | 4-frame overfit: loss 0.70→0.024, valid 0.04→0.997; checkpoint round-trip byte-identical |
| **Train the delivered model** | ✅ | Held-out 60 frames/scene: r3.6 **id 0.8118 / IoU 0.6609**, r3.9 **0.7653 / 0.6142** (constraint 0.8122/0.6613); Python f32 baseline 0.7097/0.4343. Weights ship with repo `models/parts_id8118.tpm` |
| Deployment package + single-frame inference | ✅ | `TPM1` 479 KB (q/scale/γ/β/bias); `parts-cli export/run/batch`, id 0 outside manifest |
| **3D back-projection (part point cloud)** | ✅ | `parts-3d cloud/infer/eval`; geometry uses **external depth**: per-part **3D IoU 0.6397**, centroid 30.0 mm under GT depth (10 mm voxels, `--gt` self-check identity = 1.0000)|
| Depth prediction (own geometry) | ❌ | All three versions rejected (linear readout 1.21 m / shared head 1.66 m / separate head 1.20 m MAE), competing with segmentation; see model card §4b |
| Multi-view fusion | ❌ | Union 0.49 / voting 0.47 / persistence filtering 0.09, all below single-view 0.60 |
| **Cross-assembly layout generalization** | ❌ | Zero-shot id 0.0176 ⇒ changing layout requires retraining. ⚠️ But "randomly permuted id" is the worst case: 8k sync control A **0.196** / B random id **0.088** / B renumbered by z order **0.130** (+47%) ⇒ for new assemblies, **keeping ids densely numbered along structure** gives efficiency close to the original layout |
| Manifest-constrained argmax decoding | ✅ | Take the maximum `Σ logit[i][digit_i]` over the manifest ⇒ structurally impossible to output an out-of-manifest id (pinned by unit test) |
| Evaluation (unconstrained vs constrained side by side) | ✅ | `parts-train --eval --manifest <parts.json>`: id agreement / part IoU / out-of-manifest id rate |

> The measured gain from constrained decoding is very small (0.8118 → 0.8122): the model already almost never leaves the manifest; the mechanism itself is still pinned by a unit test
> (construct "unconstrained = 8 out-of-manifest ids", constrained returns a legal id).

> ⚠️ **Methodology correction (2026-10-29)**: the earlier claim "ternary vs f32 argmax 0.9871, only loses 1.3%" was inflated by 98% background pixels.
> Looking only at GT part pixels, the ternary ckpt's plane accuracy is 0.28–0.52, while f32 is 0.74–0.91.
> This is exactly why QAT exists; the training loop can already pull it back (see overfit readings).

> Forward cross-check weights come from an existing ckpt (`D:\KF\trit-data\parts-baseline\`), used only as an **alignment baseline**;
> the delivered model is produced by this repo's Rust ternary training, weights ship with repo: `models/parts_id8118.tpm` (source and checksum in the README of the same directory).
> ⚠️ The model's scope is **a single assembly placement**: a different set of part coordinates requires retraining (see "cross-assembly layout generalization" above).

## How to run

```bash
# 夹具不在 git 里（22 MB）：D:\KF\trit-data\parts-parity
CARGO_TARGET_DIR=E:/cargo-target/trit-parts cargo build -p trit-parts --features gpu --release

# 默认目录是 ../trit-data/parts-parity；也可用 --dir 或 TRIT_PARTS_DIR 指定
E:/cargo-target/trit-parts/release/parts-parity --mode f32
E:/cargo-target/trit-parts/release/parts-parity --mode trit

# 反向内核对拍（GPU vs f64 CPU 参考，10 项；任一 > 2e-3 判红）
cargo run -p trit-parts --features gpu --bin parts-gradcheck

# 整网前向自检（对 parity 夹具，应得 0.999688）
cargo run -p trit-parts --features gpu --bin parts-train -- --selfcheck D:/KF/trit-data/parts-parity

# 训练（过拟合自检：4 帧 150 步）
cargo run -p trit-parts --features gpu --bin parts-train -- --data <场景目录> \
  --init D:/KF/trit-data/parts-parity --limit 4 --steps 150 --lr 1e-3 --report 25

# 评估（无约束 / 清单约束并排）
cargo run -p trit-parts --features gpu --bin parts-train -- --eval <场景目录> \
  --manifest <parts.json> --resume <state.bin>
```

Fixture files:

| File | Contents |
|---|---|
| `weights.bin` + `weights.json` | All f32 tensors of the ckpt (66) + name/offset/shape index |
| `input.bin` | One frame 384²×3 RGB (NHWC, `uint8/255`) |
| `logits_py.bin` | PyTorch f32 forward output for the same frame (CHW, 16×384×384) |
| `logits_trit_py.bin` | Same as above, but weights first ternarized by per-channel `mean|w|` |

## Implementation notes

- Activations are uniformly **NHWC**: `concat` is just a channel concatenation, and `convT` is a 1×1 convolution at four subpixel positions.
- **BN folding**: `w' = w·γ/√(var+ε)`, `b' = (b−mean)·γ/√(var+ε) + β`, `ε = 1e-5`.
- **Ternary weights**: per output channel `s = mean|w|`, `q = clamp(round(w/s), −1, 1)`, forward uses `q·(s·bn_scale)`.
- Dispatch `gx = 256, gy = ceil(total/16384)` to avoid the single-dimension 65535 workgroup cap.


## Integration with the generation pipeline (specified by user on 2026-10-30, must keep)

**This part head is a pluggable downstream node of the "generate photo/3D pipeline"**, not a standalone toy:

- **Interface**: input one RGB frame (NHWC, `res×res×3`, range [0,1]) → output a `res×res` part id map
  (`u32`, 0 = background/invalid); plus a manifest (`parts.json`) to decode 5-bit ternary planes into in-manifest ids.
- **Two calling paths**:
  1. Direct library call: `trit_parts::api::infer_ids(backend, &tpm, &rgb, res, &parts)` (embeddable in any Rust pipeline);
  2. Out-of-process call: `parts-cli run` (single frame) / `parts-cli batch` (whole directory), outputs `ids.bin` + `ids.pgm`.
- **Deployment package**: `TPM1` (467 KB, read-only, cross-platform), exported with `parts-cli export`.
- **Constraint**: the manifest defines id→part semantics; when changing assemblies, the manifest must be changed too — **do not** decode assembly B with assembly A's manifest.
- **Known boundaries**: ① as of 2026-10-30, trained/validated only on a **single 135-part assembly** (14 distances + 5 appearances);
  ② appearance randomization is a negative result (see LEDGER A79); ③ real photographs have never been tested.

> When the "generate photo/3D" line is built later, just plug this crate in as a node — as long as the renderer can produce RGB,
> this side can produce an id map; conversely, to "generate driven by an id map", this model can serve as a conditioning/loss term.

## Next steps

1. Formal training (900 frames 384², 2500 steps / batch 6, ≈1 hour), readings compared with the Python baseline
   (d0 0.9729 / id 0.7097 / IoU 0.4343); report the task and estimated duration before starting.
2. Rerun `--eval` after training to measure the actual gain of manifest constraints.