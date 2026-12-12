# Mask2：不改全局编码的 2-POPC 三值 GEMM

这是 opt-in 实验，而不是新的自动选核策略。`src/matmul/mask2.wgsl` 是完整 shader；`matmul::mask2::{TrialDevice,Kernel,Plan}` 是 Rust 入口。旧的 shader、`matmul::run` 的变体顺序、packers 和 CPU oracle 未被替换。

## 数据通路

每一位表示 `p-n`。装入 shared 时存 `M=p^n`、`S=n`。一对输入位若 `M_A & M_B=0`，乘积为零；否则 `S_A ^ S_B` 表示异号。故令 `v=M_A & M_B`，一个字对恒有

```text
sum32 = popcount(v) - 2 * popcount(v & (S_A ^ S_B))
```

这不是仓库 `main_tiled2o2` 的同号四项 OR 合并：非零掩码的 XOR 在协作装载时做一次，由整个输出 tile 复用。每字对只需 2 次 POPC；相对已有 o2 不进一步减少 POPC，而是改变热循环的逻辑指令和数据复用。两条轨道都置位时 `p-n=0`，XOR 掩码对这种输入也成立。合法打包从不产生这种位。所有计数和累加均为整数；`k <= i32::MAX` 时任意部分和的绝对值均不超过 k。

| 项 | `main_mask2` | `main_mask2_s2` |
|---|---:|---:|
| WG / 微块 / 输出 tile | 8×8 / 2×4 / 16×32 | 同左 |
| K slab | 32 个 u32 字，即 1024 trit | 同左 |
| 四个共享平面 | `A[16][32]` ×2，`B[32][32]` ×2 | 同左 |
| 每组 shared | 12,288 B，无行填充 | 12,288 B |
| 512×4096×512 网格 (x,y,z) | (16,32,1)，512 组 | (16,32,2)，1024 组 |
| 每组非空 slab / 源码中显式屏障 | 4 / 7 | 2 / 3 |
| 每次乘法 | 1 dispatch，直接覆盖 C | 同一 encoder 内 clear + 1 dispatch，用 `atomicAdd<i32>` |

线程 `(x,y)` 计算组内行 `{y,y+8}` 和列 `{x,x+8,x+16,x+24}` 的笛卡尔积。两个 `vec4<i32>` 是 8 个独立的标量累加器，不是假设硬件有四路向量 POPC。四列的 B 掩码/符号复用于两行。四个标量平面分别访问，不依赖 64/128 位的共享 load。

**地址。** 对 tile 内行/列号 `line` 和字偏移 `w`，槽位为 `(32*line) + (w ^ line)`，等价于 `(33*line) ^ w`。线上地址没变，低 5 位是 bank 映射而非新的输入编码。在 NVIDIA 常见的 32 个 4 B bank、32-lane warp 的模型下，协作写时每个 warp 在同一行写 `w=0..31` 的一个排列；内循环每次标量读的 `w` 固定，各不相同的 `line` 去不同 bank，相同行地址可广播。这是对地址的分析，不是跨后端无冲突的硬件计数器结果。目标形状每个 warp 每个平面的 global load 是连续的 32 个 u32；非对齐行仍正确，但不保证单次事务。

**边界和归约。** 全局读在真实的 `if` 内，而不是先读再 `select`。超界槽置零，最后一段只算 `min(32,剩余字数)`。最后一个字的高位沿用打包器零尾；行列写出各自设界。不能让部分线程在屏障前退出。S2 按完整 slab 切 K：每片最多 `ceil(words/64)*32` 个字，第二片可整组为空。非空片写到同一 i32 输出，逐次提交都清零。没有浮点归约、单独的归约 dispatch 或临时 partials。

**资源与风险。** 64 个 invocation 对 32-lane NVIDIA warp 是 2 个 warp/WG。8 个长期累加分量之外还有 8 个 B 操作数、A 和地址/临时值。WGSL 局部变量不等于物理寄存器数；wgpu 不提供最终寄存器数、spill 或实际每 SM 驻留数。若共享池按约 100 KiB/SM 算，仅这一约束给出至多 8 组/SM，不是实测 occupancy。与 reg2 对比，目标形状每个逻辑 GEMM 输入装载量（不扣缓存）从 32 MiB 降为 24 MiB，但分配的共享存储由每组 2304 B 升到 12288 B；多出的并发/寄存器成本可能大于收益。

