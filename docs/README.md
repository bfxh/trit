# 文档索引

> **唯一入口。** 仓里每篇文档都必须在这张表里有一行、且至少有一个别的文档指向它。
> 新增、搬迁、改名都要同时改这里——流程见 [specs/DOC-INDEX.md](specs/DOC-INDEX.md)，
> 一篇文档本身怎么写见 [specs/DOCUMENTATION.md](specs/DOCUMENTATION.md)。

## 先读两篇

- [positioning/DESIGN.md](positioning/DESIGN.md)：主库存什么、系统分层、「三进制」在这里指什么。
- [positioning/STATUS.md](positioning/STATUS.md)：四个状态词（跑通 / 实现未测 / 组件 / 否证）的含义与
  举证要求，判定脚本 `scripts/claims_evidence.py`。

## 目录分组

| 目录 | 放什么 | 不放什么 |
|---|---|---|
| `positioning/` | 定位、边界、分层、状态口径、路线图 | 具体读数与实验过程 |
| `reference/` | 组件地图、格式规范、模型卡、素材与容量口径 | 结论性读数（放 `results/`） |
| `results/` | 可复算的读数与结论（含负结果、未证栏） | 只有过程没有结论的日志 |
| `research/` | 研究线（`WSP-*`）的方法、读数、未证栏 | 已进入稳定 API 的能力（写进 crate 文档） |
| `security/` | 威胁模型、红队与防御沙盘、并发与高危政策 | 对真人的定位、攻击反制 |
| `engineering/` | 构建、worktree、更新与运维 | 功能设计 |
| `plans/` | 尚未落地的计划草案（每条都要写「边界」） | 已经落地的能力（挪进 `results/` 或 crate 文档） |
| `specs/` | 写作与治理规范本身 | 任何实验结论 |
| `AGENT-TASKS/` | 可直接派发给外部智能体的任务包（按 `S+/S/A/B/C` 标级） | 需求讨论、过程记录 |
| `YARA-EXPR/` | YARA 完整语义的规范原文与可派发任务卡 | 实现进度与读数（放 `results/`） |
| `review/` | 按日期的评审记录（历史，不改写） | 活跃文档 |

## positioning/ — 定位与边界

| 文档 | 一句话 |
|---|---|
| [DESIGN.md](positioning/DESIGN.md) | 设计与定位：可嵌入、可判红的三值推理底座；系统分层与表示不变量 |
| [SCOPE.md](positioning/SCOPE.md) | 仓库边界：收什么、不收什么（数据 / 二进制 / 跨仓分工） |
| [LAYERS.md](positioning/LAYERS.md) | 新代码归位判据（算子 / 算法 / 学习 / 生产链）+ `scripts/layers.py` |
| [TERNARY-BOUNDARIES.md](positioning/TERNARY-BOUNDARIES.md) | 三进制四类问题不能混谈（A 红利 / B 模拟税 / C 路径依赖 / D 基数无关） |
| [STATUS.md](positioning/STATUS.md) | 状态口径：状态词、读数与复算命令的硬要求 |
| [ROADMAP.md](positioning/ROADMAP.md) | 主库路线图：该搬进 / 该新开 / 该搬出 |

## reference/ — 组件、格式与口径

| 文档 | 一句话 |
|---|---|
| [ATLAS.md](reference/ATLAS.md) | 组件地图：前端 / 后端 / 语义层 / 横切工具 |
| [GPU-DEVICE-ID-MULTIVALUE.md](reference/GPU-DEVICE-ID-MULTIVALUE.md) | GPU 设备识别（跨后端去重 / 稳定指纹 / JSON）与多值内核（Belnap FOUR / K3 / 二值 / MV 链） |
| [GPU-MODEL-TOOLCHAIN-MAP.md](reference/GPU-MODEL-TOOLCHAIN-MAP.md) | GPU / 模型工程工具链对照图：Python 生态 → 本仓权威产物、成熟度、缺口与突破想法 |
| [TERNARY-TOOLCHAIN.md](reference/TERNARY-TOOLCHAIN.md) | 三进制构建工具链（TTIR → TRB2）的定位、论文依据与边界 |
| [TTX.md](reference/TTX.md) | TTX 三进制资产容器格式的竞争力定位与规范 |
| [MODEL-CARD.md](reference/MODEL-CARD.md) | 部件平面头（`trit-parts`）的模型卡：口径、读数、边界 |
| [DATASETS.md](reference/DATASETS.md) | 训练素材清单与可访问性实测 |
| [CAPACITY.md](reference/CAPACITY.md) | RAM / 显存 / CPU / GPU 容量预测与防爆设计 |
| [CALIBRATION.md](reference/CALIBRATION.md) | N1 校准工作手册（真实样本批次作业指导） |
| [N1-ARM64-CALIBRATION.md](reference/N1-ARM64-CALIBRATION.md) | N1 校准：真实 ARM64 PE 上的交叉引用读数 |
| [AGENT-DATA.md](reference/AGENT-DATA.md) | 智能体/语言数据质量门 M0–M2 与数据卡判据 |
| [CODEBASE-DATA.md](reference/CODEBASE-DATA.md) | 大型代码库数据：RepoUnit、依赖图、仓库级质量门 |
| [REPO-SCAN.md](reference/REPO-SCAN.md) | 本地代码库全量扫描读数：依赖图、测试关联、去重、上下文 |
| [PROVE-MODN.md](reference/PROVE-MODN.md) | `prove --mod-n`：模展开后端的界、互素要求、证书格式（含 `--cert-digest` 只存摘要）与 345 次上限 |
| [PROVE-NORMALIZE.md](reference/PROVE-NORMALIZE.md) | `prove --normalize`：有理函数规范形、多变量 GCD、证书字段与边界 |
| [TRACE-BACKENDS.md](TRACE-BACKENDS.md) | 轨迹后端：JSONL 或 trit-db 的取舍与迁移 |

## results/ — 读数与结论

| 文档 | 一句话 |
|---|---|
| [RESULTS.md](results/RESULTS.md) | 结果总目录（自动生成）：各族读到哪一步 |
| [SCORECARD.md](reference/SCORECARD.md) | 三值算子成绩单（自动生成）：带机器指纹的内存墙读数与复算命令 |
| [TEST-MATRIX.md](TEST-MATRIX.md) | 测试扩面：为什么是这些格子（四 crate 补测的读数与判据） |
| [DEPTH-RESULTS.md](results/DEPTH-RESULTS.md) | 深度头结果（自动生成） |
| [PARTS-RESULTS.md](results/PARTS-RESULTS.md) | 部件头结果（自动生成） |
| [TEXTURE-RESULTS.md](results/TEXTURE-RESULTS.md) | 纹理容器结果（自动生成） |
| [EXTRACT-RESULTS.md](results/EXTRACT-RESULTS.md) | 提取结果（自动生成） |
| [WSP3-RESULTS.md](results/WSP3-RESULTS.md) | WSP3（RLE 二级压缩）在真实 MiniLM 上的实测：无收益 |
| [WSP-E2E-RESULTS.md](results/WSP-E2E-RESULTS.md) | 真实模型端到端 bias 读数（all-MiniLM-L6-v2 第 0 层） |
| [WSP-STS.md](results/WSP-STS.md) | 真句向量（STS 风格 pair）上的编辑集门禁 |
| [WSP-STS-BENCH.md](results/WSP-STS-BENCH.md) | 真实 STS benchmark（1,379 行）上的编辑集门禁 |
| [WSP-STS-TUNED.md](results/WSP-STS-TUNED.md) | 真实 tuned 权重（非合成 Δ）上的编辑集门禁 |
| [LESSONS.md](results/LESSONS.md) | 经验与负结果（先读这篇再谈优化） |
| [COUNT-EVOLUTION.md](COUNT-EVOLUTION.md) | 变量序进化 × 随机 3-SAT 计数的同预算消融（负结果：1.17× 读数属噪声） |

## research/ — 研究线（WSP 权重空间编程 + 扫描线）

