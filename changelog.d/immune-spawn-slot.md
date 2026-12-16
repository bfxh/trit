### Fixed（`conn::serve`：线程起不来时归还并发位，不再 256 次 spawn 失败后永久拒连）

- `server/conn.rs` 里的 `admit` 先 `fetch_add` 占位，随后 `std::thread::spawn` 起线程。问题有两层：`std::thread::spawn` **失败会 panic**，panic 直接掀掉整个 `accept` 循环（服务端彻底停服）；就算只是失败，占的并发位也没人还——256 次之后 `admit` 永久返回 `false`，新连接一律被丢。
- 改用 `std::thread::Builder::spawn`（只返回 `io::Result`，不 panic），并把归还逻辑收进 `account()`：`Err` 就 `live.fetch_sub(1, SeqCst)`，同时 `sleep(REQUEST_WAIT/1000)`（15ms）退避，避免真起不来时把 accept 循环烧成忙等。
- 为了在零余量的 63 行文件里动刀，把监听循环整体拆到 `server/conn/listen.rs`（新文件），`conn.rs` 只留常量、`admit` 与 `mod` 声明：63 行 → 41 行，棘轮自动收紧到 41；`listen.rs` 新登记 68 行。
- 新增两条单测：`spawn_failure_returns_the_slot`（注入 `Err(io::Error::other(..))`，断言并发位从 1 回到 0）、`successful_spawn_keeps_the_slot`（`Ok` 不得提前扣减，归还由被起的线程自己做）。
- 补变异条目「线程起不来不归还并发位」：删掉 `fetch_sub`，`spawn_failure_returns_the_slot` 必须抓住（本地 `--only` 复跑 caught）。
- 本地门：`cargo test -p trit-immune --features full --lib` 148 passed（`server::conn::*` 4 条全绿）、clippy `-D warnings`、`cargo fmt --check`、`hazard_gate.py` findings 0、`module_budget.py` 2445 文件零欠账、`test_surface.py` / `docs_hygiene.py` 绿。
