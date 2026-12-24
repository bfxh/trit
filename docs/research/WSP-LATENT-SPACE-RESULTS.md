# 隐空间最小实验读数（E1–E5，含 E4.6/E4.7/E4.8/E4.9/E4.10/E4.11/E4.12/E4.13/E5b）

> 状态：**可复算读数 + 对照/强制补测 + E1/E3/E4 扩展**（2026-12-23 首批；2026-12-24 补 E1 随机方向对照、E2 单坐标干预与子集强制，以及 E1 真实 MiniLM 复算、E3 随机基线与训练任务向量、E3 真冲突任务向量（2/3 层与强 base 复测）、E3 固定几何语义距离控制、E4 可训练生成器与未见条件泛化、E4 规模/低秩交互外推与公平预算拼接 MLP 4 seed 复测、E4 连续随机条件 VAE（5 变体、4 fold × 4 seed）、E4.6 采样/先验缺口扫描（β 0.5/1/2/4 与线性条件先验 5 配置）、E4.7 离散 mode 码本 + 连续残差混合 latent（K∈{4,8}、R∈{0,2,4}、β∈{0.5,1} 共 7 配置）、E4.8 先验缺口归因与 mode 条件残差先验（5 配置，条件级/精确级归因）、E4.9 先验缺口修复（7 配置 × 800 轮：分离式 per-mode 解码器、mode 位自监督、条件-模式先验均值与先验样本去噪，先验合法率最高 0.967）、E4.10 非仿射结构/新种子外推（10 配置 × dev/fresh 两 16 模型家族：二次非线性目标、raw/Cycle/Quadratic 特征、E4.9 精确复现与 fresh 新种子复测、全二次特征秩亏负对照）、E4.11 嵌套选择/超参泄漏检验（2 任务 × 8 候选 × 4 外层 fold × 12 留一条件 inner fold × 2 inner seed，nested/fixed_best/fixed_p0/oracle 四策略 16 模型 t-CI）、E4.12 非线性条件残差先验（2 任务 × 5 配置 × 4 fold × 4 seed：零先验、线性 CondMode 与 16 隐层 tanh MLP 高斯先验的均值/log 方差，denoise 关/开消融，cp/p0 逐位复现 E4.10 dev）、E4.13 特征可线性化对照（Raw vs 追加 `c0c1c2` 的 Triple 特征 × 5 配置 × 4 fold × 4 seed = 160 模型：三次双射目标；Raw 上 `cn_d1-cp_d1` recon/prior `+0.842/+0.851` 且 CI 不跨 0，Triple 上 `cp-b1-d1` recon/prior 达 `0.924/0.965`、`cn_d1-cp_d1` 全 CI 跨 0）、E5 隐藏状态商空间审计、E5b 最小三值隐状态宽度与 gauge 商比较）。代码拆为 `benchmarks/wsp-internal-logic/src/latent.rs`、`src/latent/{util,e1,e3,e3/trained,e3/conflict,e3/semantic,e4,e4/generalization,e4/scale,e4/scale/metrics,e5}.rs`、`src/latent/e3/conflict/{controls,mlp,stats}.rs`、`src/latent/e4/vae.rs`、`src/latent/e4/vae/{data,net,e46,e47,e48,e49,e49/eval,e410,e410/eval,e410/tests,e411,e411/eval,e411/tests,e412,e412/eval,e412/ops,e412/prior,e412/spec,e412/tests,e413,e413/tests}.rs`、`src/latent/e5/width.rs` 以及 `src/latent/e2.rs` / `src/latent/e2/forcing.rs`（独立 benchmark workspace，不进主 CI），入口 `--latent` 与 `--latent --real`。设计与判据见 [WSP-LATENT-SPACE.md](WSP-LATENT-SPACE.md)。
> 结论边界：E1 是 4×16 QAT 小层加真实 MiniLM 6 层 `query.weight` 的 row-absmean 随机 probe（不是 STS 全量前向，也不是 GPTQ g32；真实全量 STS/GPTQ g32 读数见 `WSP-BERT6-RESULTS.md` §3.14–§3.15）；E2 是现有 DFA/XOR/加法器夹具；E3 是合成编辑任务向量加 8×1 微型训练分类器、4-bit 真冲突任务向量（弱 2 层 / 弱 3 层混合 base 与 3 层三比特多数强 base，8 seed，全 16 输入穷举，并含同稀疏度与同支集/冲突数随机对照）以及固定几何随机编辑真值表语义距离控制（4 配置 × 8 seed × 128 对，按 `Trit::Pos` 定义 16 位真值表）；E4 是手写三值生成 toy 加 256 隐藏单元可训练三值生成器（f32 `tanh` 隐藏激活）、4 fold × 4 seed 的拼接/双线性三值生成器泛化对照，以及 16 条件 × 27 码 × 3 输出、4 fold × 4 seed 的拼接 MLP（原始输入与 onehot 强基线）/ 显式双线性 / 低秩因子化（rank 2 与 4）外推对照；E4.5 是 16 条件 × 8 模式 × 7 位、4 fold × 4 seed 的连续 4 维高斯隐变量条件 VAE toy（KL 退火，拼接/双线性解码器、确定性 AE 与 dead-z 对照）；E4.6 在同一 16×8×7 toy 上只比较 β 扫描（0.5/1/2/4）与线性条件先验 5 个配置，未缩小采样/先验缺口，是 toy 负结果；E4.7 在同一 toy 上用 7 个离散码本 + 连续残差混合配置提升 recon/sample/swap，但先验合法率仍只有 `0.409–0.646`，未闭合先验缺口；E4.8 在 5 个配置上归因（条件级诊断显示残差先验不匹配为主、mode 码/解码覆盖亦有限；mode 条件残差先验不闭合，残差 KL×2 把 prior 提到 `0.679` 但 swap/probe 与模式覆盖下降）；E4.9 在同一 toy 上以 7 配置 × 16 模型、800 轮修复（分离式 per-mode 仿射解码器 + 可见 mode 3 位离散码自监督 + 条件-模式线性先验均值 + 先验残差样本解码器去噪），最优配置 recon/sample/swap/prior 为 `0.930/0.923/0.888/0.967`（prior 95% CI `[0.941,0.993]`）且残差未坍缩；纯离散 `sep-r0-bits` 也到 `0.838/0.836/0.832/0.873`；仍是同一个小 toy，不外推真实 VAE/diffusion；E4.10 在同一 toy 上把目标换成保持 3 位可见 mode 签名的二次双射（每 mode 16 点双射、前 4 位 `(-w0w1,-w1w2,-w2w3,w3)`），并比较 raw/Cycle/Quadratic 特征与 dev/fresh 两套 16 模型种子：dev 上 `affine-raw-best` 精确复现 E4.9 `0.930/0.923/0.888/0.967`，二次目标上 `quad-cycle-best` 达 `0.900/0.896/0.852/0.941`、fresh 达 `0.889/0.879/0.877/0.910`，而 `quad-raw-best` 仅 `0.008/0.005/0.007/0.010`；`affine-quad-best` 因 12 个训练条件上 `[1,c,6 个二次项]` 秩 10<11 不可辨识、held recon 仅 `0.312`；仍是固定 toy、固定超参/800 轮与同一 4 fold，非嵌套 CV、不外推真实 VAE/diffusion；E4.11 在同一 toy 上补做 2 任务 × 8 候选 × 4 外层 fold × 12 留一条件 inner fold × 2 inner seed 的嵌套选择（每任务 896 模型、共 1792 模型）：Affine nested recon/sample/swap/prior `0.869/0.854/0.846/0.883` vs fixed_best `0.908/0.896/0.896/0.939` vs fixed_p0 `0.719/0.690/0.660/0.768`（nested-fixed_best 前三项 CI 不跨 0），Quadratic nested `0.871/0.869/0.867/0.905` vs fixed_best `0.898/0.893/0.897/0.933` vs fixed_p0 `0.084/0.082/0.075/0.146`；8/8 外层选择都选中 `bits_aux=1.5`，修复收益不是纯调参假象，但固定最优读数有乐观偏差且 `prior`/`denoise` 选择不稳；oracle 仅作外层 held 上界参考，仍是 toy/固定 4 fold/800 轮，不外推真实 VAE/diffusion；E4.12 在同一 toy 上检验非线性条件残差先验：5 配置（`p0-b1-d1`、`cp-b1-d0/1`、`cn-b1-d0/1`；`CondMlp` 为共享 16 维 tanh 隐层按 mode 输出残差均值与对角 log 方差的 MLP 高斯先验）× 4 fold × 4 seed = 16 模型/配置，`cp-b1-d1` 与 `p0-b1-d1` 逐位复现 E4.10 dev；Affine 上 `cn-b1-d1` recon/sample/swap/prior `0.902/0.896/0.890/0.935` vs `cp-b1-d1` `0.930/0.923/0.888/0.967`，`cn_d1-cp_d1` 差 `-0.027/-0.027/+0.001/-0.032` 均 CI 跨 0；Quadratic 上 `cn-b1-d1` `0.900/0.894/0.901/0.923` vs `cp-b1-d1` `0.900/0.896/0.852/0.941`，差 `0.000/-0.002/+0.049/-0.018` 均 CI 跨 0；无 denoise 时 `cn-b1-d0` 也未显著优于 `cp-b1-d0`；denoise 对 `cn` 仍显著提升 swap（Affine `+0.243 [+0.137,+0.349]`、Quadratic `+0.273 [+0.171,+0.375]`），MLP 先验方差饱和到上界 `sigma=2.718`、active_res 降到 `0.69/4`（Affine）与 `0.56/4`（Quadratic），说明本 toy 里非线性/异方差先验未闭合额外缺口，线性 `CondMode` 已足够；仍是固定 toy/4 fold/800 轮/5 配置，不外推真实 VAE/diffusion/flow；E4.13 在同一 16×8×7 toy 上把目标换成三次双射（仅按 `mode & 4` 翻转符号，固定立方项 `c0c1c2`），对照 Raw 与 raw+`c0c1c2` 的 Triple 特征：每特征集 5 配置 × 4 fold × 4 seed = 16 模型/配置、共 160 模型；Raw 上 `cn-b1-d1` recon/sample/swap/prior `0.896/0.880/0.434/0.918` vs `cp-b1-d1` `0.055/0.043/0.033/0.067`（`cn_d1-cp_d1` recon `+0.842 [+0.793,+0.890]`、sample `+0.837 [+0.786,+0.887]`、swap `+0.401 [+0.374,+0.428]`、prior `+0.851 [+0.780,+0.923]`），`cn-b1-d0` 达 `0.943/0.889/0.372/0.940`；Triple 上 `cp-b1-d1` 达 `0.924/0.897/0.646/0.965`、`cn-b1-d1` `0.934/0.917/0.706/0.952`，`cn_d1-cp_d1` 五项 CI 全跨 0；说明 E4.12 的“MLP 无收益”是因为两任务在各自特征下线性可分，特征覆盖真非线性项后线性 CondMode 已足够，MLP 仅在 Raw 特征缺失该立方项时补缺口；仍是固定 toy/4 fold/800 轮/单立方项与 oracle 特征，不外推真实 VAE/diffusion/flow 或自动特征发现；E5 是 parity/mod3 编译网、`at_least_two_ones` 与三数十进制加法器 `D_carry` 的隐藏层商空间审计（隐藏类、Myhill–Nerode/进位参考类、碰撞与交叠块、宽度）；E5b 只在声明搜索类（单隐藏层、`word::encode`、权重/偏置 `{-1,0,1}`）与有界域内枚举最小三值宽度并比较 gauge 规范签名，`k_capacity` 是状态编码信息下界，`k_net_le2=none` 只表示宽度 ≤2 未找到线性读出见证。都不是通用神经网络结论。都不是大模型训练/生成结论，也不构成 Lean 证明。

## 0. 复算与总览

```bash
cargo run --manifest-path benchmarks/wsp-internal-logic/Cargo.toml --release --bin wsp-internal-logic -- --latent
TRIT_MINILM_SAFETENSORS=/path/to/model.safetensors \
  cargo run --manifest-path benchmarks/wsp-internal-logic/Cargo.toml --release --bin wsp-internal-logic -- --latent --real
cargo test --manifest-path benchmarks/wsp-internal-logic/Cargo.toml --release
```

E1 真实分支使用的 `model.safetensors` 为 `sentence-transformers/all-MiniLM-L6-v2` 快照 `1110a243fdf4706b3f48f1d95db1a4f5529b4d41`，SHA256 `53aa51172d142c89d9012cce15ae4d6cc0ca6895895114379cacb4fab128d9db`；文件不放进仓库，只用环境变量指向本地副本。

| 实验 | 对象 | 一句话读数 | 判定 |
|---|---|---|---|
| E1 合成 | 4×16 QAT 参数潜空间 | 三值化残差 `R=W−s·T` 的 `rho=0.3632`；低秩侧车 rank 1/2/4 把测试 MSE 从 `0.26450` 降到 `0.17102/0.11117/0.01974`，均显著低于同 rank/同范数随机方向对照（均值 `0.40697/0.50231/0.63484`）；boundary margin 与单 trit 翻转影响的 Pearson 仅 `-0.025` | 残差方向有信号，不只是秩/能量；margin 单独不能预测单点翻转影响 |
| E1 真实 MiniLM | 6 层 `query.weight`（384×384） | row-absmean 三值化 `rho_mean=0.5217`；rank 4/16/64 回收 probe MSE 均值 `7.7%/22.6%/56.7%`；rank 64 随机方向仍比三值基线差；margin 相关性均值 `-0.080` | 真实层上残差低秩子空间仍有可用信号；随机 probe 不等于 STS 任务指标，margin 相关性弱 |
| E2 | 激活隐空间 | `at_least_two_ones` 15 串 → 8 类隐藏向量（9 单元），最小 3 单元状态子集有 8 个（`canonical_subset=[0,2,4]`）；单坐标取反改变 `34/135` 输出（子集 `8/45`、非子集 `26/90`、成对翻转 `11/45`）；把子集强制成 8 种模式仅 `74/120` 与状态预测一致，全部 `3^9` 隐藏向量上接受一致 `13586/19683`；XOR 4 输入 → 3 类；加法器 `D_carry` 逐层隐藏类 2304→1232→601→513→513 | 隐藏层是有限商空间；“决定状态”的 3 坐标子集不等于单坐标或子集干预下的机制承重 |
| E3 合成 | 5 个编辑任务对 | 无冲突对 `min_target_satisfied=1.000`；完全冲突的 A-D 为 `0.000`，部分冲突的 B-D 为 `0.500`；同稀疏度随机编辑的 `min_sat` 均值 `0.890`，略高于真实任务均值 `0.850` | 合成夹具上“支集重叠+目标冲突”能预测合并满足率；随机编辑多不重叠，未显示任务向量在 `min_sat` 上优于随机 |
| E3 训练 | 8×1 三值分类器，4 任务×4 seed | 单任务 held-out 准确率 `base=0.375 → tuned=1.000`；24 个合并对 `min_task_acc=0.417`（同稀疏度随机对照 `0.365`）、`min_sat=1.000`（随机 `0.868`）；`conflicts=0`；`corr(jaccard,min_acc)=0.914`、`corr(cosine,min_acc)=0.989` | 合并会明显掉准确率，仅略高于随机；编辑满足率高不等于行为保住；夹具无冲突，冲突相关性不可评估 |
| E3 冲突 | 4-bit 三值 MLP，3 配置（弱 2L/3L 混合 base + 3L 三比特多数强 base），4 任务×8 seed | 相反任务对（16 对）：weak-2l `conflicts=1.06`、`min_task_acc=0.047`（同稀疏度随机 `0.236`、matched random `0.256`）；weak-3l `conflicts=1.00`、`min_task_acc=0.094`（`0.258` / `0.226`）；strong-3l `base_aux_acc=1.000`、`base_zero_frac=0.000`、`conflicts=1.44`、`min_task_acc=0.031`（`0.255` / `0.261`）；三配置全部对 seed 均值差（对 matched random）`0.083 [0.037,0.129]` / `0.081 [0.044,0.118]` / `0.061 [0.020,0.102]` | 相反任务合并掉点跨深度和强 base 仍出现，且低于同支集/冲突数随机对照；但 `corr(conflicts,min_acc)` 从 `-0.512` 变为 `-0.025`，原始冲突计数不是充分解释；仍是 4-bit toy，不能外推真实模型 |
| E3 语义 | 4-bit 随机编辑真值表，固定几何 4 配置 × 8 seed × 128 对 | `disjoint-12`：slope `-0.578`、`corr=-0.695`、`R²=0.483`、高-低四分位差 `-0.200 [-0.238,-0.161]`；`shared4-c0`：slope `-0.614`、`corr=-0.731`、`R²=0.535`、四分位差 `-0.221 [-0.236,-0.206]`；`shared4-c2`：slope `-0.572`、`R²=0.541`、差 `-0.217`；`shared4-c4`：slope `-0.562`、`R²=0.540`、差 `-0.214` | 在编辑数、交集、冲突数精确固定下，真值表语义距离仍强预测合并掉点；`conflicts=0` 也显著，说明坐标冲突计数不是充分解释；4-bit toy |
| E4 手写 | 离散码本生成 toy | live-z：`I(Z;Y\|C)=1.711` bits、`z_codes_used=9/9`、交换 z 输出变化 `102/144`；dead-z 全为 `0` / `1/9` / `0/144` | 指标能区分“用了 z”和“z 坍塌”；36 对只产生 9 种输出，容量有碰撞 |
| E4 训练 | 256 隐藏元三值生成器 | 6 训练条件：`54/54` 精确、`I(Z;Y\|C)=1.224` bits、`z_codes_used=9/9`、swap `112/216`；held-out 2 条件仅 `8/18`（每条件 `4/9` 多数类），swap `0/72`；dead-z 训练 `34/54`、`I=0`、`1/9`、swap `0/216` | 训练条件上学会因果使用 z；对未见 c 退化为常量输出，未泛化 |
| E4 泛化 | 4 fold × 4 seed，显式 `c×onehot(z)` 双线性三值生成器 vs 拼接 MLP | concat：`train=0.834`、held-out 精确 `0.566`、held-out swap `0.287`、`I=0.605` bits；bilinear：`train=1.000`、held-out `1.000`、swap `0.583`、`I=1.377` bits；非退化 3 fold 上 concat held `91/216=0.421` vs bilinear `216/216=1.000`；bilinear dead-z 对照 held `0.583`、swap `0.000`、`I=0.000` bits | 显式条件×z 交互特征把 6 条件学到的 z 用法泛化到互补 held-out 条件；拼接 256 隐藏 MLP 仍泛化失败；dead-z 无 z 信息 |
| E4 规模/低秩 | 16 条件 × 27 码 × 3 输出，4 fold × 4 seed，拼接（raw/onehot 强基线） / 显式双线性 / 因子 rank 2/4 / dead-z | 显式双线性与 factor-r4 均 `train=1.000`、held-out `1.000` CI `[1.000,1.000]`、非退化 swap `0.803` CI `[0.783,0.822]`、非退化 `I=2.534` bits CI `[2.459,2.609]`；concat-raw `train=0.525`、held-out `0.462`；concat-onehot `train=0.981`、held-out `0.500` CI `[0.369,0.631]`、非退化 held `0.475` CI `[0.363,0.587]`、非退化 swap `0.744`、`I=2.180` bits；factor-r2 `train=0.651`、held-out `0.266`、swap `0.727`、`I=2.051` bits；dead-z held `0.396`、swap `0.000`、`I=0.000` bits | 显式交互与满秩因子化在 4 seed 上精确外推；rank 2 瓶颈失败但不是 z 坍塌；拼接 onehot 强基线能把训练集拟合到 `0.981`，held-out 仍只有 `0.500`（非退化 `0.475`），说明不只是单纯训练预算问题；dead-z 仅常量命中 |
| E4 随机 VAE | 条件 VAE toy，16 条件 × 8 模式 × 7 位，4 维高斯隐变量，4 fold × 4 seed，5 变体 | `cvae-bilinear`：recon held `0.672` CI `[0.565,0.778]`、sample held `0.470`、swap held `0.376`、prior valid `0.353`、prior modes `5.98/8`、KL `2.707`、active dims `3.88/4`；`cvae-concat`：held `0.088`、swap held `0.026`、KL `2.482`；`ae-bilinear`：held `0.494`、swap `0.094`；`dead-z` held `0.008` | 显式 `c×z` 双线性交互明显提高随机隐变量的未见条件复用，但随机采样与先验覆盖仍有限；KL 退火避免完全后验坍塌，却未得到条件无关的模式隐变量；纯 toy，不是真实 VAE/diffusion |
| E4.6 采样/先验 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，5 配置：β0.5/1/2/4 + 线性条件先验 | `beta1` 复现 `cvae-bilinear`：recon held `0.672`、sample held `0.470`、swap held `0.376`、prior valid `0.353`、KL `2.707`；`beta0.5`：recon `0.594`、sample `0.503`、swap `0.338`、prior `0.309`、KL `4.064`（配对差 vs beta1：recon `-0.078 [-0.135,-0.022]`、sample `+0.033 [-0.005,+0.071]`、prior `-0.044 [-0.067,-0.021]`）；`beta2`：recon `0.152`、sample `0.086`、prior `0.151`、KL `0.398`；`beta4`：recon `0.016`、sample `0.013`、prior `0.074`、KL `0.001`；`condprior-beta1`：recon `0.559`、sample `0.407`、swap `0.325`、prior `0.320` | 未找到同时缩小采样与先验缺口的配置：β0.5 仅把 recon-sample 均值差从 `0.202` 降到 `0.091`，但代价是显著 held 重建/先验下降，且 sample 配对差 CI 跨 0；β≥2 后验坍塌；线性条件先验也略退化；toy 负结果 |
| E4.7 混合 latent | 同 E4.5 16×8×7 toy，4 fold × 4 seed，7 配置：K∈{4,8} 离散码本 × R∈{0,2,4} 高斯残差（β=0.5/1） | 纯离散 `k8-r0`：recon held `0.490`、sample `0.480`、swap `0.410`、prior `0.541`、prior modes `4.23/8`；加残差 `k8-r4`：recon `0.799 [0.667,0.931]`、sample `0.630 [0.502,0.759]`、swap `0.753 [0.591,0.915]`、prior `0.539`、modes `6.84/8`；`k8-r2` prior 最高 `0.646`；`k8-r4-b05` sample 最高 `0.681` 但 prior `0.409`；`k4-r4` recon `0.805`、sample `0.623`、swap `0.680`、prior `0.481` | 相对 E4.5 `cvae-bilinear`（`0.672/0.470/0.376/0.353`）混合 latent 同时提升 recon/sample/swap，最大是 swap；但先验合法率仍只有 `0.41–0.65`、最多 `6.84/8` 模式，残差活跃 3/4 维且探针 `0.77–0.86`，未坍缩为先验；toy 且跨实验均值比较非配对 CI |
| E4.8 先验归因 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，5 配置：`k8-r4-p0`/`k8-r4-pm`/`k8-r4-kl2`/`k8-r4-pm-kl2`/`k8-r2-pm` | `p0` 复现 `k8-r4`（recon/sample/swap/prior `0.799/0.630/0.753/0.539`）；条件级归因：`uniform_resmean_cond=0.747`、`code_prior_cond=0.520`（`prior_valid=0.539`）；`pm` prior `0.522`（配对差 `-0.017 [-0.071,+0.037]`）、modes `6.98/8`、probe `0.938`；`kl2` prior `0.679`、modes `6.05/8`、`code_prior_res=0.593`、`code_prior_cond=0.689`、`uniform_resmean=0.104`、`uniform_resmean_cond=0.690`、active `0.94/4`、probe `0.527`；`pm-kl2` prior `0.583`；`r2-pm` prior `0.499` | 残差先验 mismatch 是条件合法率主要瓶颈（`.799→.520`），mode 随机化次之（`.799→.747`）；由 mode 条件高斯均值不能闭合（`pm` 只改变残差/码的信息分配）；残差 KL×2 靠残差坍缩提高 prior 但仍远未到 1 且损失 recon/swap/probe 与模式覆盖；toy 且都是模型级配对 CI |
| E4.9 先验修复 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，800 轮，7 配置：分离式 per-mode 仿射解码器 + 可分离残差 logit 通道；`bits_aux`（可见 mode 3 位离散码自监督）、`denoise`（先验残差样本解码器去噪）、`prior`（Zero/Mode/CondMode 条件-模式线性先验均值）消融 | 最优 `sep-r4-cp-bits-dn`：recon `0.930 [0.883,0.977]`、sample `0.923 [0.874,0.972]`、swap `0.888 [0.843,0.933]`、probe `0.826`、prior `0.967 [0.941,0.993]`、prior modes `7.62/8`、`code_prior_res=0.924`、`code_prior_cond=0.959`、`codes_used=7.7/8`、`kl_res=0.043`、active `1.38/4`、sigma `1.001`；纯离散 `sep-r0-bits` recon/sample/swap/prior `0.838/0.836/0.832/0.873`；无 bits/denoise 的 `sep-r4-p0` 仅 `0.758/0.700/0.673/0.734`；零先验+bits+denoise `sep-r4-p0-bits-dn` prior `0.888`；per-mode 先验 `sep-r4-pm-bits-dn` prior `0.924`；有 cp 无 denoise `sep-r4-cp-bits` recon `0.936` 但 swap 仅 `0.581` | 针对 E4.8 瓶颈的修复在 toy 上同时提高 recon/sample/swap/prior，先验合法率从 `0.539` 提到 `0.967` 且不靠残差坍缩；mode 位自监督让纯离散也到 `0.87` prior，条件-模式先验均值与先验样本去噪分别补掉失配和 swap 退化；仍是固定 toy 与 16 模型 CI，非通用 VAE/diffusion 结论 |
| E4.10 非仿射/新种子外推 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，800 轮，10 配置 × dev/fresh 两 16 模型家族（共 320 模型）；新二次目标 `(-r0r1,-r1r2,-r2r3,r3)` + raw/Cycle/Quadratic 特征 | dev 精确复现 E4.9：`affine-raw-best` recon/sample/swap/prior `0.930/0.923/0.888/0.967`；二次目标上 `quad-raw-best` held `0.008/0.005/0.007/0.010`，`quad-cycle-p0` `0.102/0.097/0.108/0.156`，`quad-cycle-best` `0.900/0.896/0.852/0.941`（prior CI `[0.894,0.988]`）；全 6 二次项 `affine-quad-best` held recon `0.312`（recon_seen `0.934`，秩亏）；fresh 上 `affine-raw-best` `0.893/0.879/0.886/0.949`（prior CI `[0.921,0.977]`）、`quad-cycle-best` `0.889/0.879/0.877/0.910`；无 denoise 的 `quad-cycle-cp-bits` swap 仅 `0.685/0.710` | 在可辨识二次特征下 E4.9 修复仍把 recon/swap/prior 拉高且不依赖原 16 模型种子；仅换 raw 特征在二次任务失败，全 6 二次项在 12 训练条件上秩 10<11 导致 held 崩溃；仍是固定 toy/固定超参/同一 4 fold 超参选定，非嵌套 CV，不外推真实 VAE/diffusion |
| E4.11 嵌套选择/超参泄漏 | 同 E4.5 16×8×7 toy；4 外层 fold × 12 留一条件 inner fold × 2 inner seed，每任务 8 候选（`prior`×`bits_aux`×`denoise`）× 768 inner + 128 outer 模型 = 896 模型/任务（两任务共 1792）；任务为 Affine+Raw 与 Quadratic+Cycle | Affine：`nested` recon/sample/swap/prior `0.869/0.854/0.846/0.883`、`fixed_best` `0.908/0.896/0.896/0.939`、`fixed_p0` `0.719/0.690/0.660/0.768`、`oracle` `0.924/0.913/0.913/0.942`；`nested-fixed_best` 配对差 `-0.039 [-0.072,-0.007]` / `-0.043 [-0.085,-0.001]` / `-0.050 [-0.095,-0.005]` / `-0.056 [-0.119,+0.007]`。Quadratic：`nested` `0.871/0.869/0.867/0.905`、`fixed_best` `0.898/0.893/0.897/0.933`、`fixed_p0` `0.084/0.082/0.075/0.146`、`oracle` `0.902/0.891/0.897/0.935`；`nested-fixed_best` 差 `-0.027 [-0.101,+0.047]` / `-0.024 [-0.096,+0.049]` / `-0.029 [-0.104,+0.046]` / `-0.028 [-0.086,+0.031]`。选中计数：Affine `p0-b1-d1`×2 + `cp-b1-d1`×2；Quadratic `p0-b1-d0`×1 + `cp-b1-d1`×3 | 嵌套选择远高于无修复 `fixed_p0`，8/8 外层选择都取 `bits_aux=1.5`，修复收益不是纯调参假象；但 Affine 上 `nested` 比 `fixed_best` 低 3.9–5.0 点且 recon/sample/swap CI 不跨 0，固定最优读数有乐观偏差；`prior`/`denoise` 逐 fold 选择不稳，oracle-nested 差 Affine 显著（+5.5–6.7 点）而 Quadratic CI 跨 0；仍是固定 toy/4 fold/800 轮，oracle 非可部署策略，不外推真实 VAE/diffusion |
| E4.12 非线性条件残差先验 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，800 轮，2 任务 × 5 配置（`p0-b1-d1`、`cp-b1-d0`、`cp-b1-d1`、`cn-b1-d0`、`cn-b1-d1`）× 16 模型 = 160 模型；`CondMlp` 为共享 16 隐层 tanh → 每 mode 输出 4 维均值 + 4 维对角 log 方差的高斯先验 | Affine：`cp-b1-d1` `0.930/0.923/0.888/0.967`、`cn-b1-d1` `0.902/0.896/0.890/0.935`，`cn_d1-cp_d1` `-0.027 [-0.104,+0.049]` / `-0.027 [-0.108,+0.053]` / `+0.001 [-0.071,+0.074]` / `-0.032 [-0.087,+0.023]`；`cn-b1-d0` `0.924/0.879/0.646/0.886` vs `cp-b1-d0` `0.936/0.885/0.581/0.909`（swap `+0.066 [-0.074,+0.205]`）；`cn_d1-cn_d0` swap `+0.243 [+0.137,+0.349]`。Quadratic：`cp-b1-d1` `0.900/0.896/0.852/0.941`、`cn-b1-d1` `0.900/0.894/0.901/0.923`，`cn_d1-cp_d1` `0.000 [-0.070,+0.070]` / `-0.002 [-0.073,+0.069]` / `+0.049 [-0.051,+0.150]` / `-0.018 [-0.083,+0.047]`；`cn_d1-cn_d0` swap `+0.273 [+0.171,+0.375]`、sample `+0.125 [+0.046,+0.204]`、prior `+0.110 [+0.031,+0.189]`；两任务 `cn-b1-d1` 的 `prior_sigma` 均饱和到 `2.718`（log 方差上界 2），active_res 仅 `0.69/4` 与 `0.56/4`；`cp-b1-d1` 与 `p0-b1-d1` 逐位复现 E4.10 dev | 非线性/异方差 MLP 高斯先验在 Affine 与 Quadratic 上都未显著优于线性 `CondMode`（`cn_d1-cp_d1` 五项 CI 均跨 0），无 denoise 时也无显著收益；denoise 对 MLP 先验仍显著提升 swap，说明本 toy 中先验均值已足够线性、去噪仍关键；MLP 先验把方差推到上界且 active_res 更低，未见额外条件结构收益；仍是固定 toy/4 fold/800 轮/5 配置，不外推真实 VAE/diffusion/flow |
| E4.13 特征可线性化对照 | 同 E4.5 16×8×7 toy，4 fold × 4 seed，800 轮，2 特征集（Raw、raw+`c0c1c2` Triple）× 5 配置（`p0-b1-d1`、`cp-b1-d0/1`、`cn-b1-d0/1`）× 16 模型 = 160 模型；三次双射目标 `[±c0c1c2,±c1,±c2,±c3]`（`mode & 4` 翻转符号） | Raw：`cp-b1-d1` recon/sample/swap/prior `0.055/0.043/0.033/0.067`、`cn-b1-d1` `0.896/0.880/0.434/0.918`、`cn-b1-d0` `0.943/0.889/0.372/0.940`；`cn_d1-cp_d1` `+0.842 [+0.793,+0.890]` / `+0.837 [+0.786,+0.887]` / `+0.401 [+0.374,+0.428]` / `+0.851 [+0.780,+0.923]`；`cn_d1-cn_d0` recon `-0.047 [-0.085,-0.009]`、swap `+0.062 [-0.002,+0.126]`。Triple：`p0-b1-d1` `0.783/0.719/0.781/0.794`、`cp-b1-d1` `0.924/0.897/0.646/0.965`、`cn-b1-d1` `0.934/0.917/0.706/0.952`，`cn_d1-cp_d1` `+0.010 [-0.047,+0.066]` / `+0.020 [-0.040,+0.080]` / `+0.059 [-0.100,+0.219]` / `-0.014 [-0.040,+0.012]` 全跨 0；`tri_cp_d1-raw_cp_d1` `+0.869/+0.854/+0.614/+0.898`，`tri_cn_d1-raw_cn_d1` recon `+0.037 [-0.011,+0.085]`、swap `+0.272 [+0.149,+0.395]` | Raw 特征下线性 CondMode 几乎失败，CondMLP 补上立方项、recon/prior 约 +0.84/+0.85；Triple 特征线性化后 cp/cn 差异全 CI 跨 0、线性 CondMode 达 `0.924/0.965`，说明 E4.12 零增益是任务在给定特征下线性可分；Raw 上 denoise 对 cn 反而降低 recon（`-0.047`），Triple 上 denoise 仍显著提升 swap（cn `+0.377`、cp `+0.374`）；仍是固定 toy/单立方项/oracle 特征，不外推真实 VAE/diffusion/flow |
| E5 | 隐藏状态商空间 | parity max_len4：31 词→31 隐藏类 vs 2 最小 DFA 状态（width16/20，quotient31，collisions0，max_variants16）；mod3：31 vs 3（width17/23，max_variants11）；`at_least_two_ones`：8 隐藏类 vs 3 状态（quotient8，split2，max_variants4）；加法 `D_carry` 4 隐藏层：类 2304→1232→601→513 vs 进位 8，商块 2304→1296→729→729，碰撞类 0→64→116→168、冲突词对 0→256→4256→8448 | 编译 DFA 因输入直通严重过细化；`at_least_two_ones` 隐藏类是行为商的确定性但非最小细化；加法越深层跨进位碰撞越多；均为夹具/表示特定结论 |
| E5b 最小宽度/gauge | parity/mod3 max_len4（31 词）与 `at_least_two_ones` max_len3（15 词）；单隐藏层三值阈值枚举；gauge 规范签名与行为商 | parity/mod3：`k_capacity=1`、`k_sep=2`、`k_net_le2=none`；编译 layer0 width16/17、31 类、`exact_quotient=false`、constant_dims 4/5、duplicate_dims 3/4、essential_nonconst12；状态重标号编译 9/9 层 gauge 同构。`at_least_two_ones`：`k_capacity=1`、`k_sep=1`、`k_net_le2=1`，实际 width1 compact net 接受 15/15；existing width9/8 类 vs compact width1/3 类 `exact_quotient=true`；二者 `gauge_equivalent=false`、`behavior_quotient_isomorphic=true` | parity/mod3 在声明单层阈值搜索类内分离宽度 2、宽度≤2 未找到三值线性读出；`at_least_two_ones` 1 个隐藏 trit 即达到行为商；同函数重标号编译在 gauge 商下同构，过细化/重复坐标为表示装饰；只限声明搜索类与有界域 |

