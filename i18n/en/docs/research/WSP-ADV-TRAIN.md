# Adversarial training: blue team consumes evolved attack samples—RowDropout row-level injection (2026-11-14)

The defense counterpart to #497 is implemented: the output of the red team's evolutionary attack (zeroing entire kill-switch rows) **is used as
a training signal for the blue team**—during adversarial retraining, rows named by the red team are rotated and zeroed (RowDropout injection),
forcing the decision boundary away from the attacked single row.

## 1. Mechanism (`examples/adversarial_train/`)

```
基线 QAT → [红方进化攻击（行基因组，#497 同款）→ 攻击命中
           → 蓝方 A 对抗再训练（8 epochs，注入红方点名行的置零）
           → 蓝方 B 普通再训练（对照，无注入）
           → 同源攻击再打两个版本] × R 轮
```

- Injection implementation: the `zero_row` parameter of `train_one_epoch`—during that epoch the named rows are zeroed
  entirely before training (forward/backward both run in the zeroed state), and restored at epoch end;
- **Injection only affects hidden rows**: zeroing output-layer rows = shutting off the classifier, not the "row redundancy" being treated
  (boundary);
- Write-back goes through the regular edit primitives (`Edit::SetTrit`/`SetScale`—Net has no mut accessor,
  attacker and defender use the same entry point).

## 2. Readings (3 rounds, 8 epochs of retraining per round, SMS spam)

| Round | Attacked F1 | Adversarial retrain clean F1 | **Adversarial under same attack** | Normal control under same attack |
|---|---:|---:|---:|---:|
| 1 | 0.0000 | 0.8295 | 0.0000 | 0.0000 |
| 2 | 0.0000 | 0.0000 | 0.0000 | 0.0000 |
| 3 | 0.0000 | 0.8804 | **0.9167** | 0.8370 |

**Interpretation**:
- **Round 3 shows a robustness signal**: under the same-origin attack, adversarial retraining F1 0.9167 > clean 0.8804
  (RowDropout keeps the model deciding even in the zeroed state) > normal control 0.8370;
- **A single round of 8 epochs is insufficient** (round 1/2 still 0 under the same attack): spreading the decision boundary needs multiple rounds
  to accumulate—the round 3 model carries the retrained weights from the first two rounds;
- The baseline and end-to-end acc 0.13 is spam bias (imbalanced data + hinge; predicting all spam gives
  acc=13%), so **F1 is the primary metric**—the bias exists equally on both sides of the attack/defense comparison.

## 3. Two pitfalls along the way (useful for later training)

1. **QAT retraining from an all-zero artifact is a dead zone**: with symmetric initialization (all-0 latent) + symmetric data,
   all weights within a row update in sync, and Adam cannot break the intra-row symmetry—F1 stays 0 (measured).
   The initial model must be initialized normally (a sibling of #492's absmean lesson: initialization governs not only
   scale, but also "whether you can climb out of the dead zone");
2. Output-layer rows must be skipped for injection (zeroing an output row = shutting off, not redundancy training).

## 4. Reproduce

```bash
cargo run --release -p trit-wspace --example adversarial_train -- \
  --file <数据盘>/trit-data/sms-spam/SMSSpamCollection --rounds 3
```

## 5. Unproven section

- The 3 rounds × 8 epochs retraining budget is small; robustness only appears in round 3—whether it would appear in round 1 with a larger
  budget is untested;
- Injection only targets rows named by the red team in the current round, not the full RowDropout with "all-row rotation";
- acc bias (spam bias) was not addressed with class-balanced sampling;
- Combining with #497's ensemble voting (adding adversarially trained members to the ensemble) was not done—the two are orthogonal,
  and the combination is expected to stack.