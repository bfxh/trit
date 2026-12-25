# 跨任务强化学习提议器（RL Suite）

状态：**已实现并给出首轮负结果**（`learned::rl_suite` + `rl_suite_bench` + `tests/rl_suite.rs`）。
8 个 4→8→1 训练任务、8000 回合共享策略，在 8 个同宽 held-out 任务上把平均失配从
零策略的 16.875 降到 14.30（5 seed，标准差 0.82），但零失配仍为 **0/8**（逐任务
测试时训练是 4/8）；在更宽的 4→12→1 held-out 上反而从 18.875 升到 20.50（负迁移）。

与 [WSP-REAL-STS-TASK-LOOP.md](WSP-REAL-STS-TASK-LOOP.md) 配套：本篇把单任务
[WSP-RL-PROPOSER.md](WSP-RL-PROPOSER.md) 升级为跨任务共享策略并做 held-out 评测。

## 1. 定位

单任务 `train_rl` 的边界是「每次都在给定失配网络上重新采样回合，测试时训练」。
本模块新增：

- `RlTask { name, net, oracle }`：一条待修任务；
- `train_rl_suite(tasks, config) -> (RlPolicy, RlSuiteReport)`：按回合轮转训练任务集，
  所有任务共享同一份 16 维线性 softmax 策略和同一个 EMA 回报基线；
- `evaluate_rl_tasks(tasks, policy, horizon) -> Vec<RlTaskEval>`：只做贪心展开，
  不改任务网络，记录每个任务的真实 `initial_loss / after_loss / fixed / steps`。

训练原语直接复用 `learned::rl` 的 `rollout_episode` / `update_policy` / `RlRng`，没有
复制一套算法，也没有新增特征维度。

## 2. 边界

- 策略仍是 16 维手工特征上的线性 softmax；没有 MLP、值函数 critic、PPO/GRPO。
- 训练任务与 held-out 任务都是 `Net::random` + `Oracle::sampled_behavior(..., 64)`
  合成的小三值网络，不是真实模型任务；真实 STS 任务见 [WSP-REAL-STS-TASK-LOOP.md](WSP-REAL-STS-TASK-LOOP.md)。
- 任务选择是确定性轮转（`episode % tasks.len()`），动作采样由 seed 决定；没有按难度
  或回报加权采样任务。
- 没有 beam / 多次采样推理，也没有代理加速；每步仍调用真实 `Oracle::loss`。
- 没有接入 CLI 或 MCP；`RlSuiteReport` / `RlTaskEval` 可序列化 JSON，但只有库接口和
  release example。
- 只做了 `breaks=2`、`horizon=2`、arch `[4,8,1]` 训练与 `[4,8,1]` / `[4,12,1]`
  held-out；其他破坏数、horizon 与网络形状未扫。

## 3. 机制

- **训练**：总回合数 `config.episodes` 平均分摊到训练任务（轮转）；每回合用当前共享
  策略采样最多 `config.horizon` 步编辑，奖励仍是
  `(loss_before - loss_after)/initial_loss - step_penalty` 加零失配终局奖励；
  REINFORCE 梯度、EMA 基线（衰减 0.9）、熵正则、梯度裁剪都与单任务版一致。
- **评测**：`evaluate_rl_tasks` 对每个任务调用 `plan_rl` 的 argmax 展开，返回真实
  oracle 失配；与 `train_rl` 的 `greedy_after` 口径一致。
- **校验**：空任务集、空评测集、零失配训练任务、`episodes=0`、非法 `horizon` 均返回
  `Error::Wire`；`guard::check_output` 在训练前逐任务检查 oracle 输出契约。

## 4. 读数

命令：`cargo run --release -p trit-wspace --example rl_suite_bench -- 8 8 8000 2000 2 2 <seed>`
（release、同机；8 个训练任务、8 个同宽 held-out、8 个宽 held-out，每任务随机打坏 2 个
trit，共享训练 8000 回合，逐任务测试时训练 2000 回合，horizon=2，5 个 seed=0..4）。

| 分组（8 任务） | 零策略按失配 | 随机策略（5×8 任务） | 共享策略（5 seed 均值±sd） | 逐任务训练（2000 回合/任务） |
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
- **但没有一个 held-out 任务修到零失配**，而逐任务测试时训练能修好 4/8；共享策略
  目前只适合作为廉价初始化/提议排序，不足以替代逐任务训练。
- **宽网络 held-out 是明确负迁移**：共享策略 20.50 比零策略 18.875 更差，且 5 seed
  完全一致（20.5）；逐任务训练在宽网络上平均失配 12.125 虽低于零策略，也修不到 0/8。
- 随机策略一致最差（23.5–26.4），说明改善不是「任意非零权重」带来的。

## 5. 复算与测试

```bash
cargo test -p trit-wspace --test wspace_rl_suite --locked
for seed in 0 1 2 3 4; do
  cargo run --release -p trit-wspace --example rl_suite_bench -- 8 8 8000 2000 2 2 "$seed"
done
```

`tests/rl_suite.rs` 覆盖：同 seed 两次训练策略与报告逐位一致、策略 JSON 往返、
held-out 评测不修改任务网络、`evaluate_rl_tasks` 与 `plan_rl` 真实 oracle 读数一致、
空任务/空评测/零失配训练任务/非法 horizon 的错误路径。

## 6. 未证栏

- 只在合成随机网络与采样 oracle 上测过；没有真实任务、较大网络、非采样有界域。
- 没有 MLP / 特征消融 / 替代 RL 算法对照；没有 beam、多次采样或代理模型加速。
- 没有接入 CLI 与 MCP；没有跨任务策略的离线模型分发格式（模型 JSON 仍复用
  `TRIT-RL-PROPOSER` v1，不记录训练任务集元信息）。
- 5 seed 只覆盖共享训练 randomness；逐任务基线只跑了一组固定 seed。
- 没有解释宽网络负迁移的机制（特征分布漂移 vs 网络宽度改变候选特征尺度，仅是假设）。