## 1. E1：参数潜空间（QAT 小层与真实 MiniLM）

### 1.1 合成 4×16 QAT 小层

**夹具。** `TernaryLinear` 4 行 × 16 列，固定种子；输入 `x∈[−0.5,0.5]^16`，目标由固定 `true_w` 线性生成（带 0.03 噪声）；训练 25 轮 × 96 样本，`Ste::Identity`，`lr=0.0005`；测试 96 样本。训练后导出 `latent`、每行 `scale` 与 `q = quantize_with_scale(latent, scale)`，用 `LowRankResidual::build` 构造 `R` 的 top-r 侧车。

**读数。**

```text
f32_latent_mse=0.01974 ternary_mse=0.26450 residual_rho=0.3632
margin: p10=0.0315 p50=0.2372 p90=0.4350 | pearson(margin, |delta_mse|)=-0.025
rank=0 mse=0.26450 sidecar_params=0
rank=1 mse=0.17102 sidecar_params=20 random_mse=0.40697 random_range=[0.30915,0.50306]
rank=2 mse=0.11117 sidecar_params=40 random_mse=0.50231 random_range=[0.35275,0.64916]
rank=4 mse=0.01974 sidecar_params=80 random_mse=0.63484 random_range=[0.50157,0.81151]
rank=8 mse=0.01974 sidecar_params=80 random_mse=0.58523 random_range=[0.46392,0.71189]
```

- `f32_latent_mse` 用 `latent` 直接做 f32 前向，`ternary_mse` 用 `scale·T` 前向；两者差 `0.24476`，说明这个层被三值化丢掉的残差量不小（`rho=0.3632` 是 Frobenius 相对残差）。
- 侧车 rank 1/2/4 单调降低 MSE，rank 4 等于 f32 基线；因为 `rows=4`，rank 4 已满秩，rank 8 被 `LowRankResidual::build` 截到 rank 4（`sidecar_params` 同为 80）。这只验证侧车协议与小层重构，不说明所有层都能用 rank 4。
- 随机方向对照：固定 16 个种子构造同 rank、同 Frobenius 范数的正交随机残差，rank 1/2/4 的 MSE 均值 `0.40697/0.50231/0.63484`（范围分别 `[0.30915,0.50306]`、`[0.35275,0.64916]`、`[0.50157,0.81151]`），都高于 ternary 基线 `0.26450`；而实际残差侧车降到 `0.17102/0.11117/0.01974`。因此收益来自残差子空间的方向，不只是“多加了同能量的秩 r 修正”；该对照只在这个合成小层、固定种子和 16 次随机抽样上成立。
- boundary margin 的分位数全为正（p10=0.0315，p50=0.2372，p90=0.4350），但 `Pearson(margin, |delta_mse|) = -0.025`：在这个夹具里，margin 大小与“把该 trit 翻到相邻取值造成的 MSE 变化”基本无线性关系。单点翻转影响还取决于输入/输出 scale 与该坐标的权重，不能只用 margin 代替。

### 1.2 真实 MiniLM 6 层 `query.weight`

**夹具。** 从 `model.safetensors` 读取 `encoder.layer.{0..5}.attention.self.query.weight`（各 384×384），用 `Weights::to_layer()` 做**行 absmean 三值化**：每行取 `scale = mean(|w|)`，`trit = quantize_with_scale(row, scale)`，残差 `R = W − s·T`。对每层用固定种子生成 64 个随机 probe 输入 `x_j ∈ R^384`（每坐标 `uniform[−1,1]/√384`），比较 f32 输出与三值/侧车输出；`LowRankResidual` 容量 64，在 rank 4/16/64 上截断；随机方向对照用同 rank、同 Frobenius 范数的随机 `U Vᵀ`，每 rank 4 次。这里测的是**单层 query 投影的随机 probe MSE**，不是 STS 全量前向，也不是 `WSP-BERT6-RESULTS.md` §3.15 的 GPTQ g32 三值化。

**读数。**

| layer | rho | margin p50 | pearson(margin, \|delta_mse\|) | rank0 probe_mse | rank4 energy | rank16 energy | rank64 energy |
|---|---|---|---|---|---|---|---|
| 0 | 0.5196 | 0.1767 | -0.063 | 0.000820 | 0.080 | 0.229 | 0.577 |
| 1 | 0.5171 | 0.1790 | -0.081 | 0.000654 | 0.080 | 0.247 | 0.566 |
| 2 | 0.5223 | 0.1798 | -0.086 | 0.000609 | 0.086 | 0.240 | 0.564 |
| 3 | 0.5208 | 0.1777 | -0.081 | 0.000614 | 0.057 | 0.209 | 0.561 |
| 4 | 0.5294 | 0.1787 | -0.086 | 0.000602 | 0.092 | 0.242 | 0.594 |
| 5 | 0.5211 | 0.1786 | -0.082 | 0.000519 | 0.065 | 0.189 | 0.541 |
| 均值 | 0.5217 | 0.1784 | -0.080 | 0.000636 | 0.077 | 0.226 | 0.567 |

- `energy = 1 − probe_mse(rank) / probe_mse(rank0)`：top-4 奇异方向回收约 `5.7%–9.2%` probe 残差 MSE，top-16 回收 `18.9%–24.7%`，top-64 回收 `54.1%–59.4%`。top-64 把 probe_mse 从 `0.000519–0.000820` 降到 `0.000238–0.000346`。
- 随机方向对照：同 rank、同 Frobenius 范数的随机残差没有帮助，反而把 probe_mse 抬高到三值基线之上；rank 64 随机均值范围 `0.001041–0.001648`（各层 mean 约 `0.00105–0.00163`），明显差于三值基线及实际侧车。因而真实残差的低秩方向包含可复用信号，不只是“补了一个等能量矩阵”。
- 容量代价：`sidecar_params` 在 rank 4/16/64 分别为 `3072 / 12288 / 49152` 个 f32 数/层（`2·384·rank`），相对 147,456 个三值权重不是免费；rank 64 回收约 57% probe MSE，但侧车参数已约为权重个数的三分之一。
- margin 与单 trit 翻转造成的 probe MSE 变化相关性在 6 层上为 `-0.063` 到 `-0.086`（均值 `-0.080`）：与合成小层一样，margin 不能单独预测单点翻转影响；高残差层（`rho≈0.52`）上也没有变强。
- 与 `WSP-BERT6-RESULTS.md` §3.14–§3.15 的关系：那边已有真实 MiniLM 6 层全量 STS 1379 对前向读数：f32 基线 Pearson `0.8274`，absmean per-row `0.6870`，GPTQ per-row `0.7123`，GPTQ group=32 `0.7143`；GPTQ g32 加 rank16 侧车到 `0.7769`（回收 55% 权重差距，侧车字节等于三值主干 1×），rank128 到 `0.7995`（回收 75%，侧车字节 8×）。这里换用 row-absmean 三值化与单层随机 probe，得到 rank16 回收 22.6%、rank64 回收 56.7% 的 **probe MSE**。两者量化方法、指标和域都不同，不能直接互相替代；任务级验证以 BERT6 文档为准，单层 probe 只作参数残差的诊断读数。

## 2. E2：激活隐空间 census

**夹具。** 全部使用现有穷举夹具：`at_least_two_ones`（`word::all_words(3)`，15 串）、2-bit XOR（4 输入）、`addition::build()` 的 `D_carry`（4096 对）。隐藏向量取每层 `pre_activations` 的符号，状态参考 `at_least_two_ones` 取 `min(#1, 2)`，加法器取 `read_carries` 的三进位组合；`pre_pr` 是前激活矩阵的参与率 `(Σσ²)²/Σσ⁴`。

```text
at_least_two_ones: words=15 width=9 hidden_classes=8 state_det=1.000 conflicts=0 pre_pr=1.652 min_state_subset=3 subset_count=8 canonical_subset=[0, 2, 4]
intervention: single_flip_changed=34/135 subset_flip_changed=8/45 non_subset_flip_changed=26/90 pair_flip_changed=11/45 per_coord=[3, 3, 3, 3, 2, 2, 6, 6, 6]
subset_forcing: patterns=120 exact=74/120 accept=74/120 all_hidden=19683 exact=11145/19683 accept=13586/19683
xor2: words=4 width=2 hidden_classes=3 state_det=1.000 conflicts=0 pre_pr=1.800
addition D_carry: pairs=4096 layers=[75, 75, 66, 56, 28]
  layer0 width=75 hidden_classes=2304 pre_pr=1.953 carry_conflicts=0 carry_states=8
  layer1 width=75 hidden_classes=1232 pre_pr=1.972 carry_conflicts=64 carry_states=8
  layer2 width=66 hidden_classes=601 pre_pr=1.967 carry_conflicts=116 carry_states=8
  layer3 width=56 hidden_classes=513 pre_pr=3.095 carry_conflicts=168 carry_states=8
  layer4 width=28 hidden_classes=513 pre_pr=6.036 carry_conflicts=168 carry_states=8
```

- `at_least_two_ones` 的 9 个隐藏单元在 15 串上只有 8 类隐藏向量，比输入数少但比最小 DFA 状态（3）多；`state_det=1.000` 说明 `min(#1,2)` 是隐藏向量的函数，隐藏空间是行为状态的过近似，不是状态本身。穷举 `2^9=512` 个子集后，最小的**状态决定子集**是 3 个隐藏单元，共 8 个这样的子集（从三对重复的 `is_one` 单元中各取一个），规范子集为 `[0,2,4]`。
- 干预读数：对 15 个词 × 9 个隐藏坐标逐点取反（`Pos↔Neg`）并把第一层输出喂给原后续层，`34/135` 次改变输出；其中规范子集 3 个坐标 `8/45`、非子集坐标 `26/90`、成对翻转重复单元（`0/1,2/3,4/5`）`11/45`。这说明“决定状态”的 3 坐标子集是**可解码坐标**，不等于单坐标因果承重：单个重复副本被翻转时常由孪生副本/常量偏置吸收；反过来说常量单元与重复副本也会改变输出。
- 子集强制干预：把规范子集 `[0,2,4]` 强制成 `2^3=8` 种 Pos/Neg 模式、其余 6 个隐藏坐标保持原值，预测输出定义为“子集内 Pos 数 ≥ 2 则 Pos，否则 Neg”；15 词 × 8 模式共 120 例仅 `74/120` 精确一致（接受判定也是 `74/120`）。不要求可达、穷举全部 `3^9=19683` 个隐藏向量时，精确一致 `11145/19683`、接受判定一致 `13586/19683`。因此“子集决定状态”的 `state_det=1` 只在原可达隐藏类上成立；对子集做 `do` 强制后行为不由该子集单独决定，按设计判据记为**机制不忠实**的负结果（状态坐标可解码 ≠ 子集承重）。
- XOR 夹具 4 个输入只出现 3 类隐藏向量，`state_det=1.000`、0 冲突：类数不是输入数，也不是输出数，符合“隐藏空间是有限商”。
- 加法器 `D_carry`：隐藏类数随深度下降（2304→1232→601→513→513），而 `pre_pr` 从 1.953 升到 6.036；层宽从 75 降到 28，但后层前激活的有效维数反而更高（输出合并/编码把差异压缩到更少的较宽方向）。`carry_conflicts` 在层 0 为 0、层 1–4 非零，是因为三进位 `c1/c2/c3` 分布在层 0/1/2 的不同坐标上，单个中间层的隐藏向量不保证决定完整三进位组合；这不等于进位单元不承重——`WSP-INTERNAL-LOGIC-RESULTS.md` §16 已用 24,576 次强制进位干预给出 `intervention_diff=0`。

## 3. E3：任务向量几何（合成夹具与训练小网络）

### 3.1 合成编辑夹具 + 同稀疏度随机基线

**夹具。** `Net::random(&[4,6,6,2], 0xE3E3)` 为 base；5 个任务直接由 `Edit::SetTrit` 构造（A 改 L0R0 的 3 个坐标，B 改 L0R0 的另 3 个坐标并与 A 重叠 2 个，C/E 改不相交行，D 与 A 重叠并改到不同目标 trit）。`TaskVector::between` 求差分，`merge_tasks` 合并每对任务；`min_sat` 是两个任务各自编辑坐标在合并结果中被满足比例的最小值。随机基线对每对任务各生成 16 次同稀疏度随机目标编辑，再合并并测 `min_sat`。

```text
pair overlap jaccard conflicts cosine min_sat merged_edits random_min_sat
A-B inter=2 jaccard=0.500 conflicts=0 cosine=0.333 min_sat=1.000 merged_edits=4 random_min_sat=0.979
A-C inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5 random_min_sat=1.000
A-D inter=2 jaccard=0.667 conflicts=2 cosine=0.289 min_sat=0.000 merged_edits=2 random_min_sat=0.979
A-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5 random_min_sat=0.969
B-C inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5 random_min_sat=1.000
B-D inter=1 jaccard=0.250 conflicts=1 cosine=-0.289 min_sat=0.500 merged_edits=3 random_min_sat=1.000
B-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5 random_min_sat=1.000
C-D inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4 random_min_sat=0.969
C-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4 random_min_sat=1.000
D-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4 random_min_sat=1.000
```

- 无冲突对（包括 A-B 与 A/C 这种有重叠但目标一致的）`min_sat=1.000`；冲突数 2 的 A-D 为 `0.000`，冲突数 1 的 B-D 为 `0.500`。合并后的编辑数也与并集/冲突一致（A-C 3+2=5，A-D 只剩 2 条）。
- 支集 Jaccard 高不必然冲突（A-B=0.500 但 0 冲突）；只看重叠或余弦（A-D cosine=0.289 仍冲突 2 个）会漏掉目标值冲突。要预测合并结果，至少需要“支集 + 目标值”两套读数。
- 同稀疏度随机基线：每对 16 次随机编辑的 `min_sat` 均值 `0.890`（各对 `0.969–1.000`），高于真实 5 任务对的均值 `0.850`。原因是随机稀疏编辑多为不重叠/不冲突，合并几乎总满足两边；而真实夹具里 A-D、B-D 的冲突把 `min_sat` 拉低。因此这组读数没有显示任务向量在 `min_sat` 上优于随机，只验证了合成冲突能压低满足率。

### 3.2 训练任务向量（8×1 三值分类器，4 任务 × 4 seed）

**夹具。** 用 `trit_train::layer::TernaryLinear` 训练单层 8 输入→1 输出三值分类器；输入是 4-bit 模式 `{−1,+1}` 的 4 位（共 16 个模式，`train` 用 8 个奇数奇偶校验模式，held-out 用 8 个偶数奇偶校验模式：`[0,3,5,6,9,10,12,15]`）。4 个任务分别是复制输入位 `0..3` 的符号。base 在全部 16 模式 × 4 任务的混合标签上训练 300 轮；每个任务模型从 base 克隆后，在该任务的 8 个训练模式上微调 400 轮（Adam latent `lr=0.005`，scale `lr=0`，`Ste::Identity`）。抽取 `TaskVector::between(base, tuned)`，对每 seed 的 6 个任务对调用 `merge_tasks`，共 4×6=24 对；对照为每对 8 次同稀疏度随机目标编辑（共 192 次）。

**读数。**

```text
E3 trained task vectors (8x1 trit layer, 4 tasks, 4 seeds, heldout=8/task)
  base_holdout_acc=0.375 tuned_holdout_acc_mean=1.000 edit_count_mean=2.00
  real_pairs=24 jaccard_mean=0.306 conflicts_mean=0.00 cosine_mean=0.496 min_sat_mean=1.000 min_task_acc_mean=0.417
  random_same_sparsity: min_sat_mean=0.868 min_task_acc_mean=0.365 (trials=192)
  corr(jaccard,min_acc)=0.914 corr(conflicts,min_acc)=0.000 corr(cosine,min_acc)=0.989
```

- 单任务微调把 held-out 准确率从 base 的 `0.375` 提到 `1.000`；每个任务平均只改 `2.00` 个 trit（8 个权重 + 1 个 scale 的网络里），说明 task vector 很稀疏。合并后 `min_sat=1.000`（每个任务的全部编辑坐标都被满足），但 `min_task_acc=0.417`：**编辑坐标全满足不代表任务行为保住**，合并仍让准确率从 1.000 掉到约 0.42；相对同稀疏度随机扰动 `0.365` 只有约 5 个百分点的提升，而且只报了均值、没有跨 seed 置信区间，不能当作强优势。
- `min_sat` 上真实合并 `1.000` 高于随机 `0.868`，因为真实任务对 `conflicts_mean=0.00`（4 个复制不同输入位的任务，task vector 没有相互矛盾的目标）；随机对照则可能产生冲突。`conflicts` 在 24 对里全为 0，方差为 0，所以 `corr(conflicts,min_acc)=0.000` **不代表冲突与准确率无关**，只表示这个夹具没有冲突可评估；冲突对 `min_sat` 的影响只在 3.1 合成夹具里验证。
- `corr(jaccard,min_acc)=0.914`、`corr(cosine,min_acc)=0.989` 是 24 个任务对上的描述性相关，样本小且 `conflicts` 恒定，不能外推为“几何量可预测真实模型合并质量”；它们只说明在这个微型夹具里，不同 seed/任务对之间的几何差异和合并后准确率同向变化。
- 这是 8 输入×1 输出、4 个复制任务的玩具分类器，不是 MiniLM/LLM 的 task vector 数据集；没有 gauge 对齐、没有 scale 更新、没有多任务/多 seed 之外的领域泛化验证。

### 3.3 真冲突任务向量（2/3 层与强 base 三配置，4 任务 × 8 seed）

**夹具。** 输入为 4-bit 模式 `{−1,+1}^4` 的全部 16 个输入（无 held-out 划分）；4 个任务为 `+x0、−x0、+x1、−x1`：任务对 `0-1`、`2-3` 是同一输入位上的相反目标（真冲突），其余 4 个任务对为交叉任务。三值 MLP 隐藏层用 sign STE，两层为 `4→16→1`，三层为 `4→16→16→1`；QAT 为 `Ste::Identity`，Adam latent `lr=0.005`、scale `lr=0.0`，每个任务模型从同一 base 克隆后在对应任务的 16 个输入上微调 600 轮。三组配置：

- `weak-2l`：`4→16→1`，base 在全部 16 输入 × 4 任务的混合标签上训练 50 轮（保留非零 base）。
- `weak-3l`：`4→16→16→1`，同一混合标签训练 30 轮（3 层在 50 轮已接近塌缩，30 轮保留 `base_zero_frac=0.500`）。
- `strong-3l`：`4→16→16→1`，base 先在一致辅助任务“前三比特多数函数”`sign(x0+x1+x2)` 上训练 300 轮（16 个输入无平局，`base_aux_acc=1.000`、`base_zero_frac=0.000`），再从该 base 微调到四个目标任务。

每个 seed 6 个任务对，8 seed 共 48 对；`TaskVector::between(base, tuned)` 后用 `merge_tasks` 合并，几何量复用 `edit_map` / `trit_diff_vec` 的 Jaccard、目标 trit 冲突数与余弦，行为指标 `min_task_acc` 取合并网在两个任务全部 16 输入上准确率的较小值。每对生成 8 次同稀疏度随机编辑对照（沿用两任务各自编辑数），另生成 8 次 **matched random**：每任务编辑数、两任务支集交集数与目标冲突数都与真实任务对完全相同，只随机化具体坐标与目标 trit。每配置每类对照 `48×8=384` 次。CI 为 8 个 seed 均值的 t 区间（`t=2.306`），准确率区间截断在 `[0,1]`。

**读数。**

```text
E3 conflict task vectors (tasks +-x0/+-x1, 8 seeds, inputs=16/task, 3 configs)
  config=weak-2l widths=[4, 16, 1] base=Mixed base_epochs=50:
    base_acc=0.266 base_zero_frac=0.469 tuned_acc_mean=1.000 edit_count_mean=9.91
    pairs=48 conflict_pairs=13 jaccard_mean=0.236 conflicts_mean=0.42 cosine_mean=0.291 min_sat_mean=0.947 min_task_acc_mean=0.346
    opposite: pairs=16 conflict_pairs=10 conflicts_mean=1.06 min_sat=0.862 min_task_acc=0.047 random_same=0.236 random_matched=0.256
    cross: pairs=32 conflict_pairs=3 conflicts_mean=0.09 min_sat=0.990 min_task_acc=0.496 random_same=0.271 random_matched=0.267
    seed_ci95: all=0.346 [0.307,0.386] random_same=0.259 [0.227,0.291] delta_same=0.087 [0.032,0.143] random_matched=0.263 [0.239,0.288] delta_matched=0.083 [0.037,0.129] opposite=0.047 [0.000,0.100] cross=0.496 [0.452,0.540]
    corr(jaccard,min_acc)=-0.120 corr(conflicts,min_acc)=-0.512 corr(cosine,min_acc)=0.370
  config=weak-3l widths=[4, 16, 16, 1] base=Mixed base_epochs=30:
    base_acc=0.250 base_zero_frac=0.500 tuned_acc_mean=1.000 edit_count_mean=34.06
    pairs=48 conflict_pairs=18 jaccard_mean=0.128 conflicts_mean=0.50 cosine_mean=0.205 min_sat_mean=0.981 min_task_acc_mean=0.349
    opposite: pairs=16 conflict_pairs=11 conflicts_mean=1.00 min_sat=0.962 min_task_acc=0.094 random_same=0.258 random_matched=0.226
    cross: pairs=32 conflict_pairs=7 conflicts_mean=0.25 min_sat=0.991 min_task_acc=0.477 random_same=0.292 random_matched=0.290
    seed_ci95: all=0.349 [0.315,0.383] random_same=0.281 [0.263,0.298] delta_same=0.068 [0.025,0.111] random_matched=0.268 [0.252,0.285] delta_matched=0.081 [0.044,0.118] opposite=0.094 [0.017,0.171] cross=0.477 [0.450,0.503]
    corr(jaccard,min_acc)=-0.018 corr(conflicts,min_acc)=-0.362 corr(cosine,min_acc)=0.236
  config=strong-3l widths=[4, 16, 16, 1] base=Majority3 base_epochs=300:
    base_acc=0.500 base_zero_frac=0.000 base_aux_acc=1.000 tuned_acc_mean=1.000 edit_count_mean=42.06
    pairs=48 conflict_pairs=24 jaccard_mean=0.172 conflicts_mean=1.44 cosine_mean=0.267 min_sat_mean=0.961 min_task_acc_mean=0.346
    opposite: pairs=16 conflict_pairs=10 conflicts_mean=1.44 min_sat=0.948 min_task_acc=0.031 random_same=0.255 random_matched=0.261
    cross: pairs=32 conflict_pairs=14 conflicts_mean=1.44 min_sat=0.968 min_task_acc=0.504 random_same=0.304 random_matched=0.298
    seed_ci95: all=0.346 [0.315,0.378] random_same=0.287 [0.250,0.325] delta_same=0.059 [0.004,0.114] random_matched=0.285 [0.256,0.315] delta_matched=0.061 [0.020,0.102] opposite=0.031 [0.000,0.070] cross=0.504 [0.462,0.546]
    corr(jaccard,min_acc)=-0.009 corr(conflicts,min_acc)=-0.025 corr(cosine,min_acc)=0.251
```

- `weak-2l` 复现原两层的量级：base `base_acc=0.266`、`base_zero_frac=0.469`，微调后 `tuned_acc_mean=1.000`、`edit_count_mean=9.91`；相反任务对 16 对中 10 对冲突（`conflicts=1.06`）、`min_sat=0.862`、`min_task_acc=0.047 [0.000,0.100]`，低于同稀疏度随机 `0.236` 和 matched random `0.256`。随机数序列因新增 matched 对照而重新取，故随机均值与上一版略有差异；几何与真实任务读数不变。
- `weak-3l` 把同一弱混合 base 扩到三层：base `base_acc=0.250`、`base_zero_frac=0.500`，微调后 `tuned_acc_mean=1.000`、平均编辑数增至 `34.06`；相反任务对 11/16 有冲突（`conflicts=1.00`）、`min_sat=0.962`、`min_task_acc=0.094 [0.017,0.171]`，仍明显低于同稀疏度随机 `0.258` 和 matched random `0.226`；交叉任务对 `min_task_acc=0.477`。`corr(conflicts,min_acc)` 降为 `-0.362`。
- `strong-3l` 用一致辅助任务训练出活跃强 base：`base_aux_acc=1.000`、`base_zero_frac=0.000`，在四个目标任务上的平均 `base_acc=0.500`（辅助多数函数与每个目标位相关 3/4，正负任务互相抵消到一半），微调后 `tuned_acc_mean=1.000`、平均编辑数 `42.06`。相反任务对 10/16 有冲突（`conflicts=1.44`）、`min_sat=0.948`、`min_task_acc=0.031 [0.000,0.070]`，远低于同稀疏度随机 `0.255` 和同支集/冲突数 matched random `0.261`；交叉任务对 `min_task_acc=0.504`，高于各自随机对照。全部任务对平均 `min_task_acc=0.346`，对 matched random 的 seed 均值差 `delta=0.061 [0.020,0.102]`。
- 三配置中相反任务对的 `min_task_acc`（`0.047 / 0.094 / 0.031`）都低于各自同稀疏度随机（`0.236 / 0.258 / 0.255`）与 matched random（`0.256 / 0.226 / 0.261`），且 `min_sat` 仍高（`0.862 / 0.962 / 0.948`）：编辑目标满足不等于任务行为保住，这与 3.1/3.2 同向。matched random 已匹配每任务编辑数、支集交集数与目标冲突数，仍然复现不出相反任务合并的掉点，说明掉点不只来自“随机撞上了同样多的冲突坐标”。
- `corr(conflicts,min_acc)` 并不稳健：从 weak-2l 的 `-0.512` 变为 weak-3l 的 `-0.362`、strong-3l 的 `-0.025`。强 base 配置中相反任务对与交叉任务对的平均冲突数同为 `1.44`，但 `min_task_acc` 为 `0.031` 对 `0.504`；因此原始冲突计数不能单独预测合并结果，任务目标之间的语义对立（相反函数 vs 可共存的交叉函数）比坐标冲突计数更关键。
- **边界。** 这是 4-bit 全输入域的 2/3 层三值 MLP toy，无 held-out 样本；强 base 是三比特多数辅助任务上的合成预训练，不是自然数据或真实模型预训练；matched random 匹配了稀疏度、交集与冲突数，但未匹配任务函数语义；8 seed 的 t 区间只覆盖种子波动；不能外推为 MiniLM/LLM 真实任务向量合并结论。

### 3.4 固定几何语义距离控制（4-bit 随机编辑真值表，4 配置 × 8 seed × 128 对）

**问题与夹具。** E3.3 的 matched random 只匹配编辑数、支集交集与冲突数，没有匹配两个任务函数的语义关系。这里把随机编辑后的网络在全部 16 个 4-bit 输入上的 `Trit::Pos` 判决定义一个 16 位布尔真值表；base 为 `Net::random(&[4, 16, 1], seed)`（8 seed）。每对任务用构造法精确固定几何：`n_a=n_b=12`，四个配置分别为 `disjoint-12=(inter=0,conflicts=0)`、`shared4-c0=(4,0)`、`shared4-c2=(4,2)`、`shared4-c4=(4,4)`；每配置 128 对 × 8 seed = 1024 对。任务向量由 `TaskVector::between(base,tuned)` 得到，合并用 `merge_tasks`，`min_task_acc` 为合并网络分别对两个源网络真值表的逐位一致率取小；`sem_dist` 为两真值表汉明距离 / 16（0=完全相同，1=完全相反）。**几何由构造精确固定**；在每个配置内做 `min_acc ~ sem_dist` 的 OLS 回归，CI 为 8 个 seed 各自斜率、相关或高低四分位差的 t 区间（df=7，t=2.365），不是跨分布总体 CI。

**读数。**