## 复现

从仓库根目录运行。没有新依赖，沿用 `Cargo.lock`。`--rtx` **只选**名字匹配 4060 Ti 的 Vulkan 离散 NVIDIA 适配器；没有该设备返回非零，不跳过。

```bash
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
cargo run --locked --release -p trit-gpu --features gpu --example mask2_lab -- verify --rtx
cargo run --locked --release -p trit-gpu --features gpu --example mask2_lab -- bench --rtx
# 在上面多加 naive、tiled 两个交错对照：
cargo run --locked --release -p trit-gpu --features gpu --example mask2_lab -- bench-all --rtx
```

其他后端可省略 `--rtx` 让 wgpu 选择；指定软件 Vulkan 用 `--vulkan llvmpipe`。数据行是 JSONL（保留输出即可核对所有样本/顺序）。`verify` 对 5 种形状 × 5 种分布 × 两个新入口逐元素比对；任何不等返回错误及坐标。纯 CPU 回退**不**报告 GPU 通过或 GPU 时间：

```bash
# 12 KiB 不足，仍有 compute + 2304 B 共享空间及原布局所需绑定：
cargo run --locked --release -p trit-gpu --features gpu --example mask2_lab -- reg2
# 没有可用 GPU/compute 或原布局绑定数不足：用 CPU 镜像计算同一批用例，不打开适配器。
cargo run --locked --release -p trit-gpu --features gpu --example mask2_lab -- cpu
# 不想构建 wgpu：直接使用 crate 的默认 feature 和 matmul_words；运行上游 CPU 单元测试：
cargo test --locked --release -p trit-gpu --lib
# 显式运行回归测试（无适配器报错，而非算作通过）：
cargo test --locked --release -p trit-gpu --features gpu --example mask2_lab -- --ignored --nocapture
```

**计时边界。** 7 条默认路径同一个 device、同一组 buffers、同一 `Inputs::generate` 种子。每条先预热 20 次，之后 5 轮轮换起点及正反顺序，每条每轮 20 次独立编码/提交；调用与原 benchmark 共用的 `batch_ns_per`，阻塞 poll 后除以 `20*m*n*k`，取五个 ns/MAC 的中位数。不是 timestamp query。建管线、上传、oracle、poison 和回读在计时外；split 的每次清零在计时内。每个 batch 之前单独填不可能的 `i32::MIN` 并 drain，防止多个变体复用 C 造成假阳性；每个 batch 之后都回读并比较长度和全部元素。

历史读数见同版本 [README](README.md)：0.129 ps/MAC 不是当前最快记载，`main_splitk` 已记载在约 0.101 ps/MAC。应比较**本次同机**的 reg2、o2、o3 和 split4 原始样本；不把软件 Vulkan 与独显的比值当 GPU 加速比。`matmul/mod.rs` 中旧的利用率计算对已改为 3-POPC 的 split-K 仍传入 4；此实验不使用该数推断饱和度。

## RTX 4060 Ti 复测（2026-12-01）

环境：Windows 本地工作树，`NVIDIA GeForce RTX 4060 Ti`，Vulkan，NVIDIA 驱动 `616.92`，device `10243`，vendor `4318`，每组 shared 上限 `49,152 B`，subgroup `32`。构建与复跑命令：

```bash
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
bin=target/release/examples/mask2_lab
"$bin" verify-slabs --rtx > verify.jsonl
"$bin" qualify-arith --rtx > rtx-arith.jsonl
"$bin" arith-all --rtx > arith-all-1.jsonl
"$bin" shape-ab --rtx > shape-ab-1.jsonl
"$bin" shape-ba --rtx > shape-ba-1.jsonl
"$bin" shape-ba --rtx > shape-ba-2.jsonl
"$bin" shape-ab --rtx > shape-ab-2.jsonl
```

`--rtx` 只接受名字匹配 4060 Ti 的 Vulkan 离散 NVIDIA adapter；不是该卡就非零退出，不静默换卡。`verify-slabs` 本次为 288 个 exact、0 个 mismatch；`qualify-arith` 为 288 个 exact / 155 个 sample、0 个 mismatch；K16 的 6 KiB 显式测试仍输出 `K16 and K16 S2 exact at 6144 B; K32 rejected`。这些是正确性和资源契约证据，不是性能证据。