| 文档 | 一句话 |
|---|---|
| [MDD-VS-BDD.md](research/MDD-VS-BDD.md) | 三值原生 MDD vs 双轨 BDD 同函数族对撞：节点数 / 耗时读数 + 负结果 |
| [MDD-VS-BDD-ROUND2.md](research/MDD-VS-BDD-ROUND2.md) | 公平口径重测（完整三值函数 + 四种序 + Ł3/B3 + 等价/反例）、3^n vs 4^n 指数墙量化、radix 3/9/27 扫参 |
| [TRIT-MOD3-DEGREE.md](research/TRIT-MOD3-DEGREE.md) | 和 mod 3 谓词的 F₂ ANF 满次数 2n + 指数稠密 vs F₃ 二次式（Lean 定理与 n≤4 复算） |
| [TRIT-PARITY.md](research/TRIT-PARITY.md) | 合法域模三和：线性探针 1 次、自适应 XOR 恰 n+1 次、固定 XOR 恰 2n 次、随机下界与进位实现 |
| [TRIT-LINEAR.md](research/TRIT-LINEAR.md) | 任意非零权重 F₃ 线性式：坐标缩放双射搬运精确界，覆盖校验行/线性草图 |
| [TRIT-CPU.md](research/TRIT-CPU.md) | 加权 F₃ 线性式的 CPU 可落地性：Golay 伴随式 6+5 分块查表 7.3×，流式预打包位平面 4.5× / 现场打包 0.14× 负结果 |
| [TRIT-FRAME.md](research/TRIT-FRAME.md) | ECC 帧路径端到端：checksum 预计算权重 + 十六进制快路径，Golay 413 B encode 3.26× / decode 1.78× / 合计 2.68×（校验和单项 encode ≈1.18× / decode ≈1.64×） |
| [TRIT-PACKED-F3.md](research/TRIT-PACKED-F3.md) | 帧解码直吃 tryte/双平面（G11/H13/H41 413 B decode 2.16×/4.03×/7.49×）+ `TriVec` F₃ 线性接口（mdd_mod3 4.63×、f3_sketch 5.21× 标量 / 4.38× 2-bit LUT） |
| [TRIT-NATIVE-MACHINE.md](research/TRIT-NATIVE-MACHINE.md) | NTVM-1 原生三值向量执行模型：文本汇编/反汇编与 `native asm/disasm/run` CLI、完整 Lean 状态/编解码证明与 Rust 黄金向量 `decide` 对齐；对布尔双轨 VM 1.76×/1.80×，对直接编译标量 0.41×/0.49× 边界 |
| [TRYTE-LUT-COMPARISON.md](research/TRYTE-LUT-COMPARISON.md) | tryte 整表/拆表的建表、查表及完整 GEMV 分测，局部性对照与 L1 未证边界 |
| [AFFINITY-COMPARISON.md](research/AFFINITY-COMPARISON.md) | P/E 绑核与优先级对照：16/24 线程崩盘归因（调度/抢占 × 自旋屏障） |
| [WSP-RESEARCH-ROADMAP.md](research/WSP-RESEARCH-ROADMAP.md) | 权重空间编程的论文地图、技术树（L0–L7）与任务清单 |
| [WSP-INTERNAL-LOGIC.md](research/WSP-INTERNAL-LOGIC.md) | 从「读特征」升级到「读程序」：最小自动机提取、轨迹承重、Tracr 反向闭环的判据与 M0 |
| [WSP-INTERNAL-LOGIC-RESULTS.md](research/WSP-INTERNAL-LOGIC-RESULTS.md) | M0 读数：三值网络 → 最小 DFA 的提取与参考对拍（DIFF=0，7/7 状态） |
| [WSP-LATENT-SPACE.md](research/WSP-LATENT-SPACE.md) | 权重神经网络的隐空间：参数/激活/轨迹/编辑/行为/生成/INR/未观测域八类对象与实验设计（含 E4.13–E4.20 特征可线性化、特征选择、四三次项 fold 别名/嵌套选择、fold 划分敏感性与折划分随机化/`p3` inner 并列归因/`p2` epoch 诊断、多非线性项目标与四非线性输出位联合/嵌套选择、随机划分别名折模型验证边界） |
| [WSP-LATENT-SPACE-RESULTS.md](research/WSP-LATENT-SPACE-RESULTS.md) | E1–E5 隐空间实验读数（含 E4.6/E4.7/E4.8/E4.9/E4.10/E4.11/E4.12/E4.13/E4.14/E4.15/E4.16/E4.17/E4.18/E4.19/E4.20/E5b）：QAT/MiniLM 残差侧车与随机方向对照、激活 census、任务向量随机基线、训练小网络与真冲突任务对（弱 2/3 层混合 base、3 层三比特多数强 base、匹配冲突随机对照）、固定几何真值表语义距离控制、离散生成 toy、可训练生成器、4 fold × 4 seed 未见条件泛化、16 条件 × 27 码 × 3 输出规模/低秩交互外推与公平预算拼接 MLP 复测、E4.5 连续随机条件 VAE、E4.6 采样/先验缺口扫描（β 扫描与条件先验，负结果）、E4.7 离散 mode 码本 + 连续残差混合 latent（K/R/β 7 配置，提升 recon/sample/swap 但先验缺口未闭合）、E4.8 先验缺口归因与 mode 条件残差先验（5 配置，残差先验 mismatch 为主、条件均值不闭合、残差 KL×2 以坍缩换 prior）、E4.9 先验缺口修复（7 配置 × 800 轮：分离式 per-mode 解码器 + mode 位自监督 + 条件-模式先验均值 + 先验样本去噪；recon/sample/swap/prior 达 `0.930/0.923/0.888/0.967`，残差未坍缩）、E4.10 非仿射结构/新种子外推（10 配置 × dev/fresh 两 16 模型家族：二次非线性目标 + raw/Cycle/Quadratic 特征；dev 精确复现 E4.9，fresh 上最优仍 `0.893/0.879/0.886/0.949`，二次目标 `quad-cycle-best` 达 `0.900/0.896/0.852/0.941`，全二次特征秩亏 held recon 仅 `0.312`）、E4.11 嵌套选择/超参泄漏检验（2 任务 × 8 候选 × 4 外层 fold × 12 留一条件 inner fold × 2 inner seed，每任务 896 模型；Affine nested `0.869/0.854/0.846/0.883` vs fixed_best `0.908/0.896/0.896/0.939` vs fixed_p0 `0.719/0.690/0.660/0.768`；Quadratic nested `0.871/0.869/0.867/0.905` vs fixed_best `0.898/0.893/0.897/0.933` vs fixed_p0 `0.084/0.082/0.075/0.146`；8/8 外层选择取 `bits_aux=1.5`，固定最优读数有乐观偏差、prior/denoise 选择不稳）、E4.12 非线性条件残差先验（2 任务 × 5 配置 × 4 fold × 4 seed = 160 模型：零先验、线性 CondMode、16 隐层 tanh MLP 的 per-mode 均值 + 对角 log 方差高斯先验，denoise 关/开；`cp-b1-d1`/`p0-b1-d1` 逐位复现 E4.10 dev；Affine `cn-b1-d1` `0.902/0.896/0.890/0.935` vs `cp-b1-d1` `0.930/0.923/0.888/0.967`，Quadratic `0.900/0.894/0.901/0.923` vs `0.900/0.896/0.852/0.941`，`cn_d1-cp_d1` 全 CI 跨 0；无 denoise 也无显著收益；denoise 对 `cn` 仍显著提升 swap（Affine `+0.243`、Quadratic `+0.273`），`cn` 先验/后验方差饱和到 `2.718`、active_res 降到 `0.69/4` 与 `0.56/4`，本 toy 上线性条件先验均值已足够、单隐层 MLP 未带来额外收益）、E4.13 特征可线性化对照（同 toy，Raw 与追加 `c0c1c2` 的 Triple 特征 × 5 配置 × 4 fold × 4 seed = 160 模型；三次双射目标；Raw 上 `cp-b1-d1` recon/prior `0.055/0.067`、`cn-b1-d1` `0.896/0.918`，`cn_d1-cp_d1` `+0.842/+0.851` 且 CI 不跨 0；Triple 上 `cp-b1-d1` `0.924/0.965`、`cn-b1-d1` `0.934/0.952`，`cn_d1-cp_d1` 五项 CI 全跨 0；表明 E4.12 零增益是任务在给定特征下线性可分，特征缺失立方项时 CondMLP 补足缺口）、E4.14 三次特征选择与全三次特征秩亏对照（同 toy，Cubic 目标下在 6 二次 + 4 三次单项式字典上按训练折 y0 OLS 残差选择；4 特征集 × 2 配置 × 4 fold × 4 seed = 128 模型；4/4 fold 选中 `tri012`、Selected 与 oracle Triple 逐位一致（`cp` `0.924/0.897/0.646/0.965`、`cn` `0.934/0.917/0.706/0.952`），Raw 复现 E4.13；AllTriple 在 12 条件训练折列 9 秩 7，recon_seen `0.896/0.895` 而 held recon 崩至 `0.006/0.000`、相对 oracle `-0.918/-0.934`）、E4.15 四个三次单项式目标的 fold 别名审计与嵌套选择（11 候选字典上 outer OLS 与 12 留一条件 nested LOCO；`tri012/tri013/tri023` 的 outer/nested 都 12/12 选中正确项、设计秩 5→6、Oracle 上 `cp` recon `0.910–0.945` 且 `cn-cp` 五项 CI 全跨 0；`tri123` 因每个 12 条件训练折上 Raw 仿射已精确别名 `c1c2c3`，outer/nested 均选 raw、设计秩 5 而全 16 秩 6，Oracle held recon 仍仅 `0.012–0.018`）、E4.16 fold 划分敏感性（四种平衡划分 `p0_coset/p1_highblock/p2_lowstride/p3_mixed` 下仅 `p0` 别名 `tri123`，其余三种划分四目标 outer/nested 都选中对应三次项且设计秩 5→6；`Cubic123` Oracle `cp` held recon `0.898–0.926`、`oracle_cp-raw_cp` recon `+0.893/+0.438/+0.848`，Raw `cn` 也学到 `0.898/0.756/0.918`）、E4.17 折划分随机化与 inner 并列归因/`p2` epoch 诊断（32 个固定随机平衡 4-fold 划分 × 四目标：outer/nested `127/128/127/127`、nested=outer 512/512、3/512 fold 出现二次项 `p02/p13` 与真三次项并列且设计秩 6；`p3_mixed` 18/192 inner 近零并列（3 个 all11 + 15 个二项并列）；4 随机划分 256 模型 pooled Oracle `cn-cp` recon `-0.005 [-0.033,+0.023]`、`oracle_cp-raw_cp` `+0.727 [+0.689,+0.765]`；`p2_lowstride` Oracle 800→3200 轮 `cn-cp` recon/swap `-0.180/-0.218`→`-0.018/-0.003` 且五项 CI 全跨 0）、E4.18 多非线性项目标上的特征选择（两共享二次因子的三次目标 `cubic2a/cubic2b`；6 二次 + 4 三次单项式字典逐输出位训练折 OLS 选择；4/4 fold 同时选中两真三次项且合并设计秩 7，SelectedPair 与 OraclePair 逐位一致；OraclePair `cp` recon/prior `0.914/0.935` 与 `0.910/0.958`，Raw/OracleOne 的 `cp` 近零而 `cn` 补非线性缺口；AllTriple 训练折算子 9 列秩 7、held recon `0.000–0.010`；32 随机划分 pair_ok `127/128`、`126/128`，3 个别名 fold 均为 `p02` 与真三次项近零并列）、E4.19 四非线性输出位特征选择、联合子集选择与嵌套 LOCO（`nonlin4a`/`nonlin4b` 前 4 位全换成非线性项；10 候选逐输出独立 OLS 4/4 fold 选中全部真四项且合并秩 9，`SelectedInd4` 与 `OracleFour` 一致（`cp`/`cn` recon `0.934/0.924`、`0.928/0.902`）；穷举 C(10,4)=210 共享 4 项子集在固定 4/4 fold 选中近零别名、模型 `SelectedJoint4` held recon 仅 `0.039–0.141`；`AllTriple` 列 9 秩 7、held recon `0.000–0.088`；32 随机划分逐输出命中 `125/128`、`126/128`，nested=outer 128/128，联合仅 `64/128`、`123/128`）、E4.20 随机划分别名折模型验证（预声明划分 `[0,8,15,18]`、16 fold/目标，Raw/OracleFour/SelectedInd4/SelectedJoint4 × `cp-b1-d1`/`cn-b1-d1` × 4 fold × 4 seed = 1024 模型；`nonlin4a` 3 个逐输出别名 fold 上 SelectedInd4-OracleFour recon/sample CI 跨 0 但 cn swap `-0.216`、prior_valid `-0.396/-0.384` 显著为负，16 fold 汇总仅 prior_valid `-0.074/-0.072` 显著；`nonlin4b` 2 个别名 fold oracle 基线仅 recon `0.03`、prior `0.05`，SelectedInd4 重建局部偏高但 prior_valid 约 `-0.05` 一致下降；联合别名在 `nonlin4a` 14 fold 上 recon/sample/swap/prior 全大幅显著下降（16 fold SelectedJoint4 recon `-0.294/-0.282`），`nonlin4b` 2 个联合别名 fold 仅 prior 显著）、E5 隐藏状态商空间审计（碰撞/交叠块/最小 DFA 与进位参考）、E5b 最小三值隐状态宽度与 gauge 商比较（声明搜索类内枚举与行为商/紧凑网对照，含 CI） |
| [WSP-LIMITS.md](research/WSP-LIMITS.md) | `trit-wspace` 未证栏汇总（每条给来源与补证所需） |
| [WSP-BRANCH-MAP.md](research/WSP-BRANCH-MAP.md) | WSP 分支盘点、归档 refs 与恢复方式 |
| [RADIX-TUNING.md](research/RADIX-TUNING.md) | 进制调参：LSD 排序默认 11 bit、倾斜/重复分布用 std、固定扇出 trie 默认 k=4、ART/Patricia 稀疏对照（1M ART 反超 dense4 且省内存） |
| [WSP-FORMALIZATION-GUARDRAILS.md](research/WSP-FORMALIZATION-GUARDRAILS.md) | WSP 形式化问题登记、已知坑与绕过模式 |
| [WSP-SESSION-INDEX.md](research/WSP-SESSION-INDEX.md) | WSP 相关豆包会话索引与不要重复踩的结论 |
| [MCP-HARDENING.md](research/MCP-HARDENING.md) | MCP 工具面硬化：验证分层、结构化错误、引用缓存、指标、并发与边界 |
| [MCP-PERF.md](research/MCP-PERF.md) | MCP 性能读数：单次评估、引用复用、顺序 vs 并发 stdio |
| [MCP-CLIENT.md](research/MCP-CLIENT.md) | MCP 接入：客户端配置、`--print-config`、真实进程 stdio 冒烟十项 |
| [WSP-E2E-REAL-ACT.md](research/WSP-E2E-REAL-ACT.md) | 真实激活校准：MiniLM 第 0 层三段的随机 vs 真实输入对照 |
| [WSP-BERT6-RESULTS.md](research/WSP-BERT6-RESULTS.md) | MiniLM 完整 6 层：f32 对照与三值线性权重（随机输入方向翻转） |
| [WSP-ALT.md](research/WSP-ALT.md) | MXQ 之外的替代路线：BIAS/SCALE 负结果、BUDGET 同字节结果、ROTATE 与排序 |
| [WSP-MXQ-PLAN.md](research/WSP-MXQ-PLAN.md) | 字节预算内的层内混合位宽：group 3/4/5 分配器设计 |
| [WSP-BUDGET-RESULTS.md](research/WSP-BUDGET-RESULTS.md) | 同字节预算分配：L12 int3 上 Spearman +0.0048，Pearson 不显著 |
| [WSP-BLOCK-INDEX.md](research/WSP-BLOCK-INDEX.md) | WSP2 块索引与随机访问 |
| [WSP-WRITE-LOCK.md](research/WSP-WRITE-LOCK.md) | CLI 并发写锁（`--out` / `--log` 分发前加锁） |
| [WSP-TILE-EDIT.md](research/WSP-TILE-EDIT.md) | WSP1 tile 编辑：任意矩形块的事务编辑与审计 |
| [WSP-MODEL-PACK.md](research/WSP-MODEL-PACK.md) | 整模型批量容器 WSPM |
| [WSP-BOUND.md](research/WSP-BOUND.md) | `repair` 上界：候选空间内最少改几个 trit 能达成 edit 集 |
| [WSP-CERTIFY.md](research/WSP-CERTIFY.md) | `certify`：保持集副作用证书 |
| [WSP-EDITSET.md](research/WSP-EDITSET.md) | 编辑集门禁：真实 384 维输入上的达成率 / 破坏率 |
| [WSP-FFN.md](research/WSP-FFN.md) | 两层 FFN 上的编辑集门禁（单层表达力上限） |
| [WSP-ALIGNED.md](research/WSP-ALIGNED.md) | 阈值对齐后的单层 / 两层对照 |
| [WSP-REPAIR.md](research/WSP-REPAIR.md) | `repair` 路线尝试：修复已知错误样本（负结果） |
| [WSP-TIES.md](research/WSP-TIES.md) | `task-merge --trim`：TIES 的裁剪步骤 |
| [WSP-LEARNED-PROPOSER.md](research/WSP-LEARNED-PROPOSER.md) | 学习式单点编辑提议器 |
| [WSP-GRADIENT-PROPOSER.md](research/WSP-GRADIENT-PROPOSER.md) | 从手工特征到梯度提议器 |
| [WSP-RL-PROPOSER.md](research/WSP-RL-PROPOSER.md) | 强化学习多步编辑提议器（REINFORCE；两处破坏 3/8 vs 监督 1/8） |
| [WSP-RL-SUITE.md](research/WSP-RL-SUITE.md) | 跨任务强化学习提议器：共享策略 + 全候选预筛束搜索（32×256 同宽/宽均 8/8 零失配，无需逐任务训练） |
| [WSP-REAL-STS-TASK-LOOP.md](research/WSP-REAL-STS-TASK-LOOP.md) | 真实 MiniLM STS 任务闭环：三值 query 层编辑 + 保持集证书；含共享 RL 策略预筛/束搜索对照、保持集硬约束（train-safe 与全量 oracle）、train 内 K 折交叉验证、保持集软惩罚/分级 margin 风险评分、终态零回归与跨数据集/跨切分外部审计、统一精确阈值判定与仅偏置/双坐标/非三值线性微调基线对照、held-out 泛化专项（对称 margin/官方 STS-B 切分/负结果）、逐对显著性检验与 10 seed 复核、结构化行级编辑与 train+validation 监督负结果、低秩结构编辑（连续松弛+行 absmean 三值投影，10 seed validation/test 显著改善）、块对角低秩结构编辑（G=4,r=8，6,144 参数/10.15% trit 改动，10 seed validation/test 均 10/10 改善）、外部未触碰预注册确认（STS12/STS13 test：block 10/10 seed 改善，STS12 平均 +35.0 对，STS13 平均 +45.2 对；lowrank 10/10 seed 改善，平均 +127.3/+109.6 对）、阈值敏感性与 train 校准探索（`--eval-thresholds`：0.20–0.55 四组仍 10/10 seed 改善，网格峰值 +127.3/+318.9/+111.6/+207.8 对，train 选阈值配对仍 10/10 但绝对收益混合）、阈值细网格/多重比较/嵌套 CV 审计（0.20–0.80 步长 0.01：四个峰值 +127.3/+318.9/+114.1/+207.8 对，Holm 无阈值显著、exact sign-flip maxT p=0.00195；官方 STS-B train 5×3 嵌套 CV 3 seed：固定 0.5 OOF 差 +128.3/+180.0 收窄至嵌套阈值 +28.0/+48.7，train 阈值约 0.56–0.58 受 positive 24.5% 先验主导）、先验稳健阈值校准探索（未触碰 STS14/STS15：fixed 0.5 四组 10/10 正向，block +118.1/+33.9、lowrank +340.4/+106.6；`train_balanced` 提高 balanced accuracy 但常牺牲原始 wrong；`platt_train` Brier 改善、ECE 混合；朴素 Saerens EM 先验估计 0.075–0.225 远低于真实 0.227–0.296，不能解决先验漂移）、跨 backbone 复验（`all-MiniLM-L12-v2`，STS14/STS15 fixed 0.5 四组仍 10/10 正向：block +148.8/+46.9、lowrank +350.4/+131.5；阈值规则与 EM 失败模式同向复现；因标签已暴露仅作跨模型方向复验，非未触碰确认）、跨模型家族复验（`BAAI/bge-small-en-v1.5`，官方 CLS pooling：STS14/STS15 fixed 0.5 四组仍 10/10 正向，block +117.2/+109.7、lowrank +291.8/+166.4；但 fixed 0.5 的 balanced accuracy 三组下降、仅 STS14 lowrank 略升；阈值规则与 EM 失败模式同向，标签已暴露仅作方向复验）、未触碰 STS16 三模型 + 先验稳健规则复验（fixed 0.5 六组全正但幅度远小于 STS14/STS15，balanced accuracy 五降一微升；`platt_quantile`/`bootstrap_balanced` 未同时改善 raw wrong 与 balanced accuracy）、逐对显著性/FWER 审计（fixed 0.5 12 组 pair-level 置换经 Holm 全部显著，5 规则×12 组次家族 Holm 57/60、BH 58/60；跨模型配对排序随数据集/方法翻转）、同模型 BGE mean vs CLS pooling 消融（mean fixed 0.5 raw wrong 改善四组均更大但主要来自更差 baseline，final wrong 三组仍高于 CLS；两种 pooling 的 balanced accuracy 均三降一微升）、类别均衡正配对加权（`--positive-weight` 3.0889，STS16 60 runs：lowrank 三模型 final wrong 再降 +3.3/+4.3/+8.0、balanced +0.0057/+0.0048/+0.0085，block 基本无效；BGE lowrank balanced 仍低于 baseline）、层源扫描（L6 block layer 0/1/3/5：raw wrong 改善 +5.5/+3.7/+12.1/+4.2，layer 3 10/10 但 final wrong 202.9 仍高于 layer 0 的 201.5，layer 5 final 194.8 最低但 baseline 也最低）、多层 query 坐标下降编辑（L6 0→3 block 10 seeds 相对自身基线 +17.8 但堆叠拉坏 baseline，final 293.2 远差于单层 201.5，负结果）、STS14/STS15 跨 backbone 回测（L6/L12/BGE：layer 3 block raw wrong 六组均 10/10 改善但相对 layer 0 的 final/balanced 不跨 backbone 稳定；加权 lowrank 相对未加权 6/6 组 final wrong 少 23.9–49.7、balanced +0.0196–0.0268，六组 final balanced 均高于自身 baseline）、基线保持残差多层编辑（`[Q0, residual_zero]` 与单层 baseline 逐对一致；L6 STS16 10 seeds fixed 0.5 仍负：block 207.0→239.2、lowrank 207.0→213.2，残差层改动 23.1%/69.1% 且训练集过拟合，负结果）；残差尾层硬改动预算预注册（只保留残差层 top-10% trit 改动 14,745 个：block 207.0→237.3、lowrank 207.0→222.0，仍 0/10 优于单层 layer 0，训练集记忆未消失，负结果）、真实 Transformer 中间隐藏态前向预注册（layer 3 query 真实输入隐藏态训练 + 替换 layer 3 query 三值矩阵跑真实 layer 3..5：lowrank 真实前向 237.0→234.1（+2.9，8/1/1，p=0.0391），block 237.0→239.0（−2.0，1/0/9，p=0.0215）；学生端改善远大于真实前向，探索性）、真实 Transformer 前向的 STS14/STS15 外部回测（冻结 §27 layer 3 query 20 个三值矩阵：STS14 block 896→905.1（−9.1，0/0/10）、lowrank +1.1（5/0/5）；STS15 block 442→440.7（+1.3，8/1/1）、lowrank −0.1（4/1/5）；lowrank 未跨数据集复现，block 方向翻转，探索性）、真实 Transformer 前向其他层扫描（layer 0/1/3/5，各层各自冻结阈值：STS16 上 layer 0/1/5 block 均 10/10 退化（−4.6/−1.5/−3.0），低秩 0.0/−0.8/−4.4；仅 layer 3 lowrank +2.9 未跨数据集复现，layer 5 三数据集一致负向（STS15 block −18.8、lowrank −20.6）；未发现稳定可迁移层，探索性）、跨 backbone 真实前向末层验证（L12 mean pooling / BGE CLS pooling 的 layer 11 query：L12 STS16 block Δwrong −2.2、lowrank −2.8，STS14 −11.9/−17.1，STS15 −12.3/−7.9；BGE STS16 −5.8/−4.8，STS14 −6.7/−2.5，STS15 −8.0/−7.8；12 组中 11 组 10/10 退化，末层负效应跨 backbone 复现，探索性）、真实 attention 内 Q/K/V/O 联合三值结构编辑（L6 layer 3 四矩阵联合 block/lowrank 真实 block 局部训练 + layers 3..5 真实前向：STS16 block Δwrong −31.3、lowrank −45.6，STS14 −53.4/−74.5，STS15 −58.4/−77.8；6 组全 0/0/10 退化，fixed 0.5 虽改善但 balanced 与正例率下降，探索性负结果）、全模型三值化基线与真实端到端反传（6 层 36 个 Linear 全三值化零样本：f32 wrong 219/875/411→all 247/920/453、balanced 下降；§31 layer 3 QKVO baseline 改真实 layers 3..5 最终句向量反传：冻结 T=0.89 时 6 组 0/0/10 退化，但 post-hoc train 阈值校准后 lowrank 阈值均值 0.835、STS16/14/15 10/10 改善 Δwrong +10.8/+66.4/+44.6、balanced +0.0173/+0.0276/+0.0296，block 仍不稳，探索性正结果）、未触碰 STS17/STS22 每模型 train 阈值校准预注册复验（§32 冻结矩阵与 20 个 train 校准阈值直接用于 `mteb/sts17-crosslingual-sts` en-en 250 对与 `mteb/sts22-crosslingual-sts` en 197 对：主终点 STS17 lowrank 校准 Δwrong −0.7（CI [−1.7,0.2]，p=0.73，3/2/5）预注册失败，STS22 重复集 lowrank +0.7 不显著、block −3.8；同阈值 baseline 对照 4/4 组 0/0/10 退化（−5.6/−6.2/−9.8/−17.5），冻结 0.89 仍 6/6 退化；§32 校准增益不外推，探索性负结果）、未触碰 STS17/STS22/BIOSSES 全模型三值化零样本口径预注册复验（§32.1 的 36 矩阵 row-absmean 四组态按冻结阈值 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93 在 §33 三数据集全 6 层前向：主终点 STS17 all vs f32 Δwrong +7（CI [−3,17]，McNemar p=0.25）未达；`all` Pearson/Spearman 三数据集一致显著下降 0.8802→0.7795 / 0.6721→0.3975 / 0.8442→0.6227，attn/ffn wrong 与 f32 无显著差但相关性同样更低；STS22 冻结阈值下 all/attn wrong 反而显著更低（−14/−11）属工作点效应、oracle 阈值下 f32 仍最优）、真正未触碰 MTEB Pair Classification 三集全模型三值化零样本复验（§32.1 四组态冻结阈值 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93 搬到 `mteb/twittersemeval2015-pairclassification` 16,777 对、`mteb/twitterurlcorpus-pairclassification` 51,534 对、`mteb/sprintduplicatequestions-pairclassification` 101,000 对，阈值无关 AP/ROC-AUC：主终点 tse2015 ΔAP(f32−all) +0.0567（0.6786→0.6218，CI [0.0445,0.0689]）达判据；三集 `all` AP 退化全部显著 +0.0567/+0.0441/+0.1376，attn/ffn 亦一致显著退化；oracle 网格 best acc/F1 三集仍 f32 最优）、学习式行 scale 修补全模型三值化零样本损失（§32.1 `all` 冻结 trit、36 个 encoder Linear 的 20,736 个行 scale 在 STS-B train 上 `MSE(cos, score/5)` 训 10 seed；零样本主终点 tse2015 ΔAP_rec −0.0036（0.6218→0.6183，CI [−0.0053,−0.0019]，p=0.0215）未达判据；urlcorpus / sprint AP +0.0268 / +0.1155 回收 61% / 84%（10/10 seed），STS 三集 Pearson 回收 53–59%，三集 AP/AUC/Pearson 仍均低于 f32）、学习式行 scale 目标函数检验（同 §36 参数化/数据/优化，只换 pair margin logistic：零样本主终点 tse2015 ΔAP_rec −0.0909（0.6218→0.5310，CI [−0.0928,−0.0888]，0/10 改善）强负，urlcorpus −0.0195、sprint +0.0189（回收 14%），STS17 Pearson 降、STS22/BIOSSES 持平；全部 6 集低于 §36 MSE 臂）、小代码模型前端能力删除（Qwen2.5-Coder-0.5B：LoRA-NPO 48 步达主终点 ΔNLL_F +0.0461、选择性 +0.0359，但后端 +0.0103 亦显著且 10 步再学习回收 48%；前端校准行消融 g≈1.02 无区分度、5% 行置零全域崩塌 PPL ×200–1700，随机对照同样崩塌，heal 仅小幅回升，负结果）；§39 Arm A 强化扫描（KL 锚定 × 保留权重 λ_r × 步数 48/96 + 生成级评测）：comb 主终点未达（5 个布尔子判据 4 个满足，仅通用 ΔNLL_G +0.01464 CI 上界 0.01893 > 0.01124），ΔNLL_F +0.00689 / 选择性 +0.01112 / ΔNLL_R −0.00423 / recovery −0.111；k1（KL 1.0）把 ΔF/ΔR/ΔG 同压至 §38 的 0.55×/0.23×/0.40×；r4（λ_r 4.0）ΔR≈0、ΔG +0.01071 仍显著且 recovery 0.104（少量遗忘几乎不可逆）；r025（λ_r 0.25）放大遗忘 3.26× 且 R/G 同步放大 5.85×/3.86×；s96（96 步）放大遗忘 1.52× 且 recovery 0.235；生成级 16 块/组仅 r025 的 F_gen 显著退化（acc −0.100）且 R_gen nED +0.037 显著变差，其余 CI 跨 0）；§40 delta 可生成性检验（6 个 LoRA 遗忘 update：公共均值能量 0.7405、居中 PCA 3 个 PC 覆盖 94.2%，但留一仿射线性探针 6 条件仅 b0 过 cos ≥ 0.9 且 r ≤ 0.5，未达主终点；样本内仿射残差 0.09–0.27；预测 delta 端到端 ΔNLL_F CI 下界全 > 0 但只复现平均遗忘强度，comb 预测为真值 4.0×、r025 仅 0.73×，18 格符号一致 16/18）；§41 插值区 delta 生成检验（两个新超参中点 m2 = λ_r 2、k05 = λ_kl 0.5 真实训练：6 点仿射预测 delta 2/2 过门，cos 0.9805 / 0.9831、r 0.2025 / 0.1977；预测适配器端到端 6/6 符号一致、F/G 相对误差 ≤ 26%；两新点按 §39 四门口径不过附带损伤门；8 点 PCA 仍 3 维）；§42 插值生成器泛化与外推边界（二维内部点 t3 过门：8 点池仿射预测 cos 0.9864 / r 0.1725，端到端 F/G 相对误差 16%/8%、R 71%；外推点 e8（λ_r=8）delta 级过门 0.9393/0.43 但端到端不保真：F 3.0×、R 错号；8 点留一 5/8 过门；10 点 PCA 仍 k90=3）；§43 步数轴插值点 s72 与 λ_kl 外推点 k2（10 点池仿射预测：s72 主终点过门 cos 0.9565 / r 0.2971，三轴补齐；k2 描述性 cos 0.9204 / r 0.4352 且端到端准，k2 真实臂与预测适配器都过 §39 前三门（描述性，未做再学习），ΔG 0.00556 比 k1 低 38%；10 点留一 7/10；12 点 PCA k90=4）；§44 k2 再学习 recovery 结算与 λ_kl=3 外推点 k3（k3 12 点池仿射预测主终点过门 cos 0.9471 / r 0.3598，真实与预测适配器都过 §39 前三门，端到端 3/3 符号一致，ΔG 0.00478 再降 14%；k2 真实/预测 recovery 0.574 / 0.642 均 > 0.48，§39 第四门不过、无臂过全四门；12 点留一 10/12；13 点 PCA k90=4）；§45 λ_kl–λ_r 平面特征中点 mk（λ_kl=0.5、λ_r=2.0、48 步，k1–r4 特征中点）作为 §39 四门全过的首个候选：主终点未达——recovery 0.357 ✓、ΔR 0.00083 ✓、ΔF +0.01889 ✓、选择性 +0.01806 ✓，但 ΔG +0.01121 CI 上界 0.01472 > 0.01124 不过；13 点池仿射生成 mk cos 0.9837 / r 0.1915，生成适配器 recovery 0.402 ✓ 但同样差 ΔG 上界（0.01364）；13 点留一 11/13；14 点 PCA k90=4）；§46 预测器在环的 G 门定向筛选（4 个 λ_kl×λ_r 候选 k1r2/k2r2/k1r4/k05r4 先由 14 点池仿射生成预测适配器 + 预测再学习，按预注册规则选 k2r2；主终点未达——k2r2 真实臂与 k2/k3 同属前三门全过（ΔF +0.01376、选择性 +0.01383、ΔR −0.00007、ΔG +0.00573 上界 0.00855），recovery 0.672 > 0.48 卡第四门；预测适配器同样 3/4 门（预测 recovery 0.896）；14 点留一 12/14；15 点 PCA k90=4）；§47 k3 recovery 结算（0.599 不过第四门；§39 前三门全过的三臂 k2 0.574 / k3 0.599 / k2r2 0.672 全卡第四门）+ k05r4 真臂（过忘掉 +0.00844 下界 0.00025、选择性 +0.01089、ΔR −0.00245、recovery 0.183，ΔG +0.00937 上界 0.01290 不过，仍 4/5）；15 点池仿射预测 k05r4 cos 0.9852 / r 0.1713（e2e 3/3 符号一致但预测与真实卡不同门）；15 点留一 14/15；16 点 PCA k90=4）；§48 λ_r=4 行 λ_kl 内插 k075r4 / k1r4 双臂真训（均 4/5，只卡忘掉门：ΔF +0.00749 下界 −0.00037 / +0.00755 下界 −0.00008；首次同时过 ΔG 上界 0.01064 / 0.01084 与 recovery 0.325 / 0.431）；16 点池仿射预测 cos 0.9869 / 0.9843（符号 8/8 一致，预测同卡忘掉）；16 点留一 15/16；§49 λ_r=4 行 λ_kl 中点 k0625r4 真训（4/5，过忘掉下界 +0.00023、选择性 +0.01109、ΔR −0.00281、recovery 0.119，ΔG +0.00843 上界 0.01186 不过 0.01124；λ_r=4 行五点扫描确认忘掉与 ΔG 两门边界在 λ_kl≈0.65–0.68 交错不重叠，此行无解）；18 点池仿射预测 cos 0.9912 / r 0.1322（目前最好，符号 3/3 一致，预测把忘掉/ΔG 两边界判反）；18 点留一 17/18；§50 扩评估集 E2（4× 块数、未触碰续片）四门复判（**更正后**：E2 recovery 初版漏叠遗忘臂适配器，已重评）：**n_pass = 0，主终点未达**——无臂过 §39 全四门；k075r4 与 k1r4 gates1–3 全过（k075r4：ΔF +0.00581 下界 +0.00178、选择性 +0.00688、ΔR −0.00108 上界 0.00282、ΔG +0.00807 上界 0.01020）但 gate4 不过（rec 0.647 / 0.774）；k05r4 / k0625r4 卡 ΔG 上界 0.01273 / 0.01163 且 gate4 不过（0.609 / 0.543）；recovery E1 0.12–0.43（全过）→ E2 0.54–0.77（全不过、排序一致）；E1→E2 点估计漂移 ΔF −0.0015、ΔG +0.0008；CI 宽度比 F 0.47 / G 0.64 / R 0.97） |
| [WSP-GPU-SCALE.md](research/WSP-GPU-SCALE.md) | 更大模型与 GPU 落点 |
| [WSP-EVOLUTION.md](research/WSP-EVOLUTION.md) | 三值红蓝共同进化：想法进化的多智能体机制 |
| [WSP-ADV-TRAIN.md](research/WSP-ADV-TRAIN.md) | 对抗训练：蓝方吃进化攻击样本（RowDropout 行级注入） |
| [WSP-PRIMING.md](research/WSP-PRIMING.md) | 三值创造性预激发：悖论假设检验（本配置不显著+代价曲线） |
| [WSP-ADAPTIVE-DEFENSE.md](research/WSP-ADAPTIVE-DEFENSE.md) | 自适应防御：探针生成器 + 对抗集成（50× 探针效率；初始化轨迹脆弱性 5/6 塌缩） |
| [WSP-ROW-GUARD.md](research/WSP-ROW-GUARD.md) | 输出行架构冗余：行复制 + 分歧告警（击杀成本 ×K；tanh 饱和反取证发现） |
| [WSP-DGA-QAT.md](research/WSP-DGA-QAT.md) | 三值 QAT：DGA 域名检测与家族归因（真实安全数据集） |
| [GGUF-TRIT.md](research/GGUF-TRIT.md) | 三值权重 GGUF 容器（`trit-export`）的最小 v3 子集 |
| [TERNARY-AUDIT.md](research/TERNARY-AUDIT.md) | 三进制专项评估：编码可逆、逐位一致、有损量化与 WSP 模型级 GGUF 复验（58,945 + 237 例 + 103 张量） |
| [FORK-FLUSH.md](FORK-FLUSH.md) | Fork-and-Flush：多智能体任务分叉 + 清空 + 按验收分数选优 |
| [CRAM-3D-DRIFT.md](research/CRAM-3D-DRIFT.md) | CRAM + 3D 漂移：S 级任务包与 2D 最小切片（设计，未开工） |
| [CRAM-3D-DRIFT-RESULTS.md](research/CRAM-3D-DRIFT-RESULTS.md) | M0 负结果：轨迹生成器 0% 可行（约束不在 loss） |
| [CRAM-3D-DRIFT-COND.md](research/CRAM-3D-DRIFT-COND.md) | 真条件生成：goal 独立通路（代码就位；两轮负结果：条件能被用起来、路径仍画不出） |
| [CRAM-3D-DRIFT-CREATIVE.md](research/CRAM-3D-DRIFT-CREATIVE.md) | 把创造力接进漂移模型：过程/产品解耦（primer 分层 + 掩码解码 + 极小适配器，设计未开工） |
| [GAME-SCAN.md](research/GAME-SCAN.md) | 游戏环境扫描、故障注入与恢复（Phase 0） |
| [DEEP-RISK-MAP.md](research/DEEP-RISK-MAP.md) | 深层风险地图：更新 / 认领 / 牵连 |
| [DEVICE-ADAPT.md](DEVICE-ADAPT.md) | 行为级设备仿真 × 设备适配策略：CPU / GPU / NPU 计划选择与实测校准 |
| [DEVICE-ENV-MATRIX.md](DEVICE-ENV-MATRIX.md) | 多环境 / 多容器验证矩阵：同一份代码在原生宿主、WSL 与两个容器的读数对照 |
| [GRADED-NEURON-M1.md](research/GRADED-NEURON-M1.md) | 分级神经元 M1：单神经元证据、符号关系与多层散射的现状、边界和验收设计（#166） |

