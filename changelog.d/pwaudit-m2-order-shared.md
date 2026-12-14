### Changed（候选级排序 v2：序列只算一次，所有目标复用）

- `rules/feature.rs` 拆出 `order(&Rules) -> Vec<(String, &'static str)>`，`for_each` 变成薄壳；宽度闸门收进 `order()`（唯一入口判一次），`WIDTH_MAX` 从 200 万抬到 800 万。
- `rules/mod.rs` 新增 `Rules::feature_order()`；`main.rs` 在起线程前用 `Arc` 算一次，`audit_target` 收 `Option<&[(String, &'static str)]>`，直接在这条序列上 `take_while`。
- 效果：`--order feature` 的全量排序从「每目标一遍」变成「整轮一遍」。`--budget-tries 0` 实测 wide 预设（184 词 × 374 万候选）2.0s / 416MB，1 目标与 30 目标相同、jobs=1/2/8 也相同；v1 推算为 30 目标约 60s、8 线程峰值约 3.3GB。
- 语义不变：`pwaudit_seeds.py --seeds 1 --n 30 --orders class,rank,feature --jobs 2` 的 tries 与 v1 逐位相同（19 270 520 / 8 616 000 / 35 901 210），J7 命中结果比对仍一致。读数补在 `docs/security/PWAUDIT-READINGS.md` §10.11，`PWAUDIT.md` 的边界口径改成 800 万 + 一次性。