```text
E3 semantic distance control (fixed edit geometry, random edit-defined 16-bit truth tables; 8 seeds x 128 pairs/geom)
  geom=disjoint-12 n_a=12 n_b=12 inter=0 conflicts=0: pairs=1024 sem_dist_mean=0.381 range=[0.000,0.875] min_acc_mean=0.646 min_sat_mean=1.000
    regression min_acc~sem_dist: slope=-0.578 intercept=0.866 R2=0.483 corr=-0.695 | seed_ci95 slope=-0.567 [-0.641,-0.493] corr=-0.633 [-0.713,-0.554]
    quartiles: low_sem_acc=0.744 high_sem_acc=0.544 high-low=-0.200 [-0.238,-0.161]
  geom=shared4-c0 n_a=12 n_b=12 inter=4 conflicts=0: pairs=1024 sem_dist_mean=0.325 range=[0.000,0.875] min_acc_mean=0.701 min_sat_mean=1.000
    regression min_acc~sem_dist: slope=-0.614 intercept=0.900 R2=0.535 corr=-0.731 | seed_ci95 slope=-0.613 [-0.671,-0.555] corr=-0.697 [-0.740,-0.654]
    quartiles: low_sem_acc=0.806 high_sem_acc=0.586 high-low=-0.221 [-0.236,-0.206]
  geom=shared4-c2 n_a=12 n_b=12 inter=4 conflicts=2: pairs=1024 sem_dist_mean=0.342 range=[0.000,0.938] min_acc_mean=0.690 min_sat_mean=0.852
    regression min_acc~sem_dist: slope=-0.572 intercept=0.886 R2=0.541 corr=-0.735 | seed_ci95 slope=-0.578 [-0.611,-0.544] corr=-0.704 [-0.747,-0.662]
    quartiles: low_sem_acc=0.792 high_sem_acc=0.575 high-low=-0.217 [-0.228,-0.206]
  geom=shared4-c4 n_a=12 n_b=12 inter=4 conflicts=4: pairs=1024 sem_dist_mean=0.352 range=[0.000,0.875] min_acc_mean=0.685 min_sat_mean=0.722
    regression min_acc~sem_dist: slope=-0.562 intercept=0.883 R2=0.540 corr=-0.735 | seed_ci95 slope=-0.577 [-0.629,-0.525] corr=-0.702 [-0.735,-0.668]
    quartiles: low_sem_acc=0.789 high_sem_acc=0.575 high-low=-0.214 [-0.225,-0.202]
```

- 在四个几何完全固定的配置中，真值表语义距离与 `min_task_acc` 都强负相关：`slope` 为 `-0.562` 至 `-0.614`，`corr` 为 `-0.695` 至 `-0.735`，`R²` 为 `0.483–0.541`；按各 seed 排序后的高语义距离四分位比低四分位 `min_task_acc` 低 `0.200–0.221`，四个配置的 8 seed t 区间均不含 0（如 `shared4-c0` 为 `-0.221 [-0.236,-0.206]`）。
- **关键控制结果：`shared4-c0` 的坐标冲突数为 0，语义距离仍解释一半以上方差（`R²=0.535`）并造成 `-0.221` 四分位掉点。** 把 shared 坐标的冲突数从 0 增到 2、4，回归斜率和四分位差几乎不变（`-0.614/-0.572/-0.562`、`-0.221/-0.217/-0.214`），而 `min_sat` 随冲突数从 `1.000` 降到 `0.852/0.722`。这说明：编辑满足率主要受坐标级冲突影响，实际行为保持率则主要受两个任务函数的真值表语义距离影响；原始 `conflicts` 计数不是行为掉点的充分解释。
- **边界。** 这是 4-bit 输入、固定 `[4,16,1]` 随机底座与随机编辑定义任务函数的控制实验（不是先采样目标真值表再训练优化），每配置 1024 对、几何固定无协变量；结论只限于该 toy 与 `Trit::Pos` 真值表口径，不能外推到真实任务向量或大模型合并。


## 4. E4：离散码本条件生成 toy

### 4.1 手写 live/dead 对照

**夹具。** 单层 `Net`，输入 `[c0,c1,z0,z1,Pos]`（条件 `c∈{−1,+1}²` 共 4 个，隐码本 `z∈{−1,0,+1}²` 共 9 个，常量 `Pos`），输出 2 个 trit（9 种可能）。live 权重让 `c` 与 `z` 都参与，dead-z 对照组把 `z` 两列权重置 0；穷举 `4×9=36` 个 `(c,z)`。

```text
live-z: pairs=36 distinct_outputs=9 z_codes_used=9/9 swap_changed=102/144 (0.708) I(Z;Y|C)=1.711 bits
dead-z(对照): pairs=36 distinct_outputs=4 z_codes_used=1/9 swap_changed=0/144 (0.000) I(Z;Y|C)=0.000 bits
```

- 交换 `z` 改变输出的比例从 0.708 降到 0，`I(Z;Y|C)` 从 1.711 bits 降到 0；`z_codes_used`（不同 z 是否对应不同的“c→输出”函数）从 9/9 降到 1/9。三个指标都能检测“隐码本被使用 / 坍塌”。
- live 网 36 个 `(c,z)` 对只产生 9 种输出，等于 2-trit 输出上限；这说明离散码本容量与输出容量之间存在多对一碰撞，不能把不同 `z` 当成可区分的隐状态除非读出能区分。

### 4.2 可训练三值生成器（6 训练条件 / 2 held-out c）

**夹具。** 输入 6 维 `[c0,c1,c2,z0,z1,1]`：`c∈{−1,+1}^3` 共 8 个条件（`c` 索引 `[2,5]` 留作 held-out，其余 6 个训练），`z∈{−1,0,+1}²` 共 9 个码；目标 `y=(c[i0],c[i1])`，其中 `(i0,i1)` 由 9 个 z 码索引选择（9 个 z 对应 9 个不同的 c→y 函数）。生成器是两层 `TernaryLinear`：隐藏层 256 行 × 6 列，后接 f32 `tanh` 激活，输出层 2 行 × 256 列；两层均为 `Ste::Identity` QAT，Adam latent `lr=0.002`、scale `lr=0.0002`，训练 600 epoch（每 epoch 54 个训练样本，固定 seed 打乱）。推理把输出 logit `>0` 读成 `Pos`、否则读成 `Neg`（不产生 `Zero`，所以 2 输出实际最多 4 种输出）。dead-z 对照把 `z0,z1` 输入固定为 0。

```text
E4 trained-live-z: pairs=54 distinct_outputs=4 z_codes_used=9/9 swap_changed=112/216 (0.519) I(Z;Y|C)=1.224 bits
  train_conditions=6 train_exact=54/54 heldout_exact=8/18 heldout_swap_changed=0/72
E4 trained-dead-z(对照): pairs=54 distinct_outputs=2 z_codes_used=1/9 swap_changed=0/216 (0.000) I(Z;Y|C)=0.000 bits
  train_conditions=6 train_exact=34/54 heldout_exact=8/18 heldout_swap_changed=0/72
```

- 6 个训练条件上 live-z 全部 `54/54` 精确，`z_codes_used=9/9`、`I(Z;Y|C)=1.224` bits、交换 z 改变 `112/216` 输出，`distinct_outputs=4` 已用满 ±1 两输出的 4 种组合。dead-z 在训练条件上最高 `34/54`，`z_codes_used=1/9`、`I=0`、swap 变化 `0/216`，指标把“学会用 z”和“z 没用”分开。
- held-out 的 2 个 c 条件（18 对）只有 `8/18` 精确，且 `heldout_swap_changed=0/72`：模型在所有 z 上给 held-out c 输出常量，`8/18` 就是每条件 4/9 的多数类基线。也就是说，它学会了在 6 个训练条件内使用 9 个 z 码，但没有泛化到未见条件；按设计判据记为**训练条件上隐空间因果可用、未见条件不泛化**的边界结果，而不是已解决的条件生成。
- 这是 256 隐藏元的微型生成器，隐藏激活是 f32 `tanh`，不是全离散三值激活网络；也不是 VAE/diffusion/LLM 的隐空间，不把 `I=1.224` 当成生成模型质量读数。

### 4.3 未见条件泛化（4 互补 fold × 4 seed）

**夹具。** 沿用 4.2 的 8 个条件 `c∈{−1,+1}^3` × 9 个 `z` 码，目标 `y=(c[i0],c[i1])` 由 `z` 选择两个条件位（9 个 z 对应 9 个 c→y 函数）。4 个互补 fold 各留出 2 个条件：`[2,5]`、`[0,7]`、`[1,6]`、`[3,4]`（每折训练 6 个条件 × 9 z = 54 样本），每折 × 4 个种子各训练 2 种模型，共 16 个模型/结构。对照 1 是 4.2 的拼接两层三值生成器（256 隐藏元、`tanh`、600 epoch）；对照 2 是显式双线性三值生成器：27 维特征 `x[i*9+z]=c_i`（每个 `c` 位只放到对应 `z` 的 onehot 槽），无隐藏层，单层 `TernaryLinear` 2 行 × 27 列，`Ste::Identity` QAT，latent `lr=0.002`、初始 scale `0.25`、scale Adam `lr=0.01`、1200 epoch。dead-z 对照把双线性特征的 z 槽固定为 0，使特征只依赖 c。

**读数。**

```text
  fold0 held=[2, 5]: concat held=32/72 swap=0/288 train=215/216 | bilinear held=72/72 swap=224/288 train=216/216
  fold1 held=[0, 7]: concat held=72/72 swap=0/288 train=169/216 | bilinear held=72/72 swap=0/288 train=216/216
  fold2 held=[1, 6]: concat held=33/72 swap=155/288 train=167/216 | bilinear held=72/72 swap=224/288 train=216/216
  fold3 held=[3, 4]: concat held=26/72 swap=176/288 train=170/216 | bilinear held=72/72 swap=224/288 train=216/216
E4 generalization sweep (4 folds x 4 seeds = 16 models):
  concat: train=0.834 held=0.566 held_swap=0.287 held_I=0.605 bits
  bilinear: train=1.000 held=1.000 held_swap=0.583 held_I=1.377 bits
  bilinear dead-z(对照): held=0.583 held_swap=0.000 held_I=0.000 bits
```

- 双线性生成器在 16 个模型上训练集 `216/216` 精确、held-out `72/72` 每折精确（总 held `1.000`）；拼接 MLP 训练集均值 `0.834`，held-out 整体 `0.566`，其中 `fold1` 的 `[0,7]` 两个条件所有 bit 相同，目标在 z 上本来就是常量，所以 `swap=0/288`、准确率 `72/72` 是退化命中，不能当作 z 泛化证据（见测试 `fold_one_targets_are_z_degenerate`）。排除退化折后，3 个非退化 fold 上 concat held 为 `91/216=0.421`，bilinear 为 `216/216=1.000`。
- 双线性整体 `held_swap=0.583` 被 `fold1` 的 0 拉低；3 个非退化 fold 各为 `224/288=0.778`，合计 `672/864=0.778`。拼接 MLP 的 `fold0` `swap=0`，`fold2/fold3` 虽有一定 swap（`155/288`、`176/288`）但 held-out 精确仅 `0.458/0.361`，即输出随 z 变化却没有学到正确的条件—z 交互。整体条件互信息 `held_I=1.377` bits 对 `0.605` bits。
- bilinear dead-z 对照 held `0.583` 只来自常量/退化命中，`held_swap=0.000`、`held_I=0.000`：只看精确率会被常量基线骗过，必须同时看交换 z 与条件互信息。双线性 live 版同时有 `held=1.000`、`held_swap=0.583`（非退化折 `0.778`）与 `I=1.377` bits，三项一起支持“z 在未见条件上被因果使用”。
- **结论与边界。** 把 `c×onehot(z)` 交互显式写进特征后，同一组 6 训练条件下学到的 z 用法可以迁移到互补 held-out 条件；拼接 256 隐藏元 MLP 没有学到可迁移的交互。该结果只在 27 维固定特征、无隐藏层的双线性三值读出、有限 9 码目标族、4 fold × 4 seed 上成立；`fold1` 目标退化，整体 swap 含 0 拉低；不是 VAE/diffusion/LLM，也不说明更多层或自然语言条件生成已经解决。更大规模 16 条件 × 27 码 × 3 输出与低秩因子化对照见 4.4。

### 4.4 规模与低秩交互外推（16 条件 × 27 码 × 3 输出，4 fold × 4 seed）

**夹具。** 条件 `c∈{−1,+1}^4` 共 16 个（位向量按 `index >> bit` 取值），码本 `z` 由三位三进制数字 `d0,d1,d2∈{0,1,2}` 构成 27 个码。selector 映射为 `s0=(d1+d2)%4`、`s1=(d1+2*d2)%4`、`s2=(d0+d2)%4`，目标 `y_k=c[s_k]` 共 3 个输出位；系数矩阵 `[[1,1],[1,2]]` 模 4 可逆，因此 27 个码给出 27 个不同 selector 三元组，且每个输出位都覆盖全部 4 个条件位（单输出 selector 矩阵秩为 4）。4 个互补 held-out 条件 fold 为 `[[0,15,1,14],[2,13,3,12],[4,11,5,10],[6,9,7,8]]`（每折训练 12 条件 × 27 码 = 324 样本，held-out 4 条件 × 27 码 = 108 样本），每折 4 seed，共 16 个模型/结构。`c=0` 与 `c=15` 是所有位相同的退化条件，目标对 z 为常量；读数同时报全体 held 与排除 0/15 的 `nondeg` 子集。CI 为 16 个模型级读数的双侧 95% Student t 区间（df=15，t=2.131），反映 seed/fold 波动，不是总体外推置信区间。

**对照。** `concat-raw`：128 隐藏元 `tanh` 两层三值 MLP，输入 4 位 c + 3 位原始三进制 z 值 + bias（8 维），300 epoch，Adam latent `lr=0.002`、scale `lr=0.0002`（此前的欠拟合预算）。`concat-onehot`：同结构公平预算基线，输入改为 4 位 c + 27 维 z onehot + bias（32 维），256 隐藏元、450 epoch，其余优化器设置相同，训练集精确率提升到 `0.981` 以检验“拼接 MLP 失败是否只是没训够”。`bilinear`：显式 `c×onehot(z)` 特征 108 维（`x[i*27+z]=c_i`），单层 `TernaryLinear` 3×108，`Ste::Identity`，latent `lr=0.002`、scale Adam `lr=0.01`、初始 scale `0.25`，800 epoch。`factor-r2` / `factor-r4`：不展开 108 维显式特征，从原始 c 与 onehot(z) 学交互 `u: TernaryLinear(3R×4)`、`v: TernaryLinear(3R×27)`，输出 `y_k=Σ_{r<R} u_c[kR+r]·v_z[kR+r]`；R=2 是低秩瓶颈（186 权重），R=4 是满秩对照（372 权重，可表示单输出秩 4 的 selector 矩阵）；400 epoch，latent `lr=0.002`、scale `lr=0.01`、初始 scale `0.25`。`bilinear dead-z` 把显式特征的 z 槽固定为 code 0（输出只依赖 c）。`swap` 为同一条件 c 下不同 z 的两两输出变化比例，`I(Z;Y|C)` 为按条件分组的条件互信息。

**读数。**

```text
E4 scale sweep (16 c x 27 z x 3 outputs; 4 folds x 4 seeds = 16 models/arch; 95% t CI over models):
  concat-raw: train=0.525 held=0.462 held_swap=0.354 held_I=0.975 | nondeg_held=0.396 nondeg_swap=0.367 nondeg_I=1.012
    ci95: held=[0.369,0.555] held_swap=[0.252,0.456] held_I=[0.698,1.253] | nondeg_held=[0.355,0.438] nondeg_swap=[0.276,0.459] nondeg_I=[0.765,1.260]
  concat-onehot: train=0.981 held=0.500 held_swap=0.648 held_I=1.884 | nondeg_held=0.475 nondeg_swap=0.744 nondeg_I=2.180
    ci95: held=[0.369,0.631] held_swap=[0.567,0.730] held_I=[1.644,2.123] | nondeg_held=[0.363,0.587] nondeg_swap=[0.710,0.779] nondeg_I=[2.026,2.335]
  bilinear: train=1.000 held=1.000 held_swap=0.707 held_I=2.233 | nondeg_held=1.000 nondeg_swap=0.803 nondeg_I=2.534
    ci95: held=[1.000,1.000] held_swap=[0.603,0.810] held_I=[1.900,2.566] | nondeg_held=[1.000,1.000] nondeg_swap=[0.783,0.822] nondeg_I=[2.459,2.609]
  factor-r2: train=0.651 held=0.266 held_swap=0.727 held_I=2.051 | nondeg_held=0.266 nondeg_swap=0.736 nondeg_I=2.089
    ci95: held=[0.232,0.300] held_swap=[0.667,0.787] held_I=[1.787,2.315] | nondeg_held=[0.231,0.301] nondeg_swap=[0.671,0.801] nondeg_I=[1.799,2.379]
  factor-r4: train=1.000 held=1.000 held_swap=0.707 held_I=2.233 | nondeg_held=1.000 nondeg_swap=0.803 nondeg_I=2.534
    ci95: held=[1.000,1.000] held_swap=[0.603,0.810] held_I=[1.900,2.566] | nondeg_held=[1.000,1.000] nondeg_swap=[0.783,0.822] nondeg_I=[2.459,2.609]
  bilinear dead-z: train=0.409 held=0.396 held_swap=0.000 held_I=0.000 | nondeg_held=0.327 nondeg_swap=0.000 nondeg_I=0.000
    ci95: held=[0.290,0.503] held_swap=[0.000,0.000] held_I=[0.000,0.000] | nondeg_held=[0.282,0.372] nondeg_swap=[0.000,0.000] nondeg_I=[0.000,0.000]
```

- 显式双线性与 `factor-r4` 的 16 个模型全部逐项一致：`train=1.000`、held-out `1.000` CI `[1.000,1.000]`、非退化 swap `0.803` CI `[0.783,0.822]`、非退化 `I=2.534` bits CI `[2.459,2.609]`；因子化只用 372 个三值权重、不展开 108 维显式特征，也把 12 个训练条件上的 selector 交互外推到 4 个互补 held-out 条件。整体 swap 低于非退化 swap，是因为 `c=0/15` 两个退化条件的 target 不随 z 变化（真实输出 swap 为 0）。
- **公平预算拼接 MLP 仍不泛化。** `concat-onehot` 把输入改成 27 维 z onehot、隐藏元 256、训练 450 epoch 后，训练集从 `concat-raw` 的 `0.525` 提到 `0.981`（接近拟合），但 held-out 仅 `0.500` CI `[0.369,0.631]`、非退化 held `0.475` CI `[0.363,0.587]`，远低于显式双线性/factor-r4 的 `1.000`（CI 不重叠）。它确实学到了部分 z 依赖（非退化 swap `0.744`、条件互信息 `2.180` bits），但不足以正确外推未见 c。也就是说，拼接 MLP 的失败不能主要归因于“训练不足”或原始三进制数字编码；在固定单隐藏层 tanh 三值架构下，它仍缺少显式条件×z 交互的归纳偏置。`concat-onehot` 训练集约 `0.019` 仍未拟合完美，因此结论严格限定为“该预算下训练近拟合仍不泛化”，不是“任何拼接 MLP 都不可能”。
- `factor-r2` 是低秩瓶颈对照：held-out `0.266` CI `[0.232,0.300]`、训练精确率 `0.651`，但 `held_swap=0.727`、`held_I=2.051` bits 仍高，说明它确实按 z 改变了输出，只是 rank 2 不足以表示单输出秩 4 的 selector 矩阵；这不是 z 坍塌，而是秩不足导致“会用 z 但输出错”，也说明只看输出随 z 变化或互信息会漏掉容量瓶颈。
- `bilinear dead-z` 的 held 精确率 `0.396` CI `[0.290,0.503]`（非退化 `0.327`）来自按 c 输出常量的命中，`held_swap=0.000`、`held_I=0.000` bits；只看精确率会把它误判为有信号，交换 z 与条件互信息两项把它与 live 生成器区分开。
- **结论与边界。** 在 4 位条件 × 27 码 × 3 输出、无噪声的确定性 selector 目标上，显式 `c×onehot(z)` 交互和满秩因子分解都能精确外推未见条件；rank 2 瓶颈失败但未坍塌；拼接 MLP 用原始输入时欠拟合，改用 onehot 输入并扩大预算后训练近拟合仍只有约一半 held-out 正确；dead-z 只有常量命中。结论只覆盖 4 fold × 4 seed = 16 个模型/结构的 toy 读数、固定 fold、无真实数据分布或随机采样，不是 VAE/diffusion/LLM 生成结论；`concat-onehot` 与 `concat-raw` 的输入编码不同，CI 为模型级近似区间。

### 4.5 连续随机条件 VAE（16 条件 × 8 模式 × 7 位，4 fold × 4 seed）

**夹具。** 条件 `c∈{−1,+1}^4` 共 16 个，模式 `m∈0..7` 共 8 个；输出 `y∈{−1,+1}^7`：前 4 位为 `(-1)^{⌊m/4⌋}·c[(k+(m mod 4)) mod 4]`（循环移位 0–3 与整体取反的 8 种组合），后 3 位是 `m` 的三位二进制签名（±1 编码）。签名使同一条件下 8 个模式的 7 位目标编码互不相同（测试 `every_condition_has_eight_distinct_mode_targets`）；解码器必须同时使用条件 `c` 与隐变量携带的模式信息才能复现目标。4 个互补 fold 与 E4.4 相同（每折训练 12 条件 × 8 模式 = 96 样本，held-out 4 条件 × 8 模式 = 32 样本），每折 4 seed，共 16 个模型/变体。

**网络与训练。** 编码器输入 `(c,y)` 11 维 → 32 个 `tanh` 隐藏元 → 输出 4 维后验均值 `μ` 与 `log σ²`（`log σ²` 截断到 `[-6,2]`）；重参数化 `z=μ+σ·ε`，`ε∼N(0,I)`。高斯先验 `N(0,I)`，KL 为解析式 `0.5·Σ(μ²+σ²−1−log σ²)`；解码器输出 7 个 Bernoulli logits，训练损失为 BCE + β·KL。KL 权重在前 150 / 300 epoch 线性从 0 退火到 1，之后保持 β=1；Adam `lr=0.004`，300 epoch。共 5 个变体：

- `cvae-concat`：解码器把 `(c,z)` 拼成 8 维 → 32 `tanh` → 7 logits，随机采样 `z`，KL 退火。
- `cvae-bilinear`：隐交互解码器只把 `z`（4 维）送入 32 `tanh` 超网络，输出 `7×4` 交互矩阵 `A(z)` 与 7 个偏置 `b(z)`，`logit_k=b_k(z)+Σ_j A_{kj}(z)c_j`；同样随机采样与 KL。
- `ae-concat`：同 `cvae-concat` 结构，但 `z=μ` 不采样且 β=0（确定性自编码器）。
- `ae-bilinear`：同 `cvae-bilinear` 解码器，但 `z=μ` 不采样且 β=0。
- `dead-z`：解码器固定 `z=0`，只学条件到输出的常量映射，编码器不参与。

**指标。** `recon_seen/held` 用后验均值 `μ` 解码、7/7 精确率；`sample_seen/held` 对每个样本抽 4 次 `z=μ+σ·ε` 的平均 7/7 精确率；`swap_seen/held` 从源条件 `(c_src,y(c_src,m))` 取 `μ`，换到目标条件 `c_dst` 解码，比较 `y(c_dst,m)`，`held` 只计目标为未见条件；`probe_seen/held` 用训练条件按模式求 `μ` 的 8 个质心，最近质心分类模式；`prior_valid` 在每个 held 条件从 `N(0,I)` 抽 64 个 `z`，解码后恰好命中 8 个合法模式之一的比率，`prior_modes` 为平均命中的不同模式数；`kl` 为训练条件上的平均 KL（nats），`active_dims` 为平均逐维 KL > 0.01 的维数，`σ` 为后验标准差均值。`dead-z` 的 `probe`/`kl`/`active_dims` 固定为 0（无编码器/无 KL 项）。

**读数。**

```text
E4 stochastic conditional VAE (16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI)
  cvae-concat: recon_seen=0.926 recon_held=0.088 sample_seen=0.608 sample_held=0.064 swap_seen=0.193 swap_held=0.026 probe_seen=0.516 probe_held=0.541 prior_valid=0.048 prior_modes=1.81/8 kl=2.482 active_dims=3.94/4 sigma=0.565
    cvae-concat ci95: recon_held=0.088 [0.050,0.126] sample_held=0.064 [0.039,0.089] swap_held=0.026 [0.014,0.038] probe_held=0.541 [0.446,0.636] prior_valid=0.048 [0.032,0.064] kl=2.482 [2.404,2.560]
  cvae-bilinear: recon_seen=0.930 recon_held=0.672 sample_seen=0.719 sample_held=0.470 swap_seen=0.440 swap_held=0.376 probe_seen=0.667 probe_held=0.666 prior_valid=0.353 prior_modes=5.98/8 kl=2.707 active_dims=3.88/4 sigma=0.553
    cvae-bilinear ci95: recon_held=0.672 [0.565,0.778] sample_held=0.470 [0.353,0.588] swap_held=0.376 [0.180,0.572] probe_held=0.666 [0.539,0.793] prior_valid=0.353 [0.258,0.447] kl=2.707 [2.596,2.817]
  ae-concat: recon_seen=1.000 recon_held=0.363 sample_seen=1.000 sample_held=0.363 swap_seen=0.009 swap_held=0.004 probe_seen=0.655 probe_held=0.691 prior_valid=0.055 prior_modes=1.34/8 kl=0.000 active_dims=0.00/4 sigma=0.000
    ae-concat ci95: recon_held=0.363 [0.316,0.410] sample_held=0.363 [0.316,0.410] swap_held=0.004 [0.001,0.007] probe_held=0.691 [0.590,0.793] prior_valid=0.055 [0.039,0.071] kl=0.000 [0.000,0.000]
  ae-bilinear: recon_seen=0.979 recon_held=0.494 sample_seen=0.979 sample_held=0.494 swap_seen=0.147 swap_held=0.094 probe_seen=0.833 probe_held=0.857 prior_valid=0.116 prior_modes=2.89/8 kl=0.000 active_dims=0.00/4 sigma=0.000
    ae-bilinear ci95: recon_held=0.494 [0.409,0.580] sample_held=0.494 [0.409,0.580] swap_held=0.094 [0.042,0.146] probe_held=0.857 [0.786,0.929] prior_valid=0.116 [0.076,0.157] kl=0.000 [0.000,0.000]
  dead-z: recon_seen=0.008 recon_held=0.008 sample_seen=0.008 sample_held=0.008 swap_seen=0.008 swap_held=0.008 probe_seen=0.000 probe_held=0.000 prior_valid=0.059 prior_modes=0.77/8 kl=0.000 active_dims=0.00/4 sigma=0.000
    dead-z ci95: recon_held=0.008 [0.000,0.015] sample_held=0.008 [0.000,0.015] swap_held=0.008 [0.000,0.015] probe_held=0.000 [0.000,0.000] prior_valid=0.059 [0.032,0.086] kl=0.000 [0.000,0.000]
```

- `dead-z` 的 held 精确率仅 `0.008`、swap `0.008`，说明没有隐变量时解码器无法区分同一条件下的 8 个模式；隐变量是必要的。
- 拼接解码器的 `cvae-concat` 在训练条件上精确率 `0.926`，但 held-out 只有 `0.088` CI `[0.050,0.126]`、swap held `0.026`；和 E4.3/E4.4 的拼接 MLP 一样，它把大量模式信息记成了条件相关的编码，未能把“模式”变成可跨条件复用的隐变量。换成隐式 `c×z` 双线性解码器后，`cvae-bilinear` 的 held 精确率升到 `0.672` CI `[0.565,0.778]`、swap held `0.376` CI `[0.180,0.572]`、prior valid `0.353`、prior modes `5.98/8`，且条件互信息/KL 显示隐变量确实被使用（`kl=2.707`、active dims `3.88/4`、`σ≈0.553`）。这说明结构化交互能让随机隐变量跨未见条件部分复用，但没有达到确定性双线性 `c×onehot(z)` 在 E4.4 的 `1.000`。
- **随机采样有代价。** `cvae-bilinear` 的后验均值解码 held `0.672`，但 4 次重参数采样平均只 `0.470` CI `[0.353,0.588]`；从标准先验采样时，只有 `0.353` 的样本精确落在当前条件下的 8 个合法模式之一，平均覆盖 `5.98/8` 个模式，说明“后验能重建”不等于“先验采样生成合法样本”。这正是 E4.5 相比确定性码本 toy 新增的随机隐空间边界。
- **KL 退火避免完全坍塌，但没有自动解耦。** 5 个变体的 `cvae-concat`/`cvae-bilinear` 都没有 `active_dims=0` 的完全坍塌（分别 `3.94/4`、`3.88/4`，`σ≈0.55`）；但 KL 仍达 `2.48–2.71` nats，明显高于仅编码 8 个离散模式所需的约 `log 8≈2.08` nats，且 `probe_held` 仅 `0.541/0.666`、swap held 仅 `0.026/0.376`，说明隐变量仍混有相当多条件相关信息，未成为条件无关的模式编码。`ae-bilinear` 没有 KL 压力，train 近拟合 `0.979`、probe held `0.857`，但 held `0.494`、swap held `0.094`、prior valid `0.116` 均低于 `cvae-bilinear`；在该 toy 上，KL 正则没有让重建无约束的确定性 AE 获得更好的跨条件/先验复用。
- **结论与边界。** 这是一个 4 维高斯隐变量、7 位 Bernoulli 输出、8 个离散模式的**小型条件 VAE toy**；有重参数采样、解析 KL、KL 退火、随机先验采样与 dead-z 对照，但不是自然数据上的 VAE/diffusion/LLM 训练，不主张一般 VAE 行为。结论只覆盖 4 fold × 4 seed = 16 个模型/变体、固定 4 维隐空间、32 隐藏元与手工模式变换族；显式双线性解码器是给 `c×z` 交互的归纳偏置，不等于从自然数据学到的可解释生成隐空间。

### 4.6 采样/先验缺口扫描（β 0.5/1/2/4 与线性条件先验）

**夹具与变体。** 沿用 §4.5 的 16 条件 × 8 模式 × 7 位数据、4 维高斯后验、32 隐藏元双线性解码器、4 fold × 4 seed（每配置 16 个模型），训练 300 轮、`lr=0.004`、batch 与 E4.5 相同。β 变体把 KL 系数按 `beta * min((epoch+1)/150, 1)` 退火；`beta1` 与 §4.5 的 `cvae-bilinear` 配置一致，用来校验复现。`condprior-beta1` 把先验改成 `N(m(c), I)`，`m(c)=Pc+q` 为可训练线性层（零初始化，与编码器/解码器联合 Adam 训练），KL 对 `m(c)` 计算；评估时 swap 用 `m(c_dst)+(μ_src-m(c_src))`，探针/先验采样均在残余 `z-m(c)` 口径下进行，先验采样为 `m(c)+ε`。配对差是同一模型 seed 上 candidate − beta1 的均值及 95% model t-CI（df=15，t=2.131）。

