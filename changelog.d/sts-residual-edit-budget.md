### Added（STS 残差尾层硬改动预算，探索性负结果）

- `sts_beam_loop` 新增 `--residual-edit-budget <fraction>`：仅对 `residual=true` 尾层在 row-absmean 三值化后按 `|eff/row_scale − old_trit|` 保留 top-k 改动（384²×0.10 = 14,745），layer 0 不受预算约束；关闭时行为与 §25 逐字段一致（seed 7 final 247 wrong）。
- 新增 `scripts/sts_residual_budget.py` 与 L6 STS16 10 seeds × block/lowrank 共 20 个预注册探索性 run：残差层分别丢弃 19,259.2 / 87,114.1 个候选；fixed 0.5 block 207.0→237.3、lowrank 207.0→222.0，仍 0/10 优于单层 layer 0，仅 block 相对 §25 无约束尾层少 1.9 wrong（7/10），lowrank 反而多 8.8（1/10）。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§26）与 `docs/README.md`；STS16 标签已暴露，结论仍为探索性，预算只测 10% top-k，未替代正则/早停或真实中间隐藏态前向。