## security/ — 威胁模型、红队与防御

| 文档 | 一句话 |
|---|---|
| [SECURITY-NET.md](security/SECURITY-NET.md) | 网络安全面 M0：pcap → 双向流 → 三值弃权判决（含授权边界） |
| [SECURITY-RE.md](security/SECURITY-RE.md) | 网安 / 逆向技术调研：PYAS、KSword 与静态二进制分析对照 |
| [WSP-REDTEAM-STACK.md](security/WSP-REDTEAM-STACK.md) | 容器栈红队：结构化攻击读数（每条发现对应一条常跑用例） |
| [WSP-REDTEAM-MODEL.md](security/WSP-REDTEAM-MODEL.md) | 模型侧红队：三值工件的比特翻转攻击读数 |
| [WSP-REDTEAM-PROBE.md](security/WSP-REDTEAM-PROBE.md) | 红队第三弹：实测定位攻击与攻击者经济学 |
| [WSP-SEC-LOOP.md](security/WSP-SEC-LOOP.md) | 语义红队 + 完整性审计模型（负结果与方向修正） |
| [WSP-SHIELD.md](security/WSP-SHIELD.md) | 防御沙盘三件套：预测 / DDoS 盾 / 身份锁定（流量全合成） |
| [WSP-SPAM-QAT.md](security/WSP-SPAM-QAT.md) | 三值 QAT + 工件红队：SMS Spam 全链闭环 |
| [SYNC-OPS.md](security/SYNC-OPS.md) | 同步运维手册：`serve`/`pull`/`delta` 三种角色、密钥环三段轮换、`HAVE` 水位与排障表 |
| [GUARD.md](security/GUARD.md) | 训练看门狗（parts-guard）：跑完知道、卡死不漏 GPU、崩了能续 |
| [HAZARD-POLICY.md](security/HAZARD-POLICY.md) | 并发 / 内存高危用法的放行判据（`scripts/hazard_gate.py` 依据） |
| [SECURITY-SCAN.md](security/SECURITY-SCAN.md) | 静态 / 动态 / 运行时统一安全门：adapter 矩阵、fail-closed gap、一次性审计与 MCP/插件审核边界 |
| [PWAUDIT.md](security/PWAUDIT.md) | 离线口令审计 M0：三值判定、可复算台账、J1–J7 判据与 `crates/pwaudit/` 边界 |
| [PWAUDIT-READINGS.md](security/PWAUDIT-READINGS.md) | 口令审计读数：吞吐、J1–J7 逐条证据、class/rank/score 多 seed 对照 |

