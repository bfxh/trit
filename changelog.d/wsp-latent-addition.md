### Added（wspace 内部逻辑：#11 三位数加法隐性推理最小实验）

- `benchmarks/wsp-internal-logic` 新增 `addition.rs` 与 `--addition` 入口：手写 5 层三值加法网 `[73,75,75,66,56,28]`，输入/输出 unary 编码，隐藏层落出独立进位 `c1/c2/c3`。
- 声明域穷举读数：`D_out` 全部 1,000,000 对三位数输出 `diff=0`；`D_carry` 4096 对输入隐藏进位 `read_diff=0`，24,576 次强制进位干预 `intervention_diff=0`。
- 修复实验：故障行内 `repair` 单编辑恢复到 `D_out` / `D_carry` 输出全对，但补丁绕过了隐藏进位连线，修复后 `intervention_diff=1024`——记录“行为修复 ≠ 机制恢复”的负结果。
- 更新 `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md` §16、设计文档状态、benchmark README 与 `WSP-HANDOFF.md`（#11/#86 收口）。
