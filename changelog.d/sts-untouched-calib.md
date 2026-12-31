### Added（未触碰 STS17/STS22 每模型 train 阈值校准预注册复验，探索性负结果）

- 新增 `scripts/sts_real_untouched_calib.py`：把 §32 冻结的 layer 3 Q/K/V/O 三值矩阵（block/lowrank × 10 seeds）与每模型 STS-B train 校准阈值，在项目从未使用过的 `mteb/sts17-crosslingual-sts`（en-en，250 对）、`mteb/sts22-crosslingual-sts`（en，197 对）与 `mteb/biosses-sts`（100 对）上做预注册外部复验。
- 结果：预注册主终点（STS17 lowrank 校准 Δwrong = wrong(baseline@0.89) − wrong(final@T(seed))）−0.7（95% CI [−1.7, 0.2]，p=0.7266，3/2/5）失败；STS22 重复集 lowrank +0.7（p=0.7266）、block −3.8；同阈值 baseline 对照 4/4 组 0/0/10 退化，冻结 0.89 仍 6/6 退化；§32 post-hoc 校准增益未在未触碰数据集上复现。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§33/§33.1–§33.2）与 `docs/README.md`。
