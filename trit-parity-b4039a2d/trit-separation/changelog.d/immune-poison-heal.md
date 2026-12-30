### Fixed（HTTP 服务端锁中毒自愈：一次持锁 panic 不再等于永久静默 DoS）

- `server/http.rs::handle` 在每个请求入口先 `RwLock::clear_poison()`（std 1.77+）：某个 handler 在持锁时 panic，`guard::run_guarded` 会把 panic 吞掉、连接静默断开，锁从此永久中毒——此后 `server/route.rs`、`fleet_server/routes.rs` 的 27 处 `.expect("锁中毒")` 在每个请求上都 panic，服务端只剩“能 accept 但永不回包”。解毒后中毒的下一请求即为 200。
- 单仓与 fleet 共用同一条 `http::handle`，一处解毒覆盖两套路由表；`scheduler` 的 `Mutex` 侧仍是 fail-fast（进程内调度器不对外暴露请求面），未在本 PR 内改。
- 新增 `tests/server_poison.rs`：构造真中毒的 `Arc<RwLock<Journal>>` 注入 `Server::from_shared`，断言读端点连续 4 次 200、写端点（带 PSK）仍 200 入账。已做变异验证——去掉 `clear_poison()` 后两条用例全红。
- `server/http.rs` 行数仍为 51（文档两行并一行付账）；全仓 `hazard_gate.py` findings 0、`module_budget.py` 零欠账。
