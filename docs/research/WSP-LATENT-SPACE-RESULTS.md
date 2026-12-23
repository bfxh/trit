# 隐空间最小实验读数（E1–E4）

> 状态：**首批可复算读数 + 对照/强制定向补测**（2026-12-23；2026-12-24 补 E1 随机方向对照、E2 单坐标干预与子集强制模式）。代码在 `benchmarks/wsp-internal-logic/src/latent.rs`、`src/latent/e2.rs` 与 `src/latent/e2/forcing.rs`（独立 benchmark workspace，不进主 CI），入口 `--latent`。设计与判据见 [WSP-LATENT-SPACE.md](WSP-LATENT-SPACE.md)。
> 结论边界：E1 是 4×16 QAT 小层，E2 是现有 DFA/XOR/加法器夹具，E3 是合成编辑任务向量，E4 是手写三值生成 toy；都不是 MiniLM/大模型训练结论，也不构成 Lean 证明。

## 0. 复算与总览

```bash
cargo run --manifest-path benchmarks/wsp-internal-logic/Cargo.toml --release --bin wsp-internal-logic -- --latent
cargo test --manifest-path benchmarks/wsp-internal-logic/Cargo.toml --release
```

| 实验 | 对象 | 一句话读数 | 判定 |
|---|---|---|---|
| E1 | 参数潜空间 | 三值化残差 `R=W−s·T` 的 `rho=0.3632`；低秩侧车 rank 1/2/4 把测试 MSE 从 `0.26450` 降到 `0.17102/0.11117/0.01974`，均显著低于同 rank/同范数随机方向对照（均值 `0.40697/0.50231/0.63484`）；boundary margin 与单 trit 翻转影响的 Pearson 仅 `-0.025` | 残差方向有信号，不只是秩/能量；margin 单独不能预测单点翻转影响 |
| E2 | 激活隐空间 | `at_least_two_ones` 15 串 → 8 类隐藏向量（9 单元），最小 3 单元状态子集有 8 个（`canonical_subset=[0,2,4]`）；单坐标取反改变 `34/135` 输出（子集 `8/45`、非子集 `26/90`、成对翻转 `11/45`）；把子集强制成 8 种模式仅 `74/120` 与状态预测一致，全部 `3^9` 隐藏向量上接受一致 `13586/19683`；XOR 4 输入 → 3 类；加法器 `D_carry` 逐层隐藏类 2304→1232→601→513→513 | 隐藏层是有限商空间；“决定状态”的 3 坐标子集不等于单坐标或子集干预下的机制承重 |
| E3 | 任务向量几何 | 10 个任务对：无冲突对 `min_target_satisfied=1.000`；完全冲突的 A-D 为 `0.000`，部分冲突的 B-D 为 `0.500`；支集重叠本身不导致冲突 | 合成夹具上“支集重叠+目标冲突”能预测合并满足率；只是校准 |
| E4 | 离散生成 toy | live-z：`I(Z;Y\|C)=1.711` bits、`z_codes_used=9/9`、交换 z 输出变化 `102/144`；dead-z 全为 `0` / `1/9` / `0/144` | 指标能区分“用了 z”和“z 坍塌”；36 对只产生 9 种输出，容量有碰撞 |

## 1. E1：参数潜空间（QAT 小层）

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
- 与 `WSP-BERT6-RESULTS.md` §3.15 的关系：那边在 MiniLM 上 rank 16 回收 55% 权重差距；这里是 4×16 合成层上的协议复核，不替代真实模型读数。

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

## 3. E3：任务向量几何（合成编辑夹具）

**夹具。** `Net::random(&[4,6,6,2], 0xE3E3)` 为 base；5 个任务直接由 `Edit::SetTrit` 构造（A 改 L0R0 的 3 个坐标，B 改 L0R0 的另 3 个坐标并与 A 重叠 2 个，C/E 改不相交行，D 与 A 重叠并改到不同目标 trit）。`TaskVector::between` 求差分，`merge_tasks` 合并每对任务；`min_sat` 是两个任务各自编辑坐标在合并结果中被满足比例的最小值。

