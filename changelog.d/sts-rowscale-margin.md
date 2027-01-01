### Added（学习式行 scale 目标函数检验：pair margin logistic 重训，预注册探索性）

- 新增 `scripts/sts_real_rowscale_margin.py`：与 §36 同参数化（§32.1 `all` 冻结 trit、36 个 encoder Linear、20,736 个行 scale `W = T · s0 · exp(θ)`）、同 STS-B train 数据、同 batch 顺序与优化器（AdamW lr 0.01、100 步、10 seeds），只把目标换成 pair margin logistic（y=±1，margin = y·(cos−0.5)，loss = softplus((0.05−margin)·20)）；零样本评估 §35 三集与 §34 三集。
- 结果：预注册主终点 tse2015 `ΔAP_rec` = −0.0909（0.6218→0.5310，CI [−0.0928, −0.0888]，p=0.0020，0/10 改善）未达判据且强负；urlcorpus −0.0195（0/10）、sprint +0.0189（10/10，回收 14%）；STS17 Pearson 0.7795→0.7553（显著低于 all 零样本），STS22 0.3975→0.4374（Spearman 反降），BIOSSES 0.6227→0.6180；全部 6 集均低于 §36 MSE 臂。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§37 / §37.1–§37.2）与 `docs/README.md`。
