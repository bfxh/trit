# 跨任务强化学习提议器（RL Suite）

状态：**已实现；共享策略 + 束搜索 + 逐任务测试时训练 + 束搜索闭环**
（`learned::rl_suite` + `learned::rl_beam` + `learned::rl_test_time` +
`rl_suite_bench` / `rl_beam_bench` / `rl_test_time_bench` +
`tests/rl_suite.rs` / `tests/rl_beam.rs` / `tests/rl_test_time.rs`）。
8 个 4→8→1 训练任务、8000 回合共享策略配 `beam_width=4, expand=16, horizon=2` 束搜索后：
同宽 held-out 平均失配从零策略的 16.875 / 贪心 14.30 降到 **6.55 ± 0.27**（5 seed），
零失配 **1/8**；宽 4→12→1 held-out 从贪心 20.50 降到 **12.68 ± 0.27**，但仍 0/8 零失配。
若每个 held-out 任务各自测试时训练 500 回合再束搜索：同宽 **2.75 ± 0.47、零失配 4/8**，
宽 **6.55 ± 0.29、零失配 1/8**（5 seed 全部 seed 达到 4/8 与 1/8，每任务 47–66 ms）。

与 [WSP-REAL-STS-TASK-LOOP.md](WSP-REAL-STS-TASK-LOOP.md) 配套：本篇把单任务
[WSP-RL-PROPOSER.md](WSP-RL-PROPOSER.md) 升级为跨任务共享策略，并补上束搜索与
策略打分预筛的推理加速。

## 1. 定位

单任务 `train_rl` 的边界是「每次都在给定失配网络上重新采样回合，测试时训练」。
本模块新增：

- `RlTask { name, net, oracle }`：一条待修任务；
- `train_rl_suite(tasks, config) -> (RlPolicy, RlSuiteReport)`：按回合轮转训练任务集，
  所有任务共享同一份 16 维线性 softmax 策略和同一个 EMA 回报基线；
- `evaluate_rl_tasks(tasks, policy, horizon) -> Vec<RlTaskEval>`：贪心展开评测，
  不改任务网络，记录每个任务的真实 `initial_loss / after_loss / fixed / steps`；
- `plan_rl_beam(net, oracle, policy, RlBeamConfig) -> RlBeamPlan`：策略打分预筛 +
  oracle 复核的束搜索规划，返回最优路径与 `expanded / oracle_calls` 开销计数；
- `train_and_plan_rl_beam(net, oracle, RlConfig, RlBeamConfig) -> (RlPolicy, RlReport, RlBeamPlan)`：
  在当前任务上测试时训练一份策略后立刻束搜索；先校验束配置再训练，训练与搜索都不修改
  调用方网络。

训练原语直接复用 `learned::rl` 的 `rollout_episode` / `update_policy` / `RlRng`，没有
复制一套训练算法；束搜索复用 `eligible_candidates` 与同一 16 维特征表，没有新增特征。

## 2. 边界

- 策略仍是 16 维手工特征上的线性 softmax；没有 MLP、值函数 critic、PPO/GRPO。
- 训练任务与 held-out 任务都是 `Net::random` + `Oracle::sampled_behavior(..., 64)`
  合成的小三值网络，不是真实模型任务；真实 STS 任务见 [WSP-REAL-STS-TASK-LOOP.md](WSP-REAL-STS-TASK-LOOP.md)。
- 任务选择是确定性轮转（`episode % tasks.len()`），动作采样由 seed 决定；没有按难度
  或回报加权采样任务。
- 束搜索的「代理加速」是**策略打分预筛**（每个束节点每层只把得分最高的 `expand` 个
  候选交给真实 `Oracle::loss` 复核），不是学习出来的代理模型，也不保证全局最优；
  `beam_width=1, expand=1` 与贪心 `plan_rl` 逐字段一致。
- 没有接入 CLI 或 MCP；`RlSuiteReport` / `RlTaskEval` / `RlBeamPlan` 可无损读取字段，
  但只有库接口和 release example。
- 只做了 `breaks=2`、`horizon=2`、arch `[4,8,1]` 训练与 `[4,8,1]` / `[4,12,1]`
  held-out；其他破坏数、horizon 与网络形状未扫。束搜索只扫了 4 组
  `(beam_width, expand)`：`(2,4) / (4,8) / (4,16) / (8,8)`；测试时训练扫描了
  `25 / 50 / 100 / 200 / 500 / 2000` 回合，束搜索固定 `(4,16)`。
- 测试时训练从零初始化策略，没有从共享策略热启动；每个任务的训练 seed 是由基准
  seed、任务下标与预算下标派生，不是同 seed 复用。

