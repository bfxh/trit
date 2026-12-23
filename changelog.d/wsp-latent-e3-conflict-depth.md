### Docs / Research（隐空间 E3 真冲突任务向量扩到 3 层与强 base）

- E3 真冲突实验扩为三配置：`weak-2l`（4→16→1，混合 base 50 轮）、`weak-3l`（4→16→16→1，混合 base 30 轮保留非零输出）、`strong-3l`（4→16→16→1，先在一致三比特多数辅助任务训练 300 轮，`base_aux_acc=1.000`、`base_zero_frac=0.000`、目标任务 `base_acc=0.500`）。
- 新增 matched random 对照：对每对任务向量匹配每任务编辑数、支集交集数与目标冲突数；三配置中相反任务对 `min_task_acc=0.047/0.094/0.031`，均低于同稀疏度随机与 matched random（0.226–0.261），但 `corr(conflicts,min_acc)` 从 `-0.512` 变为 `-0.025`，说明原始冲突计数不充分。
- 拆分 `e3/conflict/{controls,mlp,stats}.rs`（可配置深度 MLP、matched random、聚合统计），更新 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §3.3/§5、`WSP-LATENT-SPACE.md`、`docs/README.md`、`benchmarks/wsp-internal-logic/README.md` 与 module budget / god-object surface 台账。
