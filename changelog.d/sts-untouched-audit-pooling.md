### Added（STS16 未触碰外部集、逐对显著性/FWER 审计与 BGE mean pooling 消融）

- 新增 `scripts/sts_untouched_external.py`：按 §18 冻结协议导出 STS16 test（1,186 对）三模型嵌入并运行 block/lowrank × 10 seeds 共 60 个 run，除原五条阈值规则外新增 train-only 的 `platt_quantile`（按 train positive 率取目标分位）与 `bootstrap_balanced`（200 次 train 重采样取 balanced 阈值中位数）。
- 关键结果：STS16 fixed 0.5 raw wrong 六组均正向（L6 block +5.5、8/0/2，p=0.1094；L6 lowrank +18.2，10/10；L12 block +10.2，8/1/1，p=0.03906；L12 lowrank +23.4，10/10；BGE block +25.1、lowrank +25.2，均 10/10，p=0.001953），但幅度远小于 STS14/STS15；fixed 0.5 balanced accuracy 五降一微升；`platt_quantile` 正例率固定 0.245、balanced accuracy 六组均低于 fixed 0.5，`bootstrap_balanced` 提高 balanced accuracy 但常牺牲 raw wrong，EM 在 STS16 不再严重低估。
- 新增 `scripts/sts_pairwise_audit.py`：复用全部 120 个冻结 run 做逐对置换（20,000 次）、每 seed 精确 McNemar 与 Holm/BH 校正。fixed 0.5 12 个主检验全部过 Holm（pair-level p 最大 0.00385），每 seed McNemar 11/12 组 10/10 显著；次家族 60 检验 Holm 57/60、BH 58/60；跨模型配对只在部分数据集/方法显著且排序翻转。
- 新增 `scripts/sts_pooling_ablation.py`：导出同模型 `BAAI/bge-small-en-v1.5` mean pooling 嵌入并跑 40 个 run，与 §17 的 CLS 汇总配对。fixed 0.5 mean 的 raw wrong 改善四组均大于 CLS（+182.0/+365.1/+154.5/+207.1 vs +117.2/+291.8/+109.7/+166.4，配对差 δ_CLS−δ_mean 均 0/10/0，p=0.00195，Holm=0.0078），但主要来自更差 baseline，final wrong 三组仍高于 CLS；两种 pooling 的 balanced accuracy 都三降一微升，工作点冲突未解决。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§11/§18/§19/§20）与 `docs/README.md`。
