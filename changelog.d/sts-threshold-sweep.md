### Added（STS 阈值敏感性与 train 校准阈值评估）

- `sts_beam_loop` 新增 `--eval-thresholds`（最多 64 个，取值 `(0,1]`）：在 block/lowrank 单切分报告中对 baseline 与 final 的精确整数点积/平方范数分数按多阈值重判，不重训；新增 `threshold_sweep` 报告字段、`--eval-thresholds` 校验/单测，以及 `scripts/sts_threshold_sweep.py` 的 40 个冻结 run 复算与 seed 级 bootstrap/符号检验汇总。
- 固定 `0.5` 读数与旧预注册结果逐项一致；阈值网格 `0.20–0.80` 步长 0.05 的探索性分析显示：`0.20–0.55` 四组（STS12/STS13 × block/lowrank）仍全部 10/10 seed 改善；网格平均改善峰值分别为 +127.3/+318.9/+111.6/+207.8 对（峰值使用外部 test 标签，仅作诊断）；高阈值（STS12 `0.65` 起、STS13 `0.70` 起）收益明显收窄或转负。只在官方 STS-B train 选阈值时，四组 final 对 baseline 仍 10/10 seed 改善（+182.0/+407.4/+24.3/+97.3 对），但绝对 test 收益混合（如 STS12 baseline 850→1036，STS12 lowrank final 722.7→628.6）；不能声称 train-only 阈值校准已解决。同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（第 11/12.1/13 节）与 `docs/README.md`。