## engineering/ — 构建与运维

| 文档 | 一句话 |
|---|---|
| [BUILD-PERF.md](engineering/BUILD-PERF.md) | 构建性能：本机 / CI 实测、缓存边界、采纳与未采纳项 |
| [RUST-UPDATES.md](engineering/RUST-UPDATES.md) | Rust stable 更新策略：安全优先、全量重编是预期成本、CI 版本记录与 1.101 读数 |
| [GPU-TEST-VECTORS.md](engineering/GPU-TEST-VECTORS.md) | GPU 精确穷举门：可选后端、Windows 自托管 runner、读数与边界 |
| [HARDWARE-H1.md](engineering/HARDWARE-H1.md) | H1 嵌入式底座：no_std tryte GEMV、Cortex-M4 QEMU 读数与板级边界 |
| [HARDWARE-H2.md](engineering/HARDWARE-H2.md) | H2 RTL 原型：串行 tryte GEMV、ECP5 综合 / PnR、fmax 18.36 MHz 与未上板边界 |
| [GIT-LOW-CONFLICT.md](engineering/GIT-LOW-CONFLICT.md) | Git 低冲突方案（未落地）：worktree 隔离、写入认领、串行合并队列与格式可合并边界 |
| [DOCTOR-V2.md](engineering/DOCTOR-V2.md) | doctor 开销治理：门缓存 1.26 s → 0.54 s（2.3×）、simchain 第七面接入（AI30–AI35）、ledger/registry 成本实测与不扩缓存的理由、Rust `trit-doctor` 主入口（七面 + Belnap 四值，暖态 0.110 s / 6.1×，Python 留作 reference oracle）与剩余待办 |
| [AGENT-COORDINATION.md](engineering/AGENT-COORDINATION.md) | 多智能体认领门与交接门：`--claim-gate` / `--handoff` 的三态语义、state_hash 口径、开销实测（53 / 271 ms）与未落地项 |
| [AGENT-DELIVERY.md](engineering/AGENT-DELIVERY.md) | 交接包的 DeliveryReceipt 四态账本（Rust）：sent/delivered/read/acted 顺序、actor、acted 证据、包哈希绑定、`.agent/delivery` 与 state_hash 跳过；`check` 只读预检一次给出交接门 + 账本状态；`cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check` 9/9 |
| [AGENT-CAPACITY.md](engineering/AGENT-CAPACITY.md) | 本机容量租约与跨项目协调：CPU/load/内存/GPU/磁盘/IO 探针、共享租约目录 + 跨进程锁 + TTL + 硬 deadline + heartbeat、`subagent_dispatch --capacity auto / enforce` 的 provider 前准入与 CAPACITY CONTRACT、`sandbox_run`/`run_caps` 共用租约；21/21 自测与诚实边界 |
| [AGENT-CONTEXT-SEARCH.md](engineering/AGENT-CONTEXT-SEARCH.md) | 1M 窗口 / 850K 触发 / 700K 目标：锚点保留 + 抽取式摘要 + fail-closed；搜索结果相关性/安全/权威/新鲜度/去重/token 预算评分与自动推理强度；23/23 + 22/22 自测、100/100 随机不变量、14/14 交叉接缝 |
    | [tech-stack-policy.md](tech-stack-policy.md) | 新增 Python 只准测试代码：规则、执行方式（write_file / MCP）与边界 |
