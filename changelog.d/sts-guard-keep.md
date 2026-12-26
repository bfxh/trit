### Added（真实 STS 束搜索的保持集硬约束）

- `sts_beam_loop` 新增 `--guard-keep off|train|all`：候选使指定保持集（baseline 判对的样本）任一回归就在真实目标评估前淘汰，报告记录 `guard_pairs`、`guard_rejects`、`final_guard_regressions`。`off` 与旧行为逐项一致；`train` 只保护 train 切分保持集（无 test 泄漏）；`all` 保护全量 1137 对保持集（含 test 标签，仅作 oracle 诊断）。
- 读数（seed 7/11/23、`train_ratio=4`、margin）：`train` 约束下 seed 7 保持 238/0 回归，seed 11 保持 242/2 回归（剩余回归均在 test 侧），seed 23 从 241/3 回归改善到 240/2 回归，top-1024 从 243/5 改善到 242/3；随机 top-256 seed 7 从 240/2 回归变为 238/0 回归证书通过。`all` 约束下所有配置证书通过：seed 11 242→240、seed 23 241→239、top-1024 243→239、top-4096 241→240，32 步 seed 7/11/23 为 237/239/237；top-256 耗时仍约 2.8 s，top-4096 5.0 s，全候选 8 步 37.0 s。
- 为守住模块行数预算，把策略训练/RNG 拆到 `sts_beam_loop/policy.rs`、候选保持集统计拆到 `sts_beam_loop/guard.rs`、CLI 解析拆到 `sts_beam_loop/cli.rs`、公共符号/判别拆到 `sts_beam_loop/math.rs`；更新模块预算与职责面台账。
- 更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（新增第 6 节，未证栏移至第 7 节）、`docs/research/WSP-RL-SUITE.md` 与 `docs/README.md` 索引。