```text
beta0.5: recon_seen=.992 recon_held=.594 sample_seen=.887 sample_held=.503 swap_seen=.423 swap_held=.338 probe_held=.768 prior_valid=.309 prior_modes=5.62/8 kl=4.064 active_dims=3.94/4 sigma=.433
  ci95: recon_held=.594 [.465,.723] sample_held=.503 [.380,.627] swap_held=.338 [.151,.526] prior_valid=.309 [.218,.399] kl=4.064 [3.842,4.287]
beta1: recon_seen=.930 recon_held=.672 sample_seen=.719 sample_held=.470 swap_seen=.440 swap_held=.376 probe_held=.666 prior_valid=.353 prior_modes=5.98/8 kl=2.707 active_dims=3.88/4 sigma=.553
  ci95: recon_held=.672 [.565,.778] sample_held=.470 [.353,.588] swap_held=.376 [.180,.572] prior_valid=.353 [.258,.447] kl=2.707 [2.596,2.817]
beta2: recon_seen=.218 recon_held=.152 sample_seen=.131 sample_held=.086 swap_seen=.212 swap_held=.156 probe_held=.494 prior_valid=.151 prior_modes=2.52/8 kl=.398 active_dims=1.50/4 sigma=.923
  ci95: recon_held=.152 [-.024,.329] sample_held=.086 [-.004,.177] swap_held=.156 [-.020,.332] prior_valid=.151 [.055,.247] kl=.398 [.107,.689]
beta4: recon_seen=.023 recon_held=.016 sample_seen=.015 sample_held=.013 swap_seen=.021 swap_held=.015 probe_held=.365 prior_valid=.074 prior_modes=1.52/8 kl=.001 active_dims=.00/4 sigma=.999
  ci95: recon_held=.016 [.003,.028] sample_held=.013 [.007,.019] swap_held=.015 [.004,.027] prior_valid=.074 [.055,.094] kl=.001 [.001,.002]
condprior-beta1: recon_seen=.939 recon_held=.559 sample_seen=.722 sample_held=.407 swap_seen=.401 swap_held=.325 probe_held=.658 prior_valid=.320 prior_modes=5.56/8 kl=2.737 active_dims=3.94/4 sigma=.547
  ci95: recon_held=.559 [.425,.692] sample_held=.407 [.283,.530] swap_held=.325 [.143,.507] prior_valid=.320 [.223,.417] kl=2.737 [2.612,2.862]
delta_vs_beta1 beta0.5: recon_held=-0.078 [-0.135,-0.022] sample_held=+0.033 [-0.005,+0.071] swap_held=-0.037 [-0.081,+0.006] prior_valid=-0.044 [-0.067,-0.021]
delta_vs_beta1 beta2: recon_held=-0.520 [-0.635,-0.405] sample_held=-0.384 [-0.449,-0.319] swap_held=-0.220 [-0.336,-0.104] prior_valid=-0.202 [-0.265,-0.139]
delta_vs_beta1 beta4: recon_held=-0.656 [-0.762,-0.551] sample_held=-0.457 [-0.575,-0.339] swap_held=-0.361 [-0.557,-0.164] prior_valid=-0.278 [-0.376,-0.180]
delta_vs_beta1 condprior-beta1: recon_held=-0.113 [-0.207,-0.019] sample_held=-0.063 [-0.119,-0.008] swap_held=-0.051 [-0.135,+0.034] prior_valid=-0.032 [-0.063,-0.002]
```

- **复现校验：** `beta1` 与 §4.5 `cvae-bilinear` 的 8 项读数逐项一致（recon held `0.672`、sample held `0.470`、swap held `0.376`、probe `0.666`、prior valid `0.353`、modes `5.98/8`、KL `2.707`、active dims `3.88/4`、sigma `0.553`），说明配对比较共用同一夹具与评估口径。
- **`beta0.5` 降低 KL 压力只带来“拆东墙补西墙”：** recon held 降到 `0.594`（差 `-0.078 [-0.135,-0.022]`），sample held 均值升到 `0.503`（差 `+0.033 [-0.005,+0.071]`，CI 跨 0，不能称稳健提升）；因此 `recon_held - sample_held` 均值差从 `0.202` 缩到 `0.091`，但主要是因为 held 重建掉得更多，同时先验合法率降到 `0.309`（差 `-0.044 [-0.067,-0.021]`）、swap 降到 `0.338`（差 `-0.037 [-0.081,+0.006]`）。这是以重建/先验换少量采样增益的 trade-off，不是采样缺口被修复。
- **`beta2`/`beta4` 后验坍塌：** KL 降到 `0.398`/`0.001`，active dims 降到 `1.50/4` 与 `0.00/4`，sigma 升到 `0.923`/`0.999`，recon held 降到 `0.152`/`0.016`、sample held `0.086`/`0.013`，先验覆盖 `2.52/8`/`1.52/8`。更强 KL 压力不是把后验拉向先验，而是直接把隐变量通道关掉。
- **线性条件先验未缩小缺口：** `condprior-beta1` 全部读数略低于 `beta1`：recon `-0.113 [-0.207,-0.019]`、sample `-0.063 [-0.119,-0.008]`、prior `-0.032 [-0.063,-0.002]`、KL `2.737`；swap 差 `-0.051 [-0.135,+0.034]` 跨 0。残余口径下的交换/探针仍未改善，说明只把先验均值做成条件的线性函数不足以解决模式对齐。
- **结论：** 在测试的 5 个配置里没有任何一个同时缩小随机采样缺口与先验合法率缺口；`beta0.5` 仅改变 trade-off，`beta2/4` 坍塌，线性条件先验略退化。本实验是 toy 负结果，未测试离散 mode 码本 + 连续残差的混合 latent；不能据此断言其他先验/表示也不行。

### 4.7 离散 mode 码本 + 连续残差混合 latent（K∈{4,8}, R∈{0,2,4}, β∈{0.5,1}）

**夹具与模型。** 沿用 §4.5/§4.6 的 16 条件 × 8 模式 × 7 位数据、4 fold × 4 seed、300 轮与 KL 退火（`lr=0.004`、暖身 150 轮）。离散头 `q(mode|c,y)=softmax(logits_K)` 是 `K` 类分类分布，训练用 straight-through Gumbel-max（τ=1）把 one-hot 采样送入解码器，KL 对 `Uniform(K)` 解析计算；连续头 `q(r|c,y)` 是 `R` 维高斯，KL 对 `N(0,I)`；先验为 `Uniform(K) × N(0,I)`。解码器沿用双线性结构，隐变量输入为 `[onehot(mode), r]`（共 `K+R` 维），输出仍为 `c` 与 32 隐藏元双线性映射的 7 个 logits。评估：后验均值用 argmax mode + 残差均值；随机采样按 `q(mode|c,y)` 抽 mode、按 `q(r|c,y)` 抽残差；swap 把源样本的 argmax mode 与残差均值直接用于目标条件；先验采样用均匀 mode + `N(0,I)` 残差；`probe_held` 只用残差均值质心（`R=0` 记 0）。共 7 配置 × 16 模型 = 112 个模型。

```text
E4.7 discrete codebook + continuous residual hybrid (16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI)
  k4-r0: codes=4 residual=0 recon_seen=0.215 recon_held=0.145 sample_seen=0.205 sample_held=0.136 swap_seen=0.161 swap_held=0.117 probe_held=0.000 prior_valid=0.286 prior_modes=1.19/8 kl=1.113 kl_mode=1.113 kl_res=0.000 active_res=0.00/0 sigma_res=0.000
    k4-r0 ci95: recon_held=0.145 [0.065,0.224] sample_held=0.136 [0.062,0.210] swap_held=0.117 [0.049,0.185] prior_valid=0.286 [0.125,0.447] kl=1.113 [1.026,1.200]
  k4-r4: codes=4 residual=4 recon_seen=0.977 recon_held=0.805 sample_seen=0.818 sample_held=0.623 swap_seen=0.790 swap_held=0.680 probe_held=0.770 prior_valid=0.481 prior_modes=6.70/8 kl=2.632 kl_mode=0.642 kl_res=1.990 active_res=3.12/4 sigma_res=0.682
    k4-r4 ci95: recon_held=0.805 [0.695,0.915] sample_held=0.623 [0.514,0.732] swap_held=0.680 [0.507,0.852] prior_valid=0.481 [0.363,0.600] kl=2.632 [2.499,2.765]
  k8-r0: codes=8 residual=0 recon_seen=0.847 recon_held=0.490 sample_seen=0.824 sample_held=0.480 swap_seen=0.542 swap_held=0.410 probe_held=0.000 prior_valid=0.541 prior_modes=4.23/8 kl=1.918 kl_mode=1.918 kl_res=0.000 active_res=0.00/0 sigma_res=0.000
    k8-r0 ci95: recon_held=0.490 [0.363,0.617] sample_held=0.480 [0.351,0.610] swap_held=0.410 [0.274,0.545] prior_valid=0.541 [0.414,0.667] kl=1.918 [1.861,1.976]
  k8-r0-b05: codes=8 residual=0 recon_seen=0.885 recon_held=0.555 sample_seen=0.879 sample_held=0.555 swap_seen=0.598 swap_held=0.481 probe_held=0.000 prior_valid=0.584 prior_modes=4.69/8 kl=2.016 kl_mode=2.016 kl_res=0.000 active_res=0.00/0 sigma_res=0.000
    k8-r0-b05 ci95: recon_held=0.555 [0.414,0.696] sample_held=0.555 [0.415,0.696] swap_held=0.481 [0.335,0.626] prior_valid=0.584 [0.452,0.716] kl=2.016 [1.987,2.045]
  k8-r2: codes=8 residual=2 recon_seen=0.968 recon_held=0.727 sample_seen=0.885 sample_held=0.644 swap_seen=0.692 swap_held=0.602 probe_held=0.461 prior_valid=0.646 prior_modes=6.77/8 kl=2.353 kl_mode=1.703 kl_res=0.650 active_res=1.56/2 sigma_res=0.789
    k8-r2 ci95: recon_held=0.727 [0.625,0.828] sample_held=0.644 [0.547,0.741] swap_held=0.602 [0.485,0.719] prior_valid=0.646 [0.534,0.758] kl=2.353 [2.252,2.454]
  k8-r4: codes=8 residual=4 recon_seen=0.992 recon_held=0.799 sample_seen=0.854 sample_held=0.630 swap_seen=0.882 swap_held=0.753 probe_held=0.855 prior_valid=0.539 prior_modes=6.84/8 kl=2.614 kl_mode=0.616 kl_res=1.999 active_res=3.00/4 sigma_res=0.684
    k8-r4 ci95: recon_held=0.799 [0.667,0.931] sample_held=0.630 [0.502,0.759] swap_held=0.753 [0.591,0.915] prior_valid=0.539 [0.415,0.663] kl=2.614 [2.487,2.741]
  k8-r4-b05: codes=8 residual=4 recon_seen=0.999 recon_held=0.793 sample_seen=0.924 sample_held=0.681 swap_seen=0.701 swap_held=0.603 probe_held=0.797 prior_valid=0.409 prior_modes=6.09/8 kl=3.730 kl_mode=0.937 kl_res=2.793 active_res=3.56/4 sigma_res=0.589
    k8-r4-b05 ci95: recon_held=0.793 [0.663,0.923] sample_held=0.681 [0.552,0.809] swap_held=0.603 [0.410,0.795] prior_valid=0.409 [0.269,0.549] kl=3.730 [3.359,4.100]
    delta_vs_k8-r0 k4-r0: recon_held=-0.346 [-0.466,-0.225] sample_held=-0.345 [-0.468,-0.222] swap_held=-0.293 [-0.428,-0.158] prior_valid=-0.254 [-0.399,-0.110]
    delta_vs_k8-r0 k4-r4: recon_held=+0.314 [+0.161,+0.468] sample_held=+0.143 [-0.005,+0.290] swap_held=+0.270 [+0.058,+0.482] prior_valid=-0.059 [-0.197,+0.078]
    delta_vs_k8-r0 k8-r0-b05: recon_held=+0.064 [-0.069,+0.198] sample_held=+0.075 [-0.060,+0.210] swap_held=+0.071 [-0.070,+0.212] prior_valid=+0.043 [-0.089,+0.176]
    delta_vs_k8-r0 k8-r2: recon_held=+0.236 [+0.066,+0.407] sample_held=+0.164 [-0.007,+0.334] swap_held=+0.193 [-0.004,+0.389] prior_valid=+0.106 [-0.065,+0.277]
    delta_vs_k8-r0 k8-r4: recon_held=+0.309 [+0.183,+0.434] sample_held=+0.150 [+0.005,+0.294] swap_held=+0.343 [+0.157,+0.529] prior_valid=-0.001 [-0.147,+0.144]
    delta_vs_k8-r0 k8-r4-b05: recon_held=+0.303 [+0.175,+0.431] sample_held=+0.200 [+0.073,+0.327] swap_held=+0.193 [+0.014,+0.372] prior_valid=-0.132 [-0.284,+0.021]
```

- **纯离散 K=8 仍不足，β=0.5 也无显著改善。** `k8-r0` 的 recon held `0.490`、sample held `0.480`、swap held `0.410`、prior valid `0.541`、prior modes 仅 `4.23/8`，虽然 `kl_mode=1.918` 接近 `ln 8=2.079`（说明后验并非未使用；高 KL 是离散后验对均匀先验的代价），解码/泛化仍只到一半左右。`k8-r0-b05` 各项只小幅升到 `0.555/0.555/0.481/0.584`，相对 `k8-r0` 的配对 CI 全跨 0；`k4-r0` 受 4 个码的容量限制，held 仅 `0.145/0.136/0.117/0.286`、prior modes `1.19/8`。
- **叠加连续残差显著提升 recon/sample/swap，但残差没有坍缩。** `k8-r4` 达到 recon held `0.799 [0.667,0.931]`、sample held `0.630 [0.502,0.759]`、swap held `0.753 [0.591,0.915]`、prior `0.539 [0.415,0.663]`、prior modes `6.84/8`；相对 `k8-r0` 的配对差为 recon `+0.309 [+0.183,+0.434]`、sample `+0.150 [+0.005,+0.294]`、swap `+0.343 [+0.157,+0.529]`、prior `-0.001 [-0.147,+0.144]`。`k8-r4` 的残差活跃维 `3.00/4`、`sigma_res=0.684`、残差质心探针 `0.855`，说明连续残差承担了实质信息而非常量装饰。
- **K=4 + 4 维残差能补足离散容量缺口。** `k4-r4` 的 recon held `0.805 [0.695,0.915]`、sample `0.623 [0.514,0.732]`、swap `0.680 [0.507,0.852]`、prior `0.481 [0.363,0.600]`、prior modes `6.70/8`，recon 与 `k8-r4` 相当、sample 接近，但 swap/prior 更低；残差活跃 `3.12/4`、探针 `0.770`。这说明当离散码本只有 4 类时，4 维连续残差可以部分补上 8 模式的容量缺口，但先验覆盖仍不完整。
- **`K=8, R=2` 给出最高先验合法率，`β=0.5` 给出最高采样率，但都不是全赢。** `k8-r2`：recon `0.727 [0.625,0.828]`、sample `0.644 [0.547,0.741]`、swap `0.602 [0.485,0.719]`、prior `0.646 [0.534,0.758]`、prior modes `6.77/8`；`k8-r4-b05`：recon `0.793 [0.663,0.923]`、sample `0.681 [0.552,0.809]`、swap `0.603 [0.410,0.795]`、prior `0.409 [0.269,0.549]`、prior modes `6.09/8`，KL 总 `3.730`（`kl_res=2.793`）。降低 β 换来更高 held 采样（相对 `k8-r0` `+0.200 [+0.073,+0.327]`），但先验合法率与 swap 明显回落。
- **与 E4.5 连续基线的对照。** E4.5 `cvae-bilinear` 的 held 重建/采样/swap/先验为 `0.672/0.470/0.376/0.353`；E4.7 的 `k8-r4` 为 `0.799/0.630/0.753/0.539`，四项都更高，最大提升是 swap（`0.376→0.753`），`k8-r4-b05` 把 sample 推到 `0.681`。但这是两个实验的模型级均值并列对照，模型种子前缀不同（`0xE4A5` vs `0xE4A7`），不是同模型配对差 CI；且先验合法率仍只有 `0.41–0.65`、最多 `6.84/8` 模式，没有配置把先验缺口闭合到接近 1 或使残差完全坍缩。
- **结论。** 把 mode 走离散码本、残差走高斯确实把 recon/sample/swap 都推高（相对 E4.5 连续双线性基线），尤其 swap 与 held 重建；纯离散 `K=8` 不够，连续残差承担了真实信息并补足 `K=4` 的容量缺口；但先验合法率仍低、残差分布与 `N(0,I)` 先验不匹配，先验缺口没有被解决。结论限 toy 与手工 f32 小网络，不外推到真实 VAE/diffusion。

### 4.8 先验缺口归因与 mode 条件残差先验（E4.8）

**夹具与改动。** 复用 §4.7 的 16 条件 × 8 模式 × 7 位 toy、4 fold × 4 seed、300 轮、`lr=0.004`、KL 暖身 150；固定 `K=8`，共 5 配置 × 16 模型 = 80 模型：`k8-r4-p0` 是 `N(0,I)` 残差先验基线（精确复现 E4.7 `k8-r4` 的 recon/sample/swap/prior/KL）；`k8-r4-pm` 把残差先验改为可学习 mode 条件高斯 `p(r|mode)=N(m(mode),I)`（`K×R=32` 个先验均值，与编码器联合用 Adam 更新；联合 KL 对分解后验 `q(mode)q(r)` 精确计算为 categorical KL 加 `E_k KL(q(r)||N(m_k,I))`）；`k8-r4-kl2` 只把残差 KL 权重乘 2；`k8-r4-pm-kl2` 同时用条件先验与残差 KL×2；`k8-r2-pm` 用 2 维残差加条件先验。归因指标分两层：**条件级**（与 `prior_valid` 同口径：输出属于该 held 条件的 8 个合法目标码即算合法）`code_prior_cond`（固定后验 argmax mode 码、残差从先验采样）和 `uniform_resmean_cond`（均匀 mode 码、残差用对应目标模式的后验均值）；**精确目标级**（输出必须等于该模式的具体 7 位目标）`code_prior_res` 与 `uniform_resmean`。条件级看先验合法率瓶颈，精确级额外看残差均值携带了多少模式身份。诊断采样与正式采样用独立随机流；`k8-r4-p0` 的 recon/sample/swap/prior/KL 与 E4.7 `k8-r4` 完全一致。

```text
E4.8 prior-gap attribution + mode-conditioned residual prior (16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI)
  k8-r4-p0: codes=8 residual=4 res_kl_scale=1.0 mode_prior=false recon_held=0.799 sample_held=0.630 swap_held=0.753 probe_held=0.855 prior_valid=0.539 prior_modes=6.84/8 code_prior_res=0.152 code_prior_cond=0.520 uniform_resmean=0.508 uniform_resmean_cond=0.747 codes_used=7.3/8 kl=2.614 kl_mode=0.616 kl_res=1.999 active_res=3.00/4 sigma_res=0.684
    k8-r4-p0 ci95: recon_held=0.799 [0.667,0.931] sample_held=0.630 [0.502,0.759] swap_held=0.753 [0.591,0.915] prior_valid=0.539 [0.415,0.663] code_prior_res=0.152 [0.088,0.215] code_prior_cond=0.520 [0.392,0.647] uniform_resmean=0.508 [0.367,0.650] uniform_resmean_cond=0.747 [0.602,0.891] kl=2.614 [2.487,2.741]
  k8-r4-pm: codes=8 residual=4 res_kl_scale=1.0 mode_prior=true recon_held=0.824 sample_held=0.654 swap_held=0.776 probe_held=0.938 prior_valid=0.522 prior_modes=6.98/8 code_prior_res=0.115 code_prior_cond=0.511 uniform_resmean=0.699 uniform_resmean_cond=0.808 codes_used=7.4/8 kl=2.738 kl_mode=0.282 kl_res=2.456 active_res=3.44/4 sigma_res=0.611
    k8-r4-pm ci95: recon_held=0.824 [0.686,0.962] sample_held=0.654 [0.526,0.782] swap_held=0.776 [0.598,0.953] prior_valid=0.522 [0.397,0.647] code_prior_res=0.115 [0.061,0.170] code_prior_cond=0.511 [0.388,0.635] uniform_resmean=0.699 [0.545,0.852] uniform_resmean_cond=0.808 [0.665,0.952] kl=2.738 [2.602,2.875]
  k8-r4-kl2: codes=8 residual=4 res_kl_scale=2.0 mode_prior=false recon_held=0.672 sample_held=0.629 swap_held=0.604 probe_held=0.527 prior_valid=0.679 prior_modes=6.05/8 code_prior_res=0.593 code_prior_cond=0.689 uniform_resmean=0.104 uniform_resmean_cond=0.690 codes_used=7.8/8 kl=1.852 kl_mode=1.721 kl_res=0.131 active_res=0.94/4 sigma_res=0.974
    k8-r4-kl2 ci95: recon_held=0.672 [0.501,0.843] sample_held=0.629 [0.457,0.801] swap_held=0.604 [0.413,0.796] prior_valid=0.679 [0.513,0.844] code_prior_res=0.593 [0.419,0.766] code_prior_cond=0.689 [0.525,0.853] uniform_resmean=0.104 [0.076,0.131] uniform_resmean_cond=0.690 [0.532,0.848] kl=1.852 [1.632,2.072]
  k8-r4-pm-kl2: codes=8 residual=4 res_kl_scale=2.0 mode_prior=true recon_held=0.617 sample_held=0.527 swap_held=0.518 probe_held=0.736 prior_valid=0.583 prior_modes=5.75/8 code_prior_res=0.510 code_prior_cond=0.588 uniform_resmean=0.096 uniform_resmean_cond=0.573 codes_used=7.8/8 kl=1.687 kl_mode=1.447 kl_res=0.240 active_res=1.19/4 sigma_res=0.954
    k8-r4-pm-kl2 ci95: recon_held=0.617 [0.440,0.794] sample_held=0.527 [0.351,0.704] swap_held=0.518 [0.328,0.708] prior_valid=0.583 [0.412,0.754] code_prior_res=0.510 [0.333,0.688] code_prior_cond=0.588 [0.410,0.767] uniform_resmean=0.096 [0.068,0.124] uniform_resmean_cond=0.573 [0.404,0.743] kl=1.687 [1.418,1.956]
  k8-r2-pm: codes=8 residual=2 res_kl_scale=1.0 mode_prior=true recon_held=0.648 sample_held=0.549 swap_held=0.525 probe_held=0.721 prior_valid=0.499 prior_modes=6.30/8 code_prior_res=0.276 code_prior_cond=0.527 uniform_resmean=0.215 uniform_resmean_cond=0.558 codes_used=7.7/8 kl=2.589 kl_mode=1.208 kl_res=1.381 active_res=1.88/2 sigma_res=0.579
    k8-r2-pm ci95: recon_held=0.648 [0.514,0.782] sample_held=0.549 [0.420,0.679] swap_held=0.525 [0.363,0.686] prior_valid=0.499 [0.366,0.632] code_prior_res=0.276 [0.164,0.388] code_prior_cond=0.527 [0.394,0.661] uniform_resmean=0.215 [0.130,0.300] uniform_resmean_cond=0.558 [0.417,0.698] kl=2.589 [2.465,2.713]
    delta_vs_p0 k8-r4-pm: recon_held=+0.025 [-0.060,+0.111] sample_held=+0.023 [-0.047,+0.094] swap_held=+0.023 [-0.126,+0.171] prior_valid=-0.017 [-0.071,+0.037] code_prior_res=-0.036 [-0.081,+0.008] code_prior_cond=-0.008 [-0.068,+0.052] uniform_resmean=+0.190 [+0.058,+0.323] uniform_resmean_cond=+0.062 [-0.019,+0.143]
    delta_vs_p0 k8-r4-kl2: recon_held=-0.127 [-0.357,+0.103] sample_held=-0.001 [-0.207,+0.204] swap_held=-0.149 [-0.419,+0.122] prior_valid=+0.139 [-0.051,+0.330] code_prior_res=+0.441 [+0.280,+0.602] code_prior_cond=+0.169 [-0.013,+0.352] uniform_resmean=-0.405 [-0.557,-0.252] uniform_resmean_cond=-0.057 [-0.288,+0.175]
    delta_vs_p0 k8-r4-pm-kl2: recon_held=-0.182 [-0.410,+0.046] sample_held=-0.103 [-0.300,+0.094] swap_held=-0.235 [-0.489,+0.020] prior_valid=+0.044 [-0.127,+0.215] code_prior_res=+0.359 [+0.201,+0.516] code_prior_cond=+0.069 [-0.101,+0.239] uniform_resmean=-0.412 [-0.570,-0.254] uniform_resmean_cond=-0.173 [-0.402,+0.055]
    delta_vs_p0 k8-r2-pm: recon_held=-0.150 [-0.315,+0.014] sample_held=-0.081 [-0.262,+0.100] swap_held=-0.228 [-0.453,-0.003] prior_valid=-0.040 [-0.199,+0.119] code_prior_res=+0.125 [+0.004,+0.245] code_prior_cond=+0.008 [-0.160,+0.175] uniform_resmean=-0.294 [-0.451,-0.136] uniform_resmean_cond=-0.189 [-0.358,-0.020]
```

- **基线归因：残差先验 mismatch 为主，mode 码覆盖是次要瓶颈。** `p0` 的 held 重建 `0.799 [0.667,0.931]`；把 mode 码换成均匀随机但保留后验残差均值（`uniform_resmean_cond`）仍有 `0.747 [0.602,0.891]`，只掉 `0.052`；反过来保留后验 mode 码、只把残差均值换成先验采样（`code_prior_cond`）掉到 `0.520 [0.392,0.647]`，掉 `0.279`；两者都随机时 `prior_valid=0.539 [0.415,0.663]`，几乎被残差先验瓶颈封顶。精确目标级同样显示残差均值很关键且携带模式信息：`uniform_resmean=0.508 [0.367,0.650]` 远高于均匀猜 1/8，而 `code_prior_res=0.152 [0.088,0.215]`；`codes_used=7.3/8` 表示后验 mode 码本身覆盖了 7.3 个码值，瓶颈在残差分布与解码器如何消费先验码/r，而不只是码本少用。
- **mode 条件残差先验不闭合先验缺口。** `k8-r4-pm` 把 `prior_valid` 变为 `0.522 [0.397,0.647]`，相对 `p0` 配对差 `-0.017 [-0.071,+0.037]`（跨 0）；prior modes 升到 `6.98/8`、`probe_held=0.938`、recon/sample/swap 为 `0.824/0.654/0.776`（三项配对差 CI 均跨 0）。它把 KL 从 `(kl_mode=0.616, kl_res=1.999)` 重分配为 `(0.282, 2.456)`，残差仍活跃 `3.44/4` 维；`code_prior_cond=0.511` 没有改善残差先验失配，`uniform_resmean_cond=0.808` 与精确 `uniform_resmean=0.699 [+0.545,0.852]`（配对差 `+0.190 [+0.058,+0.323]`）上升，说明可学习先验均值主要让残差均值承担更多模式信息，而不是让真实先验采样覆盖后验。
- **残差 KL×2 用坍缩残差换来更高 prior，但仍远未闭合且有代价。** `k8-r4-kl2` 的 `prior_valid=0.679 [0.513,0.844]`（配对差 `+0.139 [-0.051,+0.330]`，CI 跨 0）、`code_prior_res=0.593`（`+0.441 [+0.280,+0.602]`）、`code_prior_cond=0.689`；KL 降为 `1.852`（`kl_res=0.131`、`sigma_res=0.974`、活跃残差仅 `0.94/4`、探针 `0.527`），说明残差被压向先验后“正确 mode 码 + 先验残差”确实更容易合法。但代价是 recon `0.672`（`-0.127 [-0.357,+0.103]`）、swap `0.604`（`-0.149 [-0.419,+0.122]`）和 `prior_modes=6.05/8` 回落；精确 `uniform_resmean=0.104` 接近 1/8，残差均值不再泄漏模式信息。`uniform_resmean_cond=0.690` 说明即使理想残差下均匀 mode 码也只能到约 0.69，模式/解码覆盖仍在限制先验；因此不是“只加压残差 KL”就能闭合。
- **条件先验 + 强残差 KL 与小残差条件先验都更差。** `k8-r4-pm-kl2` 的 prior `0.583`（配对差 `+0.044 [-0.127,+0.215]`）、recon `0.617`、swap `0.518`、prior modes `5.75/8`、`kl_mode=1.447`、active `1.19/4`、`probe_held=0.736`；`k8-r2-pm` 的 prior `0.499`（`-0.040 [-0.199,+0.119]`）、recon `0.648`、swap `0.525`（配对差 `-0.228 [-0.453,-0.003]`）、probe `0.721`，2 维残差加条件先验没有带来更好的先验覆盖。
- **结论。** 这个 toy 的先验缺口不是单一瓶颈：基线里残差 `N(0,I)` 先验与后验残差分布失配是主要来源，mode 码/解码覆盖给出第二重限制；可学习 mode 条件高斯均值只重分配信息、不能闭合缺口，残差 KL×2 通过坍缩残差把 prior 提到最高 `0.679` 却损失 recon/swap/probe 和模式覆盖，仍离 1 很远。结论限同一 16×8×7 toy、手工 f32 小网络与固定高斯先验族，不外推到真实 VAE/diffusion。


### 4.9 先验缺口修复：分离式 per-mode 解码器 + mode 位自监督 + 条件先验 + 去噪（E4.9）

**夹具与改动。** 复用 §4.5–§4.8 的 16 条件 × 8 模式 × 7 位 toy、同一数据划分/fold/seed、`lr=0.004`、KL 暖身 150、4 fold × 4 seed（每配置 16 模型，共 7 配置 112 模型），训练固定改为 800 轮以观察修复后的收敛（E4.5–E4.8 为 300 轮，因此跨实验均值仅作趋势参照）。针对 E4.8 的两重瓶颈做四项修复：(1) **分离式解码器**：每个 mode 码独立的仿射条件头 `f_k(c)=W_k c+b_k`（输出 7 位 logits），残差只走零初始化的加性低秩 logit 通道 `U r`，避免共享 tanh 解码器把模式变换压进残差；(2) **mode 位离散码自监督** `bits_aux=1.5`：从 onehot mode 码用 `K×3` 个权重重建可见输出的 mode 3 位（`y[4..7]`，无额外标签），通过 straight-through 梯度约束每个离散码对应一致的目标模式；(3) **条件-模式线性先验均值** `m(c,mode)=a_k+sum_j B_{k,j} c_j`（`CondMode`；对照 `Zero` 与 `Mode` 仅 per-mode 均值），与编码器联合 Adam 更新，KL 仍精确算 categorical KL 加逐样本 `E_k KL(q(r)||N(m_k(c),I))`；(4) **先验样本解码器去噪** `denoise=1.0`：每步以 detached 后验 argmax mode 码、从条件先验采样残差 `m_k(c)+eps` 解码目标 y，把 BCE 梯度只加到解码器 `mode_w`/`res_w`，使解码器对先验残差噪声稳健而不是用残差记忆模式。配置：`sep-r0-bits`（R=0 纯离散 + bits）、`sep-r4-p0`（R=4 Zero 无 aux 对照）、`sep-r4-p0-bits`、`sep-r4-p0-bits-dn`、`sep-r4-pm-bits-dn`（Mode）、`sep-r4-cp-bits`、`sep-r4-cp-bits-dn`（CondMode）。新增 `res_gain` 指标为 `res_w` 平均绝对值，辅助确认残差通道是否仍被使用。