| [AGENT-ALIGNMENT.md](engineering/AGENT-ALIGNMENT.md) | 目标→需求→产物/证据/变更的显式对齐门：v1 单目标、v2 单根目标树、v3 证据绑定实际成功 run 命令、每个 goal 必须被需求父链覆盖、non-goal 路径/对象级排除/声明范围、声明变更必须实际发生（空变更集不再免检）、父链、悬空引用、sha256/locator、未挂变更、需求矛盾、scaffold 空骨架、journal-end 后 run 后漂移复核；101/101 自测、100/100 随机不变量、AL27–AL40 链集成、全仓 710 通过 |
| [AGENT-STABILITY.md](engineering/AGENT-STABILITY.md) | 稳定性/抖动探针：重复执行项目命令，按退出码混判、输出指纹和耗时比分出 stable-pass / stable-fail / flaky / nondeterministic / jittery / unknown；接进 `agent_verify` 默认链（有清单才启用），清单命令先过 policy；unknown 不放行、超时杀进程树、报告保留每次 exit/output SHA/耗时；38/38 自测、ST1-ST6 链集成、全仓 716 通过 |
| [AGENT-MODELS.md](engineering/AGENT-MODELS.md) | 子智能体按角色选模型：`route/probe/call`、配置 schema、密钥只走环境变量、16 条路由自测、25 条派发与输出隔离自测、未落地项 |
| [AGENT-MODEL-MANIFEST.md](engineering/AGENT-MODEL-MANIFEST.md) | 前端/后端模型与插件清单：人类面/智能体面分工、后端默认不接前端面板、多模态准入、论文式面板顺序与任务 brief；清单为模板，不是已接入声明 |
| [AGENT-SANDBOX.md](engineering/AGENT-SANDBOX.md) | workspace 沙盒：复制输入 + policy 前置 + run_caps + 宿主指纹；37 条自测、40/40 并发矩阵、hostwrite 100/100、WSL+bwrap 内核隔离 11/11 与诚实边界 |
| [AGENT-TEXT-GUARD.md](engineering/AGENT-TEXT-GUARD.md) | 外部文字污染门：不可信数据封套、隐形字符剥离、NFKD/多层编码扫描、派发输入 `prompt_guard` 与产物 `output_guard`、59/59 自测、81 例红队、90 例变形矩阵与自适应攻击边界 |
| [AGENT-REDTEAM.md](engineering/AGENT-REDTEAM.md) | 入口红队：81 例文字语料（0 攻击漏检、0 overblock）、沙盒 junction/硬链接/忽略文件及本轮 reparse 路径洞、修复与残余边界 |
| [AGENT-COMPLETION-PROVENANCE.md](engineering/AGENT-COMPLETION-PROVENANCE.md) | 编排完成回执：`finish` 默认要求 executor `Receipt`，伪造 `Passed` 报 `unattested_evidence`；CLI/库层回归与诚实边界 |
| [AGENT-METRICS.md](engineering/AGENT-METRICS.md) | 回执观测面：full/compact/坏回执的 verdict、step、run、成本、预算、claims 与 per-agent/lang/profile 统计；`agent_metrics.py` 178/178 自测，6 条真实场景聚合 |
| [AGENT-BENCH.md](engineering/AGENT-BENCH.md) | 真实任务基准：28 个代码/策略夹具、gold+negative 双 patch、Python/Node/Go/Rust 真实测试执行、policy/budget/dry-run/compact 分支；SWE-bench/Terminal-Bench/τ-bench 等谱系与本地切片边界，331/331 自测 |
| [WORK-BENCH.md](engineering/WORK-BENCH.md) | 工作任务产物基准：20 个文档/数据/表格/邮件/日历/文件整理/合规任务、15 类、81 条确定性检查、参考 81/81 与负例 20/20；原生 XLSX/DOCX/PPTX、`-Candidates` 与 182/182 自测 |
| [CMD-DRIVER.md](engineering/CMD-DRIVER.md) | PTC 命令行降错：plan 预检、argv 无 shell、逐步 verify、无盲重试、错误分类与摘要/本地回执分离；34/34 自测，work-bench 4 步 13/13、81/81 质量不变 |
| [CI-CD.md](engineering/CI-CD.md) | CI/CD 与发布：开发侧 work-bench/PTC 质量门、agent-quality workflow、Release 质量前置与用户侧资产过滤、CI 预算规则 |
| [VERIFICATION.md](engineering/VERIFICATION.md) | 主库三值语义的 Verus 验证锚点：K3 规格与代数律证明、3×3 完备对拍 `trit-core`、`scripts/verify.py` 统一入口（固定版本 + SHA-256）与 CI；覆盖范围与路线图 |
| [TERNARY-BIAS-AUDIT.md](engineering/TERNARY-BIAS-AUDIT.md) | 三值偏见审计：公开三值面台账、固定第三态塌缩变异门与一页审稿卡 |
| [FRONTEND-VERIFICATION.md](engineering/FRONTEND-VERIFICATION.md) | 浏览器前端四层验证：原生 oracle 与 WASM 差分、真实 DOM 场景、变异/篡改反向证明、运行命令与边界 |
| [CREUSOT.md](engineering/CREUSOT.md) | Creusot 评估（M4.4）：结论不接必跑；上游只覆盖 Linux/macOS、opam + Why3 安装实测停在 35 分钟、与 Verus/Kani/proptest 覆盖重叠，附复评条件与最小接入形态 |
| [LEAN.md](engineering/LEAN.md) | Lean 4 证明锚点（模型层）：零 Mathlib 小仓库直证 TriVec 单点与位平面公式，与 Verus 代码层分工同一批命题 |
| [PROOF-TOUCH-GUARD.md](engineering/PROOF-TOUCH-GUARD.md) | 通用证明面触碰守卫（Lean / Verus / Kani）：相对基准核验未触碰、分段保护清单、哈希链审计日志与告警、pre-commit/CI 拦截、开发者白名单显式授权例外与诚实边界 |
| [ENGINE-PROOF-MATRIX.md](engineering/ENGINE-PROOF-MATRIX.md) | 引擎语义安全包证明覆盖矩阵：引擎热路径 → 纯规格 → refinement 定理 → 证明三件套 → 规格反向变异 → 公理审计，当前 49 项覆盖、0 pending（pending 只减不增） |
| [LOGGING.md](engineering/LOGGING.md) | 统一运行时日志：`TRIT_LOG` 级别/前缀过滤、文本与 JSONL、文件输出；诊断走 `trit_log`、结果留 stdout 的口径与迁移现状 |
| [WORKTREES.md](engineering/WORKTREES.md) | worktree 负责人表（`git worktree list` 实时生成） |
| [AUTO-UPDATE.md](engineering/AUTO-UPDATE.md) | 自动更新与一键更新（`--check` / `--apply`） |
| [VCS-BRANCH-ISSUES.md](engineering/VCS-BRANCH-ISSUES.md) | trit-vcs 分支与更新问题清单（主库侧观察，只记录不修） |
| [ERRORS.md](ERRORS.md) | 错误台账：每条错误的现场、根因，以及固化成的检查编号（`tools/checks.sh` 判红） |

