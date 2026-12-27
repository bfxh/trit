### Fixed（wspace：第十三轮红队 R51–R54 WSPM 条目契约、元数据与二次方去重）

- `wspm/check.rs` 新增单层网络与 blob 魔数校验：`wspm::pack` 拒绝多层网络，`wspm::unpack` 拒绝含多层 blob 的容器（R51）。
- `wspm::pack` 解析 bias 引用时拒绝指向自身的目标，与 `unpack` 的“引用了自己”错误保持一致（R52）。
- `wspm::unpack` 在解码前比对 `entry.method` 与 blob 的 `WSP2/WSP3/WSP4` 魔数，伪造格式元数据被拒绝（R53）。
- `wspm::pack` / `wspm::unpack` 与 `cli_wspm::pack` 的名称查重、bias 解析改用 `HashMap` / `HashSet`，消除大条目表上的二次方扫描（R54）。
- 新增 `tests/redteam_round13.rs` 与 `tests/redteam_round13_cli.rs`（R51–R54），`docs/security/WSP-REDTEAM-STACK.md` 更新为 57 条，`WSP-HANDOFF.md` 同步。
