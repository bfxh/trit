### Changed（`trit-wspace`：`Journal` 记架构，撤销前先比对）

- `Journal` 新增 `arch`（`Patch::apply` 时取 `net.arch()`）与 `Journal::arch()` / `try_undo`：目标网架构不一致返回 `Error::ArchMismatch`，且不改动目标网。此前 `undo` 直接 `layer_mut` 下标 + `set_trit(row, col)`——层号越界当场 panic，层号对得上但行列对不上则**静默写到错位置**。
- `Journal::undo` 签名不变，内部改成 `try_undo(...).expect(...)`；22 处调用点无需改动。
- `Journal` 的实现从 `edit.rs` 拆到 `edit/journal.rs`（`edit.rs` 275 → 265 行），`trit_wspace::Journal` 的引用路径不变。
- 新测 `tests/journal_arch.rs`：同架构撤销后整网逐位相等、三种异架构都返回 `ArchMismatch` 且拒绝时不留半改状态、`undo` 在异架构上 panic。变异条目「撤销不比对架构（写到错位置）」已登记并 caught。
