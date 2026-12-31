### Added（STS 真实 Transformer 中间隐藏态前向，探索性）

- 新增 `TRIT_DUMP_TRITS` 可选审计落盘（`structural_trits.rs`）：设置时把单层结构编辑最终 384×384 三值矩阵写成 raw int8，默认行为不变；新增单元测试与 §27 导出/评估脚本 `scripts/sts_real_transformer.py`。
- 新增 layer 3 query 真实输入隐藏态导出：STS16 1186 对 / 1867 句、STS-B train 5749 对 / 10566 句；真实尾段前向（layer 3..5）与完整 6 层 `max_abs_diff=0.0`；主阈值 `T_real=0.89` 由 STS-B train baseline 在 0.50–0.95 网格最小化 train wrong 选出并冻结。
- 预注册 20 runs（10 seeds × block/lowrank），只替换 layer 3 query 权重为三值矩阵、其余权重保持 f32：lowrank 真实前向 wrong 237.0→234.1（Δ+2.9，95% CI [+1.0,+4.8]，p=0.0391，8/1/1），balanced 0.7160→0.7192；block 真实前向 237.0→239.0（Δ−2.0，p=0.0215，1/0/9）。学生端 fixed 0.5 分别 +160.7/+84.2 wrong，但真实前向仅保留约 1.8% 学生端 lowrank 改善量；STS16 已暴露，属探索性单数据集结果。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§27）与 `docs/README.md`；未测全模型三值化、其他层/权重、跨 backbone 或 STS14/STS15 回测。
