### Changed（必需检查接上 `merge_group`：merge queue 的前置接线）

- 下一步要开 GitHub merge queue（`docs/engineering/GIT-LOW-CONFLICT.md` L3）。merge queue 在 `merge_group` 事件上重跑必需检查，所以 5 个带必需检查的 workflow（`ci.yml` / `kani.yml` / `lean.yml` / `mutation.yml` / `t3.yml`）补上 `merge_group` 触发。
- `mutation.yml`：`mutation (changed crates)` 的 `if` 与 `BASE_SHA` 覆盖 merge_group（`github.event.merge_group.base_sha`）；`full-shard` / `full` 仍然只在 push/schedule/dispatch 跑，`if` 排掉 merge_group，免得进队后在 10 片全量上白烧。
- `scripts/ci_integrity.py` 新增两条判红（自测 24/24）：必需检查所在 workflow 不在 `merge_group` 触发；job 的 `if` 不覆盖 `merge_group`。`scripts/mutants/scripts__ci_integrity.py.json` 补 2 条变异（5/5 caught）守住这两条。
- `ci.yml` 的 `only_docs` / `ci_scope` 与 `lean.yml` 的 scope 在 merge_group 上都自然走全量（拿不到 PR base），不需要改。
