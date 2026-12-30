### Changed（`output_write_gate.py` 补上人证：gate-scope 冻结清单 8 → 7）

- 接着清 `scripts/mutant_scope_baseline.txt`：下一道是 `scripts/output_write_gate.py`（输出写点棘轮：裸 `fs::write(` / `File::create(` 新行 `NEW`、同行计数变多 `GREW`、台账行消失 `GONE` 都判红；`--update` 只收紧，`--allow-new` 才放行新行）。它已有 `--self-test`，失败时按门禁族口径打 `  FAIL …`，只差变异条目。
- 变异：新增 `scripts/mutants/scripts__output_write_gate.py.json` **5 条**，5/5 caught —— 同行计数不累加（`sizes[key] = 1`）、GREW 不判红、GONE 不判红、`--update` 的放行条件取反、NEW 不判红。
- 台账：`mutant_scope_baseline.txt` 删掉 `scripts/output_write_gate.py`（**8 → 7**，清单只许减少）。
