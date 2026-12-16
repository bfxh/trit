### Changed（文档收短与门禁指针）

- `docs/engineering/AUTO-UPDATE.md` 里原本未落到门禁的 33 条规矩句（fmt/载荷台账/载荷编译/单实例锁/合并证据/保护/lean 范围等）补上门禁指针（`scripts/self_update.py`、`scripts/gitflow.py`、`scripts/merge_gate.py`、`scripts/merge_json_union.py`、`scripts/lean_scope.py`、`scripts/mutation_check.py`、`lean/TritFormal/WspJournal.lean`），纯历史读数句改回陈述；`doc_rules_baseline.json` 全仓欠账 476 → 443（只减不增，已 `doc_gate --update` 收紧）。
- `docs/ERRORS.md`、`docs/results/LESSONS.md`、`docs/plans/GENERAL-PLAN.md` 顶部加一句定位：历史记录/计划记录里的「必须/一律/不许」是当时修法与读数，现行硬约束以对应门禁和 `AGENTS.md` 为准。
