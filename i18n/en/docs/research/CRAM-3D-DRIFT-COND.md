# CRAM + 3D drift: true conditional generation (M0c-COND)

> Status: **code in place, trained for two rounds, still a negative result**. See
> [`CRAM-3D-DRIFT-RESULTS.md`](CRAM-3D-DRIFT-RESULTS.md) for readings:
>
> - Run 6 (single goal, no goal loss): after 5k steps, feasibility rate **0%**, energy 50 → 20;
> - Runs 7–9 (multiple goals + goal-aware differentiable penalty): feasibility rate still **0%**, but **conditioning was really
>   used for the first time** — changing the goal increased output change from "5.2% of inter-sample variation" to "82.9%".
>
> Conclusion: **structure is not the bottleneck; the objective function is**. Conditioning can already enter the network and be used,
> but "draw a connected path according to the condition" still cannot be learned — connectivity is not differentiable, and lighting both ends does not mean they are connected.

## 0. Goal

Make the endpoint (goal) an **independent input channel** of the generator instead of stuffing it into a few dimensions of `z`:

- Input `[z(128), goal_onehot(64)]`, `fc` width `128 + 64 = 192`;
- Acceptance (not met): after 5k steps, sample 256 with fixed goal=(7,7), feasibility rate ≥10% (currently 0%);
- Regression (met): with `cond = 0`, unconditional training behavior is bit-for-bit unchanged.

## 1. Actual changes (much cheaper than designed)

The original design expected changes to `trit-grad` forward/backward/weight shapes. In practice only two files in `crates/qat` plus one split module changed:

| File | Changes |
|---|---|
| `crates/qat/src/train_trit.rs` | `Cfg.cond` (`--cond N`, default 0); in `init_gen`, `GenP::zdim = zdim + cond`, `fc_w/fc_b` initialized with the total width; `z_sample` writes the goal one-hot to the tail of z (`cond == 0` keeps the old route); `meta.json` records `cond` |
| `crates/qat/src/main.rs` | `probe` / `select` reads `cond` from `meta.json`, uses `Gen::new(128 + cond)`, writes the one-hot at the same position, and synchronizes the DPRB probe head zdim |
| `crates/qat/src/gen_qdmp.rs` (new) | `dump_gen` / `load_gen` split out of `train_trit.rs` (856 → 769 lines, the `god_file` gate only allows decrease); `load_gen` adds an fc width assertion |
| `crates/trit-grad` | **not a single line changed**: `forward_g` / `backward_g` / ternary packing / normalization kernels all only look at `GenP::zdim`; putting the total width there is enough |
| `crates/driftnet` | No change required: `format::pack`'s zdim is inferred from `fc.weight` shape, and `GpuGen` computes with the same number |

Compatibility: `cond` defaults to 0 → old models and old readings work as before; a `weights.bin` with `cond > 0` is 192 wide, and `load_gen`
reports an explicit error instead of silently truncating.

Regression evidence: with `cond = 0`, the HEAD binary and the same command (200 steps, ch=1024, ternary+ternary_fc, seed 0)
were run once each; the two `log.jsonl` files are identical bit-for-bit except for the `sec` timing.

## 2. Why still 0%

1. **The goal is constant during training**: all 1024 bytes given by `--goals` are 63, so that 64-dimensional input is
   the same constant pattern for every sample; gradients only shape it into a **constant bias**, with no pressure to "vary by goal".
2. **The loss is independent of the goal**: the objective is patch SWD + hinge fitting the CIFAR distribution; `traj_energy` is only used as a referee
   in `select`. No gradient term says "connect to the goal".
3. Weight-side check (`artifacts/traj_cond64/weights.bin`): the 64 cond columns have rms 0.042, the 128 latent columns
   0.0398, ternary-zero rate 24% / 26% — **the pathway was not trained dead**; but changing the goal changes the `fc` output by only 0.077,
   whereas the 128 latent dimensions contribute 0.45 in total (17%). The pathway is open, it was just never asked to carry information.

Changing the structure did change the distribution (energy 50 → 20, the start point lit up for the first time), but it could not produce "generation conditioned on the input".

## 2.5 Second round: multiple goals + goal-aware penalty (runs 7–9)

The first round's flaw was "constant goal, no goal in the loss". The second round replaced both at once:

- **Multiple goals**: `goals_batch` takes the endpoint from M0a's real `goals.bin` per sample (10,000 entries, 64 endpoints,
  `(7,7)` accounts for 44%), and `z_sample` consumes the per-sample goal directly;
- **Goal-aware penalty** (`--traj-weight`): `loss::traj_penalty_g` pulls both the start block's and the sample's own
  goal block's R channel toward 1, and the lit fraction toward `--traj-lit` (0.15), backpropagating dFake per sample;
  connectivity is still not differentiable.

After 5k steps × weight 0 / 1.0 / 3.0, the feasibility rate is still **0%** (best energy 50 / 20 / 46), but goal-change
sensitivity changed (`select --seed 7 --n 64 --goal 63` vs `--goal 0`, same batch of z):

| Model | Goal-change \|ΔR\| | Share of inter-sample variation | Requested-cell gain |
|---|---:|---:|---:|
| w=0 (control) | 0.00054 | 5.2% | (0,0) +0.00114 |
| w=1.0 | 0.00981 | **82.9%** | (7,7) +0.00134 |
| w=3.0 | 0.01427 | 73.6% | (7,7) +0.00027 |

This is the first time in seven runs that conditioning is **really used**: changing the goal jumps output change from 5% to 83% of inter-sample variation.
But the change is diffuse: the requested endpoint cell gains only 0.00134, while the generated image has average brightness +0.25 at `(0,0)` and −0.85 at `(7,7)`.
**Conditioning gets through, but a path still cannot be drawn** — lighting each end does not mean connecting them.

## 3. Next steps (all on the objective function, not the structure)

- **Finer path supervision**: supervise not just the two ends, but each intermediate cell along a BFS path (or use differentiable
  approximations to adjacency/length), turning connectivity into something learnable; this requires changing the loss, not just tuning weights.
- **More steps**: 20k has not been run (5k follows the budget of previous rounds); the conditioning term has only just started working, so step count may be one limit.
- **Teacher-trajectory regression**: use the BFS reference from `benchmarks/cram-drift-2d` to create "(start, goal) → path" supervised pairs,
  replacing distribution matching with conditional regression. This really tests "can the condition be learned", at the cost of leaving "unsupervised training from scratch".
- **Wrap up M0**: record the nine negative results as the conclusion — under driftnet's current "SWD + hinge" objective, the feasibility rate is always 0.

## 4. Unproven section

- The first round tested only a single goal (all 63 during training): it proves "adding an independent channel changes the sample distribution but does not bring conditionality",
  not "this structure cannot learn conditioning".
- The second round added multiple goals + a goal-aware penalty, proving "conditioning can be used", but swept only 3 weights, 5k steps each;
  20k steps, finer weight sweeps, and multi-seed error bars were not done.
- No FiLM / AdaIN conditional normalization control; learning rate and width were not tuned.
- No 3D, no multimodality; energy is still a hand-written heuristic, not the Hopfield energy from the original CRAM paper.
- Code is on `main` in `/d/KF/driftnet` (local commits, not in this repo); reading artifacts are in
  `artifacts/traj_cond64/` and `artifacts/traj_mg_w0|w10|w30/`.