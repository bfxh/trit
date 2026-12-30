### Added（trit-evidence M0：搜索证据聚合底座）

- 新 crate `crates/trit-evidence`：只回答两个问题——一条断言在多来源/多独立组/不同来路下该判 `T/F/B/N` 哪一个；一次检索的覆盖账本是否足以支撑"没搜到 = 不存在"。
- 五个模块：`claim`（断言与 id）、`provenance`（来源/独立组/来路权重）、`consensus`（四值聚合，dominance/theta/min-groups 三个可调阈值）、`coverage`（适配器报告与覆盖裁决）、`junk`（质量卡与垃圾信号）。
- 权重全是整数千分位（`1000` = 一条满权重来源），只用加、乘、比较，**没有浮点**，同一输入在任何机器上逐位一致。
- 独立 oracle 穷举 + 属性测试：36 条测试，`cargo test -p trit-evidence` 全绿。
- 边界：不碰网络、不碰存储、不碰查询规划；产品接入在 `bfxh/trit-search`，不进主库。规格见 `docs/specs/SEARCH-EVIDENCE-TASK.md`。
