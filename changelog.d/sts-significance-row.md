### Added（STS 泛化：逐对显著性检验、多 seed 复核与行级结构编辑）

- `sts_beam_loop` 单切分报告新增 `significance.train/test`：逐对 `fixed`/`regressed`/`wrong_delta`、精确 McNemar 双侧 p 值与 10000 次配对 bootstrap 95% CI；新增 `significance.rs` 与单测。
- 新增 `--edit-space row`：整行清零或整行取反的确定性结构宏动作，每轮在 2×384 个动作中按精确 train 代价贪心选择；硬 guard 下官方切分 0 步，无 guard 下 train 1300→1240 / test 242→239（fixed 21 / regressed 18），McNemar p=0.749，属噪声。
- 官方 STS-B 切分 10 seed 复核（`--seed` 与 `--policy-seed` 同步取 7,11,23,37,53,71,89,101,131,151）：legacy `margin` 平均 +1.7 对（8 差/0 好/2 平）、`margin_sym` 0.05 平均 +1.6 对（8 差/1 好/1 平）、0.1 平均 +0.1 对（3 好/6 差/1 平，逐 seed McNemar 最小 p=0.2266）；单 seed 的 -1/-3 不能复现为稳定收益。官方 train+validation 7249 对额外监督（3 seed）也无改善：0.05 平均 +0.33 对，0.1 稳定 +3 对。同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（10.2 节与未证栏）和 `docs/README.md`。