```text
E4.9 prior-gap repair: separated per-mode decoder + conditional prior + denoise (16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI)
  sep-r0-bits: residual=0 prior=Zero denoise=0.0 bits_aux=1.5 recon_held=0.838 sample_held=0.836 swap_held=0.832 probe_held=0.000 prior_valid=0.873 prior_modes=6.70/8 code_prior_res=0.838 code_prior_cond=0.879 uniform_resmean=0.106 uniform_resmean_cond=0.874 codes_used=7.2/8 kl=2.040 kl_mode=2.040 kl_res=0.000 active_res=0.00/0 sigma_res=0.000 res_gain=0.000
    sep-r0-bits ci95: recon_held=0.838 [0.772,0.904] sample_held=0.836 [0.771,0.902] swap_held=0.832 [0.763,0.901] prior_valid=0.873 [0.821,0.925] code_prior_cond=0.879 [0.812,0.946] uniform_resmean_cond=0.874 [0.820,0.928]
  sep-r4-p0: residual=4 prior=Zero denoise=0.0 bits_aux=0.0 recon_held=0.758 sample_held=0.700 swap_held=0.673 probe_held=0.428 prior_valid=0.734 prior_modes=6.58/8 code_prior_res=0.688 code_prior_cond=0.738 uniform_resmean=0.104 uniform_resmean_cond=0.763 codes_used=7.8/8 kl=1.935 kl_mode=1.828 kl_res=0.107 active_res=1.00/4 sigma_res=0.979 res_gain=0.184
    sep-r4-p0 ci95: recon_held=0.758 [0.646,0.869] sample_held=0.700 [0.569,0.831] swap_held=0.673 [0.524,0.822] prior_valid=0.734 [0.590,0.879] code_prior_cond=0.738 [0.608,0.869] uniform_resmean_cond=0.763 [0.638,0.888]
  sep-r4-p0-bits: residual=4 prior=Zero denoise=0.0 bits_aux=1.5 recon_held=0.865 sample_held=0.820 swap_held=0.829 probe_held=0.477 prior_valid=0.829 prior_modes=7.06/8 code_prior_res=0.804 code_prior_cond=0.843 uniform_resmean=0.110 uniform_resmean_cond=0.867 codes_used=7.2/8 kl=2.138 kl_mode=2.042 kl_res=0.097 active_res=1.62/4 sigma_res=0.981 res_gain=0.276
    sep-r4-p0-bits ci95: recon_held=0.865 [0.824,0.907] sample_held=0.820 [0.778,0.862] swap_held=0.829 [0.787,0.871] prior_valid=0.829 [0.784,0.873] code_prior_cond=0.843 [0.798,0.887] uniform_resmean_cond=0.867 [0.829,0.904]
  sep-r4-p0-bits-dn: residual=4 prior=Zero denoise=1.0 bits_aux=1.5 recon_held=0.854 sample_held=0.843 swap_held=0.844 probe_held=0.627 prior_valid=0.888 prior_modes=7.31/8 code_prior_res=0.847 code_prior_cond=0.892 uniform_resmean=0.115 uniform_resmean_cond=0.894 codes_used=7.3/8 kl=2.068 kl_mode=2.044 kl_res=0.023 active_res=0.88/4 sigma_res=0.999 res_gain=0.102
    sep-r4-p0-bits-dn ci95: recon_held=0.854 [0.781,0.926] sample_held=0.843 [0.767,0.919] swap_held=0.844 [0.769,0.920] prior_valid=0.888 [0.826,0.949] code_prior_cond=0.892 [0.820,0.964] uniform_resmean_cond=0.894 [0.835,0.953]
  sep-r4-pm-bits-dn: residual=4 prior=Mode denoise=1.0 bits_aux=1.5 recon_held=0.889 sample_held=0.876 swap_held=0.880 probe_held=0.982 prior_valid=0.924 prior_modes=7.25/8 code_prior_res=0.878 code_prior_cond=0.941 uniform_resmean=0.129 uniform_resmean_cond=0.596 codes_used=7.6/8 kl=2.030 kl_mode=2.001 kl_res=0.029 active_res=0.50/4 sigma_res=0.995 res_gain=0.303
    sep-r4-pm-bits-dn ci95: recon_held=0.889 [0.842,0.936] sample_held=0.876 [0.828,0.925] swap_held=0.880 [0.829,0.931] prior_valid=0.924 [0.871,0.976] code_prior_cond=0.941 [0.895,0.986] uniform_resmean_cond=0.596 [0.467,0.726]
  sep-r4-cp-bits: residual=4 prior=CondMode denoise=0.0 bits_aux=1.5 recon_held=0.936 sample_held=0.885 swap_held=0.581 probe_held=0.674 prior_valid=0.909 prior_modes=7.52/8 code_prior_res=0.871 code_prior_cond=0.900 uniform_resmean=0.133 uniform_resmean_cond=0.526 codes_used=7.8/8 kl=2.137 kl_mode=2.011 kl_res=0.126 active_res=2.06/4 sigma_res=0.973 res_gain=0.622
    sep-r4-cp-bits ci95: recon_held=0.936 [0.896,0.975] sample_held=0.885 [0.825,0.946] swap_held=0.581 [0.442,0.720] prior_valid=0.909 [0.858,0.961] code_prior_cond=0.900 [0.848,0.952] uniform_resmean_cond=0.526 [0.406,0.646]
  sep-r4-cp-bits-dn: residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_held=0.930 sample_held=0.923 swap_held=0.888 probe_held=0.826 prior_valid=0.967 prior_modes=7.62/8 code_prior_res=0.924 code_prior_cond=0.959 uniform_resmean=0.136 uniform_resmean_cond=0.592 codes_used=7.7/8 kl=2.056 kl_mode=2.013 kl_res=0.043 active_res=1.38/4 sigma_res=1.001 res_gain=0.395
    sep-r4-cp-bits-dn ci95: recon_held=0.930 [0.883,0.977] sample_held=0.923 [0.874,0.972] swap_held=0.888 [0.843,0.933] prior_valid=0.967 [0.941,0.993] code_prior_cond=0.959 [0.921,0.997] uniform_resmean_cond=0.592 [0.458,0.726]
    delta_vs_sep_p0 sep-r0-bits: recon_held=+0.080 [-0.038,+0.198] sample_held=+0.136 [-0.006,+0.279] swap_held=+0.159 [-0.004,+0.321] prior_valid=+0.138 [-0.014,+0.290] code_prior_cond=+0.141 [-0.012,+0.293]
    delta_vs_sep_p0 sep-r4-p0-bits: recon_held=+0.107 [+0.003,+0.212] sample_held=+0.120 [-0.001,+0.241] swap_held=+0.155 [+0.016,+0.295] prior_valid=+0.094 [-0.057,+0.246] code_prior_cond=+0.104 [-0.009,+0.218]
    delta_vs_sep_p0 sep-r4-p0-bits-dn: recon_held=+0.096 [-0.019,+0.210] sample_held=+0.143 [-0.003,+0.289] swap_held=+0.171 [+0.012,+0.331] prior_valid=+0.153 [-0.012,+0.319] code_prior_cond=+0.154 [+0.007,+0.301]
    delta_vs_sep_p0 sep-r4-pm-bits-dn: recon_held=+0.131 [+0.001,+0.260] sample_held=+0.176 [+0.034,+0.319] swap_held=+0.207 [+0.046,+0.368] prior_valid=+0.189 [+0.027,+0.351] code_prior_cond=+0.202 [+0.070,+0.334]
    delta_vs_sep_p0 sep-r4-cp-bits: recon_held=+0.178 [+0.079,+0.276] sample_held=+0.185 [+0.047,+0.323] swap_held=-0.093 [-0.323,+0.138] prior_valid=+0.175 [+0.035,+0.315] code_prior_cond=+0.162 [+0.029,+0.295]
    delta_vs_sep_p0 sep-r4-cp-bits-dn: recon_held=+0.172 [+0.031,+0.313] sample_held=+0.223 [+0.068,+0.377] swap_held=+0.215 [+0.066,+0.363] prior_valid=+0.233 [+0.085,+0.380] code_prior_cond=+0.221 [+0.083,+0.358]
```

- **修复结果：先验接近闭合且不靠残差坍缩。** 最优 `sep-r4-cp-bits-dn` 的 held 重建 `0.930 [0.883,0.977]`、随机采样 `0.923 [0.874,0.972]`、swap `0.888 [0.843,0.933]`、质心探针 `0.826`、先验合法率 `0.967 [0.941,0.993]`、先验覆盖 `7.62/8` 模式；条件级 `code_prior_cond=0.959 [0.921,0.997]`、精确级 `code_prior_res=0.924`、`uniform_resmean_cond=0.592`、后验码覆盖 `7.7/8`。KL 为 `2.056`（`kl_mode=2.013`、`kl_res=0.043`）、残差仍有 `1.38/4` 活跃维、`sigma_res=1.001`、`res_gain=0.395`，与 E4.8 `kl2` 的残差坍缩（active `0.94/4`、recon `0.672`、swap `0.604`）不同：修复是在保持残差通道可用的同时让先验采样合法。相对 `sep-r4-p0` 对照，recon/sample/swap/prior 配对差分别为 `+0.172 [+0.031,+0.313]`、`+0.223 [+0.068,+0.377]`、`+0.215 [+0.066,+0.363]`、`+0.233 [+0.085,+0.380]`，四项 CI 均不跨 0。
- **消融链条：分离 + bits 先把纯离散拉起来，条件先验补失配，去噪补 swap。** 只换分离式解码器 `sep-r4-p0` 仍只有 `0.758/0.700/0.673/0.734`，与 E4.8 共享解码器同量级，说明仅换头不够；加 `bits_aux=1.5` 后 `sep-r4-p0-bits` 升到 `0.865/0.820/0.829/0.829`，纯离散 `sep-r0-bits` 也到 `0.838/0.836/0.832/0.873`（prior modes `6.70/8`、`code_prior_cond=0.879`），说明 mode 位自监督解决了离散码与目标模式的错配，使 mode 码单独成为可用的离散 latent；零先验 + bits + denoise 的 `sep-r4-p0-bits-dn` 把 prior 提到 `0.888`，`kl_res=0.023`、active `0.88/4`、`res_gain=0.102`，接近“残差退化到先验、靠解码器稳健性”的路线，但 recon/sample/swap 为 `0.854/0.843/0.844`。改用 per-mode 先验均值 `sep-r4-pm-bits-dn` 得 `0.889/0.876/0.880/0.924`，probe `0.982`、active `0.50/4`；改条件-模式线性先验均值后，无去噪的 `sep-r4-cp-bits` recon 最高 `0.936`、prior `0.909`，但 swap 掉到 `0.581 [0.442,0.720]`——条件先验均值能把残差均值预测到未见 c，但解码器没学会在先验噪声下保持模式身份。叠加先验样本去噪后 `sep-r4-cp-bits-dn` swap 回到 `0.888`、prior 到 `0.967`，同时 `res_gain=0.395`，是 7 配置中唯一四项都最高的组合。
- **结论与边界。** 在同一 16×8×7 toy 上，E4.8 诊断的残差先验失配、mode 码/解码覆盖与 KL 坍缩 trade-off 通过“分离式 per-mode 解码器 + 可见 mode 位自监督 + 条件-模式线性先验均值 + 先验样本解码器去噪”同时改善：最优配置达到 recon/sample/swap/prior `0.930/0.923/0.888/0.967`，且残差未坍缩。它是 toy 上的修复性正结果，不是通用 VAE 定理：条件先验均值利用了 toy 模式的仿射结构，bits 自监督使用可见 y 的固定 3 位，800 轮轮数与 E4.5–E4.8 的 300 轮不同；跨配置仍是同一批 16 模型级配对 t-CI（df=15、t=2.131），不能外推到真实 VAE/diffusion 或自然数据。

### 4.10 非仿射结构 / 新种子外推：二次目标 + Cycle/Quadratic 特征 + dev/fresh 双家族（E4.10）

**夹具与改动。** 沿用 §4.5–§4.9 的 16 条件 × 8 模式 × 7 位 toy、同一 4 fold × 4 seed、`EPOCHS=800`、`lr=0.004`、KL 暖身 150、`MODE_TAU=1.0`、4 维残差、分离式 per-mode 解码头与 `bits_aux=1.5`/`denoise=1.0` 修复组件。为检验 E4.9 是否只对 toy 的仿射模式结构有效以及是否依赖固定种子，新增三项变化：(1) **二次非线性目标** `Task::Quadratic`：`w = flip * rotate(c, mode&3)`，前 4 位经三角 XOR 映射 `(-w0w1, -w1w2, -w2w3, w3)`，后 3 位保持与 `target(c,mode)[4..]` 相同的可见 mode 签名；每个 mode 上是 16 点双射，但二次项不在 raw 仿射张成内；(2) **特征张成** `Features::Raw`（`[c0,c1,c2,c3]`，4 维）、`Features::Cycle`（raw + 4 个邻接二次项 `c0c1,c1c2,c2c3,c3c0`，8 维；对二次目标可辨识）、`Features::Quadratic`（raw + 全部 6 个两两乘积，10 维）；解码器仍为特征上的 per-mode 仿射头，先验仍为特征上的条件-模式线性均值；(3) **双种子家族**：`dev` 沿用 E4.9 模型种子与评估随机流（`0xE4A9_E7A1`/`0xE4A9_D1A6`），`fresh` 使用全新模型种子 `0xE4AA_0000 ^ (fold<<16) ^ (seed*7919+101)`，两家族均为 4 fold × 4 seed = 16 模型/配置，10 配置共 320 模型。配置：`affine-raw-p0`、`affine-raw-p0-bits-dn`、`affine-raw-best`（三项复现 E4.9 对照/消融），`affine-cycle-best`、`affine-quad-best`（在仿射目标上改特征张成对照），`quad-raw-best`（raw 特征 + 二次目标负对照），`quad-cycle-p0`、`quad-cycle-p0-bits-dn`、`quad-cycle-cp-bits`、`quad-cycle-best`（二次目标上可辨识 Cycle 特征的四项消融）。`e410/tests.rs` 断言每 mode 二次目标是双射、Cycle 特征对 mode 0 的 16 点二次目标张成、以及每个 fold 的 12 个训练条件上 `[1,c,6 个二次项]` 秩 10、`[1,c,4 个邻接二次项]` 秩 9。

```text
E4.10 nonlinear/fresh-seed extrapolation [dev]: 16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI
  affine-raw-p0: task=Affine features=Raw residual=4 prior=Zero denoise=0.0 bits_aux=0.0 recon_seen=0.885 recon_held=0.758 sample_held=0.700 swap_held=0.673 probe_held=0.428 prior_valid=0.734 prior_modes=6.58/8 code_prior_res=0.688 code_prior_cond=0.738 uniform_resmean=0.104 uniform_resmean_cond=0.763 codes_used=7.8/8 kl=1.935 kl_mode=1.828 kl_res=0.107 active_res=1.00/4 sigma_res=0.979 res_gain=0.184
    affine-raw-p0 ci95: recon_seen=0.885 [0.823,0.946] recon_held=0.758 [0.646,0.869] sample_held=0.700 [0.569,0.831] swap_held=0.673 [0.524,0.822] prior_valid=0.734 [0.590,0.879] code_prior_cond=0.738 [0.608,0.869] uniform_resmean_cond=0.763 [0.638,0.888]
  affine-raw-p0-bits-dn: task=Affine features=Raw residual=4 prior=Zero denoise=1.0 bits_aux=1.5 recon_seen=0.887 recon_held=0.854 sample_held=0.843 swap_held=0.844 probe_held=0.627 prior_valid=0.888 prior_modes=7.31/8 code_prior_res=0.847 code_prior_cond=0.892 uniform_resmean=0.115 uniform_resmean_cond=0.894 codes_used=7.3/8 kl=2.068 kl_mode=2.044 kl_res=0.023 active_res=0.88/4 sigma_res=0.999 res_gain=0.102
    affine-raw-p0-bits-dn ci95: recon_seen=0.887 [0.839,0.936] recon_held=0.854 [0.781,0.926] sample_held=0.843 [0.767,0.919] swap_held=0.844 [0.769,0.920] prior_valid=0.888 [0.826,0.949] code_prior_cond=0.892 [0.820,0.964] uniform_resmean_cond=0.894 [0.835,0.953]
  affine-raw-best: task=Affine features=Raw residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.941 recon_held=0.930 sample_held=0.923 swap_held=0.888 probe_held=0.826 prior_valid=0.967 prior_modes=7.62/8 code_prior_res=0.924 code_prior_cond=0.959 uniform_resmean=0.136 uniform_resmean_cond=0.592 codes_used=7.7/8 kl=2.056 kl_mode=2.013 kl_res=0.043 active_res=1.38/4 sigma_res=1.001 res_gain=0.395
    affine-raw-best ci95: recon_seen=0.941 [0.903,0.978] recon_held=0.930 [0.883,0.977] sample_held=0.923 [0.874,0.972] swap_held=0.888 [0.843,0.933] prior_valid=0.967 [0.941,0.993] code_prior_cond=0.959 [0.921,0.997] uniform_resmean_cond=0.592 [0.458,0.726]
  affine-cycle-best: task=Affine features=Cycle residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.964 recon_held=0.918 sample_held=0.909 swap_held=0.896 probe_held=0.820 prior_valid=0.928 prior_modes=7.44/8 code_prior_res=0.913 code_prior_cond=0.941 uniform_resmean=0.135 uniform_resmean_cond=0.604 codes_used=7.9/8 kl=2.087 kl_mode=2.047 kl_res=0.040 active_res=1.56/4 sigma_res=0.996 res_gain=0.396
    affine-cycle-best ci95: recon_seen=0.964 [0.932,0.996] recon_held=0.918 [0.868,0.968] sample_held=0.909 [0.858,0.959] swap_held=0.896 [0.844,0.947] prior_valid=0.928 [0.879,0.977] code_prior_cond=0.941 [0.898,0.984] uniform_resmean_cond=0.604 [0.500,0.709]
  affine-quad-best: task=Affine features=Quadratic residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.934 recon_held=0.312 sample_held=0.269 swap_held=0.298 probe_held=0.723 prior_valid=0.210 prior_modes=4.56/8 code_prior_res=0.103 code_prior_cond=0.198 uniform_resmean=0.083 uniform_resmean_cond=0.199 codes_used=7.8/8 kl=2.069 kl_mode=2.033 kl_res=0.036 active_res=1.44/4 sigma_res=0.997 res_gain=0.261
    affine-quad-best ci95: recon_seen=0.934 [0.898,0.970] recon_held=0.312 [0.201,0.424] sample_held=0.269 [0.190,0.348] swap_held=0.298 [0.194,0.402] prior_valid=0.210 [0.166,0.255] code_prior_cond=0.198 [0.160,0.235] uniform_resmean_cond=0.199 [0.149,0.250]
  quad-raw-best: task=Quadratic features=Raw residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.216 recon_held=0.008 sample_held=0.005 swap_held=0.007 probe_held=0.904 prior_valid=0.010 prior_modes=0.11/8 code_prior_res=0.008 code_prior_cond=0.008 uniform_resmean=0.001 uniform_resmean_cond=0.010 codes_used=7.9/8 kl=2.045 kl_mode=2.024 kl_res=0.021 active_res=0.31/4 sigma_res=0.997 res_gain=0.174
    quad-raw-best ci95: recon_seen=0.216 [0.187,0.245] recon_held=0.008 [-0.002,0.017] sample_held=0.005 [-0.001,0.012] swap_held=0.007 [-0.001,0.016] prior_valid=0.010 [0.000,0.020] code_prior_cond=0.008 [-0.002,0.017] uniform_resmean_cond=0.010 [0.001,0.019]
  quad-cycle-p0: task=Quadratic features=Cycle residual=4 prior=Zero denoise=0.0 bits_aux=0.0 recon_seen=0.792 recon_held=0.102 sample_held=0.097 swap_held=0.108 probe_held=0.342 prior_valid=0.156 prior_modes=1.58/8 code_prior_res=0.095 code_prior_cond=0.157 uniform_resmean=0.025 uniform_resmean_cond=0.157 codes_used=7.8/8 kl=1.893 kl_mode=1.847 kl_res=0.046 active_res=0.50/4 sigma_res=0.993 res_gain=0.115
    quad-cycle-p0 ci95: recon_seen=0.792 [0.752,0.832] recon_held=0.102 [0.039,0.164] sample_held=0.097 [0.036,0.157] swap_held=0.108 [0.039,0.177] prior_valid=0.156 [0.077,0.235] code_prior_cond=0.157 [0.078,0.236] uniform_resmean_cond=0.157 [0.082,0.232]
  quad-cycle-p0-bits-dn: task=Quadratic features=Cycle residual=4 prior=Zero denoise=1.0 bits_aux=1.5 recon_seen=0.910 recon_held=0.852 sample_held=0.838 swap_held=0.848 probe_held=0.459 prior_valid=0.877 prior_modes=7.11/8 code_prior_res=0.846 code_prior_cond=0.887 uniform_resmean=0.112 uniform_resmean_cond=0.881 codes_used=7.6/8 kl=2.025 kl_mode=2.010 kl_res=0.015 active_res=0.19/4 sigma_res=0.998 res_gain=0.074
    quad-cycle-p0-bits-dn ci95: recon_seen=0.910 [0.872,0.949] recon_held=0.852 [0.788,0.915] sample_held=0.838 [0.771,0.905] swap_held=0.848 [0.785,0.912] prior_valid=0.877 [0.816,0.938] code_prior_cond=0.887 [0.824,0.950] uniform_resmean_cond=0.881 [0.821,0.941]
  quad-cycle-cp-bits: task=Quadratic features=Cycle residual=4 prior=CondMode denoise=0.0 bits_aux=1.5 recon_seen=0.933 recon_held=0.865 sample_held=0.803 swap_held=0.685 probe_held=0.492 prior_valid=0.829 prior_modes=7.16/8 code_prior_res=0.766 code_prior_cond=0.809 uniform_resmean=0.146 uniform_resmean_cond=0.537 codes_used=7.7/8 kl=2.144 kl_mode=1.990 kl_res=0.154 active_res=2.75/4 sigma_res=0.972 res_gain=0.582
    quad-cycle-cp-bits ci95: recon_seen=0.933 [0.900,0.966] recon_held=0.865 [0.813,0.918] sample_held=0.803 [0.739,0.867] swap_held=0.685 [0.614,0.757] prior_valid=0.829 [0.767,0.891] code_prior_cond=0.809 [0.745,0.873] uniform_resmean_cond=0.537 [0.474,0.601]
  quad-cycle-best: task=Quadratic features=Cycle residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.913 recon_held=0.900 sample_held=0.896 swap_held=0.852 probe_held=0.703 prior_valid=0.941 prior_modes=7.47/8 code_prior_res=0.892 code_prior_cond=0.933 uniform_resmean=0.130 uniform_resmean_cond=0.579 codes_used=7.8/8 kl=2.059 kl_mode=2.023 kl_res=0.037 active_res=1.12/4 sigma_res=0.995 res_gain=0.378
    quad-cycle-best ci95: recon_seen=0.913 [0.853,0.972] recon_held=0.900 [0.842,0.958] sample_held=0.896 [0.835,0.956] swap_held=0.852 [0.772,0.931] prior_valid=0.941 [0.894,0.988] code_prior_cond=0.933 [0.891,0.975] uniform_resmean_cond=0.579 [0.472,0.685]
    delta_vs_affine_raw_p0 [dev] affine-raw-p0-bits-dn: recon_seen=+0.003 [-0.063,+0.068] recon_held=+0.096 [-0.019,+0.210] sample_held=+0.143 [-0.003,+0.289] swap_held=+0.171 [+0.012,+0.331] prior_valid=+0.153 [-0.012,+0.319] code_prior_cond=+0.154 [+0.007,+0.301]
    delta_vs_affine_raw_p0 [dev] affine-raw-best: recon_seen=+0.056 [-0.025,+0.137] recon_held=+0.172 [+0.031,+0.313] sample_held=+0.223 [+0.068,+0.377] swap_held=+0.215 [+0.066,+0.363] prior_valid=+0.233 [+0.085,+0.380] code_prior_cond=+0.221 [+0.083,+0.358]
    delta_vs_affine_raw_p0 [dev] affine-cycle-best: recon_seen=+0.079 [+0.008,+0.151] recon_held=+0.160 [+0.023,+0.298] sample_held=+0.208 [+0.058,+0.359] swap_held=+0.222 [+0.056,+0.388] prior_valid=+0.194 [+0.041,+0.347] code_prior_cond=+0.203 [+0.067,+0.338]
    delta_vs_affine_raw_p0 [dev] affine-quad-best: recon_seen=+0.049 [-0.023,+0.122] recon_held=-0.445 [-0.603,-0.288] sample_held=-0.431 [-0.589,-0.274] swap_held=-0.375 [-0.556,-0.195] prior_valid=-0.524 [-0.666,-0.383] code_prior_cond=-0.541 [-0.667,-0.414]
    delta_vs_affine_raw_p0 [dev] quad-raw-best: recon_seen=-0.669 [-0.735,-0.603] recon_held=-0.750 [-0.860,-0.640] sample_held=-0.695 [-0.825,-0.565] swap_held=-0.666 [-0.815,-0.517] prior_valid=-0.724 [-0.868,-0.580] code_prior_cond=-0.730 [-0.861,-0.600]
    delta_vs_affine_raw_p0 [dev] quad-cycle-p0: recon_seen=-0.093 [-0.168,-0.018] recon_held=-0.656 [-0.778,-0.534] sample_held=-0.604 [-0.741,-0.466] swap_held=-0.565 [-0.714,-0.416] prior_valid=-0.578 [-0.737,-0.420] code_prior_cond=-0.581 [-0.731,-0.432]
    delta_vs_affine_raw_p0 [dev] quad-cycle-p0-bits-dn: recon_seen=+0.025 [-0.045,+0.096] recon_held=+0.094 [-0.028,+0.215] sample_held=+0.138 [-0.013,+0.288] swap_held=+0.175 [+0.012,+0.338] prior_valid=+0.143 [-0.022,+0.307] code_prior_cond=+0.149 [+0.003,+0.295]
    delta_vs_affine_raw_p0 [dev] quad-cycle-cp-bits: recon_seen=+0.048 [-0.010,+0.107] recon_held=+0.107 [-0.001,+0.216] sample_held=+0.103 [-0.019,+0.225] swap_held=+0.012 [-0.157,+0.181] prior_valid=+0.094 [-0.054,+0.242] code_prior_cond=+0.071 [-0.048,+0.190]
    delta_vs_affine_raw_p0 [dev] quad-cycle-best: recon_seen=+0.028 [-0.065,+0.121] recon_held=+0.143 [+0.000,+0.285] sample_held=+0.195 [+0.037,+0.354] swap_held=+0.178 [+0.009,+0.348] prior_valid=+0.207 [+0.040,+0.373] code_prior_cond=+0.195 [+0.044,+0.345]
E4.10 nonlinear/fresh-seed extrapolation [fresh]: 16 conditions x 8 modes x 7 bits, 4 folds x 4 seeds = 16 models/variant; 95% model t-CI
  affine-raw-p0: task=Affine features=Raw residual=4 prior=Zero denoise=0.0 bits_aux=0.0 recon_seen=0.866 recon_held=0.660 sample_held=0.578 swap_held=0.519 probe_held=0.379 prior_valid=0.621 prior_modes=6.05/8 code_prior_res=0.527 code_prior_cond=0.625 uniform_resmean=0.113 uniform_resmean_cond=0.647 codes_used=7.9/8 kl=1.959 kl_mode=1.656 kl_res=0.303 active_res=1.75/4 sigma_res=0.942 res_gain=0.313
    affine-raw-p0 ci95: recon_seen=0.866 [0.822,0.909] recon_held=0.660 [0.554,0.767] sample_held=0.578 [0.446,0.711] swap_held=0.519 [0.381,0.657] prior_valid=0.621 [0.472,0.770] code_prior_cond=0.625 [0.476,0.774] uniform_resmean_cond=0.647 [0.515,0.779]
  affine-raw-p0-bits-dn: task=Affine features=Raw residual=4 prior=Zero denoise=1.0 bits_aux=1.5 recon_seen=0.896 recon_held=0.857 sample_held=0.831 swap_held=0.844 probe_held=0.623 prior_valid=0.845 prior_modes=7.11/8 code_prior_res=0.830 code_prior_cond=0.900 uniform_resmean=0.116 uniform_resmean_cond=0.860 codes_used=7.1/8 kl=2.045 kl_mode=2.027 kl_res=0.018 active_res=0.44/4 sigma_res=0.997 res_gain=0.084
    affine-raw-p0-bits-dn ci95: recon_seen=0.896 [0.854,0.939] recon_held=0.857 [0.789,0.926] sample_held=0.831 [0.755,0.906] swap_held=0.844 [0.771,0.916] prior_valid=0.845 [0.777,0.914] code_prior_cond=0.900 [0.836,0.965] uniform_resmean_cond=0.860 [0.783,0.936]
  affine-raw-best: task=Affine features=Raw residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.903 recon_held=0.893 sample_held=0.879 swap_held=0.886 probe_held=0.861 prior_valid=0.949 prior_modes=7.33/8 code_prior_res=0.876 code_prior_cond=0.943 uniform_resmean=0.129 uniform_resmean_cond=0.754 codes_used=7.7/8 kl=2.017 kl_mode=1.982 kl_res=0.035 active_res=1.12/4 sigma_res=0.999 res_gain=0.293
    affine-raw-best ci95: recon_seen=0.903 [0.866,0.940] recon_held=0.893 [0.850,0.935] sample_held=0.879 [0.833,0.926] swap_held=0.886 [0.845,0.927] prior_valid=0.949 [0.921,0.977] code_prior_cond=0.943 [0.908,0.978] uniform_resmean_cond=0.754 [0.642,0.865]
  affine-cycle-best: task=Affine features=Cycle residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.895 recon_held=0.787 sample_held=0.785 swap_held=0.769 probe_held=0.656 prior_valid=0.824 prior_modes=6.72/8 code_prior_res=0.780 code_prior_cond=0.832 uniform_resmean=0.105 uniform_resmean_cond=0.642 codes_used=7.5/8 kl=2.037 kl_mode=2.000 kl_res=0.037 active_res=1.25/4 sigma_res=0.999 res_gain=0.267
    affine-cycle-best ci95: recon_seen=0.895 [0.855,0.934] recon_held=0.787 [0.713,0.861] sample_held=0.785 [0.713,0.857] swap_held=0.769 [0.696,0.841] prior_valid=0.824 [0.746,0.902] code_prior_cond=0.832 [0.758,0.907] uniform_resmean_cond=0.642 [0.536,0.748]
  affine-quad-best: task=Affine features=Quadratic residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.941 recon_held=0.285 sample_held=0.249 swap_held=0.285 probe_held=0.668 prior_valid=0.210 prior_modes=4.52/8 code_prior_res=0.097 code_prior_cond=0.198 uniform_resmean=0.070 uniform_resmean_cond=0.200 codes_used=7.8/8 kl=2.054 kl_mode=2.018 kl_res=0.037 active_res=1.38/4 sigma_res=0.998 res_gain=0.294
    affine-quad-best ci95: recon_seen=0.941 [0.905,0.976] recon_held=0.285 [0.174,0.397] sample_held=0.249 [0.162,0.336] swap_held=0.285 [0.180,0.390] prior_valid=0.210 [0.166,0.255] code_prior_cond=0.198 [0.154,0.242] uniform_resmean_cond=0.200 [0.156,0.245]
  quad-raw-best: task=Quadratic features=Raw residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.215 recon_held=0.010 sample_held=0.010 swap_held=0.007 probe_held=0.877 prior_valid=0.010 prior_modes=0.11/8 code_prior_res=0.010 code_prior_cond=0.014 uniform_resmean=0.002 uniform_resmean_cond=0.012 codes_used=8.0/8 kl=2.032 kl_mode=2.008 kl_res=0.025 active_res=0.56/4 sigma_res=0.996 res_gain=0.175
    quad-raw-best ci95: recon_seen=0.215 [0.189,0.241] recon_held=0.010 [-0.002,0.021] sample_held=0.010 [-0.001,0.022] swap_held=0.007 [-0.002,0.016] prior_valid=0.010 [-0.002,0.021] code_prior_cond=0.014 [0.000,0.027] uniform_resmean_cond=0.012 [-0.000,0.025]
  quad-cycle-p0: task=Quadratic features=Cycle residual=4 prior=Zero denoise=0.0 bits_aux=0.0 recon_seen=0.803 recon_held=0.098 sample_held=0.099 swap_held=0.104 probe_held=0.316 prior_valid=0.163 prior_modes=1.44/8 code_prior_res=0.101 code_prior_cond=0.163 uniform_resmean=0.017 uniform_resmean_cond=0.155 codes_used=7.8/8 kl=1.891 kl_mode=1.875 kl_res=0.015 active_res=0.31/4 sigma_res=1.000 res_gain=0.088
    quad-cycle-p0 ci95: recon_seen=0.803 [0.777,0.829] recon_held=0.098 [0.035,0.161] sample_held=0.099 [0.038,0.160] swap_held=0.104 [0.044,0.164] prior_valid=0.163 [0.100,0.225] code_prior_cond=0.163 [0.093,0.234] uniform_resmean_cond=0.155 [0.094,0.215]
  quad-cycle-p0-bits-dn: task=Quadratic features=Cycle residual=4 prior=Zero denoise=1.0 bits_aux=1.5 recon_seen=0.925 recon_held=0.867 sample_held=0.863 swap_held=0.867 probe_held=0.471 prior_valid=0.904 prior_modes=7.20/8 code_prior_res=0.868 code_prior_cond=0.909 uniform_resmean=0.118 uniform_resmean_cond=0.903 codes_used=7.7/8 kl=2.049 kl_mode=2.037 kl_res=0.012 active_res=0.25/4 sigma_res=0.998 res_gain=0.073
    quad-cycle-p0-bits-dn ci95: recon_seen=0.925 [0.876,0.974] recon_held=0.867 [0.797,0.937] sample_held=0.863 [0.791,0.935] swap_held=0.867 [0.797,0.937] prior_valid=0.904 [0.841,0.967] code_prior_cond=0.909 [0.856,0.961] uniform_resmean_cond=0.903 [0.832,0.974]
  quad-cycle-cp-bits: task=Quadratic features=Cycle residual=4 prior=CondMode denoise=0.0 bits_aux=1.5 recon_seen=0.939 recon_held=0.863 sample_held=0.800 swap_held=0.710 probe_held=0.537 prior_valid=0.845 prior_modes=7.17/8 code_prior_res=0.790 code_prior_cond=0.839 uniform_resmean=0.155 uniform_resmean_cond=0.545 codes_used=7.5/8 kl=2.177 kl_mode=1.990 kl_res=0.187 active_res=3.56/4 sigma_res=0.968 res_gain=0.598
    quad-cycle-cp-bits ci95: recon_seen=0.939 [0.916,0.962] recon_held=0.863 [0.823,0.904] sample_held=0.800 [0.752,0.848] swap_held=0.710 [0.659,0.760] prior_valid=0.845 [0.794,0.896] code_prior_cond=0.839 [0.801,0.876] uniform_resmean_cond=0.545 [0.463,0.628]
  quad-cycle-best: task=Quadratic features=Cycle residual=4 prior=CondMode denoise=1.0 bits_aux=1.5 recon_seen=0.945 recon_held=0.889 sample_held=0.879 swap_held=0.877 probe_held=0.732 prior_valid=0.910 prior_modes=7.31/8 code_prior_res=0.882 code_prior_cond=0.922 uniform_resmean=0.122 uniform_resmean_cond=0.559 codes_used=7.8/8 kl=2.063 kl_mode=2.030 kl_res=0.033 active_res=1.00/4 sigma_res=0.998 res_gain=0.352
    quad-cycle-best ci95: recon_seen=0.945 [0.909,0.980] recon_held=0.889 [0.836,0.941] sample_held=0.879 [0.828,0.931] swap_held=0.877 [0.826,0.929] prior_valid=0.910 [0.863,0.956] code_prior_cond=0.922 [0.885,0.959] uniform_resmean_cond=0.559 [0.489,0.630]
    delta_vs_affine_raw_p0 [fresh] affine-raw-p0-bits-dn: recon_seen=+0.031 [-0.022,+0.083] recon_held=+0.197 [+0.080,+0.314] sample_held=+0.252 [+0.110,+0.395] swap_held=+0.325 [+0.177,+0.473] prior_valid=+0.224 [+0.065,+0.383] code_prior_cond=+0.275 [+0.114,+0.437]
    delta_vs_affine_raw_p0 [fresh] affine-raw-best: recon_seen=+0.037 [-0.020,+0.095] recon_held=+0.232 [+0.130,+0.335] sample_held=+0.301 [+0.174,+0.428] swap_held=+0.367 [+0.234,+0.500] prior_valid=+0.328 [+0.187,+0.469] code_prior_cond=+0.318 [+0.166,+0.470]
    delta_vs_affine_raw_p0 [fresh] affine-cycle-best: recon_seen=+0.029 [-0.026,+0.084] recon_held=+0.127 [-0.003,+0.257] sample_held=+0.207 [+0.062,+0.351] swap_held=+0.250 [+0.105,+0.394] prior_valid=+0.203 [+0.059,+0.346] code_prior_cond=+0.207 [+0.067,+0.348]
    delta_vs_affine_raw_p0 [fresh] affine-quad-best: recon_seen=+0.075 [+0.019,+0.131] recon_held=-0.375 [-0.532,-0.218] sample_held=-0.329 [-0.498,-0.160] swap_held=-0.234 [-0.425,-0.043] prior_valid=-0.411 [-0.580,-0.242] code_prior_cond=-0.427 [-0.601,-0.253]
    delta_vs_affine_raw_p0 [fresh] quad-raw-best: recon_seen=-0.651 [-0.709,-0.594] recon_held=-0.650 [-0.754,-0.547] sample_held=-0.568 [-0.699,-0.437] swap_held=-0.512 [-0.648,-0.377] prior_valid=-0.612 [-0.759,-0.465] code_prior_cond=-0.611 [-0.758,-0.464]
    delta_vs_affine_raw_p0 [fresh] quad-cycle-p0: recon_seen=-0.063 [-0.104,-0.023] recon_held=-0.562 [-0.673,-0.452] sample_held=-0.479 [-0.609,-0.350] swap_held=-0.415 [-0.543,-0.288] prior_valid=-0.458 [-0.594,-0.323] code_prior_cond=-0.462 [-0.600,-0.323]
    delta_vs_affine_raw_p0 [fresh] quad-cycle-p0-bits-dn: recon_seen=+0.059 [-0.005,+0.124] recon_held=+0.207 [+0.068,+0.346] sample_held=+0.285 [+0.129,+0.440] swap_held=+0.348 [+0.182,+0.514] prior_valid=+0.283 [+0.115,+0.450] code_prior_cond=+0.284 [+0.118,+0.450]
    delta_vs_affine_raw_p0 [fresh] quad-cycle-cp-bits: recon_seen=+0.073 [+0.023,+0.123] recon_held=+0.203 [+0.105,+0.301] sample_held=+0.222 [+0.097,+0.347] swap_held=+0.191 [+0.032,+0.349] prior_valid=+0.223 [+0.074,+0.373] code_prior_cond=+0.214 [+0.073,+0.355]
    delta_vs_affine_raw_p0 [fresh] quad-cycle-best: recon_seen=+0.079 [+0.043,+0.114] recon_held=+0.229 [+0.109,+0.348] sample_held=+0.301 [+0.167,+0.435] swap_held=+0.358 [+0.214,+0.502] prior_valid=+0.288 [+0.128,+0.449] code_prior_cond=+0.297 [+0.144,+0.451]
```