```text
pair overlap jaccard conflicts cosine min_target_satisfied merged_edits
A-B inter=2 jaccard=0.500 conflicts=0 cosine=0.333 min_sat=1.000 merged_edits=4
A-C inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5
A-D inter=2 jaccard=0.667 conflicts=2 cosine=0.289 min_sat=0.000 merged_edits=2
A-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5
B-C inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5
B-D inter=1 jaccard=0.250 conflicts=1 cosine=-0.289 min_sat=0.500 merged_edits=3
B-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=5
C-D inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4
C-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4
D-E inter=0 jaccard=0.000 conflicts=0 cosine=0.000 min_sat=1.000 merged_edits=4
```

- 无冲突对（包括 A-B 与 A/C 这种有重叠但目标一致的）`min_sat=1.000`；冲突数 2 的 A-D 为 `0.000`，冲突数 1 的 B-D 为 `0.500`。合并后的编辑数也与并集/冲突一致（A-C 3+2=5，A-D 只剩 2 条）。
- 支集 Jaccard 高不必然冲突（A-B=0.500 但 0 冲突）；只看重叠或余弦（A-D cosine=0.289 仍冲突 2 个）会漏掉目标值冲突。要预测合并结果，至少需要“支集 + 目标值”两套读数。
- 这是合成任务向量的协议校准，不是训练得到的大模型任务向量，也不证明真实任务的几何可预测合并质量。

## 4. E4：离散码本条件生成 toy

**夹具。** 单层 `Net`，输入 `[c0,c1,z0,z1,Pos]`（条件 `c∈{−1,+1}²` 共 4 个，隐码本 `z∈{−1,0,+1}²` 共 9 个，常量 `Pos`），输出 2 个 trit（9 种可能）。live 权重让 `c` 与 `z` 都参与，dead-z 对照组把 `z` 两列权重置 0；穷举 `4×9=36` 个 `(c,z)`。

```text
live-z: pairs=36 distinct_outputs=9 z_codes_used=9/9 swap_changed=102/144 (0.708) I(Z;Y|C)=1.711 bits
dead-z(对照): pairs=36 distinct_outputs=4 z_codes_used=1/9 swap_changed=0/144 (0.000) I(Z;Y|C)=0.000 bits
```

- 交换 `z` 改变输出的比例从 0.708 降到 0，`I(Z;Y|C)` 从 1.711 bits 降到 0；`z_codes_used`（不同 z 是否对应不同的“c→输出”函数）从 9/9 降到 1/9。三个指标都能检测“隐码本被使用 / 坍塌”。
- live 网 36 个 `(c,z)` 对只产生 9 种输出，等于 2-trit 输出上限；这说明离散码本容量与输出容量之间存在多对一碰撞，不能把不同 `z` 当成可区分的隐状态除非读出能区分。
- 这是手写 toy，不是训练生成的 VAE/diffusion/LLM；只证明指标和穷举协议能在三值小网上工作。

## 5. 未证与边界

- E1 只测一个合成 4×16 QAT 层、固定种子；没有在 MiniLM 或多层网络重复，不声称 margin 与翻转敏感度的关系在所有层成立。随机方向对照使用 16 个固定种子，结论受抽样数和 4×16 形状限制。
- E2 的 `at_least_two_ones` 状态是 `min(#1,2)`（输出/语言状态），不是前缀树最小 DFA 的 7 状态；`state_det=1` 仅对这个状态定义成立。最小 3 单元子集只证明“决定状态”和可达类上的 `state_det`；单坐标干预覆盖 15 词 × 9 坐标（`Pos↔Neg`），子集强制覆盖 120 个词×模式及全部 `3^9` 隐藏向量，说明子集干预不忠实，但不能推出“隐藏单元因果无关”。
- E3 用合成 `Edit::SetTrit` 构造任务，不涉及训练收敛、scale 变化或真实模型合并泛化；结论限于合并投票在合成冲突上的行为。
- E4 是手写一个生成 toy，没有学习、没有先验/后验、没有 VAE/diffusion 随机采样；不能把 `I(Z;Y|C)=1.711` 当成生成模型隐空间质量读数。
- 没有新增 Lean 锚点，也没有在主 `crates/` 加入生产代码；本批读数只在独立 benchmark workspace 可复算。
