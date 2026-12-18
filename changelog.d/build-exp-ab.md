### Docs（构建实验：测试 debug=0 与本地 sccache A/B）

- `BUILD-PERF.md` 新增 §21：记录 `CARGO_PROFILE_TEST_DEBUG=0` 对 `trit-cli` 的 A/B（干净构建 68.7s→21.9s、target 410.3→313.3 MB、测试 exe 134.1→61.1 MB）及测试调试信息丢失的代价，默认 profile 不变。
- 记录本地 sccache 0.19.0 A/B：冷缓存 `-j 8` 失败、`-j 4` 续跑与热缓存 25.0s；默认 cargo 的 `cargo-drive-guard.exe` wrapper 无法无改造串联 sccache，结论是不设为本地默认。
