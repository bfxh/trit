# trit-jepa (experimental layer)

A minimal ternary JEPA latent-space prediction experiment: ternary-weight MLP encoder/predictor (STE + per-row scale + EMA target encoder + variance anti-collapse term), trained on physical trajectories from SIR, a rational rotation oscillator, and Lorenz for next-step latent prediction, and audited along the lines of `unified-world-audit` R1–R12.

## Running

```bash
cargo run --release -p trit-jepa --bin jepa_audit -- --system all
# Also run out-of-distribution initial conditions (OOD) and recursive multi-step rollout:
cargo run --release -p trit-jepa --bin jepa_audit -- --system all --ood
# Rollout-consistent training (K-step BPTT, latent MSE for multi-step, cosine for one-step):
cargo run --release -p trit-jepa --bin jepa_audit -- --system lorenz --hidden 48 --latent 16 --rollout-horizon 4 --rollout-weight 4 --ood
```

Optional arguments: `--system sir|oscillator|lorenz|all`, `--epochs N`, `--hidden N`, `--latent N`, `--seed N`, `--var-weight F`, `--lr F`, `--rollout-horizon K` (default 1 = off), `--rollout-weight F` (default 4), `--ood`.

## Audit protocol

- Baselines: `mean`, `persist`, `linear-extrap`, `ridge-oracle` (train→val lambda selection)
- Dual currency: latent cosine + state R² read out by a train-fit ridge
- Variance decomposition: `R² = C_between + C_within` (grouped by trajectory)
- Probes: linear readout of raw physical variables from online-encoder latents
- Multi-step rollout: recursive `g(g(...e(x)))` (H=1/2/4/8/16/32), compared with state-space ridge autoregression `A^h x`, persist, linear-extrap, and teacher-forcing one-step (to separate "bad one-step fit" from "multi-step error accumulation")
- Rollout-consistent training: when `rollout_horizon=K>1`, apply K-step BPTT to the predictor; the one-step loss is `1-cos`, steps 2..K use latent MSE (constraining both direction and scale), and an EMA target encoder supplies future-state targets
- Per-horizon readout (`calibrated-readout`): fit a train→val ridge separately for each H on that H's rollout latents, used only as a diagnostic to separate "does the rolled-out latent still carry information" from "one-step readout scale mismatch"; the default `jepa` column still uses the fixed one-step readout
- OOD: train/val and normalization statistics stay in-distribution; only test is replaced with out-of-distribution initial conditions (high initial infection for SIR, wider phase range for the oscillator, Lorenz x/y∈[-25,25], z∈[10,55])
- Exact verification: `trit-symbolic` checks conservation laws/invariants/quadratic equations/2x2 linear systems/polynomial identities, and repairs the quantized SIR probe back to `S+I+R=1`

## Boundaries

- Not video/high-dimensional visual JEPA; it only validates the ternary-weight interface and the audit protocol.
- `Rat<TritInt>` reduction works within the i128 window; the exact rational SIR trajectory uses only 4 states (initial value + 3 steps). Other systems are covered by exact integer invariants and polynomial identities.
