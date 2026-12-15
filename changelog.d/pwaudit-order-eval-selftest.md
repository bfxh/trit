### Changed（`pwaudit_order_eval.py` 补上自测与变异：链上欠账 4 → 3）

- 清掉 `pwaudit_replay.py` 之后，`docs/security/PWAUDIT-READINGS.md` 仍余 1 条，压在 `scripts/pwaudit_order_eval.py` 上 —— 它是**顺序评测**工具（48 词固定小语料，只比「命中前猜了几个」，用来给 `feature` 序做对照），只读台账里的 `tries`、不判红；但 J7 那句规矩引用了它，按链规则它就得有人证。
- 改：新增 `--self-test` 早退分支（**24 条**），`main()` 的返回值经 `sys.exit(main())` 往外传。夹具钉住：`variants_of` 五种变形（含 leet 的 a/o/i/s 替换）、`make_corpus` 跨调用确定 / id 唯一 / kind4 = `cap` / kind5 = `upper` / kind0 = 原词 + 数字、`stats` 的 n / median / p75 / p90 / max / mean 与空表、`write_targets` 的 md5 列与行数、`write_dict` 的集合不变 / 不同 seed 顺序不同 / 同 seed 可复现。失败按门禁族口径打印 `  FAIL <例名>`。
- 变异：新增 `scripts/mutants/scripts__pwaudit_order_eval.py.json` **5 条**，5/5 caught —— leet 的 `s` 换成 `5`、p75 取成 p70、语料周期 6 改成 5、词表洗牌忽略 seed、目标哈希用 sha1。
- 台账：`doc_chain_baseline.json` 重播后 **4 → 3**（`PWAUDIT-READINGS.md` 清账）；义务仍是 **476 条**（72 份在管）。
- 还剩 3 条 / 2 份，都是过程/读数工具：`DATASETS.md` → `fetch_textures.py`（1 条），`SECURITY-RE.md` → `yara_diff.py` + `yara_scale.py`（2 条）。同法补齐。
