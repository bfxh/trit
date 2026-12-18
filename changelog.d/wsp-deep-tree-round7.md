### Added（wspace：第七轮红队 R30–R31 深树栈安全与 handoff 收口）

- `GaugeRule` 的 `Display` / `Debug` / `Clone` / `PartialEq` / `Drop` 改为显式栈迭代实现（`gauge/rule_traits.rs`），手工深 `Seq` 不再在格式化、克隆、比较或析构时吃栈。
- `Script` 的 `Clone` / `PartialEq` / `Drop` 迭代化、`Debug` 限深截断，并在 `Script::run` 入口加入 `MAX_SCRIPT_DEPTH = 128` 深度守卫（`program/traits.rs`）；`ScriptReport::failed` 改为迭代实现。
- `wire/compose/script.rs` 拆出脚本线格式：`script_to_value` / `script_report_to_value` 迭代构造，`script_from_value` 复用同一深度守卫。
- 新增 `tests/redteam_round7.rs`（R30–R31），`docs/security/WSP-REDTEAM-STACK.md` 更新为 34 条；`WSP-HANDOFF.md` 清理 pending / softplus / `plan/**` 陈旧陈述，与当前 `lean-scope.txt` / `lean-pending.txt` 对齐。
