### Added（wspace：`verify_plan` 的 Rust↔Lean 向量对拍）

- `lean_vectors` 新增 `plan` 段：用真实 `Net::new` / `Oracle::new` / `EditPlan` / `verify_plan` 生成 17 个 `PlanCase`（9 个接受、8 个拒绝），覆盖空计划、权重/偏置编辑、残差层与跳连、两层传播、2×2 行编辑，以及补丁不一致、改动数/行见证篡改、重复步骤、before 不一致、层行越界与 oracle 不匹配。
- `WspVectors.lean` 新增 `PlanCase` 与 `plan_verify_agree`，由 Lean `WSPPlanVerify.verifyPlan` 对同一组向量逐例 `decide`；`wsp_lean_align.py` 核对通过。
- `.github/lean-scope.txt` / `lean-pending.txt`：`plan/mod.rs` 进入证明域（仅 `compile_patch` / `verify_plan`），`plan/{candidates,gauge,lift,row,types}.rs` 继续留在 pending。
- `module_budget_baseline.json` 登记新文件 `examples/lean_vectors/plan.rs`；`lean_vectors.rs` / `scaffold.rs` 的行数保持在既有棘轮上限内。
