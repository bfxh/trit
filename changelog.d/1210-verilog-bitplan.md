### Changed（Verilog 真值表与电路分析位并行、CI 门禁登记）

- `trit-circuit` 新增 `simulate_output` / `simulate_outputs` 与 `NamedTable`：按 64 行一块把信号压成
  `pos` / `neg` 两根位平面，一次 `validate` + 一次 Kahn 拓扑排序，9 项 LUT 编译一次。
- `trit-build::verilog::load` 与 `cross_check` 改用位并行表；表达式侧走 `bitplan::table`，不再逐行建
  `Assignment`。`topological_order` 从 O(n²) 串比较改成 Kahn。
- `trit-circuit::analyze` 的 3ⁿ 输出域枚举与 `detect_faults` 逐故障仿真也改用 64 行位并行：
  `output_domains` 按块聚合逐输出取值域与 X 行数，`detect_faults_bitplan` 按块比较基线与 stuck-at
  注入，witness 仍取 mask 升序的第一个区分向量。
- 职责面台账登记 `crates/trit-circuit/src/circuit/sim/table.rs` 的 5 个新类型/impl；verilog 对拍变异
  锚点随 `wanted` 变量更新，拓扑序变异锚点随 Kahn 实现更新，避免变异门 preflight / 登记表体检判红。
- `sim/table.rs` 超出模块预算，按“拆文件、别抬台账”拆成 `sim/table/{analysis,eval,ternary}.rs`；
  `sim.rs`、`tests.rs` 回到各自上限内，`module_budget_baseline` 只登记新文件并收紧既有上限。
- 读数：Verilog 8 输入 / 256 门 4.97s → 0.011s；10/256 45.38s → 0.017s；12/128 未跑完 → 0.061s。
  电路分析 12 输入 / 32 门（release，3/10 次迭代）：`analyze` 2.59s → 48.2ms，`analyze_faults`
  94.8ms → 22.0ms。
