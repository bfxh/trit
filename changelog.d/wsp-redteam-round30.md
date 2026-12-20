### Fixed（wspace：第三十轮红队 R127–R130 bias_f32 在补丁事实 / 任务向量 / 合并 / 移植中的语义边界）

- `certify::patch_facts` 的 noop 判定补齐 `bias_f32`：`SetBias` 即使三值偏置不变也会整层清空 `bias_f32`；`NegateRow` 对全零三值行仍会翻转 `bias_f32` 符号；`SwapRows` 还需比较被交换行的 `bias_f32` 位模式；三类改动不再被误报为空操作（R127）。
- `TaskVector::apply` 在应用差量编辑（`SetBias` 会清空整层 `bias_f32`）后先恢复基准的 `bias_f32`，再套用稀疏 `bias_f32` 差分，修复“改三值偏置但保留原幅度”的 base→tuned 往返丢失 `bias_f32`（R128）。
- `merge_tasks` 与 `merge_tasks_weighted` 在投票产生 `SetBias` 后同样先恢复基准 `bias_f32` 再应用合并差分，修复平票/一致票清空整层 `bias_f32` 时把未变化的幅度行一起丢掉（R129）。
- `transplant_units` 对源或目标当前层带 `bias_f32` 的情况返回含“f32 偏置层不支持单元移植”的 `Error::Wire`，与残差层移植拒绝一致，避免 `SetBias` 静默清空目标层其它行的 f32 偏置或丢失源单元幅度（R130）。
- `copy_bias_f32` 改为 `pub(crate)` 供任务向量/合并复用；新增 `tests/redteam_round30.rs`（R127–R130），红队测试 129 → 133（target 134 → 138）；`scripts/mutants/trit-wspace.json` 528 → 535 条（新增 7 条逐条 caught，并迁移 `wspace-scale: 合并不应用 scale` 与 `wspace: transplant 只查形状不查残差拓扑` 锚点）。`module_budget_baseline.json` 登记 `tests/redteam_round30.rs` 并收紧 `transplant.rs`。本轮无 Lean 模型/向量改动，上述路径均不在 `.github/lean-scope.txt`。