- **dev 精确复现 E4.9，实现与评估流未变。** `affine-raw-p0` 的 recon/sample/swap/prior 为 `0.758/0.700/0.673/0.734`、`affine-raw-p0-bits-dn` 为 `0.854/0.843/0.844/0.888`、`affine-raw-best` 为 `0.930/0.923/0.888/0.967`（prior CI `[0.941,0.993]`、`code_prior_cond=0.959 [0.921,0.997]`、`kl_res=0.043`、active `1.38/4`、`res_gain=0.395`），与 E4.9 对应配置逐项一致；相对 `affine-raw-p0` 的配对差 recon `+0.172 [+0.031,+0.313]`、sample `+0.223 [+0.068,+0.377]`、swap `+0.215 [+0.066,+0.363]`、prior `+0.233 [+0.085,+0.380]`。
- **fresh 新种子复测：E4.9 最优修复没有掉到原 16 模型种子的偶然。** `affine-raw-best` 在 fresh 家族为 recon/sample/swap/prior `0.893/0.879/0.886/0.949`（prior CI `[0.921,0.977]`、`code_prior_cond=0.943 [0.908,0.978]`、`prior_modes=7.33/8`、`kl_res=0.035`、active `1.12/4`、`res_gain=0.293`），相对 fresh `affine-raw-p0`（`0.660/0.578/0.519/0.621`）四项配对差为 `+0.232 [+0.130,+0.335]`、`+0.301 [+0.174,+0.428]`、`+0.367 [+0.234,+0.500]`、`+0.328 [+0.187,+0.469]`，CI 均不跨 0；`affine-raw-p0-bits-dn` 也在 fresh 到 `0.857/0.831/0.844/0.845`。这里换的是模型初始化/训练种子，数据划分、4 fold 与超参仍固定，不是嵌套交叉验证。
- **二次非线性任务：raw 特征失败，可辨识 Cycle 特征下修复仍成立。** `quad-raw-best` 的 held recon/sample/swap/prior 仅 `0.008/0.005/0.007/0.010`（recon_seen `0.216`、`prior_modes=0.11/8`），说明 per-mode 仿射 head 只能表达 raw 仿射模式、无法外推二次目标；换可辨识 Cycle 特征后，无修复基线 `quad-cycle-p0` 也只有 `0.102/0.097/0.108/0.156`（recon_seen `0.792`、prior modes `1.58/8`），而 `quad-cycle-best` 达到 dev `0.900/0.896/0.852/0.941`（prior CI `[0.894,0.988]`、`code_prior_cond=0.933 [0.891,0.975]`、`prior_modes=7.47/8`、`res_gain=0.378`）与 fresh `0.889/0.879/0.877/0.910`（prior CI `[0.863,0.956]`、`code_prior_cond=0.922 [0.885,0.959]`、`res_gain=0.352`），相对同家族 `quad-cycle-p0` 的 recon 配对差 dev `+0.143 [+0.000,+0.285]`、fresh `+0.229 [+0.109,+0.348]`。`quad-cycle-cp-bits` 去掉 denoise 后 swap 仅 `0.685/0.710`，叠回 denoise 后为 `0.852/0.877`，与 E4.9 的“条件先验均值 + 先验样本去噪缺一不可”一致；零先验 + bits/denoise 的 `quad-cycle-p0-bits-dn` 也有 `0.852/0.848/0.877`（dev）与 `0.867/0.863/0.867/0.904`（fresh），但 `res_gain=0.074/0.073`、active `0.19/0.25`，走的是残差退化到先验的路线。
- **全 6 个二次项不可辨识，不是“特征越多越好”。** 每个 fold 的 12 个训练条件（4 个 held 为互补对）上 `[1,c0..c3,6 个两两乘积]` 秩只有 10 < 11，存在训练集上看不出的零空间方向；因此 `affine-quad-best` 即使在仿射目标上 recon_seen 达 `0.934/0.941`，held recon/sample/swap/prior 也只有 dev `0.312/0.269/0.298/0.210`、fresh `0.285/0.249/0.285/0.210`，相对 `affine-raw-p0` 的 held recon 配对差 dev `-0.445 [-0.603,-0.288]`、fresh `-0.375 [-0.532,-0.218]`。`affine-cycle-best` 在 dev 为 `0.918/0.909/0.896/0.928`，但 fresh 掉到 `0.787/0.785/0.769/0.824`，不如 `affine-raw-best` 的 fresh `0.893/0.879/0.886/0.949`；多出的非线性特征只在目标真正需要且设计矩阵可辨识时有用。
- **结论与边界。** E4.10 在同一 toy 上把 E4.9 的最优修复外推到可辨识的二次非线性特征与全新模型种子：dev 精确复现，fresh 上 `affine-raw-best` 仍 `0.893/0.879/0.886/0.949`，二次目标上 `quad-cycle-best` 达 `0.900/0.896/0.852/0.941`（fresh `0.889/0.879/0.877/0.910`），且 raw 特征与秩亏全二次特征分别给出失败对照。边界：仍是 16×8×7 toy、固定 4 fold 与 4 seed 家族、固定 800 轮/超参、同一批 16 模型级 t-CI（df=15、t=2.131）；二次目标是我们构造的三角 XOR 双射，不是自然数据或一般非线性模式；fresh 种子只换初始化/训练随机流，不是嵌套 CV；`uniform_resmean_cond` 在 best 配置仍约 `0.58`，后验残差均值与先验均值仍不是同一对象；不能外推真实 VAE/diffusion/LLM。

### 4.11 嵌套选择 / 超参泄漏检验：4 外层 fold × 12 留一条件 inner fold × 8 候选（E4.11）

**夹具与改动。** 沿用 §4.5–§4.10 的 16 条件 × 8 模式 × 7 位 toy、4 外层 fold、`EPOCHS=800`、`lr=0.004`、KL 暖身 150、`MODE_TAU=1.0`、4 维残差、分离式 per-mode 解码头与 `bits_aux`/`denoise`/`CondMode` 先验结构。E4.10 明确留下“`bits_aux`/`denoise` 等强度是预实验后固定超参，尚未做嵌套交叉验证”的缺口；E4.11 直接验证固定的 `prior`/`bits_aux`/`denoise` 组合是否只是调参带来的读数。两个任务只保留 E4.10 已验证可辨识且非负对照的组合：`Task::Affine` 固定 `Features::Raw`（4 维），`Task::Quadratic` 固定 `Features::Cycle`（raw + 4 个邻接二次项，8 维）；不再重跑 raw 二次特征或全 6 二次项特征。每个任务 8 个候选配置：`prior ∈ {Zero, CondMode}` × `bits_aux ∈ {0, 1.5}` × `denoise ∈ {0, 1}`（命名如 `affine-raw-p0-b0-d0`、`affine-raw-cp-b1-d1`、`quad-cycle-...`，`p0`/`cp` 表示 Zero/CondMode，`b0`/`b1` 表示 `bits_aux` 0/1.5，`d0`/`d1` 表示 `denoise` 0/1）。`e411/tests.rs` 断言候选是完整 2×2×2 网格、`fixed_best`/`fixed_p0` 配置存在、内层留一条件无泄漏、outer/inner 种子族互异、Cycle 特征在每个外层 12 条件与每个内层 11 条件上秩 9（raw 秩 5），以及选择分数为四项等权均值。

**嵌套协议。** 外层：同 E4.10 的 4 个 fold，`FOLDS[outer]` 的 4 个条件作为外层 held，其余 12 个条件作外层训练。内层：在每个外层训练集 12 个条件内做 12 个**留一条件（leave-one-condition-out, LOCO）** fold，每次用 11 个条件训练、1 个条件评估；不用“留出 3 个外层 fold 条件”式内层划分，是因为 Cycle 特征 `[1,c0..c3,c0c1,c1c2,c2c3,c3c0]` 在 8 个或 10 个训练条件上会出现秩 8 < 9 不可辨识，而外层 12 条件秩 9、留一条件后的 11 条件仍秩 9。内层每个候选训练 2 个种子，外层每个候选训练 4 个种子；每任务 768 个内层模型（4 outer × 12 inner × 8 候选 × 2 seed）+ 128 个外层模型（4 outer × 8 候选 × 4 seed）= 896 个模型，两任务共 1792 个模型。外层全部 8 个候选都训练，因此每个外层 fold 的 4 个种子可以在同一批 held 读数上对齐比较策略。模型种子：外层 `0xE4AB_0000 ^ (outer<<16) ^ (seed*6151+29)`；内层 `0xE4AB_0000 ^ (1<<40) ^ (outer<<24) ^ (inner<<16) ^ (seed*6151+29)`；训练打乱种子 `model_seed ^ 0xE4AB_0F01`；评估随机流前缀 `0xE4AB_E7A1`/`0xE4AB_D1A6`（按 outer/inner tag 与模型种子分离），不与 E4.10 的 `0xE4A9_*`/`0xE4AA_*` 混用。

**预声明选择分数与策略。** 内层和外层使用同一个预声明选择分数 `score = (recon_held + sample_held + swap_held + prior_valid) / 4`（四项等权；不按结果调权重）。每个外层 fold 的候选内层分数对其 12 个 LOCO fold × 2 个 seed 共 24 个内层 held 读数取平均；内层分数最高者入选 `nested`，平手取候选列表更靠前（Zero 先于 CondMode、`bits_aux=0` 先于 1.5、`denoise=0` 先于 1，即更简单者优先）。同时报告：`fixed_best` = 固定 `CondMode + bits_aux=1.5 + denoise=1.0`（E4.9/E4.10 的 `best` 配置）；`fixed_p0` = 固定 `Zero + bits_aux=0 + denoise=0`（无修复基线）；`oracle_per_fold` = 每个外层 fold 事后按外层 held 分数选最优候选（测试集 oracle 上界，需要看外层 held，**不是可部署策略**）。每个策略汇总 4 外层 fold × 4 seed = 16 个模型读数，报告均值与 95% 模型 t-CI（df=15、t=2.131）；差值按外层 fold × seed 对齐配对后给 95% t-CI。

```text
E4.11 nested selection / hyperparameter-leakage check: 8 candidates (prior x bits_aux x denoise), 4 outer folds x 12 leave-one-condition inner folds x 2 inner seeds; outer 4 seeds = 16 models/policy; 95% model t-CI
task=Affine features=Raw: fixed_best=affine-raw-cp-b1-d1 fixed_p0=affine-raw-p0-b0-d0
  candidate affine-raw-p0-b0-d0: prior=Zero bits_aux=0.0 denoise=0.0 inner_mean=0.637 inner_by_outer=[0.712,0.668,0.509,0.660] outer_mean=0.709
  candidate affine-raw-p0-b0-d1: prior=Zero bits_aux=0.0 denoise=1.0 inner_mean=0.460 inner_by_outer=[0.461,0.457,0.375,0.547] outer_mean=0.570
  candidate affine-raw-p0-b1-d0: prior=Zero bits_aux=1.5 denoise=0.0 inner_mean=0.872 inner_by_outer=[0.880,0.857,0.875,0.876] outer_mean=0.852
  candidate affine-raw-p0-b1-d1: prior=Zero bits_aux=1.5 denoise=1.0 inner_mean=0.874 inner_by_outer=[0.898,0.877,0.862,0.861] outer_mean=0.827
  candidate affine-raw-cp-b0-d0: prior=CondMode bits_aux=0.0 denoise=0.0 inner_mean=0.574 inner_by_outer=[0.546,0.640,0.508,0.604] outer_mean=0.543
  candidate affine-raw-cp-b0-d1: prior=CondMode bits_aux=0.0 denoise=1.0 inner_mean=0.524 inner_by_outer=[0.565,0.542,0.500,0.490] outer_mean=0.600
  candidate affine-raw-cp-b1-d0: prior=CondMode bits_aux=1.5 denoise=0.0 inner_mean=0.866 inner_by_outer=[0.862,0.866,0.855,0.883] outer_mean=0.840
  candidate affine-raw-cp-b1-d1: prior=CondMode bits_aux=1.5 denoise=1.0 inner_mean=0.887 inner_by_outer=[0.887,0.875,0.895,0.888] outer_mean=0.910
  outer=0 held=[0, 15, 1, 14]: nested=affine-raw-p0-b1-d1 inner=0.898 outer=0.891 | oracle=affine-raw-cp-b1-d1 outer=0.969 | fixed_best outer=0.969 | fixed_p0 outer=0.915
  outer=1 held=[2, 13, 3, 12]: nested=affine-raw-p0-b1-d1 inner=0.877 outer=0.794 | oracle=affine-raw-cp-b1-d1 outer=0.904 | fixed_best outer=0.904 | fixed_p0 outer=0.621
  outer=2 held=[4, 11, 5, 10]: nested=affine-raw-cp-b1-d1 inner=0.895 outer=0.846 | oracle=affine-raw-p0-b1-d0 outer=0.898 | fixed_best outer=0.846 | fixed_p0 outer=0.665
  outer=3 held=[6, 9, 7, 8]: nested=affine-raw-cp-b1-d1 inner=0.888 outer=0.920 | oracle=affine-raw-cp-b1-d1 outer=0.920 | fixed_best outer=0.920 | fixed_p0 outer=0.637
  policy nested: recon_seen=0.898 recon_held=0.869 [0.824,0.914] sample_held=0.854 [0.795,0.912] swap_held=0.846 [0.787,0.905] prior_valid=0.883 [0.819,0.947] code_prior_cond=0.910 [0.861,0.960] prior_modes=7.30/8 kl_res=0.021 active_res=0.38/4 res_gain=0.187
  policy fixed_best: recon_seen=0.930 recon_held=0.908 [0.868,0.949] sample_held=0.896 [0.851,0.942] swap_held=0.896 [0.851,0.940] prior_valid=0.939 [0.904,0.974] code_prior_cond=0.944 [0.908,0.979] prior_modes=7.41/8 kl_res=0.024 active_res=0.44/4 res_gain=0.314
  policy fixed_p0: recon_seen=0.877 recon_held=0.719 [0.612,0.825] sample_held=0.690 [0.575,0.806] swap_held=0.660 [0.537,0.782] prior_valid=0.768 [0.646,0.890] code_prior_cond=0.756 [0.643,0.869] prior_modes=6.56/8 kl_res=0.090 active_res=1.12/4 res_gain=0.189
  policy oracle_per_fold: recon_seen=0.951 recon_held=0.924 [0.879,0.969] sample_held=0.913 [0.864,0.962] swap_held=0.913 [0.865,0.960] prior_valid=0.942 [0.901,0.982] code_prior_cond=0.943 [0.903,0.983] prior_modes=7.41/8 kl_res=0.026 active_res=0.62/4 res_gain=0.294
  delta nested-fixed_best: recon_held=-0.039 [-0.072,-0.007] sample_held=-0.043 [-0.085,-0.001] swap_held=-0.050 [-0.095,-0.005] prior_valid=-0.056 [-0.119,+0.007] code_prior_cond=-0.033 [-0.074,+0.008]
  delta nested-fixed_p0: recon_held=+0.150 [+0.046,+0.254] sample_held=+0.163 [+0.047,+0.279] swap_held=+0.186 [+0.065,+0.307] prior_valid=+0.115 [-0.011,+0.241] code_prior_cond=+0.154 [+0.049,+0.260]
  delta oracle-nested: recon_held=+0.055 [+0.013,+0.097] sample_held=+0.060 [+0.008,+0.111] swap_held=+0.067 [+0.014,+0.120] prior_valid=+0.059 [-0.007,+0.124] code_prior_cond=+0.032 [-0.024,+0.088]
  nested_selection_counts: affine-raw-p0-b1-d1x2 affine-raw-cp-b1-d1x2
task=Quadratic features=Cycle: fixed_best=quad-cycle-cp-b1-d1 fixed_p0=quad-cycle-p0-b0-d0
  candidate quad-cycle-p0-b0-d0: prior=Zero bits_aux=0.0 denoise=0.0 inner_mean=0.135 inner_by_outer=[0.120,0.141,0.163,0.114] outer_mean=0.097
  candidate quad-cycle-p0-b0-d1: prior=Zero bits_aux=0.0 denoise=1.0 inner_mean=0.130 inner_by_outer=[0.129,0.159,0.097,0.134] outer_mean=0.088
  candidate quad-cycle-p0-b1-d0: prior=Zero bits_aux=1.5 denoise=0.0 inner_mean=0.820 inner_by_outer=[0.856,0.839,0.784,0.800] outer_mean=0.860
  candidate quad-cycle-p0-b1-d1: prior=Zero bits_aux=1.5 denoise=1.0 inner_mean=0.807 inner_by_outer=[0.782,0.826,0.781,0.840] outer_mean=0.836
  candidate quad-cycle-cp-b0-d0: prior=CondMode bits_aux=0.0 denoise=0.0 inner_mean=0.135 inner_by_outer=[0.159,0.136,0.096,0.147] outer_mean=0.075
  candidate quad-cycle-cp-b0-d1: prior=CondMode bits_aux=0.0 denoise=1.0 inner_mean=0.132 inner_by_outer=[0.114,0.174,0.103,0.137] outer_mean=0.145
  candidate quad-cycle-cp-b1-d0: prior=CondMode bits_aux=1.5 denoise=0.0 inner_mean=0.751 inner_by_outer=[0.757,0.784,0.708,0.754] outer_mean=0.822
  candidate quad-cycle-cp-b1-d1: prior=CondMode bits_aux=1.5 denoise=1.0 inner_mean=0.841 inner_by_outer=[0.793,0.866,0.837,0.868] outer_mean=0.905
  outer=0 held=[0, 15, 1, 14]: nested=quad-cycle-p0-b1-d0 inner=0.856 outer=0.835 | oracle=quad-cycle-cp-b1-d1 outer=0.944 | fixed_best outer=0.944 | fixed_p0 outer=0.133
  outer=1 held=[2, 13, 3, 12]: nested=quad-cycle-cp-b1-d1 inner=0.866 outer=0.858 | oracle=quad-cycle-cp-b1-d1 outer=0.858 | fixed_best outer=0.858 | fixed_p0 outer=0.087
  outer=2 held=[4, 11, 5, 10]: nested=quad-cycle-cp-b1-d1 inner=0.837 outer=0.908 | oracle=quad-cycle-p0-b1-d0 outer=0.912 | fixed_best outer=0.908 | fixed_p0 outer=0.119
  outer=3 held=[6, 9, 7, 8]: nested=quad-cycle-cp-b1-d1 inner=0.868 outer=0.912 | oracle=quad-cycle-cp-b1-d1 outer=0.912 | fixed_best outer=0.912 | fixed_p0 outer=0.049
  policy nested: recon_seen=0.910 recon_held=0.871 [0.799,0.944] sample_held=0.869 [0.800,0.938] swap_held=0.867 [0.797,0.937] prior_valid=0.905 [0.847,0.964] code_prior_cond=0.911 [0.862,0.959] prior_modes=7.31/8 kl_res=0.032 active_res=0.94/4 res_gain=0.264
  policy fixed_best: recon_seen=0.926 recon_held=0.898 [0.846,0.951] sample_held=0.893 [0.842,0.943] swap_held=0.897 [0.850,0.944] prior_valid=0.933 [0.896,0.970] code_prior_cond=0.930 [0.894,0.967] prior_modes=7.42/8 kl_res=0.035 active_res=0.94/4 res_gain=0.333
  policy fixed_p0: recon_seen=0.767 recon_held=0.084 [0.050,0.118] sample_held=0.082 [0.049,0.114] swap_held=0.075 [0.039,0.112] prior_valid=0.146 [0.105,0.188] code_prior_cond=0.138 [0.092,0.185] prior_modes=1.39/8 kl_res=0.017 active_res=0.31/4 res_gain=0.090
  policy oracle_per_fold: recon_seen=0.931 recon_held=0.902 [0.852,0.953] sample_held=0.891 [0.839,0.942] swap_held=0.897 [0.850,0.945] prior_valid=0.935 [0.898,0.972] code_prior_cond=0.930 [0.893,0.967] prior_modes=7.47/8 kl_res=0.032 active_res=0.75/4 res_gain=0.285
  delta nested-fixed_best: recon_held=-0.027 [-0.101,+0.047] sample_held=-0.024 [-0.096,+0.049] swap_held=-0.029 [-0.104,+0.046] prior_valid=-0.028 [-0.086,+0.031] code_prior_cond=-0.020 [-0.067,+0.027]
  delta nested-fixed_p0: recon_held=+0.787 [+0.699,+0.875] sample_held=+0.787 [+0.704,+0.870] swap_held=+0.792 [+0.695,+0.889] prior_valid=+0.759 [+0.671,+0.847] code_prior_cond=+0.772 [+0.698,+0.847]
  delta oracle-nested: recon_held=+0.031 [-0.050,+0.113] sample_held=+0.022 [-0.060,+0.104] swap_held=+0.030 [-0.053,+0.113] prior_valid=+0.030 [-0.032,+0.091] code_prior_cond=+0.019 [-0.034,+0.072]
  nested_selection_counts: quad-cycle-p0-b1-d0x1 quad-cycle-cp-b1-d1x3
```

- **嵌套选择不是纯调参假象：`bits_aux=1.5` 在所有外层 fold 都被选中，且相对无修复 p0 仍有大幅配对提升。** 8 次外层选择（Affine 4 + Quadratic 4）全部选中 `bits_aux=1.5` 的候选；Affine 的 `nested` recon/sample/swap/prior 为 `0.869/0.854/0.846/0.883`（code_prior_cond `0.910`、prior_modes `7.30/8`、kl_res `0.021`、active `0.38/4`、res_gain `0.187`），相对 `fixed_p0`（`0.719/0.690/0.660/0.768`）四项配对差为 `+0.150 [+0.046,+0.254]`、`+0.163 [+0.047,+0.279]`、`+0.186 [+0.065,+0.307]`、`+0.115 [-0.011,+0.241]`；Quadratic 的 `nested` 为 `0.871/0.869/0.867/0.905`（code_prior_cond `0.911`、prior_modes `7.31/8`、kl_res `0.032`、active `0.94/4`、res_gain `0.264`），相对 `fixed_p0`（`0.084/0.082/0.075/0.146`）为 `+0.787 [+0.699,+0.875]`、`+0.787 [+0.704,+0.870]`、`+0.792 [+0.695,+0.889]`、`+0.759 [+0.671,+0.847]`。也就是说，E4.9/E4.10 的修复收益在“留出外层 held、只用内层 12 个 LOCO fold 选配置”的协议下没有消失；`bits_aux=1.5` 是唯一跨任务、跨外层 fold 稳定被选中的组件。
- **固定最优配置的读数存在乐观偏差：Affine 上 nested 比 `fixed_best` 低 3.9–5.0 点，CI 不跨 0；Quadratic 同方向但 CI 跨 0。** Affine 的 `fixed_best` 在新种子族上为 recon/sample/swap/prior `0.908/0.896/0.896/0.939`（prior CI `[0.904,0.974]`、code_prior_cond `0.944 [0.908,0.979]`），与 E4.10 dev/fresh 同量级但不逐项对齐（评估流与模型种子前缀不同）；`nested - fixed_best` 配对差为 recon `-0.039 [-0.072,-0.007]`、sample `-0.043 [-0.085,-0.001]`、swap `-0.050 [-0.095,-0.005]`、prior `-0.056 [-0.119,+0.007]`、code_prior_cond `-0.033 [-0.074,+0.008]`。Quadratic 的 `fixed_best` 为 `0.898/0.893/0.897/0.933`（prior CI `[0.896,0.970]`、code_prior_cond `0.930 [0.894,0.967]`），`nested - fixed_best` 为 `-0.027 [-0.101,+0.047]`、`-0.024 [-0.096,+0.049]`、`-0.029 [-0.104,+0.046]`、`-0.028 [-0.086,+0.031]`、`-0.020 [-0.067,+0.027]`。因此 E4.9/E4.10 的 `best` 应标为固定配置参考读数，不能当无偏泛化估计；E4.11 的 nested 读数（Affine `0.869/0.854/0.846/0.883`、Quadratic `0.871/0.869/0.867/0.905`）更接近“超参也由训练数据选出”的诚实估计，且仍显著高于无修复基线。
- **被选的 `prior`/`denoise` 组合随外层 fold 抖动，只有 `bits_aux` 稳定；oracle 上界显示 Affine 还有选择噪声，Quadratic 已接近 oracle。** 8 次外层选择只有两个候选被选中：Affine 外层 0/1 选 `affine-raw-p0-b1-d1`（inner score `0.898/0.877`，外层 `0.891/0.794`），外层 2/3 选 `affine-raw-cp-b1-d1`（inner `0.895/0.888`，外层 `0.846/0.920`）；Quadratic 外层 0 选 `quad-cycle-p0-b1-d0`（inner `0.856`，外层 `0.835`），外层 1/2/3 选 `quad-cycle-cp-b1-d1`（inner `0.866/0.837/0.868`，外层 `0.858/0.908/0.912`）。按候选平均 inner score，最高均为 `cp-b1-d1`（Affine `0.887`、Quadratic `0.841`），但逐 fold 最大者会在 `p0-b1-d1`/`p0-b1-d0` 与 `cp-b1-d1` 之间切换，说明单条件 held 的内层分数噪声足以翻转 `prior`/`denoise` 选择。`oracle_per_fold` 为 Affine `0.924/0.913/0.913/0.942`、Quadratic `0.902/0.891/0.897/0.935`；`oracle - nested` 配对差 Affine 为 recon `+0.055 [+0.013,+0.097]`、sample `+0.060 [+0.008,+0.111]`、swap `+0.067 [+0.014,+0.120]`、prior `+0.059 [-0.007,+0.124]`、code_prior_cond `+0.032 [-0.024,+0.088]`，Quadratic 为 `+0.031 [-0.050,+0.113]`、`+0.022 [-0.060,+0.104]`、`+0.030 [-0.053,+0.113]`、`+0.030 [-0.032,+0.091]`、`+0.019 [-0.034,+0.072]`。即 Affine 上内层选择相对测试集 oracle 仍损失约 5.5–6.7 点（三个核心指标 CI 不跨 0），Quadratic 的 nested 与 oracle 差距在 CI 内不可分辨；oracle 用了外层 held，只作上界参考。
- **结论与边界。** E4.11 用嵌套选择回答 E4.9/E4.10 的固定超参风险：修复收益不是纯调参假象（nested 远高于 `fixed_p0`，且 8/8 外层选择都用 `bits_aux=1.5`），但固定最优配置的 E4.10 dev 读数确实偏乐观（Affine nested 比 `fixed_best` 低 3.9–5.0 点且 CI 不跨 0；Quadratic 同方向但 CI 跨 0），且 `prior`/`denoise` 的逐 fold 选择不稳定，选择分数有噪声。边界：仍是同一 16×8×7 toy、同一 4 外层 fold 与 4 个外层种子、固定 800 轮/`lr=0.004`/KL 暖身 150/4 维残差与固定 8 候选网格；内层为 12 个留一条件 fold × 2 种子，单条件 held 的内层分数噪声较大；只重选 `prior`/`bits_aux`/`denoise`，不重选训练轮数、特征或目标；`oracle_per_fold` 使用外层 held，不是可部署策略；16 模型级 t-CI 不是总体置信区间；不能外推真实 VAE/diffusion/LLM，也没有非线性条件先验/归一化流或自然数据（非线性 MLP 高斯先验已由 E4.12 补测、特征可线性化边界已由 E4.13 补测，见 §4.12–§4.13；归一化流与自然数据仍未覆盖）。

