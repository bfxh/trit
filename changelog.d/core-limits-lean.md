### trit-core limits 表达式预算与枚举上限 Lean 规格与 refinement

- 新增 `TritFormal.Spec.LimitsSpec` 与 `TritFormal.LimitsRefines`，为
  `crates/trit-core/src/limits.rs` 的 `check_expr` / `checked_pow3` /
  `check_vars` / `Limits::default` 建模显式栈状态机、`u64` 幂边界与变量预算。
- 证明 `check_expr` 成功当且仅当深度与节点数均不超预算、错误原因只在实际
  超限时出现、预算不足必返回错误；`checked_pow3` 满足 `3^n ≤ u64::MAX ↔ n ≤ 40`；
  `check_vars` 按去重变量数判定；`Limits::default()` 钉住默认常量。
- 新增矩阵条目 `trit-core-limits`（矩阵 33 项、0 pending）与
  `crates/trit-core/tests/core_limits_anchor.rs` 三个代码级锚点；把
  `crates/trit-core/src/limits.rs` 纳入 `.github/lean-scope.txt`。
- 规格反向变异扩到 65 条、choice-free 目标扩到 31 个证明模块；同步
  `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
