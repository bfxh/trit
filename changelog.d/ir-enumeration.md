### Added（`trit-ir` 的第三条复核：有界全枚举）

- `Pipeline::run_verified` 此前只信 `trit-sat` + `trit-bdd` 两条求解器 oracle；现在每条 pass 在
  两条都通过后，再用**有界全枚举**复核：变量数 ≤ 8（`3^8 = 6561` 个赋值）时逐点比对
  `before` / `after` 的求值结果，不等价直接给出第一条反例（变量取值 + 两侧结果）。
- 枚举只调用 `Ir::eval`，不依赖 SAT/BDD，也不依赖 `to_expr`；变量数 > 8 时**跳过**，
  由前两条求解器兜底，不把“没枚举”伪装成“已验证”。
- 新文件 `crates/trit-ir/src/enumerate.rs`（145 行）：`truth_table`、`equivalent`、
  `MAX_ENUM_VARS`、`Counterexample`、`EnumError`；`eval_matrix` 从 `passes.rs` 迁入并原路径
  重导出（`passes.rs` 456 → 432 行，`lib.rs` 408 → 402 行）。
- `IrError::Counterexample` 新增：错误文案带具体反例，不再只有“某 oracle 判不等价”。
- 新增 `crates/trit-ir/tests/enumeration.rs`（4 条：真值表对齐 / 首条反例 / 9 变量拒绝 /
  常量无赋值）；`cargo test -p trit-ir` 12 + 4 条全绿。
- 变异：`ir: 枚举复核把不等价当等价`（`if left != right` → `if false`），本地
  `--only` 已 caught；`trit-ir` 台账 8 → 9 条。
- 文档：README / ROADMAP / `docs/engineering/VERIFICATION.md` 同步为“双求解器 + 有界枚举”，
  并在缺口清单里注明 IR 的 `eval` / `from_expr` 尚未进入 Verus/Lean 锚点。
