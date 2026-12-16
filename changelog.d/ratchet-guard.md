### Added（棘轮守卫：台账只许收紧，不许放松）

- 缺口：各门禁的台账（`claims_evidence` / `doc_rules` / `doc_chain` / `docs_hygiene` / `test_surface` / `lean_native_decide` / `output_write` / `module_budget` / `privacy_scan` / `lean_lib` / `ai_vendor` 的 `*_baseline.*` 与 `mutant_scope_baseline.txt`）只做「当前实测 vs 台账数字」比对，台账本身被改大一行 / 加一条白名单条目，门禁自己看不出来。
- 新增 `scripts/ratchet_guard.py`：把 12 份台账摊平成 `指标 -> 数值`，与 `--base` 提交里的原文做差，债务类指标只许 ≤、集合只许删；`test_surface_baseline.json` 是反向的下限棘轮（测试条数只许多不许少，改小判松）；`module_budget` 只放行 `lines <= base limit` 的新文件登记，超预算新文件不能靠登记洗白；拿不到 base 提交直接红（fail-closed）；自测 36 条（含端到端临时 git 仓：改大判红 / 收紧放行 / 删台账判红 / base 缺失判红）。
- `doc_gate.py --reseed` 收窄：同口径旧台账可读时，重播也不再接受变大（主台账与 chain 台账都查）；缺台账 / 旧口径 / 换单位才放行；自测 34 → 36。
- CI `docs gates` job 的 checkout 改 `fetch-depth: 0`，新增 `ratchet_guard --self-test` 与 `ratchet_guard --base "$BASE_SHA"`（PR 取 `pull_request.base.sha`，merge_group 取 `merge_group.base_sha`，push 取 `event.before`）。
- 配套登记：`scripts/test_surface_baseline.json` 加 `script/ratchet_guard.py: 1`；`scripts/self_update.py` 的 `GATE_EXEMPT` 加 `ratchet_guard.py` 理由（CI 带 `--base` 参数调用、零参数只出用法 ⇒ 不进审面）。
- 变异登记：`scripts__ratchet_guard.py.json` 6 条（6/6 caught），`scripts__doc_gate.py.json` 14 → 16 条（16/16 caught）。
