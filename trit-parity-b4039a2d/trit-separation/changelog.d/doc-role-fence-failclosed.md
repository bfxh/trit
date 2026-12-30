### Fixed（文档/完整性门禁补洞：围栏、record 豁免、远端保护对账）

- `doc_gate`：文档里 ``` 围栏没闭合会吞掉后面全部正文；现在 `fence_problems` 在 `audit` 硬判红，`--update` / `--reseed` 也直接拒绝（不能把被吞的规矩当零洗进台账）。
- `doc_gate`：`doc_roles.txt` 的 record glob 不许一把罩整个 `docs/`（如 `docs/**`）；改判 record 藏起台账里还有未落地规矩句的文档时，`audit` 判红且 `--update` / `--reseed` 拒绝（`role-masks-debt`）。
- `ratchet_guard`：相对 base 新增（或 rule 改 record）的 record glob 若命中仍有未落到门禁规矩句的文档，判红 `role-widened`；旧 record 豁免维持不动。
- `ci_integrity --remote`：读不到 / 返回坏 JSON / 缺 contexts 一律报错返回 1（fail-closed，不再打印「跳过」）；CI `ci-integrity` job 增加 `--remote` 步骤，使用仓 secret `PROTECTION_READ_TOKEN` 与 GitHub 上真实分支保护对账。
- 变异登记：`scripts__doc_gate.py.json` 16 → 22 条（22/22 caught），`scripts__ratchet_guard.py.json` 6 → 8 条（8/8 caught），`scripts__ci_integrity.py.json` 13 → 17 条（17/17 caught）；自测 43 / 38 / 53 条。
