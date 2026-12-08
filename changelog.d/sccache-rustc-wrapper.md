### Fixed（CI：sccache 真正接管 rustc）

- `sccache-action` 只装二进制并导出 `SCCACHE_PATH`，不接管 `cargo` 调用——此前 CI 日志长期是 `Compile requests 0`，缓存一次都没生效（`docs/engineering/BUILD-PERF.md §8`）。
- 在编译 job 里用 `$GITHUB_ENV` 设 `RUSTC_WRAPPER=sccache` 与 `SCCACHE_GHA_ENABLED=true`：作用域是本 job 后续所有步骤，且只在装了 sccache 的 job 生效；`CARGO_INCREMENTAL=0` 已在 workflow env，sccache 需要它才能缓存。
