### Fixed（trit-immune 连接监听：handler panic 泄漏并发位，256 次后永久拒服）

- 原先 `live.fetch_sub` 写在 `handler(stream)` 之后：handler 一 panic、线程展开退出，归还永远不执行，占位只增不减；累计到 `MAX_CONN`（256）后监听循环把所有新连接都当「超上限」直接关掉。
- 抽出 `server/conn/guard.rs::run_guarded`：`catch_unwind` 包住 handler，正常返回与 panic 都走同一处 `fetch_sub`；panic 仍不向监听线程传播（与原先线程直接死掉等价）。
- 新增 `panic_still_releases_slot`：占位 1 → 让 handler panic → 断言回到 0；变异（去掉 catch）被这条测试钉住。
