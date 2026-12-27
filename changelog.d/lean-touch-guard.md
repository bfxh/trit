### Added（Lean 证明面触碰守卫）

- 新增 `scripts/lean_touch_guard.py` 与 `.github/lean-touch-protected.txt`/`.github/lean-developers.txt`：
  相对基准核验 Lean 证明面是否被触碰；触碰即写追加式哈希链审计日志、告警 JSON 与 GitHub
  annotation/step summary，未授权时判红；白名单开发者 + 显式理由（本地环境变量或 PR
  `lean-touch-approved` 标签）才放行且仍留痕。
- `lean.yml` 接入守卫自测、清单体检与主检查并上传审计 artifact；`scripts/hooks.py` 的
  pre-commit 拦截暂存区越权触碰；`scripts/self_update.py` 登记对齐豁免；补变异门
  （`scripts/mutants/scripts__lean_touch_guard.py.json`，8/8 抓住）、文档
  `docs/engineering/LEAN-TOUCH-GUARD.md` 与 `hooks.py` 自测 `core.hooksPath` 隔离。
