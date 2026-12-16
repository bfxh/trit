### Changed（`trit-wspace`：`Journal` 记内容校验和，撤销前拦下漂移）

- `Journal` 新增 `after`（`apply` 之后的 `codec::checksum`，经 `Journal::capture` 生成）与 `after()` 访问器。`try_undo` 现在先比架构、再比内容：同架构但 `apply` 之后被别的补丁改过时返回 `Error::Audit`（消息带两端校验和），且不改动目标网。此前只比架构，那种情况下撤销会把旧值写回，调用方的编辑静默消失。
- 嵌套用法仍成立：`apply A` → `apply B` → 撤 B → 撤 A 回到最初；`tests/journal_drift.rs` 专门钉住这条，避免守卫误伤正常流程。
- 撤销入口拆到 `edit/journal/checked.rs`（`journal.rs` 41 行 / `checked.rs` 51 行），`trit_wspace::Journal` 的引用路径不变。
- 测试：`tests/journal_drift.rs`（漂移被拒、孪生网被拒、嵌套撤销、`undo` panic）。变异条目「撤销不比对内容（旧值盖掉别人的编辑）」已登记并 caught。
