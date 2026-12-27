### Added（真实 STS 任务上的共享 RL 策略预筛与束搜索对照）

- 新增 `crates/trit-wspace/examples/sts_beam_loop.rs`（实现位于 `sts_beam_loop/search.rs`）：复用 4.5 的 8000 回合共享 RL 策略，把真实 384×384 `query` 层的 294,912 个候选单点编辑映射到同一套 16 维特征并预筛 top-`expand`；对保留候选用真实 STS train margin/misclass 复核，做 `beam_width × horizon` 束搜索，外层每轮提交最优编辑并重跑 `Net::forward` 与保持集证书。支持 `--expand 0` 全候选扫描与 `--ranker random` 随机预筛对照。
- 读数（seed 7、`train_ratio=4`、margin）：全候选 4×2×4 轮（8 步）与单步贪心 8 步轨迹/读数完全一致（242→237，证书通过，38.8 s vs 17.2 s），说明该任务上多步束搜索未超过贪心；共享策略 top-256 4×2×8 轮用 2.7 s 得 242→238、train 104→101、test 138→137、证书 0 回归（同 16 步全候选贪心 236/32.3 s）；随机 top-256 同 16 步为 240 且 2 回归；top-1024/4096 与 32 步、seed 11/23 均出现保持集回归失败，说明策略先验有效但窗口/步数与证书截断仍需控制。
- 更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（新增第 5 节与未证栏）、`docs/research/WSP-RL-SUITE.md`（真实 STS 边界）、`docs/README.md` 索引。
