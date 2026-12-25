# 强化学习多步编辑提议器

状态：**已实现**（`crates/trit-wspace/src/learned/rl.rs` + CLI `train-rl-proposer` / `propose-rl`；跨任务共享策略升级见 [WSP-RL-SUITE.md](WSP-RL-SUITE.md)）；
在 8 个 4→8→1 两处破坏任务上，贪心策略修到零失配 **3/8**，监督式单步贪心 **1/8**，
梯度贪心 **1/8**，但单任务训练耗时约是监督式的 **300 倍**。3 步任务上只与监督式打平（2/8）。

## 1. 定位

把原来的监督式单点打分器升级为**有限步序列决策**：策略不是只看当前这一步的收益，
而是在最多 `horizon` 步内连续选择编辑。与 [`WSP-LEARNED-PROPOSER.md`](WSP-LEARNED-PROPOSER.md)
和 [`WSP-GRADIENT-PROPOSER.md`](WSP-GRADIENT-PROPOSER.md) 一样，它只训练 f32 提议器，
**不把梯度写回三值权重**；每一步的 `after_loss` 都由 `Oracle::loss` 真实计算，计划可逐条复核。

## 2. 边界

- 只在单个工件上做测试时训练（每次 `train-rl-proposer` 都在给定失配网络上重新采样回合），
  不是跨任务共享策略，也没有「训练任务 / 测试任务」分离。
- 策略是 16 维手工特征上的线性 softmax；不接入外部模型、不新增特征。
- 动作空间是 `repair::candidates` 的全部单点编辑（改一个 trit 或 bias），同一回合不重复编辑
  同一坐标；默认最多 3 步，硬上限 32 步。
- 训练只消耗 `oracle.loss` 和特征前向，不调用 `analyze` 的全量单步实测标签。
- 没有接 MCP；只提供库接口与 CLI。

## 3. 机制

- **状态**：当前 `Net` + 本回合已经编辑过的坐标集合。
- **动作**：任一合法的单点 `Edit`；策略对每个候选计算
  `score = w · features + bias`，按 `softmax(score / temperature)` 采样（训练）或取 argmax（推理）。
  `bias` 是常数 logit 平移，不改变 softmax 分布，训练时不更新。
- **特征**：复用监督式提议器的同一 16 维特征（层/行/列、当前/目标 trit、行统计、
  行激活统计、列输入统计、是否 bias/输出行）。
- **奖励**：每步 `(loss_before - loss_after) / initial_loss - step_penalty`；如果 `after_loss == 0`，
  在该步加 `success_bonus`。`Oracle::loss` 直接决定奖励，没有代理模型。
- **更新**：REINFORCE 回合回报（折扣 `gamma`）+ 滑动基线 + 熵正则；对 16 维权重
  做梯度裁剪后 SGD。训练只改策略参数，不改网络权重。
- **推理**：`plan_rl` 在每一步对剩余候选取 argmax，应用编辑并记录真实 `before_loss/after_loss`；
  `--out` 把整段计划作为 `Patch` 应用到工件。

模型 JSON 的 `magic` 为 `TRIT-RL-PROPOSER`、`version=1`，字段与校验在 `RlPolicy::from_json`。

## 4. CLI

```bash
trit-wspace train-rl-proposer broken.wsp --oracle oracle.json --out rl.json \
  [--episodes 2000] [--horizon 3] [--lr 0.08] [--gamma 0.95] \
  [--temperature 1.0] [--entropy 0.01] [--step-penalty 0.02] [--success-bonus 1.0] [--seed 7]

trit-wspace propose-rl broken.wsp --oracle oracle.json --model rl.json \
  [--steps 3] [--out fixed.wsp]
```

`propose-rl` 报告每步的 `edit / score / before_loss / after_loss / gain`，以及整段计划的
`before_loss / after_loss / fixed / used_steps`。`--steps` 缺省取模型记录的 `horizon`。

## 5. 读数

命令：`cargo run --release -p trit-wspace --example rl_proposer_bench -- 8 2 2 5000`
（同机 release 运行；4→8→1 随机网络、采样 oracle 64 样本、8 个 seed、每个任务随机打坏 2 个 trit、
`horizon=2`；RL 两行分别跑 2000/5000 回合；随机策略每个任务 20 次采样共 160 次）。

| 方法 | 修到零失配任务 | 平均最终失配 | 8 任务总耗时 |
|---|---:|---:|---:|
| 监督式贪心（`analyze` 标签 + 线性打分） | 1/8 | 11.250 | 10.9 ms |
| STE 梯度贪心（`gradient_scores`） | 1/8 | 22.375 | 0.8 ms |
| 均匀随机策略 | 1/160 | 21.806 | 15.7 ms |
| REINFORCE，2000 回合 | 3/8 | 4.750 | 1444.9 ms |
| REINFORCE，5000 回合 | 3/8 | 4.125 | 3452.7 ms |

同命令把参数改为 `-- 8 3 3 5000`（打坏 3 个 trit、`horizon=3`）：

| 方法 | 修到零失配任务 | 平均最终失配 | 8 任务总耗时 |
|---|---:|---:|---:|
| 监督式贪心 | 2/8 | 8.000 | 10.9 ms |
| STE 梯度贪心 | 0/8 | 30.875 | 1.1 ms |
| 均匀随机策略 | 1/160 | 24.525 | 22.5 ms |
| REINFORCE，5000 回合 | 2/8 | 8.000 | 5014.2 ms |

读法：

- 两步任务上 RL 把零失配任务数从 1/8 提到 3/8，平均失配从 11.25 降到 4.125；
  这是**单任务策略**学会多步组合的结果，不是跨任务泛化。
- 代价必须一起看：RL 训练 5000 回合比监督式标签+贪心慢约 300 倍（8 个任务 3452.7 ms
  vs 10.9 ms）。如果只需要单步提议或预算很紧，监督式/梯度提议仍更合适。
- 负结果：3 步任务上 RL 与监督式都只有 2/8，平均失配 8.000 vs 8.000，没有稳定优势；
  且每回合都需要真实 `oracle.loss`，大网络或穷举 oracle 不可行。

## 6. 复算与测试

```bash
cargo test -p trit-wspace --test wspace_plan rl
cargo run --release -p trit-wspace --example rl_proposer_bench -- 8 2 2 5000
```

集成测试覆盖：策略 JSON 往返、坏模型/坏配置拒绝、每步loss与真实 oracle 重放一致、
同坐标不重复、CLI `train-rl-proposer` → `propose-rl --out` 后工件失配等于 `after_loss`。

## 7. 未证栏

- 只在 4→8→1 随机网络 + 64 样本采样 oracle + 8 seed 上测过；真实任务 oracle、较大网络、
  非采样有界域未测。
- 训练是单工件测试时训练，不是跨工件共享策略；没有 held-out 任务评测。
- 贪心推理只取 argmax 单条轨迹，没有 beam / 多次采样；sampling 温度与 `horizon` 没有做全扫。
- 没有比较 MLP 策略、值函数 critic、PPO/GRPO 等替代算法。
- 没有接 MCP；`propose-rl` 不自动串起 `repair`，只输出计划与可选 `--out` 工件。
- 训练随机种子敏感性只在该 8 seed 组合上观察过，没有置信区间。