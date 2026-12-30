### Added（未触碰 STS17/STS22/BIOSSES 全模型三值化零样本口径预注册复验，探索性）

- 新增 `scripts/sts_real_untouched_zeroshot.py`：把 §32.1 的全模型 row-absmean 三值化零样本口径（36 个 encoder Linear，f32/attn/ffn/all，阈值冻结 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93）搬到 §33 的 `mteb/sts17-crosslingual-sts`（en-en，250 对）、`mteb/sts22-crosslingual-sts`（en，197 对）与 `mteb/biosses-sts`（100 对），全 6 层真实前向、复用 §33 缓存句对，并做 pair-cluster bootstrap CI 与 exact McNemar。
- 结果：预注册主终点 STS17 `all` vs `f32` Δwrong +7（18→25，CI [−3,17]，McNemar p=0.2478）未达显著；但 `all` 的 Pearson/Spearman 三数据集一致显著下降（0.8802→0.7795、0.6721→0.3975、0.8442→0.6227），`attn`/`ffn` wrong 与 f32 无显著差而相关性同样更低；STS22 冻结阈值下 all/attn wrong 反而显著更低（−14/−11）系工作点效应（positive rate 0.091→0.274；oracle 阈值下 f32 仍最优 39 vs 50/46/46）；`f32@0.89` wrong 与 §33 reference 22/67/4 完全一致。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§34/§34.1–§34.2）与 `docs/README.md`。
