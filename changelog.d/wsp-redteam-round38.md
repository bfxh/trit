### Fixed（wspace：第三十八轮红队 R159–R161 Layer::from_f32 三值化边界、ShardReplay 检查点状态自洽与 GPTQ absmean 空形状校验）

- 复用 `safetensors/quant.rs` 的行 absmean 三值化实现到公开 `Layer::from_f32`：先逐元素拒绝非有限权重与偏置并返回含行列下标 / “非有限值不能三值化”的 `Error::Wire`；行绝对值和保持 f32 快路径，溢出时改用 f64 均值后回退 f32，`[f32::MAX, f32::MAX]` 等合法有限大权重不再得到非有限 scale 而被 `InvalidScale` 拒绝，`Net::from_f32` 同步受益（R159）。
- 新增 `shard/resume.rs`：`ShardReplay::push` 在消费下一分片前校验直接构造检查点携带的状态不变量，包括 oracle 表数量与逐项合法性、`shard=0` 要求 `entries=0` / 创世链头 / 空计数与空表、`shard>0` 要求 `entries >= shard`、`applied + rolled_back + skipped == entries` 且 `behavior_checked <= entries`，错误返回含“检查点”的 `Error::Audit`（R160）。
- `gptq::absmean` 补齐与 `quantize_grouped` / `quantize_grouped_bits` / `Weights::to_layer_with_bias` 一致的空形状校验：`rows == 0 || cols == 0` 返回 `Error::EmptyLayer`，不再对空行 / 零行矩阵返回成功结果（R161）。
- 新增 `tests/redteam_round38.rs`（3 条集成回归）；红队目标测试 164 → 167。`scripts/mutants/trit-wspace.json` 573 → 576 条（新增 3 条逐条 caught，2 条 `ShardReplay::push` 旧变异随格式化迁移锚点后重新 caught）。`shard/resume.rs` 与 `tests/redteam_round38.rs` 由 `module_budget.py --update` 登记（2842 文件全部有上限），`net.rs`（665 → 648）同步收紧。本轮无 Lean 模型/向量改动；`net.rs` 属证明域，`lean_proof_triple`、`wsp_lean_align` 与 `lake build` 复核通过。
