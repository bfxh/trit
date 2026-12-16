### Changed（第九批：九道本机工具自测纳入 registry，文档指针再收紧）

- `.agent/checks/registry.json`：新增 C110–C118 九条 fast 门——`security_gate` / `lsp_registry` / `agent_audit` / `agent_metrics` / `proc_tree` / `cmd_driver` 用各自已有的 `--self-test`，`guard_redteam` 用 `--strict` 81 例回归，`constraints` / `policy` 新增 `--self-test`（7/7、5/5）覆盖裸删 companion、主库/命令侧拒绝与放行口。
- `tools/policy.py`：新增 `--self-test`，覆盖删除、force-push、只读 git、trash 放行口与组合命令逐段分类。
- `tools/constraints.py`：新增 `--self-test` 与 `tempfile` 依赖，覆盖 glob 作用域、diff 解析、整文件删除标记与回收站清单对账。
- 文档规矩指针：`AGENT-GUARDRAILS.md`（约束/策略/边界 3 条，15 → 12）；`AGENTS.md` 引用门与红队回归（14 → 11）；`docs/AGENT-TASK-STANDARD.md` 棘轮只紧不松（9 → 7）；`docs/engineering/AGENT-STABILITY.md` 策略入口（2 → 1）；`docs/security/SECURITY-SCAN.md` 审计门指针生效（1 → 0，移出台账）。
- `scripts/doc_rules_baseline.json`：330 → 320（66 份在管，只减不增）。
