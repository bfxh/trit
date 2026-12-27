### Added（STS14/STS15 先验稳健阈值校准探索）

- 扩展 `sts_beam_loop` 的 `threshold_sweep` 报告：新增 `pair_scores`（标签、`base_count`、baseline/final 精确 int 分数 `dot,na2,nb2`），并把分数计算拆到 `threshold_pair_scores.rs`，供阈值规则后处理复用。
- 新增 `scripts/sts_prior_robust.py`：在未触碰的 STS14/STS15 test 上运行 2 datasets × 2 methods × 10 seeds 的 61 点阈值扫描，并比较 `fixed_0.5`、`train_wrong`、`train_balanced`、`platt_train` 与 Saerens EM `platt_em_prior` 五条规则，报告 wrong、balanced accuracy、Brier/ECE 与估计先验。
- 关键结果：固定 0.5 在未触碰 STS14/STS15 上仍 10/10 seed 正向（block +118.1/+33.9 对，lowrank +340.4/+106.6 对，p=0.00195）；`train_balanced` 提高 balanced accuracy（如 STS14 lowrank 0.7674→0.8350，STS15 lowrank 0.8086→0.8709）但三个组合原始 wrong 高于 fixed 0.5；`platt_train` final Brier 四组均改善、ECE 仅在 block 改善；朴素 EM 严重低估目标 positive 率（STS15 0.075/0.127 vs 真实 0.227），使 baseline wrong 恶化（427.0→643.0），不能解决先验漂移。同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§11/§14.4/§15）与 `docs/README.md`。