### 15 路宽表：四次独立进程，512×4096×512

单位 ps/MAC；`q` 是 `qualify-arith` 的 block 5，`r1`–`r3` 是三次独立 `arith-all` 进程。每格是 5 个 20-submit 样本的中位数。

| 入口 | q | r1 | r2 | r3 | 四次中位数 |
|---|---:|---:|---:|---:|---:|
| `main_mask2` | 0.0849 | 0.0848 | 0.0874 | 0.0870 | **0.0860** |
| `main_mask2_k16` | 0.0837 | 0.1033 | 0.0824 | 0.0824 | 0.0831 |
| `main_mask2_k16_s2` | 0.0835 | 0.0942 | 0.0845 | 0.0833 | 0.0840 |
| `main_mask2_s2` | 0.0891 | 0.0873 | 0.0940 | 0.0881 | 0.0886 |
| `main_k32_staged2` | 0.0856 | 0.1046 | 0.0857 | 0.0884 | 0.0870 |
| `main_k32_hot2` | 0.0864 | 0.0915 | 0.0890 | 0.0858 | 0.0877 |
| `main_k32_union2` | 0.0875 | 0.0933 | 0.0893 | 0.0864 | 0.0884 |
| `main_k32_raw4` | 0.1342 | 0.1459 | 0.1249 | 0.1243 | 0.1295 |
| `main_tiled2` | 0.1221 | 0.1431 | 0.1233 | 0.1261 | 0.1247 |
| `main_tiled2o2` | 0.0882 | 0.1086 | 0.0885 | 0.0920 | 0.0902 |
| `main_splitk` | 0.1117 | 0.1032 | 0.1015 | 0.1116 | 0.1074 |
| `main_tiled2o3` | 0.1030 | 0.1137 | 0.1039 | 0.1033 | 0.1036 |
| `main_tiled4` | 0.1284 | 0.1429 | 0.1416 | 0.1299 | 0.1357 |
| `main_tiled` | 0.1676 | 0.1663 | 0.1660 | 0.1503 | 0.1661 |
| `main` | 1.5732 | 1.5164 | 1.3849 | 1.3889 | 1.4526 |

`main_mask2` 四次为 0.0848–0.0874，且每一次都快于同场 `main_tiled2o2`（0.0882–0.1086）；但 `main_mask2_k16` 在 r1 出现 0.1033，不能只看另外三次低点。`main_k32_staged2` 也不是赢家；包内 `screen` 的 candidate 是它或 `main_k32_hot2`，不等于 Mask2 方案失败。该表是单形状、单次序的 15 路大表；旧内核在同一进程内波动大，不应把某一行当成跨卡纪录。

### 4 路相邻配对：四个形状 × AB/BA 换序

`shape-ab` / `shape-ba` 固定四个入口 `main_mask2`、`main_mask2_k16`、`main_tiled2o2`、`main_splitk`；每个形状单独建 plan、预热 20 次，五轮、每样本 20 次提交。两组 AB/BA/BA/AB 共四个独立进程；BA 把每轮和预热顺序完全逆转。下表是四个进程各自中位数的中位数，方括号是四个进程的最小–最大。

| 形状 (m×k×n) | `main_mask2` | `main_mask2_k16` | `main_tiled2o2` | `main_splitk` |
|---|---:|---:|---:|---:|
| 512×4096×512 | 0.0920 [0.0915–0.0926] | **0.0879 [0.0873–0.0885]** | 0.0954 [0.0951–0.0964] | 0.1096 [0.1087–0.1132] |
| 512×2048×512 | 0.1160 [0.1155–0.1183] | **0.1131 [0.1127–0.1155]** | 0.1209 [0.1204–0.1221] | 0.1400 [0.1395–0.1406] |
| 1024×1024×1024 | 0.0881 [0.0852–0.1016] | **0.0825 [0.0801–0.0838]** | 0.0913 [0.0901–0.0936] | 0.1129 [0.1125–0.1137] |
| 256×4096×256 | 0.1840 [0.1826–0.1888] | 0.1911 [0.1868–0.1932] | 0.1863 [0.1824–0.1886] | 0.2095 [0.2047–0.2111] |

