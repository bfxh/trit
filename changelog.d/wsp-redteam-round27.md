### Fixed（wspace：第二十七轮红队 R114–R118 残差与 GPTQ 立方计算量护栏、证书拓扑与完整状态哈希、分析与解释全候选筛选护栏）

- `LowRankResidual::build` 新增 `residual/guard.rs` 计算量护栏：按 `SWEEPS·min(rows,cols)³ + rows·cols·min(rows,cols) + rows·cols·rank` 估算 Jacobi 全分解、Gram 构造与两侧投影的工作量，超过 `MAX_RESIDUAL_WORK = 2_000_000_000` 返回 `Error::Wire`，在分配残差/Gram/投影向量前拒绝 512 维以上合法形状的立方 CPU 放大（R114）。
- GPTQ 的 `quantize_grouped` 与 `quantize_grouped_bits` 共用 `gptq/inverse/guard.rs::check_work`：按 `2·cols³ + rows·cols²` 估算 Gauss-Jordan 求逆与逐列补偿，超过 `MAX_GPTQ_WORK = 2_000_000_000` 返回 `Error::Wire`，保留 768 列合法量化路径并挡住 1024 列以上的立方爆炸（R115）。
- `certify_nets` / `apply_and_certify` 改调 `Net::check_same_topology`，除形状外还拒绝逐层 residual 跳连标志不一致的工件，不再让“同 arch、不同拓扑”的网络出证书（R116）。
- `Certificate::base_state` / `edited_state` 改存 `codec::checksum` 完整工件校验和，覆盖 `scale` 与 `bias_f32`；仅改 f32 读数的证书不再出现前后状态相同的盲区（R117）。
- `analyze` / `analyze_pairs` / `analyze_triples` / `explain_sample` 在调用 `repair::candidates` 物化全部点编辑前执行 `analyze/work.rs::check_candidate_work`（经 `prepare`）：按 `2·参数量 × 参数量 × 样本数` 估算全候选克隆/前向工作量，超过 `MAX_CANDIDATE_SCREEN_WORK = 100_000_000` 返回 `Error::Wire`（R118）。
- 新增 `tests/redteam_round27.rs`（R114–R118），红队测试 116 → 121（实际 target 121 → 126）；`scripts/mutants/trit-wspace.json` 507 → 514 条（新增 7 条逐条 caught）；`module_budget_baseline.json` 登记 `src/residual/guard.rs`、`src/gptq/inverse/guard.rs`、`src/analyze/work.rs`、`tests/redteam_round27.rs` 并收紧改动文件上限。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有证明。
