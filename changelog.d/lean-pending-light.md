### trit-ir skeleton 与 trit-ops shape/quant/pool 轻量 Lean 规格与 refinement

- 新增 `TritFormal.Spec.SkeletonSpec` / `SkeletonRefines`，为
  `crates/trit-ir/src/skeleton.rs` 的节点表头行解析、`var`/`const`/`not` 与其余算子
  行渲染及 `;` 拼接建模；新增 `crates/trit-ir/tests/skeleton_anchor.rs` 三个锚点，
  对拍真实节点表规范化、截断/缺列/多余列边界与 Rust 词法边界。
- 新增 `TritFormal.Spec.ShapeSpec` / `ShapeRefines`，为
  `crates/trit-ops/src/shape.rs` 的 `gemv_f32`/`gemv_q4` 形状守卫、`arg_usize` /
  `arg_pair` 首现语义与 `check_bench_args` 建模；新增
  `crates/trit-ops/tests/lean_shape_anchor.rs` 三个锚点，对拍真实 panic 守卫、
  乘积上限与 usize 词法边界。
- 新增 `TritFormal.Spec.QuantSpec` / `QuantRefines`，为
  `crates/trit-ops/src/quant.rs` 的 `quantize_with_report` 残差平方和/原值平方和/
  零计数与退化回退建模；新增 `crates/trit-ops/tests/lean_quant_anchor.rs` 两个锚点，
  对拍真实误差报告与空输入/全零回退。
- 新增 `TritFormal.Spec.PoolSpec` / `PoolRefines`，为
  `crates/trit-ops/src/pool.rs` 的 `Pool::new` 线程钳制与 `Pool::run` 顶层调度状态机
  （单线程直调、派发集合、嵌套/残留 job/主线程/worker panic 优先级与状态复位）建模；
  新增 `crates/trit-ops/tests/lean_pool_anchor.rs` 三个锚点，对拍真实派发、主线程
  panic 与 worker panic 传播及复用。
- 新增矩阵条目 `trit-ir-skeleton`、`trit-ops-shape`、`trit-ops-quant-report`、
  `trit-ops-pool-run`（矩阵 38 项、0 pending）；把四个源路径纳入
  `.github/lean-scope.txt`，从 `.github/lean-pending.txt` 清掉对应四行（余 14 条），
  规格反向变异扩到 77 条、choice-free 目标扩到 36 个证明模块（
  `QuantRefines` 严格只依赖 `{propext, Quot.sound}`）；同步
  `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
