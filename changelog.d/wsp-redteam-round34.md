### Fixed（wspace：第三十四轮红队 R143–R146 WSP3 RLE 绝对长度上限、稀疏缩放偏置判定、group=0 校验与 WSP1 arch 层数预检）

- `wsp3::rle_decode` 经新增 `wsp3/rle/guard.rs::output` 在预分配前拒绝 `expected > MAX_RAW_BYTES`（256 MiB），与 `from_wsp3` / `huffman_decode` 的绝对上限口径一致；直接公开调用不再能按 `130×input` 预留超限容量，空流与正常往返保持不变（R143）。
- 新增 `scale/keep.rs`，`scale_task_units` / `scale_task_layers` / `scale_task_rows_patterns` / `scale_task_blocks_patterns` / `scale_task_rows_map` / `scale_task_blocks_map` 的 `bias_f32` 保留判定改为只检查 `edits` / `scales` / `bias_f32` 中实际命中的条目：未命中任何任务差分的负系数或零系数规则不再清空稀疏 `bias_f32`；命中条目的 `λ<=0` 仍按既有语义丢弃 f32 偏置（R144）。
- 新增 `gptq/group.rs::checked_group`，`quantize_grouped`、`quantize_grouped_bits` 与 `LowRankResidual::build` 遇到 `group=0` 时返回 `Error::InvalidBlock { block: 0 }`，不再静默夹成 1；`group > cols` 仍按 `cols` 处理（R145）。
- 新增 `codec/guard.rs::layers`，`codec::from_wsp` 在 `Vec::with_capacity(sizes.len() - 1)` 前按每层至少四行加末尾两行预检 `arch` 声明层数与剩余有效行数，伪造超长 `arch` 行返回含“arch 声明”的 `Error::Parse`，不再先按声明层数大块预留（R146）。
- 新增 `tests/redteam_round34.rs`（R143–R146），红队测试 145 → 149（target 150 → 154）；`scripts/mutants/trit-wspace.json` 550 → 557 条（新增 7 条逐条 caught）。`codec/guard.rs`、`gptq/group.rs`、`scale/keep.rs`、`wsp3/rle/guard.rs` 与 `tests/redteam_round34.rs` 由 `module_budget.py --update` 登记（2821 文件全部有上限），`wsp3/rle.rs`（73 → 72）同步收紧。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`。
