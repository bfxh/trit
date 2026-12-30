# 三值原生 MDD vs 双轨 BDD：同一函数族对撞读数

方向①（状态空间）的第一刀：同一批 `Expr`、同一语义（Kleene）、同一变量顺序（首次出现），
`trit-mdd`（radix-3 原生多值决策图）与 `trit-bdd`（2 bit/trit 双导轨 BDD）各走各的
构造路径，量最终规范图规模与耗时。

## 口径

- **MDD 侧** `mdd_nodes`：`Mdd::build_expr`（`Packing::ternary`，一层一个 trit，radix 3）
  建完后从根**可达**的节点数（终端不计）。`mdd9_nodes` 同法，但 `Packing::packed(vars, 2)`
  （一层两个 trit，层基数 9）。
- **BDD 侧** `bdd_nodes`：`quantify_bdd_with(expr, &[], Quantifier::Exists, …)` 的
  `Quantified::nodes()`，即双导轨编码在合法三值域上「表达式 = True」的 BDD 节点数
  （含每个变量一条 `¬(t ∧ x)` 的合法域守卫）。
  注意这不是完整的三值函数：它不含「表达式 = Unknown」那一半，读的时候要带这个口径。
- **时间**：`trit_bench::Bench` 同机 15 轮交错，中位数（µs），含建图 + 数节点；
  两边都在闭包里新建管理器，不跨轮复用哈希表。
- **随机族**：`SeedRng` 固定 20 个种子，`leaves` 是表达式叶子数；表里报中位数。
- **二值域对照**：同一批公式把全部变量标成二值（`trit-bdd` 的 `binary_vars` 只建 `t` 导轨；
  `trit-mdd` 的 `Packing::new(..., binary = 全 true, 1)` 退成 radix-2）。
- 复算：`cargo bench -p trit-mdd --bench vs_bdd`（`crates/trit-mdd/benches/vs_bdd.rs`）。
- 耗时是单次运行的中位数读数，同机重跑波动约 ±20%；**节点数是确定的**，重跑逐位相同。

## 读数（同一台 Linux 云主机，互斥跑，2026-12-16）

三值域（全三值变量，Kleene）：

| family | n | mdd_nodes | bdd_nodes | mdd9_nodes | mdd_med_us | bdd_med_us | mdd9_med_us |
|---|---:|---:|---:|---:|---:|---:|---:|
| and_chain | 4 | 7 | 10 | 3 | 11.7 | 71.3 | 8.8 |
| and_chain | 6 | 11 | 14 | 5 | 19.0 | 122.6 | 16.5 |
| and_chain | 8 | 15 | 18 | 7 | 29.5 | 214.5 | 25.7 |
| and_chain | 10 | 19 | 22 | 9 | 40.0 | 321.7 | 36.0 |
| and_chain | 12 | 23 | 26 | 11 | 59.1 | 440.0 | 49.6 |
| or_chain | 4 | 7 | 13 | 3 | 8.9 | 62.4 | 7.7 |
| or_chain | 6 | 11 | 19 | 5 | 19.3 | 149.0 | 15.6 |
| or_chain | 8 | 15 | 25 | 7 | 29.8 | 264.1 | 25.7 |
| or_chain | 10 | 19 | 31 | 9 | 42.4 | 421.4 | 37.1 |
| or_chain | 12 | 23 | 37 | 11 | 64.9 | 606.5 | 55.7 |
| xor_chain | 4 | 7 | 10 | 3 | 9.0 | 58.0 | 7.9 |
| xor_chain | 6 | 11 | 14 | 5 | 17.9 | 135.1 | 15.3 |
| xor_chain | 8 | 15 | 18 | 7 | 36.6 | 282.4 | 33.7 |
| xor_chain | 10 | 19 | 22 | 9 | 51.4 | 430.2 | 44.5 |
| xor_chain | 12 | 23 | 26 | 11 | 57.3 | 571.4 | 50.0 |
| implies_chain | 4 | 7 | 18 | 3 | 10.0 | 61.2 | 8.3 |
| implies_chain | 6 | 11 | 28 | 5 | 21.7 | 137.2 | 18.0 |
| implies_chain | 8 | 15 | 38 | 7 | 37.2 | 254.2 | 32.4 |
| implies_chain | 10 | 19 | 48 | 9 | 56.0 | 383.1 | 48.9 |
| implies_chain | 12 | 23 | 58 | 11 | 88.7 | 532.8 | 69.3 |
| equiv_chain | 4 | 13 | 16 | 6 | 15.3 | 96.2 | 15.3 |
| equiv_chain | 6 | 23 | 24 | 11 | 36.6 | 231.4 | 33.6 |
| equiv_chain | 8 | 33 | 32 | 16 | 62.6 | 417.1 | 53.8 |
| equiv_chain | 10 | 43 | 40 | 21 | 94.9 | 639.7 | 81.2 |
| equiv_chain | 12 | 53 | 48 | 26 | 131.8 | 930.5 | 109.3 |
| majority3 | 3 | 7 | 11 | 4 | 11.1 | 75.9 | 10.9 |
| random | 5 | 8 | 13 | — | 20.4 | 154.9 | 22.1 (leaves=8) |
| random | 6 | 15 | 24 | — | 37.4 | 300.3 | 39.6 (leaves=12) |
| random | 8 | 27 | 35 | — | 50.4 | 398.3 | 53.0 (leaves=12) |
| random | 10 | 53 | 59 | — | 96.9 | 823.6 | 111.6 (leaves=16) |

