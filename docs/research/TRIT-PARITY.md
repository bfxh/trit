# 合法 trit 模三求和：自适应与固定线性查询的精确分离

> 定位：给研究查询复杂度、三值表示和位平面实现的人。下文比较**同一个输入、同一个输出**，
> 问题是最坏需要几次线性测量，不是一般计算机跑几秒。基线 `b4039a2d`，2026-12-18。

## 结论和边界

[A/D] 对任意 `n ≥ 1` 和 `x ∈ {0,1,2}ⁿ`，计算 `S = Σ xᵢ mod 3`。两方都知道 n，
都只通过探针访问输入，选探针和处理答案不收费。精确输出是余数，不是只看一个输出轨。

| 每次返回 | 允许的测量 | 最坏精确次数 |
|---|---|---:|
| 一个 F₃ 元素 | 任意 F₃ 线性式 | 1 |
| 一个 bit | 根据先前答案任选各位置的布尔函数并异或 | n+1 |
| 一个 bit | 相同权限，但全部查询预先固定，任意解码 | 2n |

[A] `False, True, Unknown` 在这里是三个**代数标签** `0,1,2`，不是 K3 运算，
也不是把 `Ternary::index` 当余数。双轨 `a=[x=1]`, `b=[x=2]`，只有 `00,10,01`。
`dual_rail` 接上原 `TritMod3.val3`；`affine_local` 说明对三个合法点，任意局部布尔函数
都是双轨的仿射式。所以二值方可一次查询全部 2n 根轨的任意 XOR，含常量；更宽的逐符号
编码也给不出额外能力。**不允许**预存跨符号非线性摘要。两种探针都是全局测量，
不是把读所有 trit 当作一次内存访问。若要求只输出 `[S=r]`，F₃ 仍一次，二值自适应
至少 n、至多 n+1（`bit_lower` / `bit_upper`）；不把完整余数的精确等式套给判定位。

[D] 非空输入时常量不可能正确；空输入零次，Rust 单独处理。无条件的常数对线性差距只属于
这里的查询模型。普通 CPU 上两个位平面分别计数即可，无须按树执行。不推导电路规模、
BDD 节点数、存储、普通 RAM 时间、能耗或任何全局优越性。

## 先反驳两条过强推断

