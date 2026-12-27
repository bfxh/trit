# wsp-internal-logic — M0

独立 workspace，不进主 workspace、不进 CI（同 `dot_variants` / `wsp-no-transformer`）。

目的：把 `docs/research/WSP-INTERNAL-LOGIC.md` 的路线 1 跑通一条最小链——

```
三值前馈网络 ──穷举判决──> 前缀树自动机 ──Moore 最小化──> 最小 DFA
                                                          │
参考语言  ──前缀树──> ──Moore 最小化──> 参考最小 DFA ──────┴──> 逐串对拍
```

## 判据

- `diff net_vs_dfa = 0`：提取的 DFA 与原网络在声明域上逐串相等；
- `diff dfa_vs_ref = 0`：与参考语言的最小 DFA 逐串相等；
- `states(net) == states(ref)`：状态数一致（Moore 最小化给出最小）。

任何一条不满足即 `FAIL` 并以退出码 1 结束。

## 当前案例

`at_least_two_ones`：串长 `0..=3`，语言「至少 2 个 1」。网络吃 2 维/位置的编码
（3 位 ⇒ 6 维输入）：

- 层 1：`is_one` 每位复制两份（6 个隐藏单元），再加 3 个常量单元（bias `+1`）；
- 层 2：前 6 项 `+1`、后 3 项 `−1` ⇒ `sign(2·#1 − 3)`。

`#1=2 → 1 → Pos`、`#1=1 → −1 → Neg`、`#1=0 → −3 → Neg`、`#1=3 → 3 → Pos`。

## 读数

```text
case=at_least_two_ones max_len=3 words=15 accepted=5
  dfa states: net=7 ref=7
  diff: net_vs_dfa=0 dfa_vs_ref=0
  PASS
```

## 为什么是 7 个状态，不是 3

「至少 2 个 1」在全域（任意长度）上的经典最小 DFA 是 3 状态。这里 7 是**相对声明域**
（长度 ≤ 3）的最小：前缀的「剩余可扩展长度」参与了未来行为，导致等价类变多；前缀树末尾
还有一个越界 `DEAD` 自环。

这正是 `WSP-INTERNAL-LOGIC.md` §1 要求「域必须写进报告」的原因——**最小性是相对于域的**，
域一变状态数就变。域外不主张任何等价性。

## 跑

```bash
cargo run --release
cargo test --release
```

## #11 隐性推理最小实验：三位数十进制加法

独立入口（不属于 M0 DFA 提取链，复用同一 benchmark workspace）：

```bash
cargo run --release -- --addition
```

网络 `addition::build()`：5 层，形状 `[73, 75, 75, 66, 56, 28]`，共 `21,614` 个三值参数。
输入把 `a/b` 的个、十、百位各用 9 位 unary 编码（`d >= k` 为 `Pos`，否则 `Neg`），
再附 19 个常量 `Pos`。层 1 生成个位阈值 `q0` 与独立进位 `c1`；层 2 生成十位阈值
`q1`、个位输出的中间门 `g0` 与独立进位 `c2`；层 3 生成百位阈值 `q2`、十位门 `g1`、
个位输出 `O0` 与独立进位 `c3`；层 4/5 合并输出四位 unary 结果。进位状态与阈值比较
使用**独立副本**，因此强制进位只沿进位链向前传播，不会改写已算好的低位输出。

判据与读数（`--addition` 实际输出）：

```text
addition: domain=D_out(000..999 x 000..999) arch=[73, 75, 75, 66, 56, 28] trits=21614 checked=1000000 diff=0 first_diff=None
carries: probes=c1@L0.38,c2@L1.74,c3@L2.65 domain=D_carry checked=4096 read_diff=0 intervention_checked=24576 intervention_diff=0
repair: faulty_surface_diff=1024 edits=1 evaluated=58 restored_D_out_diff=0 restored_D_carry_diff=0 carry_read_diff=0 intervention_diff=1024 patch=Patch { edits: [SetTrit { layer: 1, row: 64, col: 28, to: Pos }] }
```

- `D_out`：全部 `1000 × 1000 = 1,000,000` 对三位数，逐位 unary 输出与 `a + b` 完全一致
  （`diff=0`）；
- `D_carry`：每位十进制数字取自 `{0,4,5,9}` 的 `4^6 = 4096` 对输入。三个隐藏进位单元
  `c1@L0.38 / c2@L1.74 / c3@L2.65` 的读数与参考进位逐对一致（`read_diff=0`）；对
  `c1/c2/c3` 分别强制 `Neg/Pos`，尾部输出与“强制该十进制列进位后的参考加法”逐对一致
  （`4096 × 3 × 2 = 24,576` 次干预，`intervention_diff=0`）；
