### Fixed（`pull` 客户端终于有读/写超时：半开对端不再把同步卡死）

- 客户端这支一直没设网络限时：服务端验签失败会直接断连、正常能看到 EOF，但只要对端接住
  连接就不吭声，`read_frame` 会一直等下去——`pull` 就永久挂在那里。
- 新增 `sync/tcp/timeout.rs`：`connect(addr)` 连上即设 30s 读/写限时，`harden(&stream)`
  给 serve 侧 accept 之后的连接用；`IO_TIMEOUT_SECS` 导出成常量，客户端与服务端同一条口径。
- `pull_merge_with` / `pull_merge_ring` 改走 `timeout::connect`；`serve_merge_with` 与
  `serve_parallel` 的超时设置收敛到 `timeout::harden`，不再各写一遍 30。
- 新增两条测试：`connect` 之后读/写限时确实被设上；对端接住却不回帧时 `read_frame`
  报超时而不是永久等（限时压到 50ms，真挂住会变成测试超时）。

边界：30s 是单次合并的口径，不是整场同步的预算——多轮拉取各算各的。
