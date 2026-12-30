### Changed（门禁补上必需检查：红了真的挡合并）

- 缺口：GitHub 只拦必需检查。`ci.yml` 里 `docs gates`（docs_hygiene / doc_gate / doc_pointers / claims_evidence / layers / readme_crates / ai_vendor_scan / crypto_scan 等 15+ 道门）、`ci integrity`（本表自己的对账门）、`privacy` 等 11 个 PR job 不在 `.github/required-checks.txt` 里，红了也不挡合并。
- `ci.yml` 其余 11 个 PR job 全部进必需清单；另把跑门禁脚本 / 形式化验证的 3 个 PR job（`proptest (trit-core algebra laws)`、`semantics drift (contract S)`、`Verus specs + trit-core bridge`）提成必需，并给 `proptest.yml` / `semantics-drift.yml` / `verus.yml` 补 `merge_group` 触发。必需检查 24 → 38 条。
- `scripts/ci_integrity.py` 新增反向判据（自测 24 → 38）：PR 上会跑、且 run 里点了 `scripts/` 或 `tools/` 下门禁脚本的 job，不在必需清单里就判红（`gate-job-unrequired`）；不能设成必需的写进 `.github/unrequired-gates.txt` 且必须带理由（初始只有按 paths 过滤触发的 `agent-quality.yml agent-quality`；条目死了 / 不再跑门禁 / 已进必需也判红）。
- `scripts/mutants/scripts__ci_integrity.py.json` 5 → 9 条变异（9/9 caught）守住反向判据的四条分支。
- 合并后需同步服务端保护（`python scripts/gitflow.py branch protect --apply` 或等价 PATCH），否则 38 条只在本表里、GitHub 仍按旧 24 条拦。
