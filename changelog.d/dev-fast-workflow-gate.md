### Changed（开发体验：dev.py fast 为 workflow 改动补完整性门）

- `scripts/dev.py` 的 `fast` 模式新增 `.github/workflows/**` 改动触发 `workflow-gates`，运行 `scripts/ci_integrity.py`；纯 workflow 改动时可跳过 Rust 门但不空跑，混合改动按 docs → test-surface → workflow 顺序先跑 Python 门。
- 自测 19 项并补对应脚本变异（合入 verify-tools 后共 20 项 / 10 变异，10/10）；`docs/engineering/BUILD-PERF.md` §13 同步更新。
