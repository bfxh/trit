# Learned single-point edit proposer

Status: **implemented** (`crates/trit-wspace/src/learned.rs` + CLI `train-proposer` / `propose-learned`).
This is the model side of "model proposes, library verifies": **it does not call an external model**, only uses the artifact itself and oracle input
statistics to train an f32 linear scorer; the caller then verifies with `analyze` / `repair` measurements.

## 1. Proposal space and features

Candidates = all single-point edits from `repair::candidates` (change one trit or one bias). Features are 16-dimensional,
fixed order:

| Feature | Meaning |
|---|---|
| `layer_frac` / `row_frac` / `col_frac` | Layer/row/column position (normalized) |
| `to` / `current` | Target trit and current trit (-1/0/+1) |
| `is_bias` | Whether it is a bias edit |
| `row_nonzero` / `row_absmean` | Row nonzero trit ratio / mean absolute weight |
| `row_scale` | Row scale / whole-model mean scale |
| `row_bias` | Row ternary bias |
| `row_activation_mean` / `row_activation_active` | Mean pre-activation magnitude / nonzero ratio of the row on oracle inputs |
| `col_input_mean` / `col_input_nonzero` | Mean / nonzero ratio of the column on that layer's inputs |
| `to_matches_bias` | Target value has the same sign as the row bias |
| `row_is_output` | Whether it is an output layer |

The scorer is `score = w·x + b`; the training label is `analyze`'s measured
`gain / (before_loss + after_loss)`, positive means reducing mismatch. Features do not read `after_loss`,
avoiding label leakage.

## 2. CLI

```bash
trit-wspace train-proposer model.wsp --oracle oracle.json --out model.json
trit-wspace propose-learned model.wsp --oracle oracle.json --model model.json \
  --limit 10 --verify
```

- `train-proposer`: all single-point candidates from `analyze` → samples; randomly hold out **edits** per `--holdout`,
  train a linear model with SGD; report train/holdout MSE, held-out top-16 hits, and positive baseline.
- `propose-learned`: score and rank by model, take top-K; `--verify` applies each top-K candidate + oracle
  to compute real `after_loss` / `gain` (library verification).

## 3. Real readings (4→8→1 random network + sampled oracle)

- Network `Net::random([4,8,1])`, oracle `sampled_behavior(vars=4, samples=64)`;
  after corrupting 8 trits, `before_loss > 0`.
- 98 single-point candidates; 98 training samples, 49/49 split, 300 epochs, lr 0.05, L2 1e-4.
- train MSE **0.00359**, holdout MSE **0.00681**.
- Held-out positive samples **23/49 (46.9%)**; model top-16 hits **10 (62.5%)**, **+15.6 pp** over baseline.
- Model top-10 `--verify` measured on the full artifact: **8/10** lower loss.
- Cost: training labels require `analyze` to measure 98 candidates; inference only does 16-dim linear
  scoring on 98 candidates without forward passes. Fits "train once offline, propose many times".

## 4. Boundaries (unproven section)

- Only randomly holds out **edits** within a single artifact, not cross-artifact/cross-task generalization; no train/test task separation.
- Features are hand-crafted static/behavioral statistics, without gradients, backpropagation, or input-output sensitivity.
- Linear f32 model; "ternary" means the proposal space is ternary edits, not ternary model weights.
- Measured only on a 4→8→1 random network + sampled oracle; real MiniLM has no task oracle, untested.
- `train-proposer` labels come from full `analyze` measurements; training cost is higher than one inference.
- Not wired to MCP; not automatically chained with `repair` (the model only outputs candidates; verification/application is up to the caller).
- No feature standardization/regularization tuning; optimal learning rate for networks of different sizes not swept.