相对同场 K32 的 K16 差（按四个进程的均值）：512×4096×512 为 **−4.49%**，512×2048×512 为 **−2.42%**，1024×1024×1024 为 **−9.41%**；256×4096×256 为 **+3.11%**。相对同场 K32 的 `main_tiled2o2` 差（按四个进程的均值）：前三个形状分别为 **+3.88%**、**+3.97%**、**+0.89%**，最后一个为 **+0.60%**（正号表示更慢）。`256×4096×256` 的 Mask2 网格只有 `ceil(256/32) × ceil(256/16) = 8 × 16 = 128` 个 CTA，明显少于其他三个形状的 512、512、2048 个 CTA；每 SM 可分摊的工作更少，所以绝对值明显偏高。这是**网格规模/占用效应**，不是把 K16 判死的理由，也不能当“更小矩阵更快”的结论。

不要把上面两张表的绝对值直接横比：15 路宽表的 `main_mask2` 是 0.0848–0.0874，4 路配对是 0.0915–0.0926；进程顺序、GPU 时钟和桌面状态不同。可比的只有**同一进程/同一形状内**的配对差。

### K16 结论修正

早期 README 的“K16 屏障减半慢约 35%”讲的是旧 3-popc 路径的 K 段缩短，不是本节的 `mask2` KW16；不要混用两个实验。本次 4 路相邻配对显示：K16 在填充足够的三个形状上比 K32 快 2.4–9.4%，但在 128 CTA 的形状上慢 3.1%；15 路宽表的 r1 又有一次 0.1033 离群。因此更准确的结论是：

- `main_mask2`（K32，12,288 B）是稳定的 opt-in 候选：宽表 0.0848–0.0874，目标形状四进程 0.0915–0.0926；在宽表和四个形状里都快于同场 `main_tiled2o2`。
- `main_mask2_k16`（6,144 B）是**形状/顺序相关**的 6 KiB 变体：在填充足够的 compute-bound 形状上有速度潜力，但 128 CTA 下更慢，宽表顺序也可能放大离群。它既不是“只能省 shared 的资源变体”，也不是“无条件速度赢家”。
- 只有目标形状上 AB/BA 复测仍胜出、且确实需要 6 KiB 容量时，才把 K16 作为 opt-in；当前不换默认内核，`matmul::run` 的变体顺序未改。

这些读数仍是一张卡、四个形状、无硬件计数器；不能据此声明跨卡最优，也不能把 `screen` 的候选/对照关系误读成整个 Mask2 方案的成败。下一步若要主张刷新纪录，需要更多形状、更多独立进程和硬件计数器（寄存器/occupancy/bank）归因。

## KW16 消融：在完全相同的 2×4 微块上把 K 段减半

`main_mask2_k16` 和 `main_mask2_k16_s2` 由 `mask2.wgsl` 加 `mask2_k16.wgsl` 的 WGSL 后缀编译。`four()`、输出函数、四个全局输入及所有 bind slots 完全共用；K32 pipeline 仍从原来的 `mask2.wgsl` 单独编译。K16 S2 刻意保留 K32 S2 的字区间，包括对不齐的形状，不把改变两片的负载均衡混入消融。旧 `verify`、`bench`、`bench-all` 的对照集合和顺序不变。

| 512×4096×512 | KW32 单片 | KW16 单片 | KW32 S2 | KW16 S2 |
|---|---:|---:|---:|---:|
| 每组共享字节 | 12,288 | 6,144 | 12,288 | 6,144 |
| 每组 K 段数 | 4 | 8 | 2 | 4 |
| 每组显式 WG 屏障 | 7 | 15 | 3 | 7 |
| 总组数 | 512 | 512 | 1024 | 1024 |
| dispatch / 清零命令数 | 1 / 0 | 1 / 0 | 1 / 1 | 1 / 1 |

K16 各平面行距 16。`slot=(line<<4)|(w^(line&15))`，`w<16`。固定一个分量的 scalar load 时，线程访问的至多 8 个列号（或一个 warp 内的 4 个行号）低四位都不同，同址为广播。不同分量在不同指令里：不能声称全部 32 行的 bank 都不同（例如相差 16 行）。协作写时一个 32-lane warp 覆盖两行，各半 warp 负责连续 16 字，偶/奇行选低/高 16 个 bank，各自内部为排列。64 个线程一次搬 4 行；K32 原先一次搬 2 行。目标形状输入载荷均为逻辑 24 MiB（不扣缓存）；切段会改变事务分组、屏障次数、寻址及可用的共享容量，**不是只改变 occupancy 的实验**。总逻辑 MAC、字对数和 POPC 密度不变。