### 4.12 非线性条件残差先验：16 隐层 MLP 均值/log 方差 vs 线性 CondMode（E4.12）

**夹具与改动。** 沿用 §4.5–§4.11 的 16 条件 × 8 模式 × 7 位 toy、同一 4 fold × 4 seed、`EPOCHS=800`、`lr=0.004`、KL 暖身 150、`MODE_TAU=1.0`、4 维残差与分离式 per-mode 解码头；任务仍为 `Affine+Raw` 与 `Quadratic+Cycle`，`bits_aux=1.5` 固定，只检验条件残差先验的形状与 denoise 的交互。每个任务 5 个配置：`p0-b1-d1`（零先验）、`cp-b1-d0`/`cp-b1-d1`（线性 `CondMode` 先验，denoise 关/开）、`cn-b1-d0`/`cn-b1-d1`（非线性 `CondMlp` 先验，denoise 关/开）。`CondMlp` 用共享 tanh 隐层（16 单元）读入当前特征向量 `f(c)`，输出层为每个 mode 同时给出 4 维残差均值 `m_k(c)` 与 4 维对角 log 方差 `log v_k(c)`（限幅 `[-4,2]`），先验为 `p(r|c,k)=N(m_k(c), diag(v_k(c)))`；训练时 KL 按后验 mode 权重 `p_k` 对各先验分量的对角高斯 KL 加权平均，梯度反传到 MLP 两层与后验残差头；采样（去噪与评估）用 `m_k(c)+sqrt(v_k(c))·eps`。线性/零先验路径保留 E4.8–E4.11 的 unit-variance KL 累加顺序，模型种子与评估随机流沿用 E4.10 `dev` 家族（`0xE4A9_0000`、`0xE4A9_E7A1`/`0xE4A9_D1A6`），因此 `p0-b1-d1` 与 `cp-b1-d1` 应逐位复现 E4.10 dev 对应配置；`e412/tests.rs` 断言 5 配置网格/命名、MLP 先验输出形状与有限性、反传改变输出、unit-variance KL 退化公式，以及含学习方差的 KL 解析梯度与有限差分一致。每配置 4 fold × 4 seed = 16 模型，两任务共 160 模型；95% 模型级 t-CI（df=15、t=2.131），差值按同一 fold × seed 配对。

**读数。**

```text
E4.12 nonlinear conditional residual prior: 5 configs (p0-b1-d1, cp-b1-d0/1, cn-b1-d0/1), 4 folds x 4 seeds = 16 models/config; 95% model t-CI; dev seeds reuse E4.10
task=Affine features=Raw: 4 folds x 4 seeds = 16 models/config
  config affine-raw-p0-b1-d1: recon_seen=0.887 recon_held=0.854 [0.781,0.926] sample_held=0.843 [0.767,0.919] swap_held=0.844 [0.769,0.920] prior_valid=0.888 [0.826,0.949] code_prior_cond=0.892 [0.820,0.964] prior_modes=7.31/8 kl_res=0.023 active_res=0.88/4 sigma_res=0.999 prior_sigma=1.000 res_gain=0.102
  config affine-raw-cp-b1-d0: recon_seen=0.969 recon_held=0.936 [0.896,0.975] sample_held=0.885 [0.825,0.946] swap_held=0.581 [0.442,0.720] prior_valid=0.909 [0.858,0.961] code_prior_cond=0.900 [0.848,0.952] prior_modes=7.52/8 kl_res=0.126 active_res=2.06/4 sigma_res=0.973 prior_sigma=1.000 res_gain=0.622
  config affine-raw-cp-b1-d1: recon_seen=0.941 recon_held=0.930 [0.883,0.977] sample_held=0.923 [0.874,0.972] swap_held=0.888 [0.843,0.933] prior_valid=0.967 [0.941,0.993] code_prior_cond=0.959 [0.921,0.997] prior_modes=7.62/8 kl_res=0.043 active_res=1.38/4 sigma_res=1.001 prior_sigma=1.000 res_gain=0.395
  config affine-raw-cn-b1-d0: recon_seen=0.974 recon_held=0.924 [0.873,0.975] sample_held=0.879 [0.820,0.939] swap_held=0.646 [0.536,0.757] prior_valid=0.886 [0.831,0.942] code_prior_cond=0.867 [0.806,0.929] prior_modes=7.47/8 kl_res=0.145 active_res=2.19/4 sigma_res=2.379 prior_sigma=2.418 res_gain=0.321
  config affine-raw-cn-b1-d1: recon_seen=0.924 recon_held=0.902 [0.846,0.959] sample_held=0.896 [0.837,0.954] swap_held=0.890 [0.831,0.949] prior_valid=0.935 [0.894,0.976] code_prior_cond=0.937 [0.896,0.978] prior_modes=7.53/8 kl_res=0.024 active_res=0.69/4 sigma_res=2.718 prior_sigma=2.718 res_gain=0.161
  delta cn_d1-cp_d1: recon_held=-0.027 [-0.104,+0.049] sample_held=-0.027 [-0.108,+0.053] swap_held=+0.001 [-0.071,+0.074] prior_valid=-0.032 [-0.087,+0.023] code_prior_cond=-0.022 [-0.086,+0.042]
  delta cn_d0-cp_d0: recon_held=-0.012 [-0.071,+0.047] sample_held=-0.006 [-0.093,+0.081] swap_held=+0.066 [-0.074,+0.205] prior_valid=-0.023 [-0.098,+0.053] code_prior_cond=-0.033 [-0.109,+0.044]
  delta cn_d1-cn_d0: recon_held=-0.021 [-0.108,+0.065] sample_held=+0.016 [-0.072,+0.104] swap_held=+0.243 [+0.137,+0.349] prior_valid=+0.049 [-0.019,+0.116] code_prior_cond=+0.070 [-0.008,+0.147]
  delta cp_d1-cp_d0: recon_held=-0.006 [-0.081,+0.069] sample_held=+0.038 [-0.052,+0.128] swap_held=+0.307 [+0.165,+0.450] prior_valid=+0.058 [-0.004,+0.120] code_prior_cond=+0.059 [-0.010,+0.128]
  delta cn_d1-p0_d1: recon_held=+0.049 [-0.017,+0.115] sample_held=+0.052 [-0.015,+0.120] swap_held=+0.045 [-0.022,+0.113] prior_valid=+0.047 [-0.019,+0.113] code_prior_cond=+0.045 [-0.012,+0.101]
  delta cp_d1-p0_d1: recon_held=+0.076 [-0.026,+0.178] sample_held=+0.080 [-0.026,+0.186] swap_held=+0.044 [-0.060,+0.147] prior_valid=+0.079 [+0.004,+0.155] code_prior_cond=+0.067 [-0.025,+0.159]
task=Quadratic features=Cycle: 4 folds x 4 seeds = 16 models/config
  config quad-cycle-p0-b1-d1: recon_seen=0.910 recon_held=0.852 [0.788,0.915] sample_held=0.838 [0.771,0.905] swap_held=0.848 [0.785,0.912] prior_valid=0.877 [0.816,0.938] code_prior_cond=0.887 [0.824,0.950] prior_modes=7.11/8 kl_res=0.015 active_res=0.19/4 sigma_res=0.998 prior_sigma=1.000 res_gain=0.074
  config quad-cycle-cp-b1-d0: recon_seen=0.933 recon_held=0.865 [0.813,0.918] sample_held=0.803 [0.739,0.867] swap_held=0.685 [0.614,0.757] prior_valid=0.829 [0.767,0.891] code_prior_cond=0.809 [0.745,0.873] prior_modes=7.16/8 kl_res=0.154 active_res=2.75/4 sigma_res=0.972 prior_sigma=1.000 res_gain=0.582
  config quad-cycle-cp-b1-d1: recon_seen=0.913 recon_held=0.900 [0.842,0.958] sample_held=0.896 [0.835,0.956] swap_held=0.852 [0.772,0.931] prior_valid=0.941 [0.894,0.988] code_prior_cond=0.933 [0.891,0.975] prior_modes=7.47/8 kl_res=0.037 active_res=1.12/4 sigma_res=0.995 prior_sigma=1.000 res_gain=0.378
  config quad-cycle-cn-b1-d0: recon_seen=0.904 recon_held=0.848 [0.793,0.902] sample_held=0.769 [0.710,0.827] swap_held=0.628 [0.549,0.707] prior_valid=0.813 [0.754,0.871] code_prior_cond=0.800 [0.753,0.847] prior_modes=7.02/8 kl_res=0.122 active_res=2.81/4 sigma_res=2.657 prior_sigma=2.675 res_gain=0.215
  config quad-cycle-cn-b1-d1: recon_seen=0.932 recon_held=0.900 [0.845,0.956] sample_held=0.894 [0.836,0.951] swap_held=0.901 [0.848,0.954] prior_valid=0.923 [0.877,0.968] code_prior_cond=0.925 [0.884,0.966] prior_modes=7.44/8 kl_res=0.020 active_res=0.56/4 sigma_res=2.718 prior_sigma=2.718 res_gain=0.138
  delta cn_d1-cp_d1: recon_held=+0.000 [-0.070,+0.070] sample_held=-0.002 [-0.073,+0.069] swap_held=+0.049 [-0.051,+0.150] prior_valid=-0.018 [-0.083,+0.047] code_prior_cond=-0.008 [-0.057,+0.041]
  delta cn_d0-cp_d0: recon_held=-0.018 [-0.075,+0.040] sample_held=-0.035 [-0.096,+0.027] swap_held=-0.057 [-0.163,+0.049] prior_valid=-0.016 [-0.080,+0.048] code_prior_cond=-0.009 [-0.067,+0.049]
  delta cn_d1-cn_d0: recon_held=+0.053 [-0.019,+0.124] sample_held=+0.125 [+0.046,+0.204] swap_held=+0.273 [+0.171,+0.375] prior_valid=+0.110 [+0.031,+0.189] code_prior_cond=+0.125 [+0.058,+0.192]
  delta cp_d1-cp_d0: recon_held=+0.035 [-0.047,+0.118] sample_held=+0.092 [-0.004,+0.188] swap_held=+0.166 [+0.056,+0.277] prior_valid=+0.112 [+0.045,+0.179] code_prior_cond=+0.124 [+0.037,+0.211]
  delta cn_d1-p0_d1: recon_held=+0.049 [-0.034,+0.131] sample_held=+0.056 [-0.032,+0.144] swap_held=+0.053 [-0.027,+0.133] prior_valid=+0.046 [-0.022,+0.114] code_prior_cond=+0.038 [-0.040,+0.116]
  delta cp_d1-p0_d1: recon_held=+0.049 [-0.040,+0.137] sample_held=+0.058 [-0.034,+0.149] swap_held=+0.003 [-0.084,+0.090] prior_valid=+0.064 [-0.010,+0.138] code_prior_cond=+0.046 [-0.022,+0.115]
```

- **基线复现。** `p0-b1-d1` 与 `cp-b1-d1` 均逐位复现 E4.10 dev 对应配置：Affine `p0-b1-d1` 为 `0.854/0.843/0.844/0.888`、`cp-b1-d1` 为 `0.930/0.923/0.888/0.967`（prior CI `[0.941,0.993]`、`code_prior_cond=0.959`、`prior_modes=7.62/8`、`kl_res=0.043`、active `1.38/4`、`res_gain=0.395`）；Quadratic `cp-b1-d1` 为 `0.900/0.896/0.852/0.941`（prior CI `[0.894,0.988]`、`code_prior_cond=0.933`、`prior_modes=7.47/8`、`kl_res=0.037`、active `1.12/4`、`res_gain=0.378`）。因此本节的 `cn`/`cp` 差异可在同一模型种子、训练随机流与评估流上配对比较。
- **非线性/异方差先验没有显著收益。** Affine 上 `cn-b1-d1` 的 recon/sample/swap/prior 为 `0.902/0.896/0.890/0.935`，`cn_d1-cp_d1` 差为 `-0.027 [-0.104,+0.049]`、`-0.027 [-0.108,+0.053]`、`+0.001 [-0.071,+0.074]`、`-0.032 [-0.087,+0.023]`，五项（含 `code_prior_cond` `-0.022 [-0.086,+0.042]`）CI 全跨 0，点估计略低。Quadratic 上 `cn-b1-d1` 为 `0.900/0.894/0.901/0.923`，`cn_d1-cp_d1` 差为 `0.000 [-0.070,+0.070]`、`-0.002 [-0.073,+0.069]`、`+0.049 [-0.051,+0.150]`、`-0.018 [-0.083,+0.047]`，同样全跨 0（swap 点估计高 4.9 点但 CI 跨 0，prior 低 1.8 点）。无 denoise 时 `cn_d0-cp_d0` 在 Affine 上 swap `+0.066 [-0.074,+0.205]`、prior `-0.023 [-0.098,+0.053]`，在 Quadratic 上 swap `-0.057 [-0.163,+0.049]`、prior `-0.016 [-0.080,+0.048]`，均无显著改善。
- **denoise 仍是主要增益来源。** 对 `cn` 先验，打开 denoise 的 `cn_d1-cn_d0` 在 Affine 上 swap `+0.243 [+0.137,+0.349]`、prior `+0.049 [-0.019,+0.116]`，在 Quadratic 上 sample `+0.125 [+0.046,+0.204]`、swap `+0.273 [+0.171,+0.375]`、prior `+0.110 [+0.031,+0.189]`；`cp_d1-cp_d0` 同方向且 swap 显著（Affine `+0.307 [+0.165,+0.450]`、Quadratic `+0.166 [+0.056,+0.277]`）。这说明 E4.9/E4.10 的 swap 修复主要来自先验样本解码器去噪，而不是先验均值函数类别；在本 toy 中线性 `CondMode` 已足以刻画残差条件均值，换成 16 隐层 MLP 不会自动替代去噪。
- **MLP 先验的方差饱和现象。** `cn-b1-d1` 在 Affine 与 Quadratic 上 `prior_sigma` 均为 `2.718`（即 log 方差上界 2）、后验 `sigma_res` 也升到 `2.718`（对照 `cp-b1-d1` 为 `1.001`/`0.995`）；同时 active_res 从 `1.38/4` 降到 `0.69/4`（Affine）、从 `1.12/4` 降到 `0.56/4`（Quadratic），`res_gain` 从 `0.395` 降到 `0.161`、从 `0.378` 降到 `0.138`，`kl_res` 降到 `0.024`/`0.020`。观测上 MLP 先验把方差推向上界、降低活跃残差维数与残差权重，却没带来 prior/swap 提升；prior_valid 仍保持 `0.935`/`0.923`、未完全坍塌，但这种“宽先验 + 低残差”不是额外条件结构收益。不能仅凭该 toy 推出所有非线性先验/flow 都无效，只说明这个 16 隐层对角高斯 MLP 在本夹具上没有超过线性先验。
- **结论与边界。** E4.12 检验 E4.11 明确留下的“未覆盖非线性条件先验”缺口：在相同 16×8×7 toy、相同 4 fold × 4 seed 与 `dev` 模型/评估随机流上，`CondMlp`（per-mode 均值 + 对角 log 方差）相对线性 `CondMode` 的所有配对差 CI 跨 0，且无 denoise 时也无收益；denoise 对 `cn` 仍是 swap 的主要驱动，`cn` 的方差饱和与 active_res 降低提示其优化退化到宽先验而非学到更细条件结构。边界：仍是同一 toy、固定 4 fold/800 轮/`lr=0.004`/KL 暖身 150/4 维残差与 5 个固定配置；只测了一种 16 隐层共享 tanh、按 mode 独立输出的对角高斯 MLP 先验，没有测归一化流/更深网络/混合先验，也没有做嵌套选择或 fresh 种子家族复测；16 模型级 t-CI 不是总体置信区间；不能外推真实 VAE/diffusion/LLM 或自然数据。该结论依赖“任务在给定特征下是否线性可分”：E4.13 在 Raw vs Triple 特征上补测后，Raw 上 CondMlp 显著优于线性 CondMode、Triple 上差异消失，见 §4.13。

### 4.13 特征可线性化对照：三次双射目标上 Raw vs Triple 特征（E4.13）

**夹具与改动。** 沿用 §4.5–§4.12 的 16 条件 × 8 模式 × 7 位 toy、同一 4 fold × 4 seed、`EPOCHS=800`、`lr=0.004`、KL 暖身 150、`MODE_TAU=1.0`、4 维残差、分离式 per-mode 解码头与 `bits_aux=1.5`；模型种子与评估随机流沿用 E4.10/E4.12 `dev` 家族。新增 `Task::Cubic`：对条件位 `c∈{0,1}^4`、mode 位 `k∈{0,...,7}`，令 `flip=+1`（`mode & 4 == 0`）或 `-1`（`mode & 4 != 0`），输出前 4 位为 `[flip*c0*c1*c2, flip*c1, flip*c2, flip*c3]`，后 3 位保留 `target(c, mode)` 的 mode 签名位；每个 mode 对 16 个条件都是双射（由输出线性位恢复 `c1..c3`，再由 `y0` 恢复 `c0=flip*y0*c1*c2`）。比较两种特征：`Features::Raw`（`[c0,c1,c2,c3]`，4 维）与 `Features::Triple`（追加固定立方项 `c0*c1*c2`，5 维）；`e413/tests.rs` 断言每个 mode 的 16 点双射与 mode 签名位保持、Raw/Triple 设计秩与每个 12 条件训练折上 Triple 列满秩（`[1,c,c0c1c2]` 秩 6），以及 Cubic+Triple 的 `CondMlp` 先验输出有限、采样确定。每特征集 5 配置：`p0-b1-d1`（零先验）、`cp-b1-d0`/`cp-b1-d1`（线性 `CondMode`，denoise 关/开）、`cn-b1-d0`/`cn-b1-d1`（`CondMlp`，denoise 关/开）；每配置 4 fold × 4 seed = 16 模型，两特征集共 160 模型；95% 模型级 t-CI（df=15、t=2.131），差值按同一 fold × seed 配对，并输出 `cn_d1-cp_d1`、`cn_d0-cp_d0`、`cn_d1-cn_d0`、`cp_d1-cp_d0`、`cn_d1-p0_d1`、`cp_d1-p0_d1` 与跨特征 `tri_cp_d1-raw_cp_d1`、`tri_cn_d1-raw_cn_d1`、`tri_cp_d0-raw_cp_d0`。

**读数。**

```text
E4.13 cubic conditional residual prior on raw vs triple features: 5 configs (p0-b1-d1, cp-b1-d0/1, cn-b1-d0/1) per feature set, 4 folds x 4 seeds = 16 models/config; 95% model t-CI; dev seeds reuse E4.10/E4.12
task=Cubic features=Raw: 4 folds x 4 seeds = 16 models/config
  config cubic-raw-p0-b1-d1: recon_seen=0.559 recon_held=0.016 [-0.007,0.038] sample_held=0.013 [-0.005,0.030] swap_held=0.008 [-0.003,0.020] prior_valid=0.044 [0.019,0.068] code_prior_cond=0.015 [-0.006,0.037] prior_modes=0.72/8 kl_res=0.012 active_res=0.06/4 sigma_res=1.000 prior_sigma=1.000 res_gain=0.072
  config cubic-raw-cp-b1-d0: recon_seen=0.640 recon_held=0.000 [0.000,0.000] sample_held=0.068 [0.029,0.108] swap_held=0.045 [0.002,0.089] prior_valid=0.042 [0.019,0.066] code_prior_cond=0.050 [0.023,0.078] prior_modes=2.00/8 kl_res=0.089 active_res=2.75/4 sigma_res=0.982 prior_sigma=1.000 res_gain=0.582
  config cubic-raw-cp-b1-d1: recon_seen=0.630 recon_held=0.055 [0.025,0.084] sample_held=0.043 [0.019,0.067] swap_held=0.033 [0.015,0.050] prior_valid=0.067 [0.035,0.099] code_prior_cond=0.054 [0.025,0.083] prior_modes=0.53/8 kl_res=0.034 active_res=0.81/4 sigma_res=0.998 prior_sigma=1.000 res_gain=0.356
  config cubic-raw-cn-b1-d0: recon_seen=0.945 recon_held=0.943 [0.912,0.974] sample_held=0.889 [0.843,0.935] swap_held=0.372 [0.311,0.432] prior_valid=0.940 [0.897,0.983] code_prior_cond=0.953 [0.910,0.996] prior_modes=7.92/8 kl_res=0.117 active_res=1.69/4 sigma_res=2.696 prior_sigma=2.698 res_gain=0.324
  config cubic-raw-cn-b1-d1: recon_seen=0.893 recon_held=0.896 [0.860,0.933] sample_held=0.880 [0.837,0.923] swap_held=0.434 [0.409,0.459] prior_valid=0.918 [0.868,0.969] code_prior_cond=0.945 [0.892,0.998] prior_modes=7.58/8 kl_res=0.034 active_res=0.56/4 sigma_res=2.718 prior_sigma=2.718 res_gain=0.241
  delta cn_d1-cp_d1: recon_held=+0.842 [+0.793,+0.890] sample_held=+0.837 [+0.786,+0.887] swap_held=+0.401 [+0.374,+0.428] prior_valid=+0.851 [+0.780,+0.923] code_prior_cond=+0.891 [+0.819,+0.962]
  delta cn_d0-cp_d0: recon_held=+0.943 [+0.912,+0.974] sample_held=+0.821 [+0.750,+0.892] swap_held=+0.326 [+0.252,+0.401] prior_valid=+0.898 [+0.841,+0.955] code_prior_cond=+0.903 [+0.842,+0.964]
  delta cn_d1-cn_d0: recon_held=-0.047 [-0.085,-0.009] sample_held=-0.009 [-0.067,+0.050] swap_held=+0.062 [-0.002,+0.126] prior_valid=-0.022 [-0.085,+0.041] code_prior_cond=-0.009 [-0.072,+0.055]
  delta cp_d1-cp_d0: recon_held=+0.055 [+0.025,+0.084] sample_held=-0.025 [-0.067,+0.017] swap_held=-0.013 [-0.051,+0.026] prior_valid=+0.025 [-0.008,+0.058] code_prior_cond=+0.004 [-0.031,+0.039]
  delta cn_d1-p0_d1: recon_held=+0.881 [+0.828,+0.934] sample_held=+0.868 [+0.813,+0.923] swap_held=+0.425 [+0.394,+0.457] prior_valid=+0.875 [+0.816,+0.934] code_prior_cond=+0.929 [+0.874,+0.985]
  delta cp_d1-p0_d1: recon_held=+0.039 [+0.001,+0.077] sample_held=+0.031 [+0.000,+0.061] swap_held=+0.024 [+0.003,+0.046] prior_valid=+0.023 [-0.011,+0.058] code_prior_cond=+0.039 [+0.001,+0.076]
task=Cubic features=Triple: 4 folds x 4 seeds = 16 models/config
  config cubic-tri-p0-b1-d1: recon_seen=0.788 recon_held=0.783 [0.707,0.859] sample_held=0.719 [0.640,0.798] swap_held=0.781 [0.709,0.853] prior_valid=0.794 [0.732,0.857] code_prior_cond=0.998 [0.995,1.002] prior_modes=7.77/8 kl_res=0.013 active_res=0.19/4 sigma_res=1.000 prior_sigma=1.000 res_gain=0.093
  config cubic-tri-cp-b1-d0: recon_seen=0.959 recon_held=0.943 [0.914,0.973] sample_held=0.721 [0.629,0.814] swap_held=0.273 [0.097,0.448] prior_valid=0.777 [0.668,0.886] code_prior_cond=0.781 [0.665,0.897] prior_modes=7.81/8 kl_res=0.058 active_res=1.94/4 sigma_res=0.989 prior_sigma=1.000 res_gain=0.741
  config cubic-tri-cp-b1-d1: recon_seen=0.935 recon_held=0.924 [0.885,0.963] sample_held=0.897 [0.855,0.940] swap_held=0.646 [0.504,0.789] prior_valid=0.965 [0.945,0.986] code_prior_cond=0.973 [0.954,0.993] prior_modes=7.83/8 kl_res=0.045 active_res=1.38/4 sigma_res=0.996 prior_sigma=1.000 res_gain=0.589
  config cubic-tri-cn-b1-d0: recon_seen=0.954 recon_held=0.934 [0.891,0.976] sample_held=0.731 [0.629,0.834] swap_held=0.328 [0.135,0.522] prior_valid=0.749 [0.646,0.851] code_prior_cond=0.796 [0.705,0.886] prior_modes=7.83/8 kl_res=0.042 active_res=1.44/4 sigma_res=2.718 prior_sigma=2.718 res_gain=0.271
  config cubic-tri-cn-b1-d1: recon_seen=0.938 recon_held=0.934 [0.896,0.971] sample_held=0.917 [0.873,0.962] swap_held=0.706 [0.580,0.832] prior_valid=0.952 [0.924,0.979] code_prior_cond=0.982 [0.969,0.995] prior_modes=7.81/8 kl_res=0.021 active_res=0.25/4 sigma_res=2.718 prior_sigma=2.718 res_gain=0.205
  delta cn_d1-cp_d1: recon_held=+0.010 [-0.047,+0.066] sample_held=+0.020 [-0.040,+0.080] swap_held=+0.059 [-0.100,+0.219] prior_valid=-0.014 [-0.040,+0.012] code_prior_cond=+0.009 [-0.010,+0.028]
  delta cn_d0-cp_d0: recon_held=-0.010 [-0.055,+0.035] sample_held=+0.010 [-0.120,+0.141] swap_held=+0.056 [-0.194,+0.305] prior_valid=-0.028 [-0.169,+0.113] code_prior_cond=+0.015 [-0.120,+0.150]
  delta cn_d1-cn_d0: recon_held=+0.000 [-0.065,+0.065] sample_held=+0.186 [+0.075,+0.297] swap_held=+0.377 [+0.158,+0.597] prior_valid=+0.203 [+0.093,+0.313] code_prior_cond=+0.187 [+0.093,+0.280]
  delta cp_d1-cp_d0: recon_held=-0.020 [-0.077,+0.038] sample_held=+0.176 [+0.079,+0.274] swap_held=+0.374 [+0.217,+0.530] prior_valid=+0.188 [+0.078,+0.298] code_prior_cond=+0.192 [+0.072,+0.313]
  delta cn_d1-p0_d1: recon_held=+0.150 [+0.053,+0.248] sample_held=+0.199 [+0.095,+0.303] swap_held=-0.075 [-0.221,+0.070] prior_valid=+0.157 [+0.084,+0.231] code_prior_cond=-0.016 [-0.030,-0.002]
  delta cp_d1-p0_d1: recon_held=+0.141 [+0.060,+0.221] sample_held=+0.179 [+0.100,+0.257] swap_held=-0.135 [-0.299,+0.029] prior_valid=+0.171 [+0.101,+0.241] code_prior_cond=-0.025 [-0.046,-0.004]
cross-feature deltas (triple - raw, same folds/seeds):
  delta tri_cp_d1-raw_cp_d1: recon_held=+0.869 [+0.827,+0.911] sample_held=+0.854 [+0.812,+0.896] swap_held=+0.614 [+0.472,+0.755] prior_valid=+0.898 [+0.861,+0.935] code_prior_cond=+0.919 [+0.883,+0.956]
  delta tri_cn_d1-raw_cn_d1: recon_held=+0.037 [-0.011,+0.085] sample_held=+0.037 [-0.020,+0.094] swap_held=+0.272 [+0.149,+0.395] prior_valid=+0.033 [-0.018,+0.085] code_prior_cond=+0.038 [-0.013,+0.089]
  delta tri_cp_d0-raw_cp_d0: recon_held=+0.943 [+0.914,+0.973] sample_held=+0.653 [+0.553,+0.752] swap_held=+0.227 [+0.062,+0.392] prior_valid=+0.735 [+0.626,+0.844] code_prior_cond=+0.731 [+0.612,+0.850]
```

