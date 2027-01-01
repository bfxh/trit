### Added（小代码模型上的前端能力删除：LoRA-NPO 与前端校准行消融的对照，预注册探索性）

- 新增 `scripts/code_unlearn_frontend.py`：在 `Qwen/Qwen2.5-Coder-0.5B`（base，fp32 CPU 评估，训练阶段 bf16 混合精度——执行前因 fp32 触发 4GB cgroup OOM 修订）上，按路径扩展名把 `codeparrot/github-code` 分片 0 切成 256-token 块（F 前端 html/css/js/ts，R 后端 py/java/cs/cpp/go/rs/sql/php，G=wikitext-2 test），预注册 Arm A（LoRA r=8 + NPO β=0.1 + 保留块 CE，48 步）与 Arm B（F_calib/R_calib 输入激活均值 Wanda 式行分数 `g=E^F/(E^R+eps)`，每层 top-5% 行置零，另同 K 随机行对照与后端 LoRA heal），测四类指标（F/R/G 的 NLL·PPL、block bootstrap CI、再学习）。
- 结果：Arm A 达预注册主终点——ΔNLL_F +0.04612（CI [0.02953, 0.06725]）、选择性 ΔNLL_F−ΔNLL_R +0.03587（CI [0.01846, 0.05743]）；但 R_eval +0.01025、G_eval +0.02247 也显著退化，10 步/10 块前端再学习回收 48%（1.31968→1.29769，base 1.27357），属选择性削弱而非干净删除。Arm B 的 g 几乎恒为 ~1.02（全 304,128 行 >0.5，无域区分度），置零 5% 行后全域崩塌（F/R/G NLL 8.08/8.70/7.92，PPL ×902/×1708/×111），随机行对照同样崩塌（6.62/7.13/8.70），12 步 heal 仅回到 6.49/6.57/7.85。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§38 / §38.1–§38.2，含执行前 OOM 修订与提交前 `DATA_DIR` 路径写法修订）与 `docs/README.md`。
