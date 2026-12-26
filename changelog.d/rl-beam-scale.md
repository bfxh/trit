### Added（RL 束搜索预筛全扫描缩放基准）

- 新增 `crates/trit-wspace/examples/rl_beam_scale_bench.rs`：在逐任务 500 回合策略上扫描 `(beam_width, expand)`。5 seed：宽 held-out 4×16 为 6.55 ± 0.29、1/8 零失配；全候选 `expand=256` 下 4×256 降到 0.12 ± 0.00、7/8，16×256 达到 0.00 ± 0.00、8/8；同宽 4×256 为 0.25 ± 0.00、7/8，32×256 达到 0.00 ± 0.00、8/8。`32×256` 两个分组各 40/40 任务全部零失配。
- 确认 4.3 中宽网络零失配瓶颈是策略打分预筛截断，不是训练回合数或束宽。
- 更新 `docs/research/WSP-RL-SUITE.md`（新增 4.4 节、状态与未证栏）与 `docs/README.md`。
