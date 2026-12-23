### Docs / Research（隐空间 E4 未见条件泛化）

- 新增 E4 未见条件泛化 sweep：4 个互补 held-out 条件折 × 4 seed = 16 模型/结构；显式 `c×onehot(z)` 双线性三值生成器 `train=1.000`、held-out `1.000`、held-out swap `0.583`（非退化 3 折 `0.778`）、`I(Z;Y|C)=1.377` bits；拼接 256 隐藏元 MLP `train=0.834`、held-out `0.566`（非退化 3 折 `91/216=0.421`）、`I=0.605` bits；bilinear dead-z 对照 held `0.583`、swap `0.000`、`I=0.000` bits。`fold1` 的 `[0,7]` 条件目标对 z 退化，已加测试说明。
- E1 结果文档补充与 `WSP-BERT6-RESULTS.md` §3.14–§3.15 真实全量 STS/GPTQ g32 读数（f32 0.8274、GPTQ g32 0.7143、rank16 0.7769、rank128 0.7995）的对照边界；同步 `WSP-LATENT-SPACE.md`、`docs/README.md` 与 `benchmarks/wsp-internal-logic/README.md`。详见 `docs/research/WSP-LATENT-SPACE-RESULTS.md` §3.3、§4.3、§5。
