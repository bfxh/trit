### Fixed（wspace：第二十五轮红队 R104–R108 ops 门禁、learned 残差前向/反向、低秩残差 trit 校验、分片游标失败事务性）

- `ops::apply_patch` 在 `oracle.is_none()` 且带 `require_before` / `require_after` 时返回 `Error::Audit`，不再静默跳过行为门禁；无 require 标志的直接应用路径不变（R104）。
- `learned/features.rs::FeatureTable::new` 在残差层叠加跳连输入 `sign(acc + skip)`，并在宽度不一致时返回 `Shape`，修复 `propose` / `samples_from_analysis` / `gradient_scores` 前向特征偏离真实前向（R105）。
- `learned/gradient.rs::gradient_scores` 输出层 raw 计入残差 skip，反向传播在下一层为残差层时累加 `deltas[next][row]` 恒等项，修复残差网络梯度失真（R106）。
- `LowRankResidual::build` 校验所有 trit 属于 `-1/0/+1`，越界返回 `Error::InvalidTrit`，不再 debug panic 或 release 静默产出非法残差（R107）。
- `ShardCursor::push` 改用局部 `prev` / `seq` 做 `verify_shard`，成功后才提交回游标，修复失败分片把链头 / 条目数推进到半成品状态并卡死后续推送（R108）。
- 新增 `tests/redteam_round25.rs`（R104–R108），红队测试 106 → 111；`scripts/mutants/trit-wspace.json` 493 → 499 条（新增 6 条逐条 caught），更新 `wspace-shard: 流式游标不验链` 锚点；`module_budget_baseline.json` 收紧 `learned/gradient.rs` 至 105 行并登记 `tests/redteam_round25.rs` 138 行，文档同步。
