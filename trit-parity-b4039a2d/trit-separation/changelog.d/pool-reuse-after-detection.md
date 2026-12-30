### Test（安全网触发后池仍可用：自锁 / 跨池成环的 panic 不许把锁或作业槽留在脏状态）

- 新增 `crates/trit-ops/tests/pool_reuse_after_detection.rs`（两条用例，各带 15s 看门狗）：同池自锁被拦下后同一个池必须还能 `run`；跨池成环被判死后两个池都必须还能 `run`。此前只断言「会 panic」，没断言「panic 之后池还能用」——把挂死换成了永久不可用，也算失败。
- 变异 +1（`run` 收尾不从作业槽取走）：本地 `caught`，下一次 `run` 撞上「池里残留了未清理的作业」即判红。条目声明 `target: test:pool_reuse_after_detection`，免得门为一条集成用例把整个包的测试目标都编一遍。
- miri / tsan / asan 各加一步 `--test pool_reuse_after_detection`：这条同时压 `run_lock` 的释放与作业槽里那个 `Arc` 的放行，正是 panic 展开路径最容易漏的地方。
- 顺带删掉行数台账里 `crates/trit-ops/src/pool/spawn.rs` 的僵尸条目（文件在 #1386 已删）。