## plans/ — 计划草案

| 文档 | 一句话 |
|---|---|
| [GENERAL-PLAN.md](plans/GENERAL-PLAN.md) | 通用提取路线：任意物体 → 部件 → 多网格，全自建 |
| [VISUAL-PLAN.md](plans/VISUAL-PLAN.md) | 视觉扩展：光影 / 风格 / 视频提取 / 画质 / UI |
| [PRIVACY-PLAN.md](plans/PRIVACY-PLAN.md) | 隐私存储：威胁模型、容器与挂载器路线、硬边界 |
| [DATA-CLEANING-PLAN.md](plans/DATA-CLEANING-PLAN.md) | 数据清洗 × 三进制：九条方向与底层缺口 |
| [MULTI-CHIP.md](plans/MULTI-CHIP.md) | 多芯片后端（x86 / ARM / 移动 SoC）设计 |

## specs/ — 写作与治理规范

| 文档 | 一句话 |
|---|---|
| [DOCUMENTATION.md](specs/DOCUMENTATION.md) | 一篇文档必须有什么：定位段、状态词、读数与复算、未证栏、对比基线（弱基准会把倍数放大） |
| [TERMINOLOGY.md](specs/TERMINOLOGY.md) | 「三进制」的三层含义与唯一用词表 |
| [README-SPEC.md](specs/README-SPEC.md) | README 规范：首屏只放什么、性能数字怎么给 |
| [DOC-INDEX.md](specs/DOC-INDEX.md) | 新增 / 搬迁 / 改名文档的流程与判红条件 |
| [AGENT-TASK-STANDARD.md](AGENT-TASK-STANDARD.md) | 最强模型任务传输标准：S+/S 起评、自包含起点、机器可判验收、形式化/独立 oracle、显式禁区、失败回退、标准棘轮 |
| [AGENT-TASK-GATE.md](AGENT-TASK-GATE.md) | S/S+ 任务门禁：任务卡 lint、证据包校验、agent_verify 链内挂钩的跑法与边界 |
| [S-PLUS-TASK-TEMPLATE.md](specs/S-PLUS-TASK-TEMPLATE.md) | S+ 任务卡模板：元数据、形式化 / 独立 oracle、复现缺口、可复算验收 |
| [S-PLUS-TRIVEC-BRIDGE.md](specs/S-PLUS-TRIVEC-BRIDGE.md) | 真实 S+ 任务：TriVec bulk 语义桥（Lean ↔ Rust/Verus，含细化缺口） |
| [TRIVEC-REFINEMENT.md](specs/TRIVEC-REFINEMENT.md) | TriVec bulk 细化边界：Lean 模型已证、Verus 锚点覆盖、仍 assumed 与反例搜索 |
| [FRONTIER.md](specs/FRONTIER.md) | 前沿设计宪章：默认 MCP/默认工具、反老旧设计三问、上帝对象上下游全禁、质量不变的超越（基线/读数/负结果） |
| [FRONTIER-FORMATTER-TASK.md](specs/FRONTIER-FORMATTER-TASK.md) | S 级任务卡：prettier 类格式化器的 Rust 重写（oracle DIFF 0 + 幂等 + 吞吐/内存超越 + 负结果入册） |
| [SEARCH-EVIDENCE-TASK.md](specs/SEARCH-EVIDENCE-TASK.md) | 任务卡（S 级）：搜索证据聚合底座 trit-evidence M0——四值立场、独立组去重、来路权重、PIC 裁决与覆盖账本 |

## AGENT-TASKS/ — 可派发的任务包

| 文档 | 一句话 |
|---|---|
| [S-YARA-FULL.md](AGENT-TASKS/S-YARA-FULL.md) | S 级任务：YARA 完整语义（官方引擎差分 + 三值性质测试 + 性能预算三条同时成立） |
| [HANDOFF-YARA-EXPR.md](HANDOFF-YARA-EXPR.md) | 交接包：YARA 完整表达式语言 + 模块对象模型（起点 `feat/pe-sections`，验收 = 官方 4.5.4 DIFF 0） |
| [HANDOFF-BITPLANE-BACKWARD-FRONTEND.md](HANDOFF-BITPLANE-BACKWARD-FRONTEND.md) | 前端交接：位平面反向 `dX` 的页面结构、数据契约、读数、禁止文案与验收清单（浏览器面，不是 YARA 解析前端） |

## YARA-EXPR/ — YARA 完整语义规范与任务卡

| 文档 | 一句话 |
|---|---|
| [README.md](YARA-EXPR/README.md) | 实现包总览：规范 00–04 + 任务卡 05，写明「P0 基建补齐前不派发」 |
| [00-RULES.md](YARA-EXPR/00-RULES.md) | 红线与工作方式：与任务卡冲突时以本文为准并停下来报告 |
| [01-SEMANTICS.md](YARA-EXPR/01-SEMANTICS.md) | 语义规范：官方 YARA 4.5.4 的算子 / 类型 / 字符串语义（2732 条向量） |
| [02-FRONTEND.md](YARA-EXPR/02-FRONTEND.md) | 前端规范：词法、规则骨架、条件解析在 `yaraparse/y2/` 里写成什么 |
| [03-PE-MODEL.md](YARA-EXPR/03-PE-MODEL.md) | `pe` 对象模型：从字节到对象树，`sigscan/pe2/` 的接口与不变量 |
| [04-CODE-MAP.md](YARA-EXPR/04-CODE-MAP.md) | 代码地图：接缝补丁里的接口清单与待写部分 |
| [05-TASKS.md](YARA-EXPR/05-TASKS.md) | 任务卡 T00–T32，每张一 PR，验收命令见目录 README §4 |

