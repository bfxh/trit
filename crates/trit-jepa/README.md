# trit-jepa（实验层）

最小三值 JEPA 潜空间预测实验：三值权重 MLP 编码器/预测器（STE + 逐行 scale + EMA 目标编码器 + 方差防坍塌项），在 SIR、有理旋转振子、Lorenz 物理轨迹上做下一步潜空间预测，并按 `unified-world-audit` 的 R1–R12 思路验收。

## 运行

```bash
cargo run --release -p trit-jepa --bin jepa_audit -- --system all
# 额外跑分布外初始条件（OOD）与递归多步 rollout：
cargo run --release -p trit-jepa --bin jepa_audit -- --system all --ood
# rollout-consistent 训练（K 步 BPTT，多步用 latent MSE，一步保持 cosine）：
cargo run --release -p trit-jepa --bin jepa_audit -- --system lorenz --hidden 48 --latent 16 --rollout-horizon 4 --rollout-weight 4 --ood
```

可选参数：`--system sir|oscillator|lorenz|all`、`--epochs N`、`--hidden N`、`--latent N`、`--seed N`、`--var-weight F`、`--lr F`、`--rollout-horizon K`（默认 1=关）、`--rollout-weight F`（默认 4）、`--ood`。

## 审计口径

- 基线：`mean`、`persist`、`linear-extrap`、`ridge-oracle`（train→val 选 λ）
- 双币种：latent cosine + train-fit ridge 读出的状态 R²
- 方差分解：`R² = C_between + C_within`（按轨迹 group）
- 探针：从 online encoder latent 线性读出原始物理量
- 多步 rollout：递归 `g(g(...e(x)))`（H=1/2/4/8/16/32），对比状态空间岭自回归 `A^h x`、persist、linear-extrap，以及 teacher-forcing 单步（用于区分“一步拟合差”与“多步误差累积”）
- rollout-consistent 训练：`rollout_horizon=K>1` 时对 predictor 做 K 步 BPTT；一步损失为 `1-cos`，2..K 步为 latent MSE（同时约束方向与尺度），EMA 目标编码器给未来状态 target
- 逐 horizon 读出（`calibrated-readout`）：对每个 H 单独用该 H 的 rollout latent 拟合 train→val ridge，仅作诊断，用来区分“滚出来的 latent 还有没有信息”与“一步 readout 尺度失配”；默认的 `jepa` 列仍固定用一步 readout
- OOD：train/val 与归一化统计保持分布内，只把 test 换成分布外初始条件（SIR 高感染初值、振子更大相位范围、Lorenz x/y∈[-25,25]、z∈[10,55]）
- 精确验算：`trit-symbolic` 检查守恒/不变量/二次方程/2×2 线性方程/多项式恒等式，并把量化后的 SIR 探针修复回 `S+I+R=1`

## 边界

- 不是视频/高维视觉 JEPA；只验证三值权重接口与审计协议。
- `Rat<TritInt>` 的约分在 i128 窗口内，SIR 精确有理数轨迹只取 4 个状态（初值 + 3 步）；其余系统用精确整数不变量与多项式恒等式覆盖。
