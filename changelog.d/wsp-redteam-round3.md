### trit-wspace 容器解析器第三轮红队（R13–R18）

- 分类混淆矩阵类别数封顶 1024，避免小工件触发 `classes²` 的 OOM 分配放大。
- `behavior_set` 与 `Oracle::sampled_behavior` 的采样数封顶 65_536，超限返回 `Wire` 错误。
- `ShardManifest::verify_texts` 的条数合计改用 `checked_add`，堵住 manifest `count` 溢出 panic。
- MCP `wsp_shard` 的 `start + limit` 改为 `saturating_add`，堵住分页溢出 panic。
- 检查点校验 `applied + rolled_back + skipped == entries` 且 `behavior_checked <= entries`，重放计数统一 `checked_add`。
- MCP `wsp_audit_shards` 增加检查点前缀校验：`shard` 不得超过分片数，且 `shard_count/entries/head` 必须与分片前缀一致。
- 新增 `crates/trit-wspace/tests/redteam_round3.rs` 6 条回归（红队总数 15 → 21），同步 `docs/security/WSP-REDTEAM-STACK.md`。