- 修复实验：在 `q1_10` 行把来自 `c1` 的输入权重 `+1 → 0` 注入故障（`D_carry` 上
  `1024` 对输出漂移）。限定作用域为故障行、256 条样本上 `repair` 返回单编辑补丁
  （`evaluated=58`），恢复到 `D_out` / `D_carry` 输出全对；但补丁把同层输入克隆
  `q0_10` 的权重从 `0` 改成 `+1`，而不是恢复 `c1` 权重。因此隐藏进位读数仍全对，
  强制进位干预却有 `1024` 次不一致：**行为修复 ≠ 机制恢复**，I/O 穷举无法代替 L-D 干预。

## 隐空间最小实验（E1–E5，含 E4.6/E4.7/E4.8/E4.9/E4.10/E4.11/E4.12/E4.13/E4.14/E4.15/E4.16/E4.17/E4.18/E4.19/E4.20/E5b）

独立入口（复用同一 benchmark workspace；读数见 `docs/research/WSP-LATENT-SPACE-RESULTS.md`）：

```bash
cargo run --release --bin wsp-internal-logic -- --latent
TRIT_MINILM_SAFETENSORS=/path/to/model.safetensors \
  cargo run --release --bin wsp-internal-logic -- --latent --real
```

覆盖 E1 参数潜空间（4×16 QAT 小层 + `LowRankResidual` 侧车，以及真实 MiniLM 6 层 `query.weight` 的 row-absmean 随机 probe 复算）、E2 激活 census（DFA/XOR/加法器 `D_carry`）、E3 任务向量（合成编辑夹具 + 同稀疏度随机基线 + 8×1 训练小网络任务向量 + 4-bit 真冲突三配置：弱 2 层/3 层混合 base 与 3 层三比特多数强 base，8 seed、相反/交叉任务对、同稀疏度与同支集/冲突数随机对照）、E4 离散码本条件生成 toy（手写 live-z/dead-z 对照 + 256 隐藏元可训练三值生成器 + 显式 `c×onehot(z)` 双线性三值生成器，4 互补 fold × 4 seed 的未见条件泛化与 dead-z 对照；以及 16 条件 × 27 码 × 3 输出规模 sweep：拼接 MLP（raw 与 onehot 公平预算强基线）、显式双线性、低秩因子化 rank 2/4 与 dead-z 对照，4 fold × 4 seed，输出模型级 95% t CI），E4.5 连续随机条件 VAE toy（16 条件 × 8 模式 × 7 位、4 维高斯隐变量、KL 退火、拼接/双线性解码器、确定性 AE 与 dead-z 5 变体对照，4 fold × 4 seed，输出后验均值/随机采样/swap/质心探针/先验采样合法率与覆盖模式数/KL/活跃维数与模型级 95% t CI）、E4.6 采样/先验缺口扫描（同夹具上 β 0.5/1/2/4 与线性条件先验 5 配置，配对差 t-CI；负结果：没有配置同时缩小采样与先验缺口）、E4.7 离散 mode 码本 + 连续残差混合 latent（同 16×8×7 toy，K∈{4,8} × R∈{0,2,4} × β∈{0.5,1} 共 7 配置、112 模型；输出后验均值/采样/swap/先验采样/KL/残差活跃维数与探针的模型级 t-CI；相对 E4.5 连续基线提升 recon/sample/swap，但先验缺口未闭合），E4.8 先验缺口归因与 mode 条件残差先验（同 toy 固定 K=8 共 5 配置 × 16 模型：基线 `k8-r4-p0` 精确复现 E4.7 `k8-r4`；条件级归因 `uniform_resmean_cond=0.747`、`code_prior_cond=0.520`（prior_valid `0.539`）表明残差先验 mismatch 为主、mode/解码覆盖次之；可学习 `p(r|mode)=N(m(mode),I)` 的 prior 仅 `0.522` 不闭合；残差 KL×2 提到 `0.679` 但残差活跃 `0.94/4`、probe `0.527`、modes `6.05/8`，recon/swap 下降；toy 负结果/归因），E4.9 先验缺口修复（同 toy 4 fold × 4 seed、7 配置 × 16 模型、800 轮：分离式 per-mode 仿射解码器 `W_k c+b_k` + 可分离残差 logit 通道、可见 mode 3 位离散码自监督 `bits_aux`、条件-模式线性先验均值 `m_k(c)`、先验残差样本解码器去噪 `denoise`；最优 `sep-r4-cp-bits-dn` 的 recon/sample/swap/prior 为 `0.930/0.923/0.888/0.967`（prior CI `[0.941,0.993]`、`prior_modes=7.62/8`、`code_prior_cond=0.959`、active `1.38/4`、`res_gain=0.395`）；纯离散 `sep-r0-bits` 也到 `0.838/0.836/0.832/0.873`；去噪把条件先验下的 swap 从 `0.581` 拉到 `0.888`；toy 修复性正结果，依赖仿射模式结构与固定超参，不外推真实 VAE/diffusion），E4.10 非仿射结构/新种子外推（同 toy 4 fold × 4 seed、10 配置 × 16 模型、800 轮，`dev` 与 `fresh` 两个种子家族共 320 模型：二次目标 `(-w0w1,-w1w2,-w2w3,w3)`，raw/Cycle/Quadratic 特征；dev 上 `affine-raw-best` 精确复现 E4.9 `0.930/0.923/0.888/0.967`；fresh 上 `affine-raw-best` `0.893/0.879/0.886/0.949`（prior CI `[0.921,0.977]`）；二次目标上 `quad-raw-best` 仅 `0.008/0.005/0.007/0.010`，`quad-cycle-p0` `0.102/0.097/0.108/0.156`，`quad-cycle-best` dev `0.900/0.896/0.852/0.941`、fresh `0.889/0.879/0.877/0.910`；无 denoise 的 `quad-cycle-cp-bits` swap `0.685/0.710`；全 6 二次项在 12 训练条件上秩 10<11，`affine-quad-best` held recon 仅 `0.312/0.285`；固定 toy/4 fold/超参，fresh 非嵌套 CV，不外推真实 VAE/diffusion），E4.11 嵌套选择/超参泄漏检验（同 toy，2 任务 `Affine+Raw`/`Quadratic+Cycle` × 8 候选 `prior{Zero,CondMode}` × `bits_aux{0,1.5}` × `denoise{0,1}`；4 外层 fold × 12 留一条件 LOCO inner fold × 2 inner seed，每任务 768 inner + 128 outer = 896 模型、两任务共 1792 模型；预声明四项等权选择分数，Affine nested/fixed_best/fixed_p0/oracle 为 `0.869/0.854/0.846/0.883`、`0.908/0.896/0.896/0.939`、`0.719/0.690/0.660/0.768`、`0.924/0.913/0.913/0.942`，Quadratic 为 `0.871/0.869/0.867/0.905`、`0.898/0.893/0.897/0.933`、`0.084/0.082/0.075/0.146`、`0.902/0.891/0.897/0.935`；8/8 外层选择都用 `bits_aux=1.5`，nested 远高于 fixed_p0，但 Affine 比 fixed_best 低 3.9–5.0 点（前三项配对 CI 不跨 0）、Quadratic CI 跨 0；prior/denoise 选择随 fold 抖动，oracle 为外层 held 上界；固定 toy/4 fold/800 轮，不外推真实 VAE/diffusion），E4.12 非线性条件残差先验（同 toy 4 fold × 4 seed、2 任务 × 5 配置 × 16 模型 = 160 模型的固定网格：`p0-b1-d1` 零先验、`cp-b1-d0/1` 线性 CondMode 先验、`cn-b1-d0/1` 16 隐层 tanh MLP 输出 per-mode 4 维残差均值与对角 log 方差（限幅 `[-4,2]`），denoise 关/开；`cp-b1-d1`/`p0-b1-d1` 逐位复现 E4.10 dev；Affine `cp-b1-d1` `0.930/0.923/0.888/0.967`、`cn-b1-d1` `0.902/0.896/0.890/0.935`，Quadratic `cp-b1-d1` `0.900/0.896/0.852/0.941`、`cn-b1-d1` `0.900/0.894/0.901/0.923`；`cn_d1-cp_d1` 十项配对 CI 均跨 0，`cn_d0-cp_d0` 也无显著收益；denoise 对 `cn` 仍显著提升 swap（Affine `+0.243`、Quadratic `+0.273`），`cn-b1-d1` 的 `prior_sigma`/`sigma_res` 均饱和到 `2.718`、active_res 降至 `0.69/4` 与 `0.56/4`；结论为本夹具上线性条件先验均值已足够，单隐层 MLP 高斯先验没有额外收益，固定 toy/4 fold/5 配置，不外推 flow/真实 VAE/diffusion），E4.13 特征可线性化对照（同 toy 4 fold × 4 seed、2 特征集 × 5 配置 × 16 模型 = 160 模型的固定网格：三次双射目标 `Task::Cubic`，`mode & 4` 翻转子任务符号，输出 `[±c0c1c2,±c1,±c2,±c3]`，每 mode 对 16 条件双射；比较 `Features::Raw`（4 维）与追加固定立方项 `c0c1c2` 的 `Features::Triple`（5 维，每个 12 条件训练折上秩 6 列满秩）；`p0-b1-d1`、`cp-b1-d0/1`、`cn-b1-d0/1` 五配置；Raw 上 `cp-b1-d1` recon/sample/swap/prior `0.055/0.043/0.033/0.067`、`cn-b1-d1` `0.896/0.880/0.434/0.918`、`cn-b1-d0` `0.943/0.889/0.372/0.940`，`cn_d1-cp_d1` 五差 `+0.842/+0.837/+0.401/+0.851/+0.891` 且 CI 不跨 0；Triple 上 `p0-b1-d1` `0.783/0.719/0.781/0.794`、`cp-b1-d1` `0.924/0.897/0.646/0.965`、`cn-b1-d1` `0.934/0.917/0.706/0.952`，`cn_d1-cp_d1` 五项 CI 全跨 0；跨特征 `tri_cp_d1-raw_cp_d1` `+0.869/+0.854/+0.614/+0.898`、`tri_cn_d1-raw_cn_d1` 仅 swap `+0.272 [+0.149,+0.395]` 显著；Raw 上 denoise 使 cn recon `-0.047`、swap `+0.062` CI 跨 0，Triple 上 denoise 仍显著提升 swap（cn `+0.377`、cp `+0.374`）；结论为 E4.12 的零增益是任务在给定特征下线性可分，特征缺失非线性项时 CondMLP 补足条件均值缺口，特征覆盖后线性 CondMode 已足够；单一固定立方项/oracle 特征/fixed toy，不外推真实 VAE/diffusion/flow 或自动特征发现），E4.14 三次特征选择与全三次特征秩亏对照（同 toy 4 fold × 4 seed、Cubic 目标、4 特征集 × 2 配置 × 16 模型 = 128 模型：候选字典为 6 个二次单项式 + 4 个三次单项式，`Selected` 仅按每个 12 条件训练折对 cubic 输出 y0 的 per-mode OLS SSE 选择单项式；4/4 fold 选中 `tri012`（SSE `4.733e-30`、次优 `tri013` SSE `64.0`、设计秩 6），`Selected` 与 `OracleTriple` 逐位一致（`cp` `0.924/0.897/0.646/0.965`、`cn` `0.934/0.917/0.706/0.952`，差全为 `+0.000`），Raw 复现 E4.13；`AllTriple`（raw + 4 个三次项，8 维）在全部 16 条件上秩 9，但每个 12 条件训练折设计列 9、秩 7，recon_seen `0.896/0.895` 而 held recon 仅 `0.006/0.000`、sample `0.001/0.004`、swap `0.000/0.001`、prior `0.001/0.002`，相对 oracle recon `-0.918/-0.934`；结论为给定次数字典上训练折选择可恢复 oracle 立方项，而盲目全三次特征因 nullspace 不可辨识导致 held 崩溃；字典 2/3 次先验/监督训练折选择/fixed toy，未做次数发现/嵌套/fresh 种子/flow，不外推真实 VAE/diffusion/LLM），E4.15 四个三次单项式目标的 fold 别名审计与嵌套选择（四目标 `Cubic/Cubic013/Cubic023/Cubic123`、11 候选字典上 outer OLS 与 12 留一条件 nested LOCO、`Raw` vs `Oracle` × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 256 模型；`tri012/tri013/tri023` 的 outer/nested 都 12/12 选中正确项、设计秩 5→6，Oracle 上 `cp` recon `0.910–0.945`、`cn-cp` 五项 CI 全跨 0；`tri123` 因每个 12 条件训练折上 Raw 仿射已精确别名 `c1c2c3`，outer/nested 均选 raw、设计秩 5 而全 16 秩 6，Oracle held recon 仍仅 `0.012–0.018`），E4.16 fold 划分敏感性与解除 `tri123` 陪集别名（保持目标/11 候选字典/选择器/nested LOCO/两配置不变，只把 `p0_coset` 换成 `p1_highblock`/`p2_lowstride`/`p3_mixed` 三种平衡划分；选择审计四划分 × 四目标，`Cubic123` 上 Raw/Oracle × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed × 4 划分 = 256 模型（fresh 种子 `0xE4B0_*`）。仅 `p0` 的 `tri123` 别名；`p1/p2/p3` 四目标 outer/nested 都选中对应三次项且设计秩 5→6，`p3_mixed` 有少量 inner 分裂票但聚合正确；`Cubic123` Oracle `cp` held recon `0.898–0.926`、`oracle_cp-raw_cp` recon `+0.893/+0.438/+0.848`（CI 全不跨 0），Raw `cn` held recon `0.898/0.756/0.918`；`p2` 上 Oracle `cn` 五项显著低于 `cp`、`p1/p3` 全跨 0；结论为 E4.15 失败是折划分可辨识性（fold alias）而非目标/字典/选择器失效，仍固定 toy/人工划分/2 配置且仅模型验证 `Cubic123`，不外推真实 VAE/diffusion/LLM），E4.17 折划分随机化、`p3_mixed` inner 并列归因与 `p2_lowstride` epoch 诊断（32 个固定 LCG/Fisher–Yates 平衡 4-fold 划分 × 四目标 outer OLS/12 留一 nested LOCO：outer_ok/nested_ok `127/128/127/127`、nested=outer 512/512、chosen/oracle 秩 6 均 100%、仅 3/512 fold 出现真三次项与二次项 `p02/p13` 近零 SSE 并列（设计秩仍 6，nested 也选替身）；`p3_mixed` 18/192 inner fold 近零并列（`4/4/4/6`，3 个 all11 + 15 个二项并列）解释 E4.16 分裂票；4 个预声明随机划分上 `Cubic123` Raw/Oracle × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 256 模型（fresh `0xE4B1_*`，pooled 64 模型/配置）：`oracle_cp-raw_cp` recon `+0.727 [+0.689,+0.765]`，pooled Oracle `cn-cp` recon/sample/swap 均跨 0（`-0.005/-0.014/-0.016`）、仅 prior `-0.027 [-0.052,-0.002]`；`p2_lowstride` Oracle 复用 E4.16 种子扫描 800/1600/3200 轮（各 32 模型），`cn-cp` recon/swap 从 `-0.180/-0.218` 收窄到 `-0.018/-0.003` 且 3200 轮五项 CI 全跨 0，说明 `p2` 的 `cn` 掉点以 800 轮欠训练/优化为主，不是 `CondMlp` 结构性失败；边界：固定 32 划分/4 个模型划分、仅 `Cubic123` 模型验证、仅 `p2` Oracle 做 epoch 扫描、固定 2 配置与 800 轮基线，不外推真实 VAE/diffusion/LLM），E4.18 多非线性项目标上的特征选择（同 toy，4 fold × 4 seed × 5 特征集 Raw/OracleOne/OraclePair/SelectedPair/AllTriple × 2 配置 × 16 模型 = 160 模型/目标，fresh `0xE4B2_*`：两共享二次因子的三次目标 `cubic2a/cubic2b`；6 二次 + 4 三次单项式字典逐输出位训练折 OLS 选择，4/4 fold 同时选中 `tri012+tri013`/`tri012+tri023`（SSE `4.733e-30`、次优 `64.0`、单特征秩 6、合并秩 7、Raw 秩 5），SelectedPair 与 OraclePair 逐位一致；OraclePair `cp`/`cn` recon/sample/swap/prior `cubic2a` `0.914/0.852/0.557/0.935` 与 `0.900/0.845/0.564/0.862`、`cubic2b` `0.910/0.875/0.693/0.958` 与 `0.910/0.866/0.606/0.917`；Raw/OracleOne 的 `cp` recon `0.000–0.012` 而 `cn` 补到 `0.857–0.893` 但 swap/prior 低；AllTriple 训练折算子 9 列秩 7、held recon `0.000–0.010`；32 随机划分 pair_ok `127/128`、`126/128`，3 别名 fold 为 `p02` 与真三次项近零并列；边界：固定 toy/两目标/4 fold/2 配置/逐输出独立非嵌套选择，随机划分仅审计选择，未测非共享或更多非线性输出、次数发现与自然数据，不外推真实 VAE/diffusion/LLM），E4.19 四非线性输出位特征选择、联合子集选择与嵌套 LOCO（`nonlin4a`/`nonlin4b` 前 4 位全换成非线性项；10 候选 6 二次+4 三次逐输出独立 OLS 4/4 fold 选中全部真四项且合并设计秩 9，`SelectedInd4` 与 `OracleFour` 逐位一致（`cp`/`cn` recon `0.934/0.924` 与 `0.928/0.902`、prior `0.990/0.973` 与 `0.985/0.950`）；穷举 C(10,4)=210 共享 4 项子集联合选择在固定 4/4 fold 选中训练近零别名（全 16 条件 SSE >100），模型 `SelectedJoint4` held recon 仅 `0.051/0.086` 与 `0.039/0.141`、prior `0.000`；`AllTriple` 列 9 秩 7、held recon `0.000–0.088`；32 随机划分逐输出全 4 命中 `125/128`、`126/128`、alias 3/2 fold，nested=outer 128/128（inner split calls `138/512`、`177/512`），联合命中 `64/128`、`123/128`（`nonlin4a` 65/128 fold 有近零并列）；边界：固定 toy/两目标/4 fold/2 配置，模型仅固定 fold 验证，未做联合嵌套选择/次数发现/自然数据，不外推真实 VAE/diffusion/LLM），E4.20 随机划分别名折模型验证（E4.19 的 4 个预声明随机划分 `[0,8,15,18]`、16 fold/目标，Raw/OracleFour/SelectedInd4/SelectedJoint4 × `cp-b1-d1`/`cn-b1-d1` × 4 划分 × 4 fold × 4 seed = 64 模型/配置、512 模型/目标（共 1024），fresh `0xE4B4_*`；`nonlin4a` 逐输出命中 13/16、联合 2/16，`nonlin4b` 两者 14/16；`nonlin4a` 3 个逐输出别名 fold 上 SelectedInd4-OracleFour recon/sample CI 跨 0、swap cn `-0.216 [-0.429,-0.003]`、prior_valid `-0.396/-0.384` 与 code_prior_cond `-0.397/-0.420` 显著为负，16 fold 汇总仅 prior_valid `-0.074/-0.072` 显著；`nonlin4b` 2 个别名 fold 上 oracle 基线仅 recon `0.03`、prior `0.05`（秩 8），SelectedInd4 recon 局部偏高（cn `+0.289 [+0.009,+0.569]`）但 prior_valid `-0.052/-0.051` 一致下降，16 fold 汇总接近 oracle；联合别名在 `nonlin4a` 14 fold 上 SelectedJoint4-OracleFour recon/sample/swap/prior 全大幅显著下降（recon `-0.336`/`-0.322`，16 fold `-0.294`/`-0.282`），`nonlin4b` 仅 2 个联合别名 fold（cp recon `-0.027` 跨 0、cn `+0.172` 跨 0，仅 prior 约 `-0.05` 显著）；结论：固定 fold 的 SelectedInd4=OracleFour 不能外推随机别名 fold，prior_valid/code_prior_cond 与 swap 更敏感，联合共享子集在 `nonlin4a` 型多别名目标风险最大；边界：仅 4 个按别名位置预声明划分/16 fold/两目标/2 配置/800 轮，别名子组仅 8–12 模型级 t-CI 非总体置信区间，未在全部 128 随机 fold 上跑模型，未做联合嵌套选择/次数发现/自然数据，不外推真实 VAE/diffusion/LLM），以及 E5b 最小三值隐状态宽度与 gauge 商（parity/mod3 max_len4 与 `at_least_two_ones` max_len3：`k_capacity`/`k_sep`/`k_net_le2`、编译层过细化统计、状态重标号编译 9/9 层 gauge 同构、width9 现有网与 width1 compact 网行为商同构但 gauge 不同构）。`--real` 所需 `all-MiniLM-L6-v2` `model.safetensors` 不放进仓库，用 `TRIT_MINILM_SAFETENSORS` 指向本地快照；快照与 SHA256 见结果文档 §0。

## 已做与未做

已做：轨迹提取与穷尽干预（`--trace` / `--intervene`）、Tracr 反向闭环（10 个程序）、
状态爆炸预算（`--budget`）、M3 循环执行（`--trace-cell`），以及 #11 三位数十进制加法
（`--addition`）。

未做（后续里程碑）：

- 括号匹配、Tomita #3；3-bit 二进制加法器（与 #11 的三位数十进制加法是不同夹具）；
- #11 除 Rust 穷举实验外，模型级 Lean 锚点见 `lean/TritFormal/WSPLogicAddition.lean`（行族 / 逐列进位语义；不逐位复刻 21,614 个权重）。