从仓库根目录：

```bash
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
bin=target/release/examples/mask2_lab
"$bin" verify-slabs --rtx > verify.jsonl
"$bin" slab-ab --rtx > pair-1.jsonl
"$bin" slab-ba --rtx > pair-2.jsonl
"$bin" slab-ba --rtx > pair-3.jsonl
"$bin" slab-ab --rtx > pair-4.jsonl
"$bin" slab-all --rtx > all.jsonl
```

`verify-slabs` = 12 个形状 × 6 个输入分布 × 4 个入口，全长精确回读。新增 `last` 仅最后一维非零，沿行/列改变符号，专门检查 slab 尾字、bit31 及第二片。适配器有 6 KiB 但不足 12 KiB 时改用 `verify-k16`（只编 K16 两个入口）；更低可用原 `reg2` 或显式 `cpu`。可将 `--rtx` 换为 `--vulkan llvmpipe` 复现软件路径，不能据此报告独显纪录。

`slab-ab` / `slab-ba` 各有 4 个变体，配对始终相邻：只比较相同分片策略的 K32/K16。每个进程预热各 20 次，五轮、每样本 20 次提交，复用原始 batch 计时。BA 将 AB 每轮和预热顺序完全逆转；四次进程用 AB、BA、BA、AB，平衡主顺序。`slab-all` 加上 naive、tiled、reg2、reg4、o3、o2、split4，是独立的 11 路对照，不并入配对结果。每个 JSONL 自带 adapter、backend、driver、顺序、单位、原始样本及中位数。不要把不同适配器的 JSONL 当成一组。

额外回归（无 Vulkan 不能算作通过）：

```bash
cargo test --locked --release -p trit-gpu --features gpu --lib mask2::tests
cargo test --locked --release -p trit-gpu --features gpu --lib k16_runs_on_a_device -- --ignored --nocapture
cargo test --locked --release -p trit-gpu --features gpu --example mask2_lab all_slab_cases -- --ignored --nocapture
```

6 KiB 测试用 `request_device` 真正将每组 shared 上限设为 6144 B，而非在报告里四舍五入；在该设备执行新两个入口，并检查 K32 的 12288 B 要求被 host 拒绝。它证明 pipeline 资源契约而非物理驻留率。另有地址模型测试枚举所有写入和各 scalar load 的 bank/广播地址，并检查配对调度的顺序平衡。

## KW32 算术对照：拆开 POPC 合并和有效位预计算

新增四个**单片**入口，使用同一 `src/matmul/mask2/arith_core.wgsl`。编译时确定 `arith_plane`（shared 第一个平面存什么）和 `arith_dot`（每个字对的运算）；没有供线程读取的模式变量，也没有热循环 `switch`。`mask2/arith.rs` 拼接的源码就是交给 `ShaderSource::Wgsl` 的完整模块。K32、K16 和原始 `matmul.wgsl` 对照仍保留。

| 入口 | shared 内容 | 逻辑点积 |
|---|---|---|
| `main_k32_raw4` | pos, neg | `pc(pp)+pc(nn)-pc(pn)-pc(np)` |
| `main_k32_union2` | pos, neg | `pc(pp\|nn)-pc(pn\|np)` |
| `main_k32_hot2` | pos, neg | 热循环构造 `M=pos^neg`，再用 `pc(v)-2*pc(d)` |
| `main_k32_staged2` | `M`, neg | 装入 shared 时构造 M，热循环用同一个 `four()` |

这里 `pp=ap&bp` 等，`v=M_A&M_B`，`d=v&(S_A^S_B)`。Raw4/Union2 两个并集分别消去的重复项 **相等**（都为 `ap&an&bp&bn`），所以差不变。Hot2/Staged2 连算法都相同，只移动有效位的构造位置。每个入口的组数、线程映射、共享槽位、12,288 B 容量、累加器、尾字/行列边界及 store 完全一致；目标形状每组 7 个显式屏障、1 dispatch/GEMM、无 clear。不能把比较 A 的整个时间差解释成孤立的单条 POPC 指令成本。

