### Added（真实 STS 束搜索的 train 内 K 折交叉验证）

- `sts_beam_loop` 新增 `--cv-folds K`（默认 `0`，支持 `2..=10`）与 `--guard-keep val`：外层 train 按 `seed` 打乱顺序轮转分 K 折，每折用 K−1 折做 fit 搜索、留 1 折做 validation；`val` 只保护当前折 baseline 判对的 validation pairs（无 test 泄漏），外层 test 仍只作最终审计。报告新增 `cv.fold_reports[]`、`cv.oof_val`、`cv.test_summary`、`cv.all_summary`。
- 为守住模块行数预算并复用单切分循环，拆出 `sts_beam_loop/run.rs`、`data.rs`、`cv.rs`、`validate.rs`，主文件 352→153 行、cli 91→74 行；`--cv-folds 0` 默认输出与旧版除计时字段外逐项一致（seed 7、top-256 4×2×8：238、train 101、test 137、`oracle_evals=10240`、16 步）。
- 读数（5 折、seed 7、top-256、4×2×8、margin）：`off` OOF val 104→105 / test 均值 138.4 (+0.4) / test 回归 5 / 0/5 折通过；`val` OOF val 104→103 / test 均值 137.8 (-0.2) / test 回归 4 / 1/5 折通过；`train` 137.8 / 4 / 1/5；`all` oracle test 均值 137.0 / 0 回归 / 5/5 折通过。seed 11/23 的 `val` 与 `off` test 逐折相同（12/5 个回归），未能复制 oracle 零回归。大窗口 top-1024/4096 与 32 步下 `val` test 均值升到 140.4/139.6/138.0、回归 19/11/6，`all` 才回到 137.8/137.6/136.4。
- 更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（新增第 7 节，未证栏移至第 8 节）、`docs/research/WSP-RL-SUITE.md`、`docs/README.md`；模块预算与职责面台账同步。
