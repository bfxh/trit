### Changed（`--check -f json` 带 `tables`）

- 人读输出已经能区分摘要证书与完整表证书，脚本侧却还只能从 `backend` 文本里找 ASCII 之外的
  「摘要表 / 完整表」。现在 `-f json` 多一个机器可读字段：
  ```json
  {"backend": "Z/…Z 模展开，摘要表 6670 项（不是整数恒等）",
   "checked": true, "tables": "sha256", "verdict": "proven"}
  ```
  完整表是 `"tables": "full"`；gf2 / gf3 / z / witness 没有这张表，输出里不带该键。
- 表形态的判定收在 `prove/report.rs`：只有模 `n` 的复核路径把证书传进去，字段从证书的 `tables`
  读，不从人读文本反推。顺带把 `report` 从 `prove.rs` 挪到独立文件，438 行的 `prove.rs` 降到 421，
  `report.rs` 35 行新登记。
- `prove.rs` 因此腾出行数给 `mod report;` 与再导出；`cert_multi/tail.rs` 改收证书、自己算表形态，
  仍在 25 行上限内；`cert.rs` 保持 88/89。
- 新增 `prove_check_json_tables_cmd.rs`（4 条：单模摘要 / 单模完整 / 多模摘要 / gf3 无该键）。