二值域对照（`binary_vars` = 全部变量；`trit-bdd` 只建 `t` 导轨，`trit-mdd` radix-2）：

| family | n | mdd_nodes | bdd_nodes | mdd_med_us | bdd_med_us |
|---|---:|---:|---:|---:|---:|
| and_chain | 12 | 12 | 14 | 28.4 | 17.2 |
| implies_chain | 12 | 12 | 14 | 26.0 | 16.9 |
| equiv_chain | 12 | 23 | 25 | 53.6 | 28.4 |
| majority3 | 3 | 4 | 6 | 6.6 | 6.1 |

## 读法

1. **`[A]` 三值原生规范图的节点数在多数函数族上更少**：30 个三值族读数里 27 个
   `mdd_nodes ≤ bdd_nodes`（3 个例外全是 `equiv_chain n≥8`，见负结果 1）；
   `implies_chain n=12` 是 23 vs 58（2.5×），`or_chain n=12` 23 vs 37（1.6×），
   `and_chain`/`xor_chain` 则是 23 vs 26（1.13×，几乎持平）。**同一批函数里红利的幅度差 2 倍以上**，
   不是一个常数因子。
2. **`[B]` 双轨税的大小由函数结构决定**：`bdd_nodes` 里含每变量一条 `¬(t∧x)` 合法域守卫
   （n=12 时守卫本身是一串 12 个子句的合取），`and_chain` 只差 3 个节点（23 vs 26）；
   `implies_chain` 的 58 则比 23 多 35 个，是「Unknown 走双轨表」在 BDD 里拆出的额外结构。
3. **`[D]` 时间差里有实现成熟度，不能全记到基数账上**：MDD 侧 `build_expr` 按子树指针记忆化 +
   哈希 cons；`trit-bdd` 的 `Encoder` 是逐门 3×3 真值表展开、无子树记忆化。
   三值域中位耗时 MDD 快 5–10×（`and_chain n=12`：59 vs 440 µs），但二值域对照里
   双轨 BDD 反超（17 vs 28 µs）——**这条不能写成「MDD 比 BDD 快 10 倍」的基数结论**。
4. **`[A]` radix-9 又把节点砍一半**：`mdd9_nodes` 在 `and_chain n=12` 是 11（radix-3 是 23，
   BDD 是 26），耗时也略低（50 vs 59 µs）；`equiv_chain n=12` 26 vs 53。一层两个 trit 的
   打包宽度是真实可用的旋钮，代价是层内 `apply` 的 9 路分支（本表规模内没吃亏）。

### 负结果（留档）

- **`equiv_chain` n≥8 双轨 BDD 节点反而更少**：n=8 32 vs 33、n=10 40 vs 43、n=12 48 vs 53。
  这个函数族里 MDD 的 3 叉层比 BDD 的导轨层更胖；**「三值原生一定更小」是假的**，要按函数族选。
- **二值域里双轨 BDD 不付税**：`trit-bdd` 对二值变量只建 `t` 一根导轨，节点只比 radix-2 MDD
  多 1–2 个，耗时反超（见上表）。变量其实是二值时三值原生没有任何结构优势。
- **没有量到 `3^n` vs `4^n` 的指数墙**：本表规模 n≤12 的结构化公式两边都没到爆炸点；
  「满三叉树 `3^n` 叶子 vs 双轨 `4^n` 码字」现在只在 Lean 侧证了计数（`TritFormal.TritMDD`
  的 `three_pow_lt_four_pow` / `invalidCodes_pos`），还没有一个 Rust 端真实函数族把这条差距
  量成节点数或时间。这是这条线下一步该打的靶子。

## 边界

- BDD 侧读的是「`expr = True` 的合法域 BDD」节点数，不是完整三值函数（缺 Unknown 那一半），
  与 MDD 侧「整棵规范图可达节点」不是同一个对象；比较的是量级，不是逐节点对等。
- 固定变量序（首次出现）与 Kleene 语义；没试变量排序（`equivalent_bdd_best` 的 4 种静态序）
  与 Łukasiewicz / Bochvar。
- 时间含 `trit_bench` 测量框架之外的一切实现细节（哈希表实现、分配器、biodivine 的
  管理器设计），只能同机复算，不能跨机器对比。