## 3. 机制

- **训练**：总回合数 `config.episodes` 平均分摊到训练任务（轮转）；每回合用当前共享
  策略采样最多 `config.horizon` 步编辑，奖励仍是
  `(loss_before - loss_after)/initial_loss - step_penalty` 加零失配终局奖励；
  REINFORCE 梯度、EMA 基线（衰减 0.9）、熵正则、梯度裁剪都与单任务版一致。
- **贪心评测**：`evaluate_rl_tasks` 对每个任务调用 `plan_rl` 的 argmax 展开，返回真实
  oracle 失配；与 `train_rl` 的 `greedy_after` 口径一致。
- **束搜索**：每层对束内每个状态用策略给全部候选打分，按分数降序（同分按候选下标
  保证确定性）取前 `expand` 个，逐个应用并调用真实 `Oracle::loss`；子状态按
  `after_loss` 升序、累计策略分降序、步数升序排序，保留前 `beam_width` 个；遇到零失配
  提前停止。搜索期间每次 oracle 调用都计数，不修改调用方网络。
- **校验**：空任务集、空评测集、零失配训练任务、`episodes=0`、非法 `horizon`、
  `beam_width` 不在 `1..=64`、`expand` 不在 `1..=256` 均返回 `Error::Wire`；
  `guard::check_output` 在训练/规划前检查 oracle 输出契约。

## 4. 读数

### 4.1 共享策略贪心 vs 零策略/随机/逐任务训练

命令：`cargo run --release -p trit-wspace --example rl_suite_bench -- 8 8 8000 2000 2 2 <seed>`
（release、同机；8 个训练任务、8 个同宽 held-out、8 个宽 held-out，每任务随机打坏 2 个
trit，共享训练 8000 回合，逐任务测试时训练 2000 回合，horizon=2，5 个 seed=0..4）。

| 分组（8 任务） | 零策略按失配 | 随机策略（5×8 任务） | 共享策略贪心（5 seed 均值±sd） | 逐任务训练（2000 回合/任务） |
|---|---:|---:|---:|---:|
| 训练任务 4→8→1 | 19.625 | 23.800 | **15.65 ± 0.14**，零失配 1/8 | — |
| held-out 4→8→1 | 16.875 | 26.425 | **14.30 ± 0.82**，零失配 0/8 | **6.00**，零失配 4/8 |
| held-out 4→12→1 | 18.875 | 23.550 | **20.50 ± 0.00**，零失配 0/8 | **12.125**，零失配 0/8 |

共享训练耗时约 0.79 s/次；逐任务训练 8 个同宽任务约 1.39 s、8 个宽任务约 2.19 s
（测试时训练，不含共享训练）。

补充扫参（单 seed，同一 bench）：

- 8000 → 32000 回合：训练任务失配 124 → 110，同宽 held-out 16.25 → 15.75，
  宽 held-out 19.88 → 19.88；仍无零失配。
- 8 → 24 个训练任务、48000 回合：训练任务 438 → 418（1/24 零失配），同宽 held-out
  15.62、宽 held-out 19.38；增加任务数和回合数只带来小幅同宽改善，未解决宽网络迁移。

读法：

- **同宽 held-out 有一致的平均失配改善**（16.875 → 14.30，约 -15%），且 5 个 seed
  方向一致（12.75–15.00 之间），说明共享策略学到了一些可迁移的单步特征偏好。
- **贪心没有把任何 held-out 任务修到零失配**，而逐任务测试时训练能修好 4/8。
- **宽网络 held-out 是明确负迁移**：贪心 20.50 比零策略 18.875 更差，且 5 seed
  完全一致（20.5）；逐任务训练在宽网络上平均失配 12.125 虽低于零策略，也修不到 0/8。
- 随机策略一致最差（23.5–26.4），说明改善不是「任意非零权重」带来的。

### 4.2 同一共享策略 + 束搜索

命令：`cargo run --release -p trit-wspace --example rl_beam_bench -- 8 8 8000 2 2 <seed>`
（同一批任务生成方式；5 seed=0..4；下表为 5 seed 均值±sd；`fixed` 是每个 seed 的
零失配任务数列表；`calls` 是 8 个任务总 oracle 调用次数；`ms` 是 8 个任务推理总耗时）。

