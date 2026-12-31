# trit-learn: ternary training primitives (publishable)

A small `publish = true` crate depending only on `trit-core`. It holds shared primitives that **change parameters**:
quantization / STE, batched QAT fully-connected layer, activations, losses, optimizers. Putting them in a publishable crate lets
experimental layers (`trit-train` / `trit-attn` / `trit-graph`) avoid depending on each other
(publish graph constraint in `scripts/publish_graph.py`).

## Modules

| Module | Contents | Main exports |
|---|---|---|
| `quant` | absmean ternary quantization, **three STE variants** (Identity / `Clipped` / Soft), scale gradients. Implementation moved down to `trit-core::quant`; same-name re-exports kept here so existing import paths and external git pins are unaffected | `Quantized`, `Ste`, `ternarize`, `quantize_with_scale`, `scale_grad` |
| `dense` | Batched ternary QAT fully-connected layer `Y[t,r] = scale[r]·Σ_c q[r,c]·X[t,c]`; forward always uses ternary weights, backward goes to latent through STE, gradients accumulated within the layer | `TernaryDense` |
| `activation` | `tanh` / `ReLU` / `sigmoid` and their derivatives; derivatives are given by the **post-activation output** | `Activation` |
| `loss` | MSE / hinge / softmax cross-entropy and analytic gradients; transcendental functions evaluate in f64 internally then round back to f32, avoiding 1 ulp libm differences across platforms amplifying into different training trajectories | `mse`, `hinge`, `softmax`, `cross_entropy`, `softmax_backward` |
| `opt` | Flat-vector optimizers (SGD with momentum / Adam) and global norm clipping; one instance per parameter tensor, no global state | `Optimizer`, `Sgd`, `Adam`, `clip_global_norm` |
| `forecast` | Time-series forecasting: SMA rolling average, `Ewma` / `Holt` two-parameter smoothing O(1) online update and multi-step extrapolation; error metrics are for evaluation only, not gradients | `Ewma`, `Holt`, `sma`, `mae`, `rmse`, `mape` |
| `metrics` | Multi-class confusion matrix and evaluation metrics (accuracy, per-class and macro P/R/F1); no serde dependency, serialization by caller | `Confusion` |

The crate root re-exports `Activation`, `TernaryDense`, `mse`, `softmax`, `cross_entropy`,
`softmax_backward`, `Optimizer`, `Sgd`, `Adam`, `clip_global_norm`,
`Quantized`, `Ste`, `ternarize`, `quantize_with_scale`, `scale_grad`,
`Ewma`, `Holt`, `sma`, `mae`, `rmse`, `mape`, `Confusion`
(list in `crates/trit-learn/src/lib.rs`). `hinge` is not promoted to the root; use `trit_learn::loss::hinge`.

## Usage

Quantization and STE:

```rust
use trit_learn::{Ste, ternarize};

let q = ternarize(&[0.9, -0.4, 0.05]);
assert_eq!(q.q, vec![1, -1, 0]);
let grad = Ste::Soft.backward(0.9, q.scale, 0.1);
assert!(grad.is_finite());
```

One QAT step (`T = 2` samples, `cols = 3`, `rows = 2`):

```rust
use trit_learn::{Adam, Ste, TernaryDense, mse};

let mut layer = TernaryDense::new(
    2, 3,
    |r, c| ((r * 3 + c) as f32 - 2.0) * 0.1,
    |_| 0.5,
    Ste::Identity,
);
let mut latent_opt = Adam::new(0.01);
let mut scale_opt = Adam::new(0.01);

layer.zero_grad();
let batch = [1.0f32, 0.5, -0.5, 0.0, 1.0, -1.0]; // T×cols，行主序
let y = layer.forward(&batch);                    // T×rows
let (_loss, dy) = mse(&y, &[1.0, -1.0, -1.0, 1.0]);
layer.backward(&dy);
layer.update(&mut latent_opt, &mut scale_opt);
```

`forward` caches the input batch; `backward` must immediately follow a same-shape `forward`; `update` **does not clear gradients**,
call `zero_grad` yourself before the next step. Shapes and gradient conventions in `crates/trit-learn/src/dense.rs`.

## Who uses it

- `trit-train`: QAT for ternary linear layers (`quant`);
- `trit-graph`: TriMPNN's learnable three-state transition table (`quant`);
- `trit-attn`: training integration of attention + residual + FFN (full set).

## Boundaries

- No autodiff, no computation graph: backward is written by each layer itself; `backward` only handles that layer.
- No optimizer global state or parameter groups; `TernaryDense` has no bias (M0 boundary, see `crates/trit-learn/src/dense.rs`).
- No evaluation checklist / content fingerprint / independent verifier: `trit-learn` only guarantees training primitives are consistent, does not claim model quality.

## Reproduce

```bash
cargo test -p trit-learn
python scripts/publish_graph.py     # 发布图门
```