### Changed（架构门禁：多语言模块预算 + 职责面计数纠偏）

- `scripts/module_budget.py` 的 800 行预算从只扫 `.rs` 扩到 `SOURCE_SUFFIXES` 多语言源码（`.py/.lean/.sh/.ps1/.mjs/.ts/.c/.h/.go/.v/.sv/.wgsl` 等），同一本只降不升台账；存量超限文件登记为 `DEBT` 冻结，新文件超 800 行仍拒绝登记。自测补了多语言登记、新语言超预算拒绝、存量债务不可增长三类反证（33/33）。
- `crates/trit-policy/tests/god_object_surface.rs` 先做词法清洗再计职责面：注释/字符串/字符字面量里的花括号不再干扰块深度（此前测试里的模板字符串会被当成真实类型/impl 登记，并可能让整段源码漏扫）；同一类型的多个 `impl` 块改为**累加** pub fn 数（此前取每块最大值，拆 impl 块可绕过）；补 `pub const/unsafe/extern fn` 与单元/元组结构体不吞后续项的回归反证；新类型首次登记上限从 32 收紧到 16，存量按真实计数重播台账并冻结。
- 修正过期文档/注释：`docs/specs/FRONTIER.md` 的职责面条目统计（旧正文写死 1634 个条目 / p95=10，实际台账 3330 个条目 / p95=8）改为直接指向 `scripts/god_object_surface.json`；`docs/positioning/DESIGN.md` 的实验层 crate 计数与磁盘介质实测行数、`docs/engineering/GIT-LOW-CONFLICT.md` 的 3000 行口径、`scripts/merge_gate.py` 的 2900 行旧注释同步修正。