- **Raw 特征：线性 CondMode 几乎没有泛化，CondMlp 补上非线性缺口。** `cp-b1-d0`/`cp-b1-d1` 的 recon 仅 `0.000/0.055`、sample `0.068/0.043`、swap `0.045/0.033`、prior `0.042/0.067`，`prior_modes=2.00/8` 与 `0.53/8`；`p0-b1-d1` recon `0.016`、prior `0.044`。`cn-b1-d1` 达 recon `0.896 [0.860,0.933]`、sample `0.880 [0.837,0.923]`、swap `0.434 [0.409,0.459]`、prior `0.918 [0.868,0.969]`、`code_prior_cond=0.945`；`cn-b1-d0` 更高：recon `0.943 [0.912,0.974]`、sample `0.889`、swap `0.372 [0.311,0.432]`、prior `0.940 [0.897,0.983]`、`prior_modes=7.92/8`。配对差 `cn_d1-cp_d1` 在 recon/sample/swap/prior/code_prior 上为 `+0.842 [+0.793,+0.890]`、`+0.837 [+0.786,+0.887]`、`+0.401 [+0.374,+0.428]`、`+0.851 [+0.780,+0.923]`、`+0.891 [+0.819,+0.962]`，`cn_d0-cp_d0` 为 `+0.943/+0.821/+0.326/+0.898/+0.903`，均远离 0；`cn_d1-p0_d1` 同方向且 CI 不跨 0。与 E4.12 不同，这里方差饱和并未伴随均值无效：`cn_d1` 的 `prior_sigma=2.718`、`active_res=0.56/4`，但 recon/prior 已接近 `0.9`，说明 MLP 确实学到了立方条件均值；`cn_d0` 的 `prior_sigma=2.698`、`active_res=1.69/4` 也保持高准确率。Raw 上打开 denoise 使 `cn` recon 显著降到 `-0.047 [-0.085,-0.009]`、sample `-0.009 [-0.067,+0.050]`、swap `+0.062 [-0.002,+0.126]`、prior `-0.022 [-0.085,+0.041]`，即当先验均值已补齐非线性且解码器/后验对齐时，先验样本去噪不是必要增益，甚至会削弱重建。
- **Triple 特征：加入 `c0c1c2` 后任务线性化，线性 CondMode 追上 CondMlp。** 在 5 维 Triple 特征下，`cp-b1-d1` 达 recon `0.924 [0.885,0.963]`、sample `0.897 [0.855,0.940]`、swap `0.646 [0.504,0.789]`、prior `0.965 [0.945,0.986]`、`code_prior_cond=0.973`；`cn-b1-d1` 为 `0.934/0.917/0.706/0.952`、`code_prior_cond=0.982`。`cn_d1-cp_d1` 五差为 `+0.010 [-0.047,+0.066]`、`+0.020 [-0.040,+0.080]`、`+0.059 [-0.100,+0.219]`、`-0.014 [-0.040,+0.012]`、`+0.009 [-0.010,+0.028]`，全部跨 0；无 denoise 的 `cn_d0-cp_d0` 也全跨 0。跨特征看，`tri_cp_d1-raw_cp_d1` 在 recon/sample/swap/prior/code_prior 上为 `+0.869 [+0.827,+0.911]`、`+0.854 [+0.812,+0.896]`、`+0.614 [+0.472,+0.755]`、`+0.898 [+0.861,+0.935]`、`+0.919 [+0.883,+0.956]`；`tri_cn_d1-raw_cn_d1` 仅 swap 显著 `+0.272 [+0.149,+0.395]`，recon `+0.037 [-0.011,+0.085]`、sample `+0.037 [-0.020,+0.094]`、prior `+0.033 [-0.018,+0.085]` 均跨 0。`p0-b1-d1` 在 Triple 上也有 recon `0.783`、prior `0.794`（因 per-mode 解码器可直接拟合线性化目标，但先验采样噪声仍压低精确率）；`cp` 与 `cn` 的差异消失说明增量来自特征基覆盖目标函数，而不是 MLP 结构本身。
- **denoise 在 Triple 上仍有显著作用，在 Raw+CondMlp 上则没有。** Triple 上 `cn_d1-cn_d0` 的 sample/swap/prior/code_prior 为 `+0.186 [+0.075,+0.297]`、`+0.377 [+0.158,+0.597]`、`+0.203 [+0.093,+0.313]`、`+0.187 [+0.093,+0.280]`，recon `0.000 [-0.065,+0.065]`；`cp_d1-cp_d0` 同方向：sample `+0.176 [+0.079,+0.274]`、swap `+0.374 [+0.217,+0.530]`、prior `+0.188 [+0.078,+0.298]`、recon `-0.020 [-0.077,+0.038]`。这与 E4.12 的“denoise 主因是 swap”一致，但只在先验均值函数不足以独自覆盖目标（或线性先验需要去噪纠正先验样本）时成立；Raw+CondMlp 已经学到完整三次均值后，denoise 对 recon 反而有轻微负作用，swap 也无显著增益。因此 denoise 的收益依赖“先验/特征缺口由谁承担”，不能脱离特征与先验容量单独声明。
- **结论与边界。** E4.13 回答了 E4.12 的混杂：E4.12 的 `Affine+Raw` 与 `Quadratic+Cycle` 目标在其给定特征下都是线性可分的（Affine 输出是 raw 的线性函数，Quadratic 输出是 Cycle 特征的线性函数），所以线性 `CondMode` 已足够，MLP 先验没有可补的均值结构。把目标换成 Raw 特征下的三次双射后，线性 `CondMode` 崩溃而 `CondMlp` 在 Raw 上把 recon/prior 提到 `0.896/0.918`（`cn_d1-cp_d1` `+0.842/+0.851`）；一旦特征加入 `c0c1c2`（Triple）使目标线性化，线性 `CondMode` 立即达到 `0.924/0.965`，`cn_d1-cp_d1` 全 CI 跨 0。结论不是“MLP 先验普遍有效/无效”，而是：在这个 toy 中，条件先验的收益取决于特征基是否覆盖目标的条件均值非线性；特征缺失时非线性先验可补缺口，特征覆盖后线性先验已足够。边界：仍是同一 16×8×7 toy、固定 4 fold × 4 seed/800 轮/`lr=0.004`/KL 暖身 150/5 配置；只测一个固定立方项 `c0c1c2`、无旋转、仅按 `mode & 4` 翻转符号的 Cubic 目标，Triple 特征是已知目标的 oracle 单项（不是从数据中自动发现特征），只测共享 16 隐层 tanh 的 per-mode 对角高斯 `CondMlp`，没有测归一化流/更深/混合先验/自动特征选择/嵌套选择或 fresh 种子家族；16 模型级 t-CI 不是总体置信区间，不能外推真实 VAE/diffusion/LLM 或自然数据。

## 5. E5：隐藏状态商空间审计

**定义。** 对夹具的词/前缀集合 `W` 与隐藏层 `l`，隐藏等价取该层全部激活符号向量 `h_l(w)`；行为等价对 parity、mod3、`at_least_two_ones` 取其最小 DFA 的 Myhill–Nerode 剩余语言状态（分别为 2、3、3 类），对加法器 `D_carry` 取 3-bit 进位状态（8 类，作为加法器行为商参考，不是字符串后缀 DFA）。每个隐藏类记录它包含的行为状态数：碰撞类数 `collisions`、隐藏词对 `hidden_pairs`、跨行为状态的冲突词对 `conflict_pairs`；再把隐藏类按行为状态细分，交叠块数记为 `quotient_classes = |hidden ∩ semantic|`；`split_states` 是被多个隐藏类分裂的行为状态数，`max_variants` 是同一行为状态最多对应隐藏类数，`width` 是该层单元数。碰撞图把同隐藏类的两个词连边，`hidden_pairs` 为总边数，`conflict_pairs` 为两端行为状态不同的边数。

**夹具。** parity/mod3 用 `compile::compile(..., max_len=4)`（31 个词、9 个隐藏层；隐藏层含输入直通与常量，用 `compile::encode3` 输入）；`at_least_two_ones` 用现有 9 隐藏元网络（`max_len=3`、15 词、1 个隐藏层，`word::encode` 输入）；加法器 `build()` 在 `D_carry` 4096 对上取前 4 个隐藏层（width `75/75/66/56`，第 5 层输出层不计）。

**读数。**

```text
E5 hidden-state quotient audit
E5 parity max_len=4 words=31 min_dfa_states=2 used_ref_states=2 hidden_layers=9
  parity: all 9 layers width alternate 16/20, hidden_classes=31, quotient_classes=31, collisions=0, conflict_pairs=0, split_states=2, max_variants=16
E5 mod3 max_len=4 words=31 min_dfa_states=3 used_ref_states=3 hidden_layers=9
  mod3: all 9 layers width alternate 17/23, hidden_classes=31, quotient_classes=31, collisions=0, conflict_pairs=0, split_states=3, max_variants=11
E5 at_least_two_ones max_len=3 words=15 min_dfa_states=3 used_ref_states=3 hidden_layers=1
  E5 at_least_two_ones layer=0 width=9 hidden_classes=8 ref_states=3 quotient_classes=8 collisions=0 conflict_pairs=0 hidden_pairs=11 split_states=2 max_variants=4
E5 addition D_carry pairs=4096 carry_ref_states=8 used_ref_states=8 hidden_layers=4
  E5 addition layer=0 width=75 hidden_classes=2304 ref_states=8 quotient_classes=2304 collisions=0 conflict_pairs=0 hidden_pairs=2560 split_states=8 max_variants=500
  E5 addition layer=1 width=75 hidden_classes=1232 ref_states=8 quotient_classes=1296 collisions=64 conflict_pairs=256 hidden_pairs=8576 split_states=8 max_variants=250
  E5 addition layer=2 width=66 hidden_classes=601 ref_states=8 quotient_classes=729 collisions=116 conflict_pairs=4256 hidden_pairs=25536 split_states=8 max_variants=125
  E5 addition layer=3 width=56 hidden_classes=513 ref_states=8 quotient_classes=729 collisions=168 conflict_pairs=8448 hidden_pairs=29728 split_states=8 max_variants=125
```

- **编译 DFA：严重过细化，没有跨行为碰撞。** parity 与 mod3 的 9 个隐藏层都恰好 31 个隐藏类（每词一个），而最小 DFA 只有 2 / 3 个状态；交叠块数为 31，即隐藏分区是行为商的确定性细化（`collisions=0`），但比行为商多 10–15 倍，`max_variants=16 / 11`。原因是 `compile` 的隐藏层同时传递输入 one-hot 与常量，完整隐藏向量把整个词编码进去；这是该显式编译表示的“装饰状态”，不是 DFA 状态本身，也不能外推到其他架构。
- **`at_least_two_ones`：确定性但非最小的隐藏细化。** 9 个隐藏单元把 15 个词分成 8 类，最小 DFA 只有 3 个状态，`quotient_classes=8`、`collisions=0`、`conflict_pairs=0`、`split_states=2`、`max_variants=4`：每个隐藏类只对应一个行为状态（所以隐藏向量决定状态），但同一行为状态被多个隐藏类拆分，隐藏类数（8）大于状态数（3）。这给出“过细化/装饰状态”的直接计数。
- **加法器：越深越从过细化转向跨进位碰撞。** 第 0 层隐藏类 2304、商块 2304、`collisions=0`、`max_variants=500`（每个进位状态被大量隐藏类分裂）；第 1–3 层隐藏类降为 1232/601/513，但出现 64/116/168 个碰撞类，冲突词对 256/4256/8448，交叠块为 1296/729/729，`split_states=8` 且 `max_variants=250/125/125`。因此没有哪一层的隐藏划分同时等于进位商；深层在减少隐藏类的同时把不同进位状态合并进同一隐藏向量。
- **边界。** 隐藏向量包含输入直通/常量等完整激活坐标，商空间数字只描述这些夹具在给定表示下的“隐藏类 vs 行为类”关系；DFA 的行为参考是最小 DFA 剩余状态，加法参考是手工定义的 3-bit 进位状态而非完整加法行为；不主张隐藏类计数等于推理能力或一般网络隐空间结论。

### 5.1 E5b：最小三值隐状态宽度与 gauge 商

**定义与搜索类。** 对 `parity`、`mod3`（`max_len=4`，31 个词）与 `at_least_two_ones`（`max_len=3`，15 个词），输入用 `word::encode`，隐藏层单元权重和偏置均取自 `{-1,0,1}`，单隐藏层、三值阈值激活。枚举全部单元函数，按“不同行为状态之间的分离掩码”分组，并保留同掩码下所有不同的实际隐藏值向量（避免按掩码去重丢失线性可读出的见证）。`k_capacity = ceil(log_3 used_states)` 是任意三值状态编码的信息容量下界；`k_sep` 是隐藏向量能细化行为商（不同行为状态不得碰撞）的最小单层宽度；`k_net_le2` 额外要求存在三值线性读出层，使 `out==Pos` 与语言接受集一致，并在宽度 ≤2 内穷举（未找到记 `none`）。

**读数。**

```text
E5b parity max_len=4 words=31 states=2 k_capacity=1 k_sep=2 k_net_le2=none
E5b impl parity-compiled-layer0 width=16 hidden_classes=31 states=2 behavior_determining=true quotient_classes=31 exact_quotient=false constant_dims=4 duplicate_dims=3 essential_nonconst=12
E5b gauge parity_compiled_vs_relabeled layers=9 same_layers=true matched=9/9 gauge_equivalent=true
E5b mod3 max_len=4 words=31 states=3 k_capacity=1 k_sep=2 k_net_le2=none
E5b impl mod3-compiled-layer0 width=17 hidden_classes=31 states=3 behavior_determining=true quotient_classes=31 exact_quotient=false constant_dims=5 duplicate_dims=4 essential_nonconst=12
E5b gauge mod3_compiled_vs_relabeled layers=9 same_layers=true matched=9/9 gauge_equivalent=true
E5b at_least_two_ones max_len=3 words=15 states=3 k_capacity=1 k_sep=1 k_net_le2=1
E5b at_least_two_ones compact_net_accepts_all=true
E5b impl at_least_two_ones-existing width=9 hidden_classes=8 states=3 behavior_determining=true quotient_classes=8 exact_quotient=false constant_dims=3 duplicate_dims=5 essential_nonconst=3
E5b impl at_least_two_ones-compact width=1 hidden_classes=3 states=3 behavior_determining=true quotient_classes=3 exact_quotient=true constant_dims=0 duplicate_dims=0 essential_nonconst=1
E5b gauge at_least_two_ones_existing_vs_compact width_equal=false gauge_equivalent=false behavior_quotient_isomorphic=true
```

- **`at_least_two_ones`：1 个隐藏 trit 达到行为商。** `k_sep=1`、`k_net_le2=1`；实际构造的紧凑 `Net` 隐藏宽度 1、输出层 1，对 15 个词全部与参考接受集一致（`compact_net_accepts_all=true`）。1 个三值状态正好编码 3 个行为状态（`k_capacity=1`）；existing width9 网虽 `behavior_determining=true`，但有 8 个隐藏类、3 个常量维、5 个重复维，只比行为商多 5 个过细化类，`exact_quotient=false`。
- **parity/mod3：声明搜索类内分离宽度 2，宽度≤2 的线性读出未找到。** 两者 `k_sep=2`（1 个三值隐藏单元无法区分 2/3 个行为状态），但 `k_net_le2=none`：在宽度 ≤2 的全部三值线性读出中未找到满足 `out==Pos` 接受判据的见证；`k_capacity=1` 只是抽象状态编码下界，不代表存在 1 单元网络。这里没有构造 parity/mod3 的紧凑网，也没有证明宽度 ≥3 或更深网络不存在。
- **gauge 商：状态重标号编译同构，过细化是表示装饰。** 把 parity/mod3 编译网按状态重命名后重新编译，9 层逐层宽度相同、匹配坐标数 9/9、`gauge_equivalent=true`（每个隐藏坐标函数在全局取负与排序后签名一致），说明状态编号变化只改变隐藏坐标的 gauge 代表，不改变函数。原编译 layer0 分别有 16/17 个宽度、31 个隐藏类、`exact_quotient=false`，4/5 个常量维、3/4 个重复维、12 个非恒定本质坐标；因此“宽度 16/17”大部分是输入直通、常量与重复坐标，不是行为商自由度。
- **跨实现比较：现有网与紧凑网行为商同构但不 gauge 同构。** `at_least_two_ones` 现有网（width9、8 实际隐藏类）与紧凑网（width1、3 类）都有 `behavior_determining=true`，且覆盖同一 3 个行为状态，故 `behavior_quotient_isomorphic=true`；但宽/坐标函数不同，`width_equal=false`、`gauge_equivalent=false`。这区分了“计算同一函数/行为商”与“同一局部坐标实现”：前者是函数等价，后者才由 gauge 签名比较。
- **结论：** 在这些有界夹具上，行为商的最小三值状态宽度下界只有 1 trit，但单隐藏层阈值网络的精确 `k_sep` 为 parity/mod3 2、`at_least_two_ones` 1；后者实际用 1 个隐藏单元实现。编译 DFA 的 16/17/9 宽度和 31/8 隐藏类主要是过细化与常量/重复坐标。所有“最小”只在声明的单隐藏层 + `word::encode` + `{-1,0,1}` 权重/偏置搜索类与有界域内成立。

## 6. 未证与边界

- E1 合成夹具只测一个 4×16 QAT 层、固定种子；真实分支只测 MiniLM 6 层 `query.weight` 的 row-absmean 三值化与随机 probe，不是 GPTQ g32，也不是 STS 全量 1379 对前向，因此不能与 `WSP-BERT6-RESULTS.md` §3.15 的验证集 Pearson 直接换算。真实全量 STS/GPTQ g32 读数已在该文档 §3.14–§3.15 单独记录（f32 0.8274、GPTQ g32 0.7143、rank16 0.7769、rank128 0.7995），本文件不重复声称完成那项前向；margin 相关性弱只说明单层单点翻转下 margin 不是充分统计量。随机方向对照在真实分支每 rank 只有 4 次、在合成分支 16 次。
- E2 的 `at_least_two_ones` 状态是 `min(#1,2)`（输出/语言状态），不是前缀树最小 DFA 的 7 状态；`state_det=1` 仅对这个状态定义成立。最小 3 单元子集只证明“决定状态”和可达类上的 `state_det`；单坐标干预覆盖 15 词 × 9 坐标（`Pos↔Neg`），子集强制覆盖 120 个词×模式及全部 `3^9` 隐藏向量，说明子集干预不忠实，但不能推出“隐藏单元因果无关”。
- E3 合成夹具用 `Edit::SetTrit` 构造任务，不涉及训练收敛、scale 变化；随机基线 `min_sat` 未优于同稀疏度随机。训练夹具是 8×1 微型分类器（4 个复制位任务、4 seed、24 对），train/held-out 按奇偶模式划分，无冲突任务对，`conflicts` 相关性不可评估；`min_task_acc` 仅略高于随机对照，样本小且无置信区间，结论不能外推到真实模型任务向量合并。
- E3 冲突夹具扩为 3 配置（弱 2 层 / 弱 3 层混合 base + 3 层三比特多数强 base），4 个相反/交叉任务 × 8 seed，全 16 输入穷举、无 held-out 划分；强 base 是合成辅助任务预训练（`base_aux_acc=1.000`、`base_zero_frac=0.000`、目标任务平均 `base_acc=0.500`），不是自然数据或真实模型 base。相反任务对在三种配置下 `min_task_acc=0.047/0.094/0.031`，均低于同稀疏度随机与 matched random（`0.226–0.261`）；但 `corr(conflicts,min_acc)` 从 `-0.512` 变为 `-0.025`，说明冲突计数本身不稳健，且 matched random 仍未匹配任务函数语义；单一 4-bit 输入域、8 seed 且相反任务 CI 下界被截断到 0，不能外推到真实模型任务向量。
- E4 手写 toy、256 隐藏元拼接生成器与双线性泛化生成器都是 2 trit 输出的微型离散条件生成；拼接版隐藏层用 f32 `tanh`，4.2 的单 seed 单折 held-out 退化为常量输出（`8/18`、swap `0/72`），4.3 扩到 4 fold × 4 seed 后 held-out 均值 `0.566`、非退化 3 fold 仅 `91/216=0.421`，仍明显低于显式双线性；双线性版 4 fold × 4 seed 在 3 个非退化 fold 上 held-out 全对，但只有 27 维显式 `c×onehot(z)` 特征、无隐藏层，且 `fold1` 目标对 z 退化；没有先验/后验、没有 VAE/diffusion 随机采样，不把 `I(Z;Y|C)` 当作真实生成模型指标。
- E4.5 条件 VAE 是 16 条件 × 8 模式 × 7 位的合成模式变换族，4 维高斯后验、32 隐藏元、手写 f32 反传与 Adam、KL 退火；`cvae-bilinear` 的 held 精确率 `0.672` 来自手工 `c×z` 双线性归纳偏置与后验均值解码，采样 held `0.470`、先验合法率 `0.353`/覆盖 `5.98/8` 模式仍远未解决随机采样生成；无自然数据、无真实 VAE/diffusion 训练，不把 toy 的 KL/后验读数外推到真实生成模型。
- E4 规模/低秩 sweep 是 16 条件 × 27 码 × 3 输出的确定性 selector toy，4 fold × 4 seed 共 16 个模型/结构；CI 是 16 个模型级读数的 t 区间（df=15，t=2.131，折叠固定），不是独立总体置信区间。`concat-raw` 训练集 `0.525`、held-out `0.462`；`concat-onehot` 用 z onehot 输入把训练集提到 `0.981` 后 held-out 仍只有 `0.500` CI `[0.369,0.631]`（非退化 `0.475`），说明失败不能只归因于训练不足或 raw 编码，但其训练集仍留 `0.019` 未拟合，且改变了输入编码；`factor-r2` 的失败是 rank 不足（单输出 selector 矩阵秩 4），`factor-r4` 与显式双线性指标相同；`dead-z` 的精确率来自常量命中，swap 与条件互信息均为 0；所有结论不外推到真实模型、随机生成模型或一般低秩泛化规律。
- E3 语义距离控制是 4-bit 输入、随机 `[4,16,1]` base 与随机编辑定义真值表的固定几何实验（`Trit::Pos` 为 1），每配置 8 seed × 128 对 = 1024 对、无训练优化或目标真值表采样；`min_sat` 随冲突数下降而行为掉点斜率跨冲突数近乎不变，只说明该 toy 中坐标冲突计数不足以解释真值表语义掉点，不外推真实任务或大模型。
- E5 隐藏商空间审计使用现有编译 DFA、`at_least_two_ones` 与加法器 `D_carry`；DFA 最小状态为无限语言 Myhill–Nerode 商（parity 2、mod3 3、`at_least_two_ones` 3），加法参考状态是 8 个进位组合，不是完整输出函数商；隐藏向量包含输入直通与常量，故 parity/mod3 的 31 类/2–3 状态只是显式编译表示的超细化读数，不是通用网络隐空间或推理机制的结论。
- E4.6 沿用 §4.5 的 16×8×7 toy（4 fold × 4 seed，每配置 16 模型，共 80 模型），只测试 β∈{0.5,1,2,4} 与线性条件先验 5 个配置；β0.5 的 sample 配对差 CI 跨 0，recon-sample 均值差缩小主要由 held 重建下降造成，不能称为采样缺口已解决；β2/4 是后验坍塌，条件先验也只做了零初始化线性均值。未测试非线性先验或自然数据（离散 mode 码本 + 连续残差的混合 latent 已由 E4.7 另行补测，见 §4.7），不能外推到真实 VAE/diffusion。
- E4.7 在同一 16×8×7 toy 上比较 7 个 K/R/β 配置（每配置 16 模型，共 112 模型）；`q(mode|c,y)` 用 straight-through Gumbel-max 训练，评估时后验均值用 argmax、随机采样按离散分布抽码，残差头的 KL 目标为 `N(0,I)`；`probe_held` 只测残差质心（`R=0` 记为 0）。与 E4.5 的四项并列比较是跨实验均值差（种子前缀不同，不是配对 CI）；混合 latent 相对 E4.5 提升了 recon/sample/swap，但先验合法率仍只有 `0.409–0.646`、最多 `6.84/8` 模式，残差活跃 3/4 维，不能用 toy 结果声称先验缺口闭合或外推到真实 VAE/diffusion。（先验缺口归因与 mode 条件残差先验已由 E4.8 另行补测，见 §4.8。）

- E4.8 在同一 16×8×7 toy 上只比较 5 个固定配置（每配置 16 模型，共 80 模型）：`N(0,I)` 基线、可学习 mode 条件高斯均值 `N(m(mode),I)`、残差 KL×2、二者组合与 2 维残差条件先验；没有训练完整非线性条件先验/归一化流，也没有逐维或逐模式自适应 KL 权重。条件级指标 `code_prior_cond`/`uniform_resmean_cond` 与 `prior_valid` 都是“属于该 held 条件 8 个合法码集合”的合法率，精确级 `code_prior_res`/`uniform_resmean` 要求匹配具体目标模式；两类不可混用。`prior_modes` 是每条件 64 个先验样本的去重命中数，不是总体模式覆盖上界。结果是 toy 固定种子/固定折叠配对 CI，不能外推到真实 VAE/diffusion 或一般条件先验。（先验缺口修复已由 E4.9 另行补测，见 §4.9；非线性 MLP 高斯先验已由 E4.12 补测、特征可线性化边界已由 E4.13 补测，见 §4.12–§4.13。）
- E4.9 仍在同一 16×8×7 toy 上，4 fold × 4 seed、每配置 16 模型，但训练固定 800 轮（E4.5–E4.8 为 300 轮），共 7 配置 112 模型；最优 `sep-r4-cp-bits-dn` 的 prior `0.967 [0.941,0.993]`、recon `0.930`、swap `0.888` 是固定种子/折叠的模型级 t-CI，不是总体置信区间；`prior_modes=7.62/8`、`codes_used=7.7/8` 仍有少量模式/码未覆盖，并非严格 1。修复依赖 toy 的模式仿射结构（每 mode 独立仿射头、条件-模式线性先验均值）、可见输出的固定 3 位 mode 自监督、以及从条件先验采样的解码器去噪；没有测试自然数据、归一化流或真实 VAE/diffusion（非线性 MLP 高斯先验已由 E4.12 补测、特征可线性化边界已由 E4.13 补测，见 §4.12–§4.13），也没有证明在一般模式下同样闭合。`bits_aux`/`denoise` 强度是预实验后选定的固定超参，未做嵌套交叉验证或新种子独立复测，存在调参偏差风险（嵌套选择偏差已由 E4.11 补测，见 §4.11）。`res_gain` 只是 `res_w` 的平均绝对值，不等价于残差在后验/先验中的全部作用；`uniform_resmean_cond=0.592` 说明后验残差均值与先验均值仍不是同一对象。
- E4.10 仍在同一 16×8×7 toy 上，4 fold × 4 seed、每配置 16 模型，但扩为 10 配置 × 两个种子家族（`dev` 沿用 E4.9，`fresh` 全新模型种子），共 320 模型；固定 800 轮/超参与同一 4 fold，`fresh` 只换初始化/训练随机流，不是嵌套交叉验证，CI 仍是 16 模型级 t-CI（固定超参的嵌套选择偏差已由 E4.11 补测，见 §4.11）。二次目标 `(-w0w1,-w1w2,-w2w3,w3)` 是手工构造的每 mode 16 点双射，不是自然数据或一般非线性；`quad-raw-best` 的失败只说明 raw 特征下 per-mode 仿射 head 无法表达二次项，`affine-quad-best` 的失败来自 12 训练条件上 `[1,c,6 个二次项]` 秩 10<11 的零空间不可辨识，不能推出非线性特征或更大模型必然失败；`affine-cycle-best` 在 fresh 上不如 `affine-raw-best`，说明多特征不是免费收益。`uniform_resmean_cond` 在 best 配置仍约 `0.58`，后验残差均值与先验均值仍非同一对象；`probe_held` 只是训练条件残差质心对 held 条件 mode 的最近邻分类，`quad-raw-best` 的 `probe_held=0.904` 与近零 recon/prior 并存，不能当作生成能力证据。
- E4.11 仍在同一 16×8×7 toy 上，4 外层 fold（沿用 E4.10 的 4 个互补 fold 划分，不重新抽外层折）× 12 个留一条件内层 fold × 2 个内层种子、每任务 8 候选 × 768 内层 + 128 外层模型 = 896 模型/任务，两任务共 1792 模型；固定 800 轮、`lr=0.004`、KL 暖身 150、4 维残差与 8 候选网格，只选择 `prior`/`bits_aux`/`denoise`，不重选训练轮数、特征、目标或折数。内层每个 fold 只留 1 个条件（8 个 mode）评估，选择分数是四项等权平均，单条件 held 的内层分数噪声足以让 `prior`/`denoise` 选择在 fold 间翻转；`fixed_best` 的 E4.11 读数来自新模型种子前缀，和 E4.10 dev/fresh 同量级但不逐项对齐；`oracle_per_fold` 使用外层 held 选候选，是 test-set 上界、不是可部署策略。16 模型级 t-CI 不是总体置信区间；仍不能外推真实 VAE/diffusion/LLM，也未覆盖归一化流或自然数据（非线性 MLP 高斯先验已由 E4.12 补测、特征可线性化边界已由 E4.13 补测，见 §4.12–§4.13）。
- E4.12 仍在同一 16×8×7 toy 上，4 fold × 4 seed、每配置 16 模型，2 任务 × 5 配置 = 160 模型；固定 800 轮、`lr=0.004`、KL 暖身 150、4 维残差与 5 个固定配置，未做嵌套选择或 fresh 种子家族复测。只测了一种 `CondMlp`：共享 16 隐层 tanh、每 mode 输出 4 维均值与 4 维对角 log 方差（先验限幅 `[-4,2]`），未测归一化流、更深/混合先验或跨 mode 相关协方差；`cn-b1-d1` 的 `prior_sigma=2.718` 与 `sigma_res=2.718` 表明先验/后验方差都顶到上界，不能把该配置的 prior_valid 当成一般异方差先验能力证据。`cp-b1-d1`/`p0-b1-d1` 逐位复现 E4.10 dev 仅说明 unit-variance 旧路径与 `dev` 随机流一致；`cn` 使用新的广义 KL 路径与 MLP 初始化（`0xE4AC_3C3C`），其 16 模型级 t-CI 不是总体置信区间，也不能外推真实 VAE/diffusion/flow 或自然数据。该“宽先验而非结构收益”的解读以任务在给定特征下线性可分条件；E4.13 的 Raw 三次双射下同样方差饱和但学到有效非线性均值，见 §4.13。
- E4.13 仍在同一 16×8×7 toy 上，4 fold × 4 seed、2 特征集 × 5 配置 × 16 模型 = 160 模型；固定 800 轮、`lr=0.004`、KL 暖身 150、4 维残差与 5 个固定配置，未做嵌套选择或 fresh 种子家族复测。`Task::Cubic` 只含一个固定立方项 `c0c1c2` 且仅按 `mode & 4` 翻转子任务符号，不含旋转或多个立方项；`Features::Triple` 是已知目标的 oracle 单项（由 `Task::Cubic` 设计直接给出），因此只说明“特征基覆盖目标非线性时线性先验足够、缺失时 MLP 可补足”，不证明模型能自动发现立方特征或外推到一般非线性条件映射。16 模型级 t-CI 不是总体置信区间；不能外推真实 VAE/diffusion/LLM 或自然数据。
- E5b 的 `k_sep`/`k_net_le2` 只在声明的单隐藏层、`word::encode` 输入、权重/偏置 `{-1,0,1}` 搜索类与有界域（parity/mod3 `max_len=4`、`at_least_two_ones` `max_len=3`）内精确枚举；`k_capacity` 只是三值状态编码的信息容量下界，不是网络可实现性证明；`k_net_le2=none` 仅表示宽度 ≤2 的线性读出未找到见证，不能推出任意网络/更深/更宽也不存在。parity/mod3 的 gauge 同构只是状态重标号后的编译实现同构，不是不同架构同构；`at_least_two_ones` 的 `behavior_quotient_isomorphic=true` 表示两边都行为决定且覆盖同一行为状态集，不等于 gauge 同构；现有网 8 类仍为过细化，紧凑网 3 类为 exact quotient。
- 没有新增 Lean 锚点，也没有在主 `crates/` 加入生产代码；本批读数只在独立 benchmark workspace 可复算。
