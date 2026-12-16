### Added（`trit sync pull|serve`：帧认证同步终于有运维入口）

- 新增 `trit sync pull <addr>`：从对端拉一次并合并，复用 `pull_merge` / `pull_merge_with` /
  `pull_merge_ring` 三条路径；`trit sync serve <addr>` 常驻接连接（`--once` 只接一个、
  `--max N` 接够 N 个就退）。
- 认证三选一：不给（明文，只建议回环/内网）、`--psk-hex` / `--psk-file`（单 PSK）、
  `--ring-file`（密钥环，能验退役钥签的帧 ⇒ 不停机轮换）。两套同时给直接报错，不猜。
- 环文件是纯文本：`primary <hex>` 恰一行、`retired <hex>` 任意行、`#` 注释。
  轮换就是改这个文件再重启 serve，diff 里谁进谁出一眼可见。
- 新增 `sync::tcp::serve_forever(&TcpListener, &mut Journal, Mode, max)` 与
  `sync::tcp::Mode`（`Open` / `Psk` / `Ring`）：三种认证共用一条连接处理路径，
  `serve_merge_ring` 改成它的薄封装。`max == 0` 表一直转到被中断。
- 对端验签失败会直接断连、不回错误帧，客户端原先只报 `failed to fill whole buffer`；
  现在翻成「对端没回帧（多半是验签失败被拒，或对端不是本协议）」。
- `cmd_lock` 拆到 `bin/trit/lock.rs`（`bin/trit.rs` 顶到行数上限，纯拆分、行为不变）。

边界：串行接连接，不做并发——账本时钟在 `&mut Journal` 上，并发接会抢同一个时钟；
同步是低频运维动作，串行足够且合并语义好讲。`--ring-file` 里的钥是明文，文件权限自负。
