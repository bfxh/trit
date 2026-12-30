# Reinforcement-learning multi-step edit proposer

Status: **implemented** (`crates/trit-wspace/src/learned/rl.rs` + CLI `train-rl-proposer` / `propose-rl`; see [WSP-RL-SUITE.md](WSP-RL-SUITE.md) for the cross-task shared-policy upgrade);
On 8 tasks with 4→8→1 and two damaged positions, the greedy policy repairs to zero mismatches **3/8**, supervised single-step greedy **1/8**,
gradient greedy **1/8**, but single-task training takes about **300×** as long as supervised. On 3-step tasks it only ties supervised (2/8).

## 1. Positioning

Upgrades the original supervised single-point scorer into **finite-horizon sequential decision-making**: the policy does not just look at the gain of the current step,
but chooses edits successively within at most `horizon` steps. Like [`WSP-LEARNED-PROPOSER.md`](WSP-LEARNED-PROPOSER.md)
and [`WSP-GRADIENT-PROPOSER.md`](WSP-GRADIENT-PROPOSER.md), it only trains an f32 proposer,
**does not write gradients back into ternary weights**; each step's `after_loss` is actually computed by `Oracle::loss`, so the plan can be audited item by item.

## 2. Boundaries

- Trained only on a single artifact at test time (each `train-rl-proposer` resamples episodes on the given mismatched network),
  not a cross-task shared policy, and with no "training task / test task" split.
- The policy is a linear softmax over 16 hand-crafted features; no external model, no new features.
- The action space is all single-point edits from `repair::candidates` (change one trit or bias); the same coordinate is not edited twice
  within an episode; default at most 3 steps, hard cap 32 steps.
- Training consumes only `oracle.loss` and feature forward passes; it does not call `analyze`'s full single-step measured labels.
- Not wired into MCP; provides only library APIs and CLI.

## 3. Mechanism

- **State**: the current `Net` + the set of coordinates already edited in this episode.
- **Action**: any legal single-point `Edit`; the policy computes for each candidate
  `score = w · features + bias`, sampled by `softmax(score / temperature)` (training) or argmax (inference).
  `bias` is a constant logit shift that does not change the softmax distribution and is not updated during training.
- **Features**: reuses the same 16-dimensional features of the supervised proposer (layer/row/column, current/target trit, row statistics,
  row activation statistics, column input statistics, whether bias/output row).
- **Reward**: each step `(loss_before - loss_after) / initial_loss - step_penalty`; if `after_loss == 0`,
  add `success_bonus` at that step. `Oracle::loss` directly determines the reward; there is no surrogate model.
- **Update**: REINFORCE episode return (discount `gamma`) + moving baseline + entropy regularization; SGD after gradient clipping on the 16-dimensional weights.
  Training changes only policy parameters, not network weights.
- **Inference**: `plan_rl` takes argmax over remaining candidates at each step, applies the edit and records the real `before_loss/after_loss`;
  `--out` applies the entire plan as a `Patch` to the artifact.

The model JSON `magic` is `TRIT-RL-PROPOSER`, `version=1`; fields and validation are in `RlPolicy::from_json`.

## 4. CLI

```bash
trit-wspace train-rl-proposer broken.wsp --oracle oracle.json --out rl.json \
  [--episodes 2000] [--horizon 3] [--lr 0.08] [--gamma 0.95] \
  [--temperature 1.0] [--entropy 0.01] [--step-penalty 0.02] [--success-bonus 1.0] [--seed 7]

trit-wspace propose-rl broken.wsp --oracle oracle.json --model rl.json \
  [--steps 3] [--out fixed.wsp]
```

`propose-rl` reports each step's `edit / score / before_loss / after_loss / gain`, as well as the whole plan's
`before_loss / after_loss / fixed / used_steps`. `--steps` defaults to the model's recorded `horizon`.

## 5. Readings

Command: `cargo run --release -p trit-wspace --example rl_proposer_bench -- 8 2 2 5000`
(same-machine release run; 4→8→1 random network, sampled oracle with 64 samples, 8 seeds, each task randomly damages 2 trits,
`horizon=2`; the two RL rows run 2000/5000 episodes respectively; the random policy samples 20 times per task for 160 total).

| Method | Tasks repaired to zero mismatches | Mean final mismatches | Total time for 8 tasks |
|---|---:|---:|---:|
| Supervised greedy (`analyze` labels + linear scoring) | 1/8 | 11.250 | 10.9 ms |
| STE gradient greedy (`gradient_scores`) | 1/8 | 22.375 | 0.8 ms |
| Uniform random policy | 1/160 | 21.806 | 15.7 ms |
| REINFORCE, 2000 episodes | 3/8 | 4.750 | 1444.9 ms |
| REINFORCE, 5000 episodes | 3/8 | 4.125 | 3452.7 ms |

Same command with arguments changed to `-- 8 3 3 5000` (damage 3 trits, `horizon=3`):

| Method | Tasks repaired to zero mismatches | Mean final mismatches | Total time for 8 tasks |
|---|---:|---:|---:|
| Supervised greedy | 2/8 | 8.000 | 10.9 ms |
| STE gradient greedy | 0/8 | 30.875 | 1.1 ms |
| Uniform random policy | 1/160 | 24.525 | 22.5 ms |
| REINFORCE, 5000 episodes | 2/8 | 8.000 | 5014.2 ms |

How to read:

- On two-step tasks, RL raises the count of zero-mismatch tasks from 1/8 to 3/8 and lowers mean mismatches from 11.25 to 4.125;
  this is the result of a **single-task policy** learning multi-step combinations, not cross-task generalization.
- The cost must be read alongside it: RL training for 5000 episodes is about 300× slower than supervised labels + greedy (3452.7 ms for 8 tasks
  vs 10.9 ms). If only single-step proposals are needed or the budget is tight, supervised/gradient proposers remain more suitable.
- Negative result: on 3-step tasks RL and supervised both reach only 2/8, with mean mismatches 8.000 vs 8.000 — no stable advantage;
  and every episode requires the real `oracle.loss`, which is infeasible for large networks or exhaustive oracles.

## 6. Reproduction and tests

```bash
cargo test -p trit-wspace --test wspace_plan rl
cargo run --release -p trit-wspace --example rl_proposer_bench -- 8 2 2 5000
```

Integration tests cover: policy JSON round-trip, rejection of bad models/bad configurations, per-step loss matching real oracle replay,
no repeated coordinates, and after CLI `train-rl-proposer` → `propose-rl --out` the artifact mismatch equals `after_loss`.

## 7. Unproven section

- Tested only on 4→8→1 random networks + 64-sample sampled oracle + 8 seeds; real-task oracles, larger networks,
  and non-sampled bounded domains are untested.
- Training is single-artifact test-time training, not a cross-artifact shared policy; no held-out task evaluation.
- Greedy inference takes only a single argmax trajectory, with no beam / repeated sampling; sampling temperature and `horizon` were not fully swept.
- No comparison against MLP policies, value-function critics, PPO/GRPO, or other alternative algorithms.
- Not wired into MCP; `propose-rl` does not automatically chain `repair`, and only outputs the plan plus optional `--out` artifact.
- Sensitivity to training random seeds was observed only on this 8-seed combination; no confidence intervals.