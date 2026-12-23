### Docs / Research（隐空间 E4 公平预算拼接 MLP 与 4 seed CI）

- E4 规模 sweep 升级为 4 fold × 4 seed = 16 模型/结构，并输出模型级 95% Student t 区间；新增 `concat-onehot` 公平预算强基线（z onehot 输入、256 隐藏元、450 epoch），训练集从 `concat-raw` 的 `0.525` 提升到 `0.981`，但 held-out 仍只有 `0.500` CI `[0.369,0.631]`（非退化 `0.475`），说明拼接 MLP 失败不只是训练不足或 raw 编码；显式双线性与 `factor-r4` 仍为 `train=1.000`、held-out `1.000`、非退化 swap `0.803`、`I=2.534` bits（CI 同步记录）。
- 同步 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §4.4/§5、`WSP-LATENT-SPACE.md`、`docs/README.md` 与 `benchmarks/wsp-internal-logic/README.md`；拆分 `e4/scale/metrics.rs` 评分/CI 子模块并更新 module budget 与 god-object surface 台账。
