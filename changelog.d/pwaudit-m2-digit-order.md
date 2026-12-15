### Changed（数字后缀层序：按公开频次排后缀）

- 新增 `crates/pwaudit/src/rules/digit_order.rs`：`0–9` 与 `10–99` 两层按公开口令频次降序（zxcvbn 训练片前 20 000 条，加权统计；`1` 77 399 次、`12` 3 617 次，`93`–`98` 为 0）。`score` 的数字块改走这张表，3 位以上数字仍升序；候选多重集合不变，`rank` / `class` / `word` / `feature` 的读数逐位不动。
- 读数（`docs/security/PWAUDIT-READINGS.md` §10.13）：400 目标、seed 1 下 `score` p75 59 012 → 40 073（−32%）、p90 426 896 → 272 710（−36%）；数字后缀主导的目标集上 median 42 249 → 23 291（−45%）。seed 2 同向。
- 代价写清楚：低频后缀被推到更后面，两套目标里 p75 一套持平（195 019 → 194 497）。
- 测试与变异：`tables_are_complete_permutations`、`digits_follow_the_frequency_layer`；变异登记「数字后缀退回升序」。
