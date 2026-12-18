### Changed（构建：trit-wspace 集成测试 target 按域合并，106 → 12）

- `crates/trit-wspace/Cargo.toml` 设 `autotests = false`，把顶层 `tests/*.rs` 按域在 `tests/groups/` 下合并成 9 个显式 `[[test]]` target；`lock` / `lock_age` / `lock_hardlink` 保留原 target 名。测试文件与断言不删改，nextest 测试总数保持 749（含 #1609 新增的 `redteam_round7` 2 条）。
- 同机独立空 target 实测 `cargo test -p trit-wspace --no-run --locked`（基线 b4039a2d）：干净构建 83.9s → 27.3s，target 3708.2 MB → 1656.9 MB，nextest suite 108 → 14，输出 exe 140 → 46；rebase 到 e3ea46cc 后实跑 `cargo nextest run -p trit-wspace --locked` 738 passed / 11 skipped。
- 文档复算命令改为新 target 名：`docs/research/MCP-HARDENING.md`、`docs/security/WSP-REDTEAM-STACK.md`、`docs/security/WSP-SEC-LOOP.md`；`BUILD-PERF.md` 新增 §17。
