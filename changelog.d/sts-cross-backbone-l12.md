### Added（STS14/STS15 跨 backbone L12 复验）

- 新增 `scripts/sts_cross_backbone.py`：按 §16.1 冻结协议，用 `sentence-transformers/all-MiniLM-L12-v2`（384 维、mean pooling、layer 0 `query`）导出 STS14/STS15 test 与官方 STS-B train 嵌入，运行 block/lowrank × 10 seeds 共 40 个 61 点阈值扫描 run，并复用五条阈值规则汇总。
- 关键结果：固定 0.5 四组均 10/10 seed 改善（p=0.00195）：STS14 block `916.0→767.2`（+148.8）、lowrank `916.0→565.6`（+350.4）；STS15 block `452.0→405.1`（+46.9）、lowrank `452.0→320.5`（+131.5）。`train_balanced` 仍常以原始 wrong 换 balanced accuracy；`platt_train` Brier 四组改善而 ECE 混合；朴素 EM 仍严重低估目标 positive 率（STS14 0.185/0.223 vs 0.296；STS15 0.079/0.132 vs 0.227）。同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§11/§16）与 `docs/README.md`。
