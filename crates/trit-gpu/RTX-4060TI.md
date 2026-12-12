# RTX 4060 Ti 复核：直接微块与列映射

这份记录回答一个具体问题：软件 Vulkan（llvmpipe）上胜出的 8×8 直接微块，换到真实 RTX 4060 Ti 是否仍然成立。

## 结论

不成立。4060 Ti 上两次独立进程的结果是：

- `main_reuse_r8c8`（8×8）对 `main_stripe_solo`：**3/20、4/20 胜，配对中位 +7.07%、+8.41%**，即比 Solo 慢。
- `main_reuse_r8c4`（8×4）对同一个 Solo：**19/20、20/20 胜，配对中位 −9.80%、−11.07%**，满足两次独立复测、每次至少 15 胜、变化 ≤−2% 的门槛。
- `main_reuse_r4c8`（4×8）：两次独立进程均为 16/20 胜，**−4.26%、−3.45%**；方向正确但弱于 8×4，且没有多形状数据，只作备选。
- `main_reuse_r8c4` 直接对 `main_reuse_r8c8`：**17/20 胜，−16.13%**。

因此在这张卡上应把 **8×4** 作为直接微块的主候选，但只在多形状记录中通过白名单的形状上使用；不能把 8×8 当成软件后端排名的直接延续。

## 设备与命令

- GPU：NVIDIA GeForce RTX 4060 Ti 8 GB，Vulkan，驱动 616.92，subgroup 32。
- 构建：`cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab`
- 对照：`mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r8c4 --rtx`
- 8×8：`mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r8c8 --rtx`
- 4×8：`mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r4c8 --rtx`
- 8×4 对 8×8：`mask2_lab.exe confirm-duel main_reuse_r8c8 main_reuse_r8c4 --rtx`
- 正确性：`mask2_lab.exe verify-reuse --rtx`

## 原始结果

负值表示候选比基线快；“wins”是 20 个配对样本中候选更快的次数。

| 候选 vs `main_stripe_solo` | 进程 | wins/20 | 配对中位变化 |
|---|---:|---:|---:|
| `main_reuse_r8c8`（8×8） | 1 | 3 | **+7.07%** |
| `main_reuse_r8c8`（8×8） | 2 | 4 | **+8.41%** |
| `main_reuse_r8c4`（8×4） | 1 | 19 | **−9.80%** |
| `main_reuse_r8c4`（8×4） | 2 | 20 | **−11.07%** |
| `main_reuse_r4c8`（4×8） | 1 | 16 | **−4.26%** |

| 候选 | 基线 | wins/20 | 配对中位变化 |
|---|---:|---:|---:|
| `main_reuse_r8c4` | `main_reuse_r8c8` | 17 | **−16.13%** |

在合并后的当前 main 基线上重跑，方向一致：

| 候选 vs `main_stripe_solo` | wins/20 | 配对中位变化 |
|---|---:|---:|
| `main_reuse_r8c4`（8×4） | 19 | **−11.19%** |
| `main_reuse_r8c8`（8×8） | 3 | **+7.71%** |

每轮都输出 `strict_4060ti=true` 和 `all_blocks_below_0_129ps=true`。绝对目标线通过并不等于相对基线胜出：8×8 也过绝对线，但仍比 Solo 慢。

## 正确性

`verify-reuse --rtx` 覆盖四个直接微块和多组形状（含 1×1×1、奇数尺寸、4095/4096 边界、64×4095×65 等），执行 **784 个全矩阵检查，0 个 mismatch**。所以上述性能差异不是错误 kernel 跑出来的。

## 解释与边界

包内 `solo-layout-report.md` 已经提示：8×8 每线程 64 个 i32 累加分量，512×512 输出只形成 64×64 个工作组（每个工作组 64×64 输出），真实 GPU 上容易受寄存器和占用率限制；llvmpipe 的寄存器/占用模型与真实显卡不同。

本次结果支持这个解释，但还没有证明因果：要证明，需要补 8×4/8×8 的寄存器用量、occupancy 或硬件计时器数据。当前能确定的是**性能现象**和**正确性**，不是“寄存器压力就是唯一原因”。

## 建议

1. 不要因为 llvmpipe 上 8×8 最快，就把它设成所有后端的默认替换项。
2. 4060 Ti / 真实 Vulkan 路径在通过白名单的形状上使用 `main_reuse_r8c4`；8×8 保留为软件后端候选或可选实现。
3. 4×8 已补第二次独立进程（16/20、−3.45%），仍只作备选；没有多形状证据，不进入主候选。
4. 固定 8×4 的 split-K=1/2/4 与多形状记录见 [`RTX-4060TI-MULTISHAPE.md`](RTX-4060TI-MULTISHAPE.md)：8×4 只在 512×4096×512、512×2048×512、1024×1024×1024 通过，256×4096×256 为负结果；split-K 只在部分形状通过，均只作 opt-in 白名单。

以上都是 opt-in 实验入口，不改变现有默认 kernel 选择。
