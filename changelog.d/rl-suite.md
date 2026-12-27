### Added（跨任务强化学习提议器）

- 新增 `learned::rl_suite`：`RlTask`、`train_rl_suite`、`evaluate_rl_tasks`、`RlSuiteReport` / `RlTaskEval`；多任务轮转共享同一份 16 维线性 softmax 策略，复用 `learned::rl` 的 rollout/REINFORCE 原语。
- 新增 `crates/trit-wspace/examples/rl_suite_bench.rs`：8 个 4→8→1 训练任务 + 8 个同宽 held-out + 8 个 4→12→1 held-out，对照零策略、随机策略、共享策略与逐任务测试时训练。
- 5 seed 读数（8000 回合共享训练）：同宽 held-out 平均失配 16.875→14.30（0/8 零失配，逐任务 4/8）；宽 held-out 18.875→20.50（负迁移）；零失配训练任务 1/8；共享训练约 0.79 s/次。
- 新增 `tests/rl_suite.rs` 覆盖确定性、JSON 往返、held-out 不改任务网络、真实 oracle 一致性与错误路径。
- 文档新增 `docs/research/WSP-RL-SUITE.md` 并登记 `docs/README.md`。
