### Docs / Research（隐空间 E3 真冲突任务向量验证）

- 更新 E3 冲突任务向量读数：4→16→1 两层 sign-hidden 三值 MLP 在 `+x0、−x0、+x1、−x1` 四个任务 × 8 seed 上，base 改为混合标签训练 50 轮以保留非零输出（`base_acc=0.266`、`base_zero_frac=0.469`）；相反任务对 16 对中 10 对冲突、`conflicts=1.06`、`min_task_acc=0.047`（同稀疏度随机 0.231）、`min_sat=0.862`；交叉任务对 32 对 `min_task_acc=0.496`（随机 0.262）、`min_sat=0.990`；48 对 `corr(conflicts,min_acc)=-0.512`，全部对 seed 均值差 `0.094 [0.050,0.139]`，结论边界见 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §3.3/§5。
