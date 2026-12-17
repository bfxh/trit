### trit-wspace 容器解析器第二轮红队（R7–R12）

- WSP4 `canonical_codes` 改用 `u64` 计算码字，修掉码长 32 的移位溢出/绕过 Kraft 问题。
- WSP2 索引 JSON 块偏移校验改用 `checked_add`，堵住 `trits_offset + first` 溢出 panic。
- 分片解析的 `count` 预分配封顶 1024（最终仍精确核对条数），并修 `oracle_parent + 1` 溢出。
- CLI `task-scale` 与 MCP `task_scale` 的展示总数改用 `block_size.max(1)` 计算，避免 `div_ceil(0)` 除零；0 仍由 `scale_task_blocks` 返回结构化错误。
- JSON 验证集三值数字解析先用 `i8::try_from` 再转 `Trit`，不再把 257 等值截断成 +1。
- 新增 `crates/trit-wspace/tests/redteam_round2.rs` 6 条回归（与 `redteam.rs` 合计 9 → 15 条），同步 `docs/security/WSP-REDTEAM-STACK.md`。
