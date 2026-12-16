### Changed（tag 发布补齐 Verus / Lean 证明门）

- `.github/workflows/release.yml`：新增 `prove-verus` / `prove-lean` 两个 reusable workflow 调用，`build` 显式 `needs` 它们；tag 发布前未过证明就不构建、不发布。
- `.github/workflows/verus.yml`、`.github/workflows/lean.yml`：补 `workflow_call` 触发，复用同一套必需证明工作流（不复制步骤）；Lean 在 tag push 无 base 时按全跑处理。
- `scripts/ci_integrity.py`：新增 `release_gate_violations`，判红「缺调用 / proof job 不在 release needs 链 / 被调用 workflow 缺 workflow_call」，并补 3 条对应变异；自测 57/57。
- `docs/engineering/VERIFICATION.md`：发布口径补 `lean` 与 `scripts/ci_integrity.py` 门禁指针，欠账 2 → 1。
- `scripts/doc_rules_baseline.json`：全仓未落门禁规矩 337 → 336（67 份在管，只减不增）。
