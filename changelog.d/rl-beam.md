### Added（RL 束搜索与策略打分预筛）

- 新增 `learned::rl_beam`：`RlBeamConfig { horizon, beam_width, expand }`、`RlBeamPlan { plan, expanded, oracle_calls, beam_width }` 与 `plan_rl_beam`；每层用策略打分预筛候选，再用真实 `Oracle::loss` 排序保留束宽，遇到零失配提前停止。
- 新增 `crates/trit-wspace/examples/rl_beam_bench.rs`：同一跨任务共享策略对照贪心与 `2×4 / 4×8 / 4×16 / 8×8` 束搜索；5 seed 读数：同宽 held-out 贪心 14.30 → **6.55 ± 0.27**（零失配 1/8，逐任务 6.00/4/8），宽 held-out 20.50 → **12.68 ± 0.27**（仍 0/8，逐任务 12.125）；8 任务推理 4.8–7.1 ms。
- 新增 `tests/rl_beam.rs`：覆盖 `beam_width=1, expand=1` 与贪心逐字段一致、逐步真实 oracle 重放、不劣于贪心、不修改任务网络、开销计数、非法配置与零失配早停。
- 更新 `docs/research/WSP-RL-SUITE.md` 与 `docs/README.md`。
