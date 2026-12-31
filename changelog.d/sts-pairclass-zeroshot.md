### Added（真正未触碰 MTEB Pair Classification 三集全模型三值化零样本口径预注册复验，探索性）

- 新增 `scripts/sts_real_pairclass_zeroshot.py`：把 §32.1 的全模型 row-absmean 三值化四组态（36 个 encoder Linear，阈值冻结 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93）零样本搬到三个项目从未用过的 MTEB Pair Classification 测试集——`mteb/twittersemeval2015-pairclassification`（16,777 对，3,790 正，主集）、`mteb/twitterurlcorpus-pairclassification`（51,534 对，12,988 正，重复集）、`mteb/sprintduplicatequestions-pairclassification`（101,000 对，1,000 正，探索集），全 6 层前向，阈值无关 AP（rank 版）/ROC-AUC 为主指标，Poisson(1) pair-bootstrap CI（seed 1912）。
- 结果：预注册主终点 tse2015 `ΔAP = AP(f32) − AP(all)` = +0.0567（0.6786→0.6218，CI [0.0445, 0.0689]）达到成功判据；三数据集 `all` 的 AP 退化全部显著（+0.0567 / +0.0441 / +0.1376），attn/ffn 亦一致显著退化（+0.0237/+0.0380、+0.0148/+0.0100、+0.0442/+0.0235）；ROC-AUC 同向，冻结阈值下 F1 全面下降，oracle 网格 best accuracy/F1 仍是 f32 三集最高。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§35/§35.1–§35.2）与 `docs/README.md`。