| 分组 | 方法 | 5 seed 平均失配 | 零失配任务/seed | 8 任务 oracle 调用 | 8 任务推理 ms |
|---|---|---:|---|---:|---:|
| 训练任务 4→8→1 | 贪心 | 15.65 ± 0.14 | 1/8 ×5 | — | — |
| | beam 2×4 | 13.25 ± 0.38 | 1/8 ×5 | 96 | 1.3 |
| | beam 4×8 | 10.68 ± 0.17 | 1/8 ×5 | 296 | 3.2 |
| | **beam 4×16** | **8.38 ± 0.12** | **2/8 ×5** | 584 | 4.8 |
| | beam 8×8 | 10.43 ± 0.07 | 1/8 ×5 | 520 | 5.5 |
| held-out 4→8→1 | 贪心 | 14.30 ± 0.82 | 0/8 ×5 | — | — |
| | beam 2×4 | 8.05 ± 0.81 | 0/8,1/8×4 | 98 | 1.4 |
| | beam 4×8 | 7.17 ± 0.39 | 1/8 ×5 | 296 | 3.1 |
| | **beam 4×16** | **6.55 ± 0.27** | **1/8 ×5** | 584 | 4.8 |
| | beam 8×8 | 7.17 ± 0.39 | 1/8 ×5 | 520 | 5.6 |
| held-out 4→12→1 | 贪心 | 20.50 ± 0.00 | 0/8 ×5 | — | — |
| | beam 2×4 | 15.70 ± 0.31 | 0/8 ×5 | 104 | 2.0 |
| | beam 4×8 | 14.45 ± 0.27 | 0/8 ×5 | 328 | 4.5 |
| | **beam 4×16** | **12.68 ± 0.27** | 0/8 ×5 | 648 | 7.1 |
| | beam 8×8 | 14.45 ± 0.27 | 0/8 ×5 | 584 | 8.0 |

读法：

- **束搜索把共享策略从「略有改善」拉到接近逐任务测试时训练**：同宽 held-out 贪心
  14.30 → beam 4×16 **6.55**（逐任务 6.00），推理 8 任务共 4.8 ms，而逐任务训练需要
  1.39 s；宽 held-out 20.50 → **12.68**（逐任务 12.125），推理 7.1 ms vs 训练 2.19 s。
- 束搜索在各分组、各 seed 方向一致；同宽 held-out 5/5 seed 至少修好 1/8 任务
  （逐任务 4/8），宽网络仍 0/8 但失配已从 20.50 降到 12.68（跨过零策略 18.875）。
- `beam 4×16` 比 `beam 4×8` / `8×8` 明显更好，说明候选预筛宽度 `expand` 是主要收益
  来源；8×8 与 4×8 持平，继续加束宽而不加预筛宽度收益有限。
- 束搜索的代价是 oracle 调用次数：4×16 在 8 个任务上 584 次（约 73 次/任务），
  但即使 584 次真实 oracle 调用仍只耗时 4.8–7.1 ms（小网络），因此在这个规模上
  「预筛 + 束搜索」比逐任务重新训练更划算。
- 负结果仍成立：宽网络 held-out 上即使 4×16 也修不到零失配，跨宽度泛化未解决。

### 4.3 逐任务测试时训练 + 束搜索（TTA）

命令：`cargo run --release -p trit-wspace --example rl_test_time_bench -- 8 8000 2 2 <seed>`
（同一批任务生成方式；先训练共享策略作为零样本对照，再对每个 held-out 任务各自
从零训练一份策略并立即用 `train_and_plan_rl_beam` 以 `beam 4×16, horizon=2` 搜索；
5 seed=0..4；`fixed` 为每个 seed 的零失配任务数列表，`plan ms` 是每任务训练+束搜索
平均耗时）。

| 分组 | 方法 | 5 seed 平均失配 | 零失配任务/seed | 每任务训练+束搜索 ms |
|---|---|---:|---|---:|
| held-out 4→8→1 | 共享策略 + beam 4×16 | 6.55 ± 0.27 | 1/8 ×5 | 0（共享训练 0.77 s/次） |
| | 逐任务 100 回合 + beam | 3.45 ± 0.63 | 4/8 ×5 | 10.4 |
| | 逐任务 200 回合 + beam | 3.60 ± 0.16 | 3/8 ×5 | 19.9 |
| | **逐任务 500 回合 + beam** | **2.75 ± 0.47** | **4/8 ×5** | **47.2** |
| | 逐任务 2000 回合 + beam | 2.30 ± 0.21 | 4/8,4/8,5/8×3（均值 4.4/8） | 172.6 |
| held-out 4→12→1 | 共享策略 + beam 4×16 | 12.68 ± 0.27 | 0/8 ×5 | 0 |
| | 逐任务 100 回合 + beam | 8.45 ± 0.59 | 0/8×4,1/8×1 | 14.2 |
| | 逐任务 200 回合 + beam | 7.17 ± 1.41 | 0/8×3,1/8×2 | 27.3 |
| | **逐任务 500 回合 + beam** | **6.55 ± 0.29** | **1/8 ×5** | **66.2** |
| | 逐任务 2000 回合 + beam | 6.22 ± 0.87 | 0/8 ×5 | 262.4 |

