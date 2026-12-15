### Changed（`ai_vendor_scan.py` 补上人证：gate-scope 冻结清单 9 → 8）

- 接着清 `scripts/mutant_scope_baseline.txt`：第二道是 `scripts/ai_vendor_scan.py`（AI 厂商标识门：URL / 邮箱 / trailer / remote 不得指向 AI 服务厂商）。它已有 `--self-test`，失败时也按门禁族口径打 `FAIL …`，只差变异条目。
- 变异：新增 `scripts/mutants/scripts__ai_vendor_scan.py.json` **5 条**，5/5 caught —— URL 命中不判、邮箱命中不判、trailer 命中不判、厂商表里 anthropic 拼错、扫到命中也不报。
- 台账：`mutant_scope_baseline.txt` 删掉 `scripts/ai_vendor_scan.py`（**9 → 8**，清单只许减少）。
