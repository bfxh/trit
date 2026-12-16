### Fixed（变异门：`--files` 的覆盖口径）

- `--files` 只对 cargo 目标生效：CI 拼出的「脚本 + 任意 crate `.rs`」不再把 python/bash 目标的自变异整包过滤掉（原先脚本改动的几十条一条都不跑）。
- `--files` 选中的源码文件在登记表 0 条且本次选中 0 条 ⇒ 判红 `UNREGISTERED CHANGED FILES`，不再静默 `return 0`；同一批里还有别的条目在跑时只点名提醒，不判红。tests/benches/examples、EXEMPT 的包、删除型 PR 的已删文件不逼登记。
- 头部读数改成「选中数/全量数」（`trit-wspace=1/344`），不再把全量当成实际跑的条数。
- `.github/workflows/mutation.yml`：没有 rust 文件时不再把脚本目标一起清零——脚本/bash-only PR 的变异 job 不再整步跳过；crate 的 `Cargo.toml`/文档改动仍不跑整包（大 crate 300+ 条要 60+ 分钟），纯文档 PR 的 `pkgs` 为空，job 仍会跳过。
- 自测 156→167；本包自变异 45→50，50/50 全抓。
