# 活动声明（多智能体重叠提醒）

机器读写：`scripts/agent_claims.py`。人可读，收工请 release。


| id | who | repo | paths | claimed_at | ttl_min | note | renewed |
| --- | --- | --- | --- | --- | --- | --- |
| c1 | qoder:weather-space-06e60810 | bfxh/BSHSQ | crates/vxl-phys-aero,crates/vxl-phys-fluid,crates/vxl-phys,crates/vxl-phys-core,crates/vxl-phys-terrain,docs/WEATHER-ROADMAP.md,scripts/gate_gold.sh | 1796773986 | 240 | 天气线 W3.3 冰面摩擦（core::ice 档位 + 判据 11 条 + 金样第 20 条）；此前 W1.3/W2.1/W3.1 已落 | 0 |
| c2 | human:doubao-lean-gate | bfxh/trit | .github/lean-scope.txt,.github/workflows/lean.yml,.github/required-checks.txt,scripts/lean_scope.py,scripts/self_update.py,scripts/test_surface_baseline.json,docs/engineering/AUTO-UPDATE.md | 1796923974 | 90 | 更新机制加 Lean 门：作用域清单+共享解释器；lean job PR 常驻并进必需检查；self_update 落地后跑 lake build+对齐，红默认回滚 | 0 |
| c3 | qoder:3708a276-tryte-pr | bfxh/trit | crates/trit-ops/src/bin/bench_tryte.rs,docs/results/TRYTE-LUT-COMPARISON.md,docs/results/tryte-lut-data,CHANGELOG.md | 1797443921 | 240 | tryte 整表与拆表分阶段测量工具和实测归档 | 0 |
| c4 | qoder:3708a276-tryte-pr-gates | bfxh/trit | docs/README.md,scripts/module_budget_baseline.json,scripts/test_surface_baseline.json,scripts/ledger-snapshot | 1797444350 | 240 | 新增 benchmark 的门禁登记、文档索引及必需的脱敏交接快照同步 | 0 |
