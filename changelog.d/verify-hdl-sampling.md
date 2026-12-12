### Added（trit-build：`--verify-hdl` 抽样，交互调试不再每次 531,441 行）

- 现象：`--verify-hdl` 的 iverilog 真仿真是外部事件驱动，12 变量 531,441 行全量要 8.06s；
  改一行表达式就要重跑全量，交互调试太慢。
- 改法：`TRIT_HDL_SAMPLE=N` 按 `ceil(rows/N)` 步长生成 `check_row` 抽样，末行不在步长落点时
  额外补检；不设置仍全量。抽样只作用于 HDL testbench，Rust 真值表照旧全量。
- 结构：testbench 渲染从 `hdl.rs` 拆到 `hdl/testbench.rs`；缓存命中后重建 tb 也读取同一环境变量。
- 读数（2 核 VM，release，12 变量 11 门）：全量 **8.06s**；`TRIT_HDL_SAMPLE=256`
  **0.286s（约 28×）**，实际检查 257 行（末行补检），manifest 仍记总行数 531,441。
- 测试：testbench 单测钉住 stride 与末行补检；集成测试用 27 行表达式断言
  `OK 6 of 27 rows (stride 6)`；模块预算 `debt=0`。
