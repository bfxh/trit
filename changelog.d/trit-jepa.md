### Added（最小三值 JEPA 物理轨迹实验核）

- 新增实验 crate `trit-jepa`（`publish = false`），依赖 `trit-learn` / `trit-num` / `trit-symbolic`：三值权重 MLP 编码器/预测器（STE + 逐行 scale + EMA 目标编码器 + 方差防坍塌项），在小规模物理轨迹（SIR、有理旋转振子、Lorenz）上做潜空间下一步预测。
- 按 `unified-world-audit` 的 R1–R12 口径实现审计：`mean` / `persist` / `linear-extrap` / `ridge-oracle` 基线、latent cosine 与状态 R² 双币种、`R² = C_between + C_within` 方差分解、train-fit ridge 读出、物理量线性探针。
- 接入 `trit-symbolic` 精确验算：SIR 精确有理数守恒、振子 `x²+y²=1` 不变量、二次方程反解 `y`、2×2 逆旋转、多项式恒等式，以及把 f64 探针输出量化回 `1/1000` 后用 `R=1-S-I` 投影回守恒面的修复审计。
- 新增 `jepa_audit` CLI；默认配置 80 epochs、hidden=24、latent=8，release 下三个系统各自约 1–3 秒跑完。默认结果（seed 固定）：SIR jepa-readout R²=0.9831 低于 persist 0.9919 与 linear-extrap 0.9999（latent cos 0.9977 高，但读出后不如平凡基线）；振子 1.0000 与 ridge-oracle 持平；Lorenz 0.8130 高于 ridge-oracle 0.7619、linear-extrap 0.7046、persist 0.6548，探针物理量平均 R²=0.9617。
- 16 个单测覆盖仿真不变量、归一化仅拟合 train、三值线性前向/EMA/MLP 反向、余弦梯度有限差分、训练收敛、ridge/R²/ANOVA 恒等式、符号求解与探针守恒修复；同步登记 module budget baseline，并把 `trit-symbolic` 两处测试文件压回既有行数上限。

### Added（多步 rollout 与 OOD 审计）

- 新增 `rollout_eval`：潜空间递归 rollout H=1/2/4/8/16/32，对比状态空间岭自回归、persist、linear-extrap 和 teacher-forcing 单步参照；horizon=1 与 `audit` 的 `jepa-readout` 严格同口径（单测断言 <1e-9）。
- 新增 `build_ood_dataset` 与 `--ood`：只在 test 换分布外初始条件，train/val 与归一化统计不变（SIR 初始感染 25%–40%；振子 p=-36/-30/24/36；Lorenz x,y∈[-25,25]、z∈[10,55]）。
- 默认 seed 结果：Lorenz in-dist rollout JEPA R² h1=0.8130/h2=0.5335/h4=-0.1867，均高于 ridge-rollout（0.7619/0.3002/-0.2103）；h8 起 JEPA 崩塌到 -0.7610，而 teacher-forcing 稳定在 0.81 —— 说明误差主要来自潜空间递归累积而非一步预测；4 个 seed 在 h1/h2/h4 均高于 ridge-rollout。OOD Lorenz h1=0.8354/h2=0.6192/h4=0.0847，也均高于 ridge-rollout（0.7786/0.3293/-0.2233），h8 后转负。
- SIR 上 rollout 暴露更明显：h=8 JEPA 0.7367 低于 ridge-rollout 0.9581，h=16 0.3523 低于 ridge 0.9247；OOD SIR 同样 h=4 起明显落后 ridge。单测增至 18 项。

### Added（rollout-consistent 训练与逐 horizon 读出诊断）

- 新增 `train_rollout::train_jepa_rollout(dataset, cfg, horizon, weight)`：构造按轨迹切分的 K 步窗口，对三值 predictor 做 K 步 BPTT，让 `g^h(e(x_t))` 对齐 EMA 目标编码器的 `e_bar(x_{t+h})`；一步仍用 cosine，2..K 步改用 latent MSE（cosine 不约束尺度/偏移，实测小模型在随机种子下 rollout 后一步 readout 会失配到负 R²）。
- 新增 CLI `--rollout-horizon K` / `--rollout-weight F`（默认 K=1 关闭，权重 4）；新增 `rollout_calibrated::rollout_horizon_readout` 与 CLI `calibrated-readout` 诊断列（逐 horizon 单独拟合 ridge）。
- 默认 seed（Lorenz，hidden=48 latent=16，K=4，weight=4，对比同容量一步训练）：一步 R²=0.9172（一步基线 0.9203），h2=0.8236（基线 0.6937），h4=0.7513（基线 -0.0922），逐 horizon 读出 h8=0.2888（基线 0.0807）；4 个 seed 的 h4=0.6412–0.7615、逐 horizon h8=0.1383–0.2888；OOD 默认 seed h1/h2/h4=0.8967/0.7929/0.7354，逐 horizon h8=0.2229。固定一步 readout 的 h8 仍为负（-0.4912），说明长程仍受一步 readout 尺度失配和混沌放大限制。
- 同容量消融：48/16 不做 rollout（K=1）h4=-0.0922、h8=-1.0984；24/8 做 rollout（K=4,w=4）h4=-0.1482、逐 horizon h8=0.0898，说明容量和 rollout 训练需配合；SIR 上 48/16 w=4 一步 R²=0.9994（OOD 0.9994）超过 ridge 0.9990/0.9992，但固定一步 readout 的多步 h2 仍差，逐 horizon 读出保持 0.998。单测增至 22 项。
