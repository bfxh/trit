### Fixed（wspace：第二十二轮红队 R89–R93 gauge 对齐带符号零与残差耦合、局部化残差输入、readout 调权架构与空行记录校验）

- 新增 `plan/gauge/row_match.rs`：`row_matches` 对 `bias_f32` 的比较改为与 `Layer::PartialEq` 同口径的 `a == b`，符号翻转产生 `-0.0` 时不再把合法的 `+0.0` 偏置行判成不匹配（R89）。
- `GaugeAlignment::apply` 现在按目标网络校验残差层必须方阵、`Q_l == Q_{l-1}`，并校验输出层 `Q` 恒等，拒绝把普通网络对齐的隐藏置换作用到残差网络上产生非等价网络（R90）。
- 新增 `localize/input.rs::layer_input`：`localize_row` 的自适应位置打分按真实前向逐步重放前层并叠加残差跳连 `sign(act + skip)`，不再直接用跳连前 `preactivation` 的符号（R91）。
- `tune::readout_loss` 补 `oracle.check_arch(net)?`，`TuneMetric::Readout` 在输出维度不一致时与其它指标一样返回 `Shape` 错误，而不是 `Ok(WeightTuning)`（R92）。
- 新增 `plan/row/verify.rs`：`verify_row_checks` 在遍历 `checks` 前先校验行号与权重长度，即使 `checks=[]` 也拒绝越界行号和错误权重长度（R93）。
- 新增 `tests/redteam_round22.rs`（R89–R93），红队测试 91 → 96；`scripts/mutants/trit-wspace.json` 469 → 476 条（新增 7 条逐条 caught，原 `pre-activation` 复核变异随 `verify_row_checks` 迁移到 `plan/row/verify.rs` 并继续 caught）；`module_budget_baseline.json` 登记 3 个新子模块与 `tests/redteam_round22.rs` 并收紧 `plan/gauge.rs` / `plan/row.rs`，`.github/lean-scope.txt` 补 `plan/gauge/**` / `plan/row/**`，并把 3 条旧 `test:plan_diagnostics` 变异目标名修正为实际聚合目标 `test:wspace_plan`，文档同步。
