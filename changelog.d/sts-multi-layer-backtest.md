### Added（STS 多层坐标下降编辑与 STS14/STS15 回测，探索性）

- `sts_beam_loop` 的 `--query` 扩展为逗号分隔的多个 tensor 名，按顺序构造多层三值学生网络；新增 `structural_body.rs`、`multi_layer.rs` 与拆出的 `block_tests.rs`/`lowrank_tests.rs`，结构训练改为按层传入输入激活与 bias，支持一轮逐层坐标下降并在完整多层前向评估。`cargo test --release -p trit-wspace --example sts_beam_loop` 19/19 通过，clippy/fmt 通过。
- 新增 `scripts/sts_multi_layer.py`：L6 layer 0→3 block 在 STS16 上 10 seeds。相对自身 baseline fixed 0.5 wrong 311.0→293.2（+17.8，10/10，p=0.00195），balanced 0.6026→0.6210；但堆叠已把 baseline 从单层 207.0 拉到 311.0，final 比单层 201.5 差 91.7（0/10 更好），该实现为负结果。
- 新增 `scripts/sts_followup_backtest.py`：L6 在 STS14/STS15 各 10 seeds 回测。layer 3 block raw wrong 改善复现（+110.4/+47.9，均 10/10），final 比 layer 0 少 23.3/3.0 个 wrong，balanced 方向随数据集翻转；类别加权 lowrank 相对未加权 final wrong 少 44.4/30.1（均 10/10），balanced +0.0223/+0.0268，且两数据集 final balanced 均高于各自 baseline。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§11/§23/§24）、`docs/README.md`、模块预算与测试面台账；所有新实验均标记为探索性，STS14/STS15/STS16 标签均已暴露。

