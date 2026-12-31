### Added（学习式行 scale 修补全模型三值化零样本损失，预注册探索性）

- 新增 `scripts/sts_real_rowscale_learned.py`：在 §32.1 `all` 组态（trit 符号与零位冻结）上把 36 个 encoder Linear 的行 scale 改为可训练 `W = T · s0 · exp(θ)`（20,736 标量，θ 初始 0），STS-B train 5,749 对、全 6 层真实前向、`MSE(cos, score/5)`、AdamW lr 0.01、10 seeds 各 100 步；零样本评估 §35 的 Pair Classification 三集（AP / ROC-AUC 主指标）与 §34 的 STS17 / STS22 / BIOSSES（Pearson / Spearman）。
- 结果：预注册主终点 tse2015 `ΔAP_rec` = −0.0036（0.6218→0.6183，CI [−0.0053, −0.0019]，sign p = 0.0215，9/10 seed 退化）未达判据；次要终点 urlcorpus ΔAP +0.0268（回收 61%）、sprint +0.1155（回收 84%），均 10/10 seed 改善；STS 三集 Pearson 均显著提升（0.7795→0.8385、0.3975→0.5425、0.6227→0.7540，回收 53–59%）；tse2015 ROC-AUC +0.0066 但 AP 反向。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§36 / §36.1–§36.2）与 `docs/README.md`。
