### Changed（`--check -f json` 再加 `items`）

- `tables` 只说了形态，脚本想按项数分派（比如对大表走流式、对摘要证书只比哈希）还得从
  `backend` 的中文句子里抠数字。现在模 `n` 的复核 JSON 同时带项数：
  ```json
  {"backend": "Z/…Z 模展开，摘要表 6670 项（不是整数恒等）",
   "checked": true, "items": 6670, "tables": "sha256", "verdict": "proven"}
  ```
  完整表同样是 `"items": 6670`；gf2 / gf3 / z / witness 没有项表，两个键都不带。
- `cert_form` 拆出 `tables()`（机器值）与 `items()`（项数，摘要取 `项数:` 前缀、完整表取数组长度），
  `note()` 仍给人读文本用，32 行不变。`report.rs` 在 35 行上限内组装 JSON。
- 新增 `prove_check_json_items_cmd.rs`（4 条：单模摘要 / 单模完整 / 多模摘要 / gf2 不带键）。
- 变异：原「摘要证书也说自己完整表」跟着 `cert_form` 重算锚点，另加「JSON 的 items 永远说 0」，
  台账 74 条。
