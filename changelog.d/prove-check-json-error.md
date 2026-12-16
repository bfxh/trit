### Changed（`--check -f json` 失败也出结构化对象）

- 之前 `-f json` 只在成功时给 JSON；失败一律走 stderr 的中文 `Error:` / `复核失败:`，脚本拿不到
  可解析的错误。现在 `--check` 的所有失败出口在 JSON 模式下打印：
  ```json
  {"checked": false, "error": "证书缺少 backend", "reason": "check-failed"}
  ```
  `reason` 分四类：`io`（读不到文件）、`invalid-json`（不是合法 JSON）、`not-a-certificate`
  （`certificate` 缺失的「判不了」记录）、`check-failed`（其余：缺字段、schema、未知后端、复算不一致）。
  退出码仍是 `1`。
- 文本模式行为不变：只写 stderr、stdout 为空；入口从 `prove.rs` 挪到 `prove/check_entry.rs`，
  错误文案统一由一处打印（此前加载/解析错误是顶层 `Error:`，复核不一致是 `复核失败:`）。
- `report()` 不再自己 `eprintln!` + `exit`，错误改为向上返回，由入口按格式渲染；`prove.rs`
  421 → 385 行，`report.rs` 35 → 29 行，新文件 `check_entry.rs` 79 行。
- 新增 `prove_check_json_error_cmd.rs`（4 条：非证书 / 篡改证书 / 非法 JSON / 文本模式仍走 stderr）。
- 变异：原「判不了的记录也按后端分派」锚点随入口迁移到 `check_entry.rs`，另加
  「JSON 失败也说 checked 为 true」，台账 75 条。
