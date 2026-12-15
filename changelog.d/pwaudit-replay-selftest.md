### Changed（`pwaudit_replay.py` 补上自测与变异：链上欠账 5 → 4）

- 链检查把「规矩压在没变异条目的门上」冻结成台账，剩的 5 条全是读数/过程工具。这轮先动 `scripts/pwaudit_replay.py` —— 它做的就是**判定**（逐条重算 `verdict` 与 `found_sha256`、用另一套实现重算慢哈希），但此前只有 `main()` 里一路 `print`，没有任何自测面，变异门一跑就停在参数解析。
- 改：把逐条复核从 `main()` 抽成 `check_rows(audit, plain, targets)`，返回 `(bad, checked, skipped, 明细行)`，打印与判定分开；`targets=None` 专指「没给 `--targets`」（与「给了但空清单」区分开）。新增 `--self-test` 早退分支：20 条检查，钉住三个解码器（`crypt7_num` / `crypt7_decode` / `bcrypt_b64_decode` 的位序向量）与逐条判定的每一处反证（`found_sha256` 不符、`length` 不符、cracked 缺明文对照、清单里找不到 id、未命中却写了 `found_sha256`、`unknown` 缺 `reason`、非法 `verdict`），失败按门禁族口径打印 `  FAIL <例名>`。
- 变异：新增 `scripts/mutants/scripts__pwaudit_replay.py.json` **5 条**，5/5 caught —— `found_sha256` 比对恒过、`length` 比对恒过、`unknown` 缺 `reason` 不判红、非法 `verdict` 静默放过、`crypt7_num` 位移错位。
- 台账：`doc_chain_baseline.json` 重播后 **5 → 4**（`PWAUDIT.md` 的 J9 表行与 `PWAUDIT-READINGS.md` 的复核条不再欠账）；`PWAUDIT-READINGS.md` 仍余 1 条，那是同一份文档里指向 `scripts/pwaudit_order_eval.py` 的 J7 句，不是这次动的脚本。义务仍是 476 条。
- 剩下 4 条 / 3 份：`DATASETS.md` → `fetch_textures.py`，`PWAUDIT-READINGS.md` → `pwaudit_order_eval.py`，`SECURITY-RE.md` → `yara_diff.py` + `yara_scale.py`（2 条）。同法逐个补齐。
