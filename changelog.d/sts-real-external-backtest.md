### Added（STS 真实 Transformer 前向 STS14/STS15 外部回测，探索性）

- 新增 `scripts/sts_real_external.py`（§28 预注册、导出与汇总）：复用 §27 冻结的 layer 3 query block/lowrank × 10 seeds 三值矩阵与 `T_real=0.89`，在 STS14（3750 对）与 STS15（3000 对）真实 layer 3..5 前向上回测；不改训练协议、不重选阈值。
- 结果：lowrank 未跨数据集复现（STS14 896→894.9，+1.1，5/0/5，p=1.0；STS15 442→442.1，−0.1，4/1/5，p=1.0）；block 方向翻转且 STS14 10/10 退化（STS14 896→905.1，−9.1，p=0.0020；STS15 442→440.7，+1.3，8/1/1，p=0.0391）。固定 0.5 在 STS15 两方法均显著退化（−16.8/−13.4）；网格上也无稳定优于 baseline 的工作点。STS14/STS15 标签已暴露，属探索性复验。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§28/§28.1/§28.2）与 `docs/README.md`。
