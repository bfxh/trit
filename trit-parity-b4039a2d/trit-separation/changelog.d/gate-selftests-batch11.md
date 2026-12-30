### Changed（第十一批：新门绕过审查——constraints/policy 自测补到端到端）

- `tools/constraints.py --self-test` 7 → 17：经 `cmd_check` 真跑临时 diff，覆盖 unsafe 无 SAFETY 说明拦截/有说明放行、`println!` 拦截、`unwrap` 只 warn、公开 API 删除拦截、整删测试文件拦截、裸删源文件拦截、回收站清单抵扣、命令侧 `rm` 拦截、清空规则表后内核规则仍自动恢复。
- `tools/policy.py --self-test` 5 → 15：经 `classify_one` 覆盖网络默认拒绝/`-AllowNetwork` 才放行、删除无 `-Allow` 逃逸、主库删除缺 `--approval-note` 拒绝/带说明放行、trash-put 在 workspace-write 放行而 read-only 拒绝、force push 默认拒绝/显式 `git-destructive` 才放行、read-only 拒绝写入。
- 审查结论：C108–C118 的其余门自测已含拒绝路径（model_router/handoff/security_gate/lsp_registry/agent_audit/agent_metrics/proc_tree/cmd_driver/guard_redteam），本轮只补实测最薄的 C117/C118，不造新门。
- `scripts/doc_roles.txt`：写明 TEST-MATRIX / MODEL-CARD / GIT-LOW-CONFLICT / SECURITY-NET 等纯报告/设计/计划文档按现有台账冻结，不造假门；也注明不能改判 record（`ratchet_guard` 拒绝隐藏欠账）。
