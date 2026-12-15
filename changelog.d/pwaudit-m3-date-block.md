### Added（M3 第一块：纯数字日期块）

- `rules/date.rs`：`DDMMYYYY` / `YYYYMMDD` / `DDMMYY` 三种排版，年份 1900–2099，按「1970–2009 先来」的层序；空间 182 062 条，`date::count()` 可复算。
- 规则文件新增 `dates = on|off`（`Digits.dates`，默认关）；仓库里带一份 `scripts/pwaudit_dates.rules`（basic + 日期块）。默认关，所以既有读数与 J7 全不受影响。
- `rules/orders.rs`：把 `for_each_by_rank` 从 `rules/mod.rs` 拆出来，`mod.rs` 701 → 652 行，给新块腾出棘轮空间。
- 读数 §10.19：852 条日期口令（留出片里全部 6/8 位日期串）不开 0% → 开 30.0%；折算等权覆盖 +0.6pp。400 目标抽样看不见（期望 0.7 条）。代价：`date` 权重置顶时 p90 205 258 → 418 641，挤掉的是数字尾巴目标。
