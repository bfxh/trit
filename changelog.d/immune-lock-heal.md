### Fixed（服务端取锁全走恢复路径：路由表里 27 处 `.expect("锁中毒")` 清零；危险门新增第 8 条规则）

- 新增 `server/locks.rs`：`rd()` / `wr()` 用 `unwrap_or_else(PoisonError::into_inner)` 取锁，中毒也照样取回内部值——与 `server/http.rs::handle` 入口的 `clear_poison()` 构成两层防线（一层清标志，一层不认标志）。
- `server/route.rs`（13 处）与 `fleet_server/routes.rs`（14 处）全部改走 `locks::rd/wr`，用限定路径调用（`super::locks::rd(journal)`、`crate::server::locks::rd(fleet)`），不新增 `use` 行，两个文件行数保持 322 / 384；`server.rs` 用「两行文档并一行」给 `pub(crate) mod locks;` 付账，仍 442 行。
- 效果：毒化不再能把服务端锁死。一次 handler panic 只让那一个连接断掉，后续请求照常 200（`tests/server_poison.rs` 已钉住这条端到端链路）。
- `scripts/hazard_gate.py` 新增规则 `lock-poison-expect`（`.lock()/.read()/.write().expect(..)`）：任何「锁上直接 expect」都要么给恢复路径、要么在 ALLOW 表登记为什么必须 fail-fast。现状只剩两处登记——`trit-build/src/parallel.rs`（3 处）与 `trit-immune/src/scheduler.rs`（2 处），理由同为「`scope` 内的局部锁，毒化随本次调用结束，worker panic 本来就会由 `thread::scope` 重抛」。
- 自审从 6 条反证加到 7 条：`bad_poison_expect.rs` 必须变红、`good_lock_recover.rs` 必须不红。`docs/security/HAZARD-POLICY.md` 规则表与放行清单同步更新。
- 本地门：`cargo test -p trit-immune --features full --lib server::` 16 passed（含 `locks::tests` 两条：中毒后读仍取回值、中毒后写仍可写且可见）、`--test server_poison` 2 passed、clippy `-D warnings`、`fmt --check`、`hazard_gate.py --self-test` ok + 全仓 findings 0、`module_budget.py` 零欠账、`test_surface.py` / `docs_hygiene.py` / `ci_integrity.py` 绿。
