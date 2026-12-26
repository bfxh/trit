### Changed（模块预算债务清零：gitflow 按职责拆为十段）

- `scripts/gitflow.py` 5581 → 83 行：保留原 docstring / imports / 常量与 `merge_gate` 引导，
  其余按顶层定义顺序拆入 `scripts/gitflow_parts/` 十个分文件（167–794 行，全部 ≤800 行），
  由入口按序 `exec` 进同一模块命名空间，保留 `--self-test` 的 `globals()` 补丁语义与单一 CLI 入口。
- `self_test` 的 2500+ 行夹具体按原缩进拆成四个分段，在临时目录上下文里共用同一命名空间顺序执行，
  自测仍为 395/395 全过；入口保留 `self_test` 封装以承接测试面台账计数。
- `gate_provenance` 改为逐一对源入口与全部分段比较 `origin/main` blob，避免拆分后只盯入口漏判判据漂移。
- 变异登记表 `scripts/mutants/scripts__gitflow.py.json` 的 232 条锚点全部改指所在分段文件，`pkg` 仍为
  `scripts/gitflow.py`。
- 清理两处旧文档行号指针（`CHANGELOG.md`、`docs/ERRORS.md`）到 `04_watch_lock.py` 新位置。
- module budget 超限债务 1 → 0（全仓无 >800 行源码文件）。
