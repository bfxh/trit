### Fixed（trit-immune：同步 serve 的 accept 不再被一个 `EMFILE` 抬掉）

- `sync/tcp/keyring/serve/accept.rs` 的两个 accept 循环（串行 `serve_forever`、有界并发 `serve_parallel`）原来直接 `listener.accept()?`：`EMFILE`/`ENFILE`（fd 耗尽）这种**瞬时**错误会把整台常驻服务当场返回给调用方——运维端点被一个坏对端或者一次 fd 抖动搞下线，比不并发更糟。
- 新文件 `serve/accept/retry.rs`：`accept(listener)` 对 `Err` 退避重试（20ms × 最多 25 次 ≈ 0.5s），连续失败到上限才把最后一个错误交出去——既不会忙等，也不会"假活"（监听器真坏了照样如实返回）。两个循环改用 `accept(listener)?`。
- 用例：`transient_errors_are_retried_with_backoff` 用假 accept 一直返 `Err`，断言尝试次数恰为 `ACCEPT_RETRIES` 且总耗时 ≥ (N−1)×退避；`success_is_not_retried` 用真回环连接断言第一条就成功、不多试一次。
- 行数：`accept.rs` 92 保持上限（压缩两处注释腾出空间），`retry.rs` 新登记 72 行。变异 +1：`immune: 同步 serve 的 accept 只试一次（瞬时错误直接抬掉服务）`（`1..ACCEPT_RETRIES` → `1..1`）。
