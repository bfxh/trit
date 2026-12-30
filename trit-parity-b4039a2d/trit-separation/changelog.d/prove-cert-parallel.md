### Changed（多模证书复核改并行，六模 `--check` 35 秒 → 6.2 秒）

- `--check` 的多模路径原来是一个 `for` 循环逐个模数重算，六模就是串行展开六遍。
  改用生成时已经在用的 `multi/parallel.rs::judge_all`：每个模数一个线程，结果按索引回填。
- `judge_all` 的第四参数从 `max_terms: usize` 改成 `Option<usize>`。生成走
  `Some(--max-terms)`，复核走 `None`——生成时的项数上限不该反过来把复核挡住。
- `cert_multi::check` 里那句「两侧展开是否相等」的独立断言删掉了：`judge_all` 的
  `Proven` 只在 `first_difference` 为空时出现，`first_bad` 一为空就已经蕴含了这一条，
  留着是重复；`first_bad` 的 bail 文案仍然点名到具体模数。
- 实测（release）：六模 `^192` 证书 15.4 秒 → **2.7 秒**、`^230` 证书 35.0 秒 → **6.2 秒**，
  各快约 5.6 倍，比生成（5.3 / 11.9 秒）还快——复核不写证书。
- 回归：`schema` 1 / 2 / 3 的三份旧证书（7.9 MB 的 `schema:1`、`schema:2` 满写、三模
  `schema:3`）全部仍通过；改一个系数、调换模数顺序两份坏证书都被拒，报错点名到模数。
- 新增 `tests/prove_cert_tamper_cmd.rs`：生成一份三模证书，把第二个模数表的首项系数
  从 1 改成 7，断言 `--check` 退出 1 且 stderr 里出现「展开表与复算结果不一致」与该模数。
