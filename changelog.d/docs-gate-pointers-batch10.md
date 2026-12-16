### Changed（第十批：会话/观察/回收站/编排四工具自测入 registry）

- `.agent/checks/registry.json`：新增 C119–C122 四条 fast 门——`resume.py --self-test`（14/14，会话状态机与拒绝覆盖）、`watch.py --self-test`（11/11，事件账本与疲劳阈值）、`trash.py --self-test`（8/8，移动/恢复/双确认销毁/root 边界）、`agent_verify.py --self-test`（15/15，ASCII 回执、compact 视图、delta 重建与策略证据）。
- `tools/resume.py`、`tools/watch.py`、`tools/trash.py`、`tools/agent_verify.py`：新增 `--self-test`，全部只在临时目录跑、输出 `N/N`，不依赖仓库状态。
- `AGENT-GUARDRAILS.md`：ASCII 回执与 compact 视图（`agent_verify`）、journal restore 回收站（`trash`）、task-id 约束（`resume`）、结果标签统计（`watch`）、sandbox-run 边界行补门禁指针（12 → 5）。
- `scripts/doc_rules_baseline.json`：320 → 313（66 份在管，只减不增）。
- `.agent/terms.json`：`agent_verify.py` 新增自测导致 `failed`/`verdict` 两处引文锚点下移，按 reason 重新锚定，术语契约漂移归零。
