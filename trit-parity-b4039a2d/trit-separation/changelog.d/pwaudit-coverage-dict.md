### Added（覆盖优先词典的可复现构造）

- 新增 `scripts/pwaudit_dict.py`：按「训练片词干频次 → 主词表余量 → 补充公开表」三段拼词典，输出 `.dict` 与 manifest（各段条数、每个输入的 sha256）。
- 用 google 20k + zxcvbn 的 wikipedia/surnames/names/tv 公开表拼出 173 050 词，`dict_sha256 = 0f6cc043…121c`；配 `--preset basic --budget-tries 2000000` 跑 §10.16 的脚本，预算内命中 52.0%（命中目标 p50 52 700 / p75 172 159 / p90 347 955），与 §10.16 手拼结果一致。
- 口径写清：这是换词表不是换规则，不涉及 J7；跨词表只能比「预算内命中率」，不能比 tries。代价沿用 §10.16（旧 400 目标命中 396 → 338、p75 4.4×）。
