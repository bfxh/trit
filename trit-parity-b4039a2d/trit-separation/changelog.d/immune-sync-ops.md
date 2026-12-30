### Fixed（合并内核按写者 id 分命名空间，复制账本的两端会撞桶）

`merge_with_bases` 用**写者 id** 给「自有 spawn 的本地 id」分桶。CLI 一律 `open_as(path, 0)`
看不出来；但边缘机的账本是从主库复制来的，写者 id 天然相同——两份流 `own_local.insert` 互相
覆盖，`RECORD` 引用的 spawn 局部 id 被改写成错的全局 id，条目直接判进隔离区。

新加的三客户端并发增量测试把它撞出来了（本机写出 `RECORD 2`、主库是 `RECORD 3`）。改成按
**副本标号**（`replicas.iter().enumerate()`）记，与写者 id 无关；v1 全量路径（`pull_merge_with`
/`merge_into`/`anti_entropy`）共用同一个内核，一并修好。

### Added（并发与共写者回归 + 同步运维手册）

- `tests/delta_parallel.rs`：3 个客户端并发走增量，各自两轮 `[4, 0]`；断言服务端账本逐字节
  不变、三份副本逐字节一致。
- `tests/merge_same_writer.rs`：两个副本共用写者 id，`anti_entropy` 后不留隔离条目、两边日志
  逐字节一致、三条 `RECORD` 指向三个不同节点。不碰帧，直接打合并内核。
- `docs/security/SYNC-OPS.md`：三种角色（主库/边缘机/探针）、常用命令、认证三档与环文件、
  帧版本与水位、PSK 三段轮换、排障表（含退出码 0/1/3）、边界与相关测试。
