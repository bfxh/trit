### Changed（cert_manifest_gate 补上人证：链上冻结欠账 10 → 8）

- 上一条链检查把 10 条「规矩压在没变异条目的门上」冻结成台账。这个 PR 先清最容易的一块：`scripts/cert_manifest_gate.py` 自己就有 12 条自测，但**跑不起来** —— 它没有 `--self-test` 入口，任何想便宜复核它的人（包括变异门）一跑就进 `cargo build`，于是它一直是「没人证」的。
- 改：`main()` 里加 `--self-test` 早退分支；自测失败改成按门禁族口径打印 `  FAIL <label>`（原先写 stderr「自测失败：」，变异门的 classify 认不出，会落进未点名）。
- 变异：新增 **2 条**，2/2 caught —— 篡改真值翻第一行而不是最后一行（`翻最后一位` 变红）、反例赋值点改成 1（`改反例赋值点` 变红）。第一批两条都 **UNNAMED**，因为脚本根本没有 `--self-test` 入口、每次都去 `cargo build`；同一批里「数 OK 行」那条也 SURVIVED —— 它本来就分不清 `OK   x` 与 `FAIL OK x` 的差别，我写的变异等于没改行为。
- 台账：`mutant_scope_baseline.txt` 删掉 `cert_manifest_gate.py`（补齐就删，清单只许减少）；`doc_chain_baseline.json` 重播后 **10 → 8**（`CI-CD.md` 与 `VERIFICATION.md` 各少 1），义务仍是 476 条。
- 顺记一个同类问题留给下一步：`scripts/task_card_lint.py` 的自测入口叫 `--selftest`（无连字符），变异门传的是 `--self-test`，argv 解析直接退 2 —— 和 cert 门一个病，只是它还没发作。
