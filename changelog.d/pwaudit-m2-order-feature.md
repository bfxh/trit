### Added（候选级特征打分 v1 + 顺序评测脚本）

- 新增 `crates/pwaudit/src/rules/feature.rs` 与 `--order feature`：年份尾巴、常见数字尾巴、长度、大小写形态、重复串、leet 痕迹逐候选加分；先按 `rank` 铺一遍再排序，候选多重集合与 `class` 逐条相同（J7 有测试守住）。候选数超 200 万直接拒，不静默退回别的顺序。
- 新增 `scripts/pwaudit_order_eval.py`：48 词小语料的顺序评测（64 目标 × 5 seed，口令必在候选空间内，seed 只打乱词表行序），补 `pwaudit_seeds.py` 的空白——wide 语料装不下候选级排序。
- 读数（`docs/security/PWAUDIT-READINGS.md` §10.10）：`word` 29.3k / `class`=`rank` 17.1k / `feature` 42.5k（中位 tries）。**v1 反而更差**：年份尾巴 +40 把「所有词 × 所有年份」抬成一个 9600 条的块，打散了块序的交错。
- 结论写进边界：`feature` 只作可复现对照、不作默认；下一步要么把候选顺序算一次给所有目标复用，要么换不依赖全量收集的排序。
