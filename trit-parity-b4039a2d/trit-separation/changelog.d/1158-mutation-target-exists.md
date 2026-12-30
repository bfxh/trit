### Changed（变异门：`target` / `targets` 声明与等锁单列）

- 变异条目可声明 `target` / `targets`：`lib`、`test:<名>`、`bin:<名>`，裸名按 `tests/<名>.rs` 与 `src/bin/<名>.rs` 的文件事实推断。空串、双写、类型认不出、文件不存在都在 preflight 判红；声明后只编这些 target（`--lib` / `--test <名>` / `--bin <名>`），不再每次编整包。存在性按 `Cargo.toml` 的 `[[test]]` / `[[bin]]` 显式 `path` 认，自定义路径不会误判成「缺 tests/<名>.rs」。
- 声明 target 后，基线或变异跑出 0 个测试不再当「绿」或「存活」：基线报 `BASELINE NO TESTS`、变异报 `NO-OUTPUT`，两头都判红。多个 target 逐个跑基线，任意一个 0 条就判红（聚合 `ran_any` 会掩盖另一个 target 空跑）。
- `run_command` 从 `communicate(timeout=)` 改成边读边攒（原写法在进程退出前拿不到任何输出，看不见 cargo 那行等锁提示）。见到 `Blocking waiting for file lock` 起计，超过 `MUTANT_LOCK_GRACE_SECS`（默认 120 秒）杀整棵树，返回独立哨兵 `LOCK_WAIT_RC`，汇总里单列 `LOCK-WAIT` 并判红——等锁是「没结论」，既不算抓住也不算存活。
- 锁检测只对 cargo 开、按行首匹配：python/bash 自测输出里出现同样字样时不会被父门误杀（2026-11-06 门跑自己自测时真踩过）。
- `tally` 增加 `lock_waits` 口径；并行聚合的判决解析补 `LOCK-WAIT`；`docs/engineering/CI-CD.md` 排障表补 `LOCK-WAIT` 与 `BASELINE NO TESTS` 两行。
- 自测 193/193；门自身这一包 53 条自变异 53/53 全抓（新增 5 条覆盖 manifest path 与逐 target 基线）。