## review/ — 评审记录（按日期，不改写）

| 文档 | 一句话 |
|---|---|
| [trit-audit-2026-10-25.md](review/trit-audit-2026-10-25.md) | 只读审计报告（基于 `582b6c6`） |
| [gpu-unlock-2026-10-26.md](review/gpu-unlock-2026-10-26.md) | gpu-unlock 兼容性评估（Issue #167） |
| [tensor-core-path-audit-2026-10-26.md](review/tensor-core-path-audit-2026-10-26.md) | 有没有张量核 GEMM 路径（存在性核查） |
| [mimosa-deep-scan-2026-10-28.md](review/mimosa-deep-scan-2026-10-28.md) | Mimosa 深度安全扫描复核 |
| [self-audit-2026-10-28.md](review/self-audit-2026-10-28.md) | 工具链自审：用自己的扫描器挖自己 |

## 噪声与独立性审计

| 文档 | 一句话 |
|---|---|
| [noise-model-register.md](noise-model-register.md) | 主库多副本 / 重试 / 校验 / 冗余设计的独立性与 `rho` 登记表；空白或未测即未定价，不列发布清单 |
| [consensus-noise-audit.md](consensus-noise-audit.md) | `trit-orch` 与 `netsec` 的投票/仲裁/重试独立性审计：无多数票，重点收口同盘回退与可选锚点口径 |

## 其他

- `assets/`：README 图表（SVG，由 `scripts/gen_docs_charts.py` 生成）。
- `SECURITY-NET-BASELINE.json`：`SECURITY-NET.md` 的基线台账，不单独阅读。

## 维护口径

- **新增文档**：写文件 → 在本索引对应分组加一行 → 让至少一篇别的文档指向它。只做第一步等于没提交
  （[specs/DOC-INDEX.md](specs/DOC-INDEX.md)）。
- **搬迁 / 改名**：全仓引用一起改。链接可达性由 `python scripts/doc_pointers.py` 判红
  （它同时核对「行号指针」与「markdown 链接目标存在」）。
- **`CHANGELOG.md` 里的旧路径**：历史记录按当时路径叙述，不随搬迁改写；查当前路径以本索引为准。
- **`review/`**：评审记录按日期沉淀，允许引用已过期路径，不参与活跃索引的维护要求。

