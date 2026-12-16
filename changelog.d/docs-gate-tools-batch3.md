### Changed（tools 门纳入 doc_gate + 第三批规矩补门禁指针）

- `scripts/doc_gate.py`：门禁正则新增 `tools/*.py`；只有登记在 `.agent/checks/registry.json` 且 CI fast 自测会执行的 tools 工具才算已落地（同时进入 `gate_pkgs` 链条白名单），未登记的 tools 路径仍按未落地规矩计数。新增两条变异条目覆盖白名单与落地判定，自测 47/47。
- `docs/engineering/AGENT-ALIGNMENT.md`：26 条未落门禁规矩补 `tools/alignment_gate.py` 指针（26 → 0）。
- `docs/engineering/GIT-LOW-CONFLICT.md`：worktree 隔离、合并串行、禁直推 main、格式化合并驱动等 5 条补 `scripts/worktree_guard.py`、`scripts/gitflow.py`、`scripts/merge_gate.py`、`scripts/hooks.py`、`scripts/merge_json_union.py` 指针（17 → 12）。
- `AGENTS.md`：pre-commit 钩子规则与 CHANGELOG 追加规则补 `scripts/hooks.py`、`scripts/docs_hygiene.py` 指针（20 → 15，其余由 tools 门自动落地）。
- `scripts/doc_rules_baseline.json` 已收紧：全仓未落门禁规矩 418 → 381（只减不增）。
