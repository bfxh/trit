### Added（RL 逐任务测试时训练 + 束搜索）

- 新增 `learned::rl_test_time::train_and_plan_rl_beam`：在当前任务上先 `train_rl` 训练策略，再立即做 `plan_rl_beam`；先校验束配置再训练，训练与搜索都不修改调用方网络。
- 新增 `crates/trit-wspace/examples/rl_test_time_bench.rs`：5 seed 扫描每任务训练回合数 25/50/100/200/500/2000 并对照共享策略束搜索。逐任务 500 回合 + beam 4×16：同宽 held-out 6.55 → **2.75 ± 0.47**、零失配 **4/8**（5/5 seed）；宽 12.68 → **6.55 ± 0.29**、零失配 **1/8**（5/5 seed）；每任务训练+束搜索 47–66 ms。2000 回合同宽 2.30 ± 0.21 但宽 0/8 零失配。
- 新增 `tests/rl_test_time.rs`（3 项测试）并在 `crates/trit-wspace/Cargo.toml` 登记测试目标。
- 更新 `docs/research/WSP-RL-SUITE.md` 与 `docs/README.md`。