读法：

- **束搜索显著放大逐任务测试时训练**：逐任务 500 回合时，同宽贪心 6.80 → beam
  **2.75**、零失配从平均 3.4/8 → **4/8**；宽贪心 12.93 → beam **6.55**、零失配从
  平均 0.8/8 → **1/8**。
- **500 回合是成本/收益拐点**：同宽 500 回合已和 25–100 回合同处 4/8 左右的零失配
  平台，但平均失配最低（2.75）；2000 回合把同宽平均再降到 2.30，却要 3.7× 时间且
  宽网络零失配反降为 0/8。500 回合在 5/5 seed 上同宽稳定 4/8、宽稳定 1/8。
- **与共享策略束搜索对照**：逐任务 500 回合把同宽平均失配从 6.55 → **2.75**
  （-58%）、宽从 12.68 → **6.55**（-48%），代价是每任务 47–66 ms 训练+搜索；
  8 个任务合计 0.38–0.53 s，已经低于一次共享训练的 0.77 s（共享策略适合反复评测
  大批任务时摊薄）。
- **宽网络仍未解决零失配**：TTA 500 回合只能修好 1/8，2000 回合为 0/8；宽网络
  初始失配更高（19.25 vs 11.125），问题不是简单增加训练回合或束宽能根治。

## 5. 复算与测试

```bash
cargo test -p trit-wspace --test wspace_rl_suite --locked
cargo test -p trit-wspace --test wspace_rl_beam --locked
cargo test -p trit-wspace --test wspace_rl_test_time --locked
for seed in 0 1 2 3 4; do
  cargo run --release -p trit-wspace --example rl_suite_bench -- 8 8 8000 2000 2 2 "$seed"
  cargo run --release -p trit-wspace --example rl_beam_bench -- 8 8 8000 2 2 "$seed"
  cargo run --release -p trit-wspace --example rl_test_time_bench -- 8 8000 2 2 "$seed"
done
```

`tests/rl_suite.rs` 覆盖：同 seed 两次训练策略与报告逐位一致、策略 JSON 往返、
held-out 评测不修改任务网络、`evaluate_rl_tasks` 与 `plan_rl` 真实 oracle 读数一致、
空任务/空评测/零失配训练任务/非法 horizon 的错误路径。

`tests/rl_beam.rs` 覆盖：`beam_width=1, expand=1` 与 `plan_rl` 逐字段一致、束搜索路径
逐步真实 oracle 重放一致且不劣于贪心、不修改任务网络、`expanded / oracle_calls`
计数、非法配置与零失配网络的早停。

`tests/rl_test_time.rs` 覆盖：`train_and_plan_rl_beam` 与独立 `train_rl` + `plan_rl_beam`
逐字段一致、不修改任务网络、非法训练/束配置报错、已经精确的网络报错、束搜索深度
短于训练 horizon 时仍计数正确且不劣于初始贪心。

## 6. 未证栏

- 只在合成随机网络与采样 oracle 上测过；没有真实任务、较大网络、非采样有界域。
- 没有 MLP / 特征消融 / 替代 RL 算法对照；束搜索只做策略打分预筛，没有学习型代理
  模型或多次采样投票。
- 没有接入 CLI 与 MCP；没有跨任务策略的离线模型分发格式（模型 JSON 仍复用
  `TRIT-RL-PROPOSER` v1，不记录训练任务集元信息）。
- 5 seed 只覆盖共享训练 randomness；逐任务基线只跑了一组固定 seed；束搜索只测了
  `horizon=2, breaks=2` 与 4 组 `(beam_width, expand)`，未测更长 horizon、更大束宽
  或动态预筛预算。
- 已在逐任务 `train_rl` 策略上复用束搜索（4×16，见 4.3）；但没有证明共享策略束搜索
  能替代逐任务训练（同宽 1/8 vs 4/8 零失配），也没有把测试时训练接入 CLI/MCP。
- 测试时训练的每任务预算与束宽未做联合扫参（只扫了回合数，固定 beam 4×16），也没有
  warm-start 或早停（何时停止逐任务训练）策略。
- 没有解释宽网络负迁移的机制（特征分布漂移 vs 网络宽度改变候选特征尺度，仅是假设）。