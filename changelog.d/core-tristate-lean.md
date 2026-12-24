### trit-core tristate 三态总线与多驱动解析 Lean 规格与 refinement

- 新增 `TritFormal.Spec.TriStateSpec` 与 `TritFormal.TriStateRefines`，为
  `crates/trit-core/src/tristate.rs` 的 `resolve` / `resolve_all` / 字符与三值转换 /
  `TriStateDriver::output` / `resolve_drivers` / `TriStateBus::resolve` 建模。
- 证明高阻单位元、相反电平冲突左右顺序、`resolve_all` 首冲突、驱动器未使能隔离、
  多驱动按非高阻数量 ≥2 判冲突（同值双驱动也算）并收集全部冲突 lane，以及双总线
  宽度检查与逐 lane 首冲突契约。
- 新增矩阵条目 `trit-core-tristate`（矩阵 34 项、0 pending）与
  `crates/trit-core/tests/core_tristate_anchor.rs` 三个代码级锚点；把
  `crates/trit-core/src/tristate.rs` 纳入 `.github/lean-scope.txt`。
- 规格反向变异扩到 69 条、choice-free 目标扩到 32 个证明模块；同步
  `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
