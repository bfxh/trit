### Added（发版体积门：三平台 `dist` 产物上限与构建耗时记录）

- 新增 `scripts/release_size.py` 与 `scripts/release_size_baseline.json`：记录未压缩二进制、压缩归档与构建耗时；二进制超过基线即失败，归档超基线先告警、超出 4 KiB 压缩抖动容差才失败，构建耗时超过基线 1.5 倍只告警。
- `release.yml` 三平台构建计时并在打包后跑体积门，报告写入 `artifacts/release-size-<asset>.json` 作为 artifact 保留 7 天（不进入 Release 资产）；`ci.yml` 的 release-preflight 与 `release.yml` 的 guard 均跑自测和基线校验。
- `BUILD-PERF.md` §10.3 与 `CI-CD.md` §4.3 记录口径和有意增长时的 `record` 更新流程。
