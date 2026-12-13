### Added（workflow YAML 语法进必需门）

- `ci integrity` 加一步 `Workflows parse (YAML syntax)`：ruby/Psych 解析 `.github/workflows/*`，语法坏直接红。
- 起因：#1339 把未加引号的 `server::` 写进 tsan.yml，main 上每次 0 秒失败。
