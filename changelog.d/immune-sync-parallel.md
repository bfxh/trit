### Added（`trit sync serve --threads N`：有界并发接连接，合并段仍串行）

- 新增 `sync::tcp::serve_parallel(&TcpListener, &Mutex<Journal>, Mode, max, threads)`：
  最多 `threads` 条连接同时在飞；**读帧与回帧在网络线程里，验签+合并+签名在账本锁内**，
  一个半开对端不会把整台端点卡成串行。合并段仍是串行的——账本时钟在 `&mut Journal` 上，
  这点没有放宽。
- 单条连接出错只打一行、不撂倒服务：并发端点被一个坏对端搞下线，比不并发更糟。
- `trit sync serve --threads N`（默认 1，即沿用旧串行路径）；`--once` 与 `--max` 语义不变，
  但 `max` 现在卡的是**接进来的连接数**——并发下拿「合并成功数」当循环条件会让 accept 多堵一次。
- `serve_forever` 与 `serve_parallel` 一起搬进 `keyring/serve/accept.rs`（`serve.rs` 顶到上限），
  `handle_stream` 与新的 `merge_frame` 留在 `serve.rs`，三种认证形态共用同一段合并逻辑。
- 新增 `tests/parallel_tcp.rs`：三个客户端同时拉，服务端三条增量一条不丢。
- `sync` 的四个参数解析单测搬到 `bin/trit/sync/tests.rs`，并补 `--threads` 默认值/坏值两条。

边界：`threads` 是硬上限，不做队列；超出的连接在内核 backlog 里等着。真要扛量得先把
`Journal` 换成「单写者 + 队列」，这次没动那层。
