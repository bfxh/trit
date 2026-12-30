# From hand-crafted features to a gradient proposer

Status: **Route A is implemented** (`gradient_scores` in `crates/trit-wspace/src/learned.rs` + CLI `propose-gradient`);
routes B/C are still designs.

## 1. Route A: gradient-informed ranking (implemented, `crates/trit-wspace/src/learned.rs`)

Run one forward pass per oracle sample, then backpropagate with STE:

- Forward matches `Net::readout`: hidden layer `sign(acc)`, output layer keeps `scale * acc`;
- Loss is squared error between raw output and target trit (-1/0/+1);
- Output layer `δ = (raw - target) * scale`;
- Hidden layer `δ = Σ δ_next · w_next`; the derivative of `sign` uses the straight-through estimator (STE, always 1);
- Weight gradient `∂L/∂w = δ_row · x_col`, bias gradient `∂L/∂b = δ_row`, accumulated per sample then averaged.

Candidate score = `-grad · (to - current)` (descent direction positive), top-K sorted. Unlike `analyze`,
this runs **one** forward + one backward pass rather than one forward per candidate.

```bash
trit-wspace propose-gradient model.wsp --oracle oracle.json --limit 8 --verify
```

`--verify` applies each top-K candidate and computes real `after_loss`/`gain` against the oracle, keeping library verification.

## 2. Readings (4→8→1 random network, 64 sampled oracle items, 8 trits corrupted, 98 candidates)

| Item | Value |
|---|---:|
| `analyze` (98 forward passes) | 6.11 ms |
| `gradient_scores` (1 forward + backward) | 0.24 ms |
| Speedup | ~25× (debug build) |
| gradient top-10 true hits | 7/10 |
| analyze top-10 true hits | 10/10 |
| Overlap of the two top-10s | 3/10 |

Conclusion: directions from STE gradients have 70% of top-10 truly lowering loss at about 25× lower cost; but ranking does not fully match
discrete measurements (overlap only 3/10), so it cannot replace `analyze`'s final verification.

## 3. Routes B/C (not implemented)

### B. Differentiable features + MLP

- Input: per-layer input `x`, local statistics of `w`/`b`/`scale`, `∂L/∂w`;
- 1 hidden-layer MLP (16→32→1), hand-written forward/backward;
- Loss: pairwise ranking (positive samples `gain>0` before negatives) or MSE;
- Only trains the scorer; does not write weights back.

### C. End-to-end differentiable surrogate

- One-hot input for action `a ∈ {+1,0,-1}`;
- Target: differentiable surrogate of measured `gain` or `Δloss` (computed with relaxed weights);
- Backpropagates through the feature extractor;
- At inference, score each candidate and verify with the library.

## 4. Next steps

1. Add `|∂L/∂w|` to `learned`'s 16 features (dimension 17), retrain the linear model, see if top-K improves.
2. Compare gradient vs linear vs analyze top-K hits and overlap across more seeds/networks.
3. If linear is still insufficient, move to B's MLP; consider C only after there is a real task oracle.

## 5. Unproven section

- STE gradient ranking does not fully agree with true gains of discrete edits (top-10 overlap 3/10).
- Measured only on a 4→8→1 random network + sampled oracle; gradient scale/numerical stability on real large models untested.
- Timings are debug-build readings; release ratio not separately measured.
- B/C unimplemented; deviation of the end-to-end surrogate from true `gain` unproven.