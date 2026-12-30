### Changed（第二批文档规矩补门禁指针）

- `docs/security/HAZARD-POLICY.md`：档位表、问题 1、规则表中含“禁止/只许/必须”等行、`bench.rs` 允许项与“新增高危用法流程”段补上 `scripts/hazard_gate.py` 指针，未落门禁规矩 10 → 0。
- `docs/engineering/CI-CD.md`：分支保护 required checks、发布 preflight、CHANGELOG/tag 校验、workflow concurrency/timeout/预算规则补上 `scripts/ci_integrity.py`、`scripts/release_preflight.py`、`scripts/release.py`、`scripts/ci_budget.py` 指针，12 → 4。
- `docs/AGENT-TASK-STANDARD.md`：S/S+ 四门槛与验收、S+ 形式化覆盖域/复现缺口、测试与模块预算、Lean 禁 `sorry`/`axiom`/`native_decide`、厂商绑定与降级反模式补上 `scripts/task_card_lint.py`、`scripts/test_surface.py`、`scripts/module_budget.py`、`scripts/lean_axioms.py`、`scripts/lean_scope.py` 指针，16 → 10。
- `docs/AGENT-TASK-GATE.md`：任务卡禁厂商/型号绑定一条补上 `scripts/task_card_lint.py` 指针，9 → 8。
- `scripts/doc_rules_baseline.json` 已用 `doc_gate.py --update` 收紧：全仓未落门禁规矩 443 → 418（只减不增）。
