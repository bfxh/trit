### Changed（CI：核实 sccache 命中并修复 Windows 接线）

- `docs/engineering/BUILD-PERF.md` §8 补上 2026-12-16 多平台 CI 的 `--show-stats` 实测：Ubuntu/macOS 可缓存请求分别 85/145 个全部命中、0 读写错误；同时也记录 1703/1600 个不可缓存请求（clippy/binary/多输入文件），确认 sccache 是 `rust-cache` 的补充而非替代。
- `.github/workflows/ci.yml` 的「接入 sccache（rustc 包装器）」步骤补 `shell: bash`：此前 Windows runner 默认 pwsh 不认 `$GITHUB_ENV`，导致 Windows job 的 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED` 根本没写入、`Compile requests` 恒为 0。
