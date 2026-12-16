### Fixed（门禁面扫描补齐 `.yaml` workflow）

- 缺口：`scripts/mutation_check.py` 的 `cited_gates` 只扫 `.github/workflows/*.yml`，不看 `*.yaml`；用 `.yaml` 后缀声明的 workflow 里点名的门会被漏掉，既逃过 `--gate-scope` 的「必须有变异条目」检查，也不会被当成门。
- `cited_gates` 改为同时扫描 `*.yml` 与 `*.yaml`；自测 217 → 218 条，新增合成 `.yaml` workflow 点名 `yaml_gate.py` 的断言。
- 变异 `scripts__mutation_check.py.json` 62 → 63 条，新增「只扫 *.yml 漏掉 *.yaml」1 条 caught。
