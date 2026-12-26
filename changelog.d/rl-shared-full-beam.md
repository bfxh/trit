### Added（共享策略 + 全候选预筛束搜索基准）

- 新增 `crates/trit-wspace/examples/rl_shared_full_bench.rs`：同一份 8000 回合共享策略配 `expand=256` 全候选束搜索，5 seed 下 `32×256` 在同宽与宽 held-out 均达到 0.00 ± 0.00、8/8 零失配（两个分组各 40/40 任务全部零失配），与逐任务 500 回合策略读数一致或更好。
- 确认采样预筛截断是 4.2 共享策略 4×16 零失配低的瓶颈；在全候选束搜索下共享策略无需逐任务训练即可达到 8/8。
- 更新 `docs/research/WSP-RL-SUITE.md`（新增 4.5 节、状态与未证栏）与 `docs/README.md`。
