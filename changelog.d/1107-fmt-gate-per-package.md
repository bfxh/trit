### Fixed（self_update 的 fmt 门改逐包，绕开隔离副本的 os error 206）

- `scripts/self_update.py` 的 `cargo fmt --check` 门不再用 `cargo fmt --all -- --check`，改成 `cargo metadata` 取包名后逐包 `cargo fmt -p <包> -- --check`。`--all` 把所有包（含 `third_party` 路径依赖）拼进一次 cargo-fmt 调用，在 Windows 隔离副本的长根下会撞 `os error 206（文件名或扩展名太长）`，`--apply` 因此无法落地。
- 同一棵 32 字符根的树实测：`--all` 红（206），逐包 50/50 绿（A468/A469），覆盖面不变；门名字仍是 `cargo fmt --check`，读数改为「N 个包全绿」/「N/M 个包红：…」。
- 变异门新增一条（逐包红不汇总 ⇒ 报绿），已被 `fmt 红 ⇒ 门红判红` 夹具抓住。
