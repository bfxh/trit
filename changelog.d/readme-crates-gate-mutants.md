### Changed（`readme_crates.py` 补上人证：gate-scope 冻结清单 10 → 9）

- `scripts/mutant_scope_baseline.txt` 冻结着 10 道「被 CI workflow 或 AGENTS.md 点名、但自己还没有变异条目」的门。这轮清第一道：`scripts/readme_crates.py`（README「稳定 API」表 ↔ Cargo 发布口径对账：计数、存在、可发布、重复行）。
- 改：它的 `--self-test` 早就有 5 个用例（1 正 + 4 反），但失败时打的是「存活    <例>」—— 变异门的 classify 认不出点名，会落进未点名。改按门禁族口径：失败打 `  FAIL <例名>  [detail]`，全过打 `self-test: 5/5 passed`。用例与判定语义不动。
- 变异：新增 `scripts/mutants/scripts__readme_crates.py.json` **5 条**，5/5 caught —— 表头计数不比对、重复行不判、表里的 crate 不存在也不报、publish 禁用不判、`publish = false` 当成可发布。
- 台账：`mutant_scope_baseline.txt` 删掉 `scripts/readme_crates.py`（**10 → 9**，清单只许减少）。
