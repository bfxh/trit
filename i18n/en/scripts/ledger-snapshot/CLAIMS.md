# Active claims (multi-agent overlap reminder)

Machine-readable: `scripts/agent_claims.py`. Human-readable; release when done.


| id | who | repo | paths | claimed_at | ttl_min | note | renewed |
| --- | --- | --- | --- | --- | --- | --- | --- |
| c1 | qoder:weather-space-06e60810 | bfxh/BSHSQ | crates/vxl-phys-aero,crates/vxl-phys-fluid,crates/vxl-phys,crates/vxl-phys-core,crates/vxl-phys-terrain,docs/WEATHER-ROADMAP.md,scripts/gate_gold.sh | 1796773986 | 240 | Weather line W3.3 ice friction (core::ice tiers + 11 criteria + golden sample #20); earlier W1.3/W2.1/W3.1 landed | 0 |
| c2 | human:doubao-lean-gate | bfxh/trit | .github/lean-scope.txt,.github/workflows/lean.yml,.github/required-checks.txt,scripts/lean_scope.py,scripts/self_update.py,scripts/test_surface_baseline.json,docs/engineering/AUTO-UPDATE.md | 1796923974 | 90 | Add Lean gate to update mechanism: scope list + shared interpreter; lean job stays resident on PRs and enters required checks; after self_update lands run lake build+alignment, roll back on red by default | 0 |