### Added（WSP 强化学习多步编辑提议器）

- `learned::rl` 新增 16 维特征线性 softmax 策略与 REINFORCE 训练（回合回报基线、熵正则、梯度裁剪、同坐标去重）；`RlPolicy` JSON 为 `TRIT-RL-PROPOSER` v1，提供 `train_rl` / `plan_rl`，推理每步用 `Oracle::loss` 实测。
- CLI 新增 `train-rl-proposer` 与 `propose-rl`（支持 `--episodes` / `--horizon` / `--lr` / `--gamma` / `--temperature` / `--entropy` / `--step-penalty` / `--success-bonus` / `--seed` 与 `--steps` / `--out`），用法写入 `usage.rs` 与 `crates/trit-wspace/README.md`。
- 新增 `rl_proposer_bench` 对照示例与 `tests/rl.rs`；8 个 4→8→1 两处破坏任务（`horizon=2`、5000 回合）RL 零失配 3/8、平均失配 4.125，监督式贪心 1/8 / 11.250，梯度贪心 1/8 / 22.375，但 RL 训练慢约 300 倍；3 步任务上 RL 与监督式同为 2/8（负结果）。
- 文档新增 `docs/research/WSP-RL-PROPOSER.md` 并登记 `docs/README.md`。
