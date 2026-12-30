### Changed（task_card_lint 也能被人证：链上欠账 8 → 7）

- 和 cert 门同一个病：自测入口叫 `--selftest`，变异门传的是 `--self-test`，argparse 直接退 2 —— 于是它也从没被变异跑过。`docs/specs/S-PLUS-TASK-TEMPLATE.md` 里那条「`scripts/task_card_lint.py` 会跳过 TEMPLATE 文件」就压在没人证的门上。
- 改三处：`--selftest` 加 `--self-test` 别名；失败信息统一成 `  FAIL <原因>`（原先散着写 "selftest: bad S+ card unexpectedly passed"，变异门的 classify 认不出）；**夹具从「断言 ok 为假」收紧成「点名哪几处坏了」**。
- 最后一条是关键：坏卡同时踩了 `role` 形状和「主定理 TODO」两处，单点变异时另一处仍把 `ok` 压住，只断言 `ok` 的夹具等于给变异留掩体 —— cert 门那一轮就是这么 SURVIVED 的。现在要求错误串里必须同时出现「role 形状非法」和「主定理」，两条单点变异各破一条。
- 变异：新增 **2 条**，2/2 caught（不查 role 形状 ⇒ 缺「role 形状非法」；占位符不查 ⇒ 缺「主定理」）。
- 台账：`doc_chain_baseline.json` 重播 **8 → 7**，义务仍是 476 条；`mutant_scope_baseline.txt` 不动（它不在 workflow 点名的那 58 道门里，是文档点名的工具）。