独立编译/复现（在项目根目录）：

```bash
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
bin=target/release/examples/mask2_lab
"$bin" arith-ir
"$bin" arith-wgsl main_k32_staged2 > main_k32_staged2.wgsl
# 真机一条命令：严格选择 4060 Ti / Vulkan；任一对拍/设备检查失败退出非零。
"$bin" qualify-arith --rtx > rtx-arith.jsonl
# 明确的软件适配器运行；不会给出 RTX 刷纪录判定。
"$bin" arith-suite --vulkan llvmpipe > soft-arith.jsonl
```

Suite 在同一个 device 上先做 12×6×4 次完整回读，之后生成一次计时用确定性输入，做 AB/BA/BA/AB 四块相邻配对，再做与全部 11 个旧对照同场的 `arith-all`。每个计时块单独建 plan、上传并预热，各变体在块内共用同一组 buffers。每条路径 20 次预热、5×20 次计时，检查在计时外、旧 split 路径的清零在计时内。每对记录 `100*(t_new/t_base-1)`；正号更慢。A 是 Union2 对 Raw4；B 是 Staged2 对 Hot2。AB 和 BA 的每轮次序相反。`arith-ir` 仅检查 wgpu 自带的 Naga 前端 IR（剔除不可达函数后统计），不是物理寄存器或 ISA 计数。四个 kernel 不需要额外特性；资源不足可显式用 `reg2` 或 `cpu`。

`qualify-arith` 不能用 `--vulkan llvmpipe` 代替 `--rtx`；成功的日志必须有 device、全部 exact/sample/median、`screen` 和最终 `suite_complete`。`screen` 比较最快候选与同次最快旧对照；早期门槛用 **0.000129 ns/MAC**（不是 0.129 ns/MAC）。即便某一轮同时过两关，也只是筛选结果，需要换序复测才能主张刷新纪录。要分别运行各段可使用 `verify-arith`、`arith-ab`、`arith-ba` 和 `arith-all`。

## 直接微块、列映射与 KStripe

本分支还加入一组 opt-in 入口：

- `main_stripe_*` / `main_burst_*`：KStripe 与 BurstFold，第一轮 K 维分条实验。
- `main_colmap_*`：列映射 P4/P8，第二轮列复用实验。
- `main_reuse_*`：直接微块 R4C4/R8C4/R4C8/R8C8，每线程 4×4、8×4、4×8、8×8 个输出；`main_reuse_r8c4_s2` / `main_reuse_r8c4_s4` 是固定 8×4 的 split-K=2/4 非默认成员。
- `mask2_lab` 增加 `stripe-suite`、`burst-suite`、`colmap-suite`、`reuse-suite`、`verify-reuse`、`verify-reuse-split`、`confirm-duel`、`confirm-sweep`、`confirm-sweep-all` 和对应的 `*-wgsl`/`*-ir` 入口。

这些入口不改变原 `matmul::run` 的默认顺序或自动选核。`confirm-duel` 固定两个 kernel、四块 AB/BA 交错、五轮、每样本 20 次提交，用独立进程复测；默认形状仍是 `512×4096×512`，新增 `--shape MxKxN` 只改形状。`confirm-sweep` 跑单个形状的一块（5 轮、每样本 20 次提交，共 5 对），`confirm-sweep-all` 用 4 个真正独立的子进程按 `AB/BA/BA/AB` 覆盖 4 个形状，每个子进程写一个 JSONL。

**真实显卡的结论与软件后端不同。** RTX 4060 Ti 上 8×8 对 Solo 只赢 3/20、4/20（+7.07%、+8.41%），8×4 赢 19/20、20/20（−9.80%、−11.07%）；8×4 直接对 8×8 为 17/20（−16.13%）。`verify-reuse --rtx` 的 784 个全矩阵检查为 0 mismatch。多形状复核（4 形状 × 4 独立进程）进一步显示 8×4 只在 512×4096×512、512×2048×512、1024×1024×1024 通过，256×4096×256 为 2/20、+7.48%；split-K 只在部分形状通过。详细原始读数、复现命令和解释边界见 [`RTX-4060TI.md`](RTX-4060TI.md) 与 [`RTX-4060TI-MULTISHAPE.md`](RTX-4060TI-MULTISHAPE.md)。
