### Docs / Research（隐空间 E4 规模与低秩交互外推）

- 新增 E4 规模 sweep：16 条件 × 27 码 × 3 输出、4 互补 held-out 条件折 × 2 seed = 8 模型/结构；`bilinear` 与 `factor-r4` 均为 `train=1.000`、held-out `1.000`、`held_swap=0.707`（非退化 `0.803`）、`I(Z;Y|C)=2.233` bits（非退化 `2.534`）；`factor-r2` 受秩瓶颈限制 `train=0.660`、held-out `0.247`、`held_swap=0.727`、`I=2.045` bits；拼接 128 隐藏元 MLP 在同一预算下 `train=0.529`、held-out `0.461`（非退化 `0.397`）；dead-z 对照 held `0.414`、`held_swap=0.000`、`I=0.000` bits。
- 登记新模块 `benchmarks/wsp-internal-logic/src/latent/e4/scale.rs` 的 module budget 与 god-object surface 台账；同步 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §4.4、`docs/research/WSP-LATENT-SPACE.md`、`docs/README.md` 与 `benchmarks/wsp-internal-logic/README.md`。
