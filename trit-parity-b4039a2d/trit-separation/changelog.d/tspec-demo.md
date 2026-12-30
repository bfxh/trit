### Added（`.tspec` 最小前端）

- 新增 `trit_ir::spec`：解析 `algebra` / `circuit` / `assert equiv` 三行语法，实参按形参替换后走同一条 IR + 全枚举复核。
- 示例 `crates/trit-ir/examples/maj3.tspec`（20 行）与可执行 `tspec_check`：`cargo run -p trit-ir --example tspec_check -- crates/trit-ir/examples/maj3.tspec`。
- 超过 8 个变量直接报错，不抽样；断言失败返回首条反例。
- 测试 4 条：示例 27 赋值、实参改名、反例、9 变量拒绝。