- [A] [原 ANF 结果](TRIT-MOD3-DEGREE.md)与 [PR 1572](https://github.com/bfxh/trit/pull/1572)
  在整个 `4ⁿ` 码空间取 `11→0`。`n=1,r=1` 的表按 `00,10,01,11` 排是 `0100`。
  改为 `0101` 就是 `a`，合法值不变，顶项系数从 1 到 0，次数 2 变 1。
  见 `single_rail` 和 Rust `invalid_extension_counterexample`。旧文中指数的是项数，
  不是次数。另一条猜想“完整余数必读 2n 个二值答案”也被 `n=2` 的 3 问树否证。
- [D] [MDD 第二轮](MDD-VS-BDD-ROUND2.md)和 [PR 1561](https://github.com/bfxh/trit/pull/1561)
  没有得到同函数 `4ⁿ/3ⁿ` 的图规模分离。满树、归约图、管理器分配量、可达节点不是一回事。
  `fair` 的 MDD 建图固定 Kleene，因此这里不把其他代数的行当成同任务证据。

查重范围：检索克隆时的公开 issue（171 条，含评论）和 PR（1,440 条的标题、正文及状态），
对文档、Lean、基准、测试做全目录索引和主题复核，未发现这组三个精确值。外部检索词含
`parity decision trees MOD3`, `linear sketches`, `ternary input`, `limited adaptivity`。
邻近题目包括 [Direct Sums for Parity Decision Trees](https://doi.org/10.4230/LIPIcs.CCC.2025.16)、
[Parity Decision Tree Complexity is Greater Than Granularity](https://arxiv.org/abs/1810.08668)。
外部仅据检索条目筛查，未能完整取得论文正文；没有用它们作为证明前提，也不主张首创。

## 证明的关键步骤

[D] [TritParity](../../lean/TritFormal/TritParity.lean) 定义 `Tree.run`、`Tree.depth` 与
`Tree.cost`。有限决策树的每个内部节点可选一整个新掩码，叶子直接给余数。

1. **构造。** 已处理前缀的和表示成 `c+t (mod 3)`，c 已知，隐藏位 t 只是上一个符号
   的局部函数，初值都是 0。追加符号只问 `q=t XOR a`：

   | 答案 | 新 c | 新 t | 依据 |
   |---|---|---|---|
   | 1 | c | `1-b` | `t+a=1` |
   | 0 | `c+2` | `[x=0]` | `2a-b ≡ -(a+b)`，且 `ab=0` |

   末尾再问一次隐藏位。`step`、`scan_spec`、`optimal_correct` 给出全长证明。每个实际
   查询只碰相邻两位置；Rust `protocol` 只收答案，构造不需要显式分配指数棵子树。
2. **任意首问都有盲区。** 每个位置有两个符号给相同局部答案，独立选择便得到一个
   `2ⁿ` 点的合法子立方，其上首问恒定。`hist_varies` 证明每个这样的立方上，三个余数
   的计数奇偶并非全相同（加一个坐标就是混合两种循环移位），故某个余数出现奇数次。
   对任意带符号乘积权，若各局部权和均偶，`divisibility` 证明深度 d 的树经任意整数
   读出后的加权和在 `d+k≤n` 时被 `2ᵏ` 整除。核心是 `split_mass`：把二倍分支和
   写成原权与按查询翻符号权下的四项，翻符号不破坏偶性。因此剩余深度至少 n。
   `hard_input` 用截断树把结论落实到某个**实际合法输入**，排除纯粹不可达的深路径。
3. **固定测量。** [TritSketch](../../lean/TritFormal/TritSketch.lean) 的 `transport` 将
   任意两个不同四码字的所有仿射响应差，同时搬到两个合法输入上。每个非零二位差都能
   由合法点对给出，交换该对方向不改 XOR，却能让余数差非零。于是正确固定测量的仿射
   延伸必须在 `4ⁿ` 个虚拟点上单射，虽不要求在非法点给正确输出。`fixed_lower` 用
   `4ⁿ ≤ 2ᵏ` 收尾；`read_all_correct` 读两轨取等。总定理是 `Sketch.separation`。

### 允许犯错也不能只问常数次

[D] `random_bound`：输入均匀，独立随机种子均匀选非空有限树列表（允许重复），
每棵深度 ≤ d。若成功率为 P，则

```text
3P - 1 ≤ 2 (2ᵈ - 1) (2/3)ⁿ
P ≥ 2/3  ⇒  3ⁿ ≤ (2ᵈ - 1) 2ⁿ⁺¹
```

证明全用整数计数。命中记 2，未命中记 −1。三个平移的分数之和为零，乘任意局部 ±1
符号后取和的绝对值至多为原最大绝对值的两倍，故叶子相关和至多 `2ⁿ⁺¹`。再用
`split_mass` 对树归纳，均匀权时去掉常数项，得到 `(叶数−1)·2ⁿ⁺¹`。列表逐项累加。
这给出线性下界；`random64` 在 n=64 时给出至少 37 问，不是说 37 问足够。
若每个输入成功率都 ≥ 2/3，平均也必然满足；不涉及期望停止时间或任意非均匀输入。

## 独立验证和二进制宿主读数

[D] [Rust 例程](../../crates/trit-mdd/examples/mod3_parity.rs) 的最优化器不调用上述构造。
自适应端枚举全部非零双轨掩码，以剩余输入集合和预算为状态，叶子选多数标签；固定端
求覆盖全部异色对 XOR 差的最少掩码。两边都不预先填入最优次数。

| n | 预算 d 从 0 开始的最优正确数（到首次全对） | 自适应 | 固定 |
|---:|---|---:|---:|
| 1 | 1, 2, 3 | 2 | 2 |
| 2 | 3, 5, 8, 9 | 3 | 4 |
| 3 | 9, 13, 19, 24, 27 | 4 | 6 |

[B] **把问答序列变成一次整字加法。** 低位在前，`A,B` 是两个 64 位平面，
`P=0xaaaaaaaaaaaaaaaa`。令 `G=(~A)&(B XOR P)`，带溢出地加 `(A|G)+G`。
进位恰为隐藏位异或当前位号的奇偶，故低 64 位结果异或 P 就是 64 个 q，
溢出位是末态 t。一个字的余数为 `(popcount(q)+t+2) mod 3`（`−64 ≡ 2`）。
每字重启，尾部补零。`Carry.ripple`、`Carry.word64` 验算自然数等式；它们不是
Rust 到机器码的精化证明。与直接两平面 popcount 相比，源码每字少一次计数，却多了
逻辑操作和溢出处理；不声称汇编指令数或运行时间必减。

[B] 独立标量模三基准对拍 `n=0..11` 的全部 265,720 个输入；另测跨字、全常量、
单点、交替、百万位和 10,000 个固定种子随机字的每个响应与末位。
`planes` 直接按 `popcount(A)+2·popcount(B)` 取模；`packed` 为进位内核，
`adaptive` 是逐问模拟。三者读取同一个已打包的 `TriVec`，不计转换。

2026-12-18，Windows 10.0.26300.10251，i7-13650HX，rustc 1.100.1，release 本机指令集。
固定种子 `0x59e1349aee352601`，热输入；每组 9 次轮换顺序、取中位数。每次计时按
`max(2, floor(B/n))` 次调用，前两列 B=2²⁶，逐问 B=2²⁰，均折算成 ns/trit。
独立串行运行 5 组，表中各列分别取组中位数，最后一列括号为组间最小和最大值。

| n | planes | packed | adaptive | planes/packed（越大越利于 packed） |
|---:|---:|---:|---:|---:|
| 64 | 0.05082 | 0.05429 | 2.00443 | 0.907 (0.671–0.946) |
| 4096 | 0.00494 | 0.00693 | 3.90854 | 0.728 (0.683–0.748) |
| 65537 | 0.00448 | 0.00608 | 5.62898 | 0.734 (0.658–0.875) |
| 1048576 | 0.00456 | 0.00621 | 5.70402 | 0.743 (0.685–0.745) |

**负结果 [B]**：串行的 20 个规模×组读数都不及直接两平面计数。另一次和全仓测试并发的
试跑在 64/4096/65537/1048576 四档给出 1.324/1.260/1.995/0.780，方向不稳定；
不据此宣称加速。未绑核，非冷缓存或外存吞吐测量，真实硬件应重新量。

## 复现

在仓库根目录，用与 `lean/lean-toolchain` 一致的 Lean 4.37.1、Rust、Python 和可用的
C 编译器运行。下列为 bash；全工作区建议将 Cargo 目标目录放到有足够空间的盘。

```bash
(cd lean && lake build)
(cd lean && printf '%s\n' 'import TritFormal' 'open TritFormal.TritParity' \
  '#print axioms Sketch.separation' '#print axioms hard_input' '#print axioms bit_lower' \
  '#print axioms random_bound' '#print axioms random64' '#print axioms Carry.word64' | lake env lean --stdin)
python scripts/lean_axioms.py
python scripts/lean_proof_triple.py
cargo test --locked -p trit-mdd --example mod3_parity
cargo test --locked -p trit-mdd
for i in 1 2 3 4 5; do
  RUSTFLAGS="-C target-cpu=native" cargo run --locked --release -p trit-mdd --example mod3_parity || exit 1
done
cargo test --workspace --locked --no-fail-fast
cargo test -p trit-policy --test frontier_design
python scripts/module_budget.py
python scripts/sync_handoff_snapshot.py --check
```

## 未证栏

- [D] 单一判定位的一般精确深度在 n 和 n+1 之间；随机界没有匹配上界；有限轮自适应折中未解。
- [D] 两个最优计数器只跑到 n=3。一般结论依靠 Lean 的归纳与计数，不是把小样本外推。
- [B] 还没有从 Rust 的指针、尾位不变量到 Lean 的端到端精化；还需形式化实现和编译桥。
- [A/D] 不含非线性全局探针、原生器件速度和能耗；历史优先权需继续查阅全文并独立同行复核。
