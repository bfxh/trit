### Docs / Research（隐空间 E3 真冲突任务向量验证）

- 新增 E3 冲突任务向量读数：4→16→1 两层 sign-hidden 三值 MLP 在 `+x0、−x0、+x1、−x1` 四个任务 × 8 seed 上，相反任务对 16 对 `conflicts=1.44`、`min_task_acc=0.047`（同稀疏度随机 0.217）、`min_sat=0.685`；交叉任务对 32 对 `min_task_acc=0.500`（随机 0.250）、`min_sat=0.966`；48 对 `corr(conflicts,min_acc)=-0.640`，全部对 seed 均值差 `0.110 [0.070,0.151]`。base 混合训练后输出塌缩（`base_acc=0.000`、`base_zero_frac=1.000`），结论边界见 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §3.3/§5。
