### Added（STS 基线保持残差多层编辑，探索性负结果）

- `sts_beam_loop` 支持 `--query ... ,residual_zero` 全零残差层（`y = sign(x + W x)`，初值恒等），并让 block/lowrank 训练在计算预激活时纳入残差跳连；单层 `[Q0]` 与 `[Q0, residual_zero]` 的 baseline wrong 逐项一致（STS16 fixed 0.5 均为 207.0）。
- 新增 `scripts/sts_residual_layer.py` 与 L6 STS16 10 seeds × block/lowrank 共 20 个探索性 run：fixed 0.5 下 block 207.0→239.2（0/0/10）、lowrank 207.0→213.2（1/1/8），残差层平均改动 23.1%/69.1% trits，训练集明显过拟合而 held-out 变差。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§25）与 `docs/README.md`；STS16 标签已暴露，全部结论仍为探索性，且该残差尾层不是真实 Transformer layer 3 隐藏态前向。
