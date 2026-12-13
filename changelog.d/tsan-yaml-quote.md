### Fixed（tsan.yml 的 `server::` 加引号）

- `run` 值里的 `server::` 未加引号会让 YAML 解析失败，tsan 工作流在 main 上每次 0 秒红；改成整串加引号，step 名里的 `::` 也去掉。
- 用 PyYAML 复核 `.github/workflows/*.yml` 全部可解析。
