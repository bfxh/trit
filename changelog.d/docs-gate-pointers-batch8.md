### Changed（第八批：模型路由与交接包门进 registry）

- `.agent/checks/registry.json`：新增 C108（`python tools/model_router.py --self-test`）与 C109（`python tools/handoff.py --self-test`）两条 fast 门。
- `tools/handoff.py`：`validate()` 现在也拒绝包内本机盘符/UNC 路径（不再只在 `create` 时检查），并新增 `--self-test` 8 条。
- `docs/engineering/AGENT-MODELS.md`：角色绑定、失败不静默换模型补 `tools/model_router.py` 指针（3 → 1），自测口径更新为 19/19。
- `docs/engineering/AGENT-COORDINATION.md`：交接包字段/过期/本机路径规则补 `tools/handoff.py` 指针（4 → 1）。
- `AGENTS.md`：已有 handoff 指针随注册生效（15 → 14）。
- `scripts/doc_rules_baseline.json`：未落门禁规矩 336 → 330（67 份在管，只减不增）。
