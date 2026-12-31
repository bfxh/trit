### Added（STS 全模型三值化基线与真实端到端反传，探索性）

- 新增 `scripts/sts_real_fullmodel_e2e.py`：零样本评估 `all-MiniLM-L6-v2` 6 层 36 个 Linear 的 row-absmean 全模型三值化（f32/attn/ffn/all）；并在 §31 layer 3 Q/K/V/O baseline 上以真实 layers 3..5 最终句向量 pair margin loss 端到端反传 block/lowrank 编辑，10 seeds 评估 STS16/STS14/STS15。
- 结果：冻结 `T=0.89` 下 6 组仍 0/0/10 退化；事后 train 阈值校准后 lowrank 三数据集 10/10 改善（Δwrong +10.8/+66.4/+44.6，balanced +0.0173/+0.0276/+0.0296，阈值均值 0.835），block 仅在 STS14 10/10、STS16/STS15 7/0/3；全模型 all 三值化相对 f32 wrong 219/875/411→247/920/453。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§32/§32.1–§32.3）与 `docs/README.md`。
