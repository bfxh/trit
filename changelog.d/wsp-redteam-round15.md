### Fixed（wspace：第十五轮红队 R59–R62 WSPM 载荷覆盖、权重分片清单与验证集共享存储）

- WSPM blob 区间校验改由 `wspm/layout.rs` 执行，要求区间互不相交并严格铺满 `entries_end..payload_end`，拒绝前导间隙、相邻间隙与尾部未覆盖字节（R59）。
- `WeightManifest::from_json` 拒绝 `shard_rows=0`、零行分片与 `rows > shard_rows`，整数解析改 `usize::try_from` 并限制 shards 数组预分配；`join` 同样校验 `shard_rows` 与单片声明行数（R60）。
- `ShardHeader.oracles` 改为 `Vec<Arc<Value>>`，跨片与条目共享存储；`shard/oracles.rs` 用与 `Value` 相等语义一致的内容键驱动 `HashSet` / `HashMap`，替换 `Vec::contains` / `position` 的二次方查找并加单表与累计引用上限；`from_texts` 直接借用上一片有效表（R61）。
- `AuditLog` 增加私有 `oracle_cache`，`record_with_oracle` 命中缓存时复用已有 `Arc` 与根序号，`from_jsonl` 同步填充缓存并让重复内嵌验证集共享存储，消除逐条全表深比较与重复分配（R62）。
- 新增 `tests/redteam_round15.rs`（R59–R62），`docs/security/WSP-REDTEAM-STACK.md` 更新为 65 条，`WSP-HANDOFF.md` 同步。
