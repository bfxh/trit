# 三值原生 MDD vs 双轨 BDD（第二轮）：公平口径、指数墙与 radix 扫参

接 [MDD-VS-BDD.md](MDD-VS-BDD.md) 列出的三个未打靶子：BDD 侧 `Encoder` 补子树记忆化并补齐
**完整三值函数**口径（`True` 半 + `Unknown` 半，四种静态序取最优）、把 `3^n vs 4^n` 的
计数差距量成真实节点数、把 `Packing::packed` 的打包宽度（radix 3 / 9 / 27）扫参。

## 本轮新增的 API 口径

- **`trit-bdd::function_bdd_nodes(expr, alg, binary_vars, request)`**：返回
  `FunctionNodes { true_nodes, unknown_nodes, total_nodes }`。两半都按
  `Bdd::size()` 计（非常量 = 内部节点 + 2 终端，常假 = 1），不含合法域守卫
  （双轨非法码 `(t, x) = (1, 1)` 在两半里都落到 `False`）。旧文档的 `bdd_nodes`
  只量了「= True」且带守卫的一半，不能与新口径混比。
- **`function_bdd_nodes_from_table(vars, values)`**：按 `trit_eval::assignment_index`
  编号（`False=0, True=1, Unknown=2`，`vars[0]` 最低位，长 `3^n`）从完整真值表直接建
  双轨 BDD；**`boolean_bdd_nodes_from_table(vars, bits)`**：普通 `m` 位布尔随机函数
  （长 `2^m`，`vars[0]` 最低位）作二进制最坏情形基线。
- **`trit-mdd::Mdd::from_truth_table(values)`**：同一编号约定，自底向上经 `Mdd::mk`
  归约与共享，建规范 MDD（只支持全三值打包，含二值槽位返回 `MddError::Malformed`，见 `crates/trit-mdd/tests/truth_table.rs`）。
- **`Encoder` 记忆化**：`trit-bdd` 的编码器以 `Expr` 节点地址为键缓存已编码子树，
  建图不再逐门重复展开（`encode` / `binary_op` 改为 `&mut self`，对外 API 不变）。
- 复算：`cargo bench -p trit-mdd --bench fair | wall | radix`
  （`crates/trit-mdd/benches/{fair,wall,radix}.rs`，2026-12-17 同一台 Linux 云主机互斥跑，
  耗时波动约 ±20%；节点数为确定值）。

## 读数 1：完整三值函数口径（Kleene，四种静态序最优）

`mdd_nodes` = radix-3 MDD 可达内部节点；`bdd_nodes` = 首次出现序的完整函数总节点
（`total_nodes`）；`bdd_best` = `Appearance / Reverse / FrequencyDesc / FrequencyAsc`
里最小的总节点数。

| family | n | mdd_nodes | bdd_nodes | bdd_best | best_order | mdd_us | bdd_us |
|---|---:|---:|---:|---:|---|---:|---:|
| and_chain | 4 | 7 | 29 | 29 | appearance | 13.4 | 56.3 |
| and_chain | 6 | 11 | 43 | 43 | appearance | 22.9 | 111.3 |
| and_chain | 8 | 15 | 57 | 57 | appearance | 33.2 | 190.7 |
| and_chain | 10 | 19 | 71 | 71 | appearance | 58.0 | 296.2 |
| and_chain | 12 | 23 | 85 | 85 | appearance | 63.6 | 405.2 |
| or_chain | 4 | 7 | 31 | 28 | reverse | 12.4 | 62.0 |
| or_chain | 6 | 11 | 47 | 40 | reverse | 21.6 | 131.7 |
| or_chain | 8 | 15 | 63 | 52 | reverse | 34.1 | 253.1 |
| or_chain | 10 | 19 | 79 | 64 | reverse | 46.4 | 377.3 |
| or_chain | 12 | 23 | 95 | 76 | reverse | 72.8 | 547.9 |
| xor_chain | 4 | 7 | 27 | 25 | reverse | 12.6 | 57.8 |
| xor_chain | 6 | 11 | 39 | 35 | reverse | 21.0 | 127.3 |
| xor_chain | 8 | 15 | 51 | 45 | reverse | 35.9 | 233.0 |
| xor_chain | 10 | 19 | 63 | 55 | reverse | 46.1 | 352.4 |
| xor_chain | 12 | 23 | 75 | 65 | reverse | 65.4 | 505.1 |
| implies_chain | 4 | 7 | 35 | 34 | reverse | 13.8 | 61.3 |
| implies_chain | 6 | 11 | 51 | 51 | appearance | 27.3 | 131.0 |
| implies_chain | 8 | 15 | 67 | 67 | appearance | 43.6 | 231.9 |
| implies_chain | 10 | 19 | 83 | 83 | appearance | 64.1 | 336.8 |
| implies_chain | 12 | 23 | 99 | 99 | appearance | 94.4 | 500.1 |
| equiv_chain | 4 | 13 | 45 | 45 | appearance | 19.1 | 99.1 |
| equiv_chain | 6 | 23 | 73 | 73 | appearance | 42.2 | 228.0 |
| equiv_chain | 8 | 33 | 101 | 101 | appearance | 69.3 | 392.2 |
| equiv_chain | 10 | 43 | 129 | 129 | appearance | 100.1 | 606.1 |
| equiv_chain | 12 | 53 | 157 | 157 | appearance | 135.2 | 858.7 |
| majority3 | 3 | 7 | 29 | 29 | appearance | 15.5 | 79.8 |

三种代数语义（n=8，majority3 为 n=3；`bdd_best` 同为四序最优）：

| alg | family | n | mdd_nodes | bdd_nodes | bdd_best |
|---|---|---:|---:|---:|---:|
| Kleene | implies_chain | 8 | 15 | 67 | 67 |
| Kleene | equiv_chain | 8 | 33 | 101 | 101 |
| Kleene | xor_chain | 8 | 15 | 51 | 45 |
| Kleene | majority3 | 3 | 7 | 29 | 29 |
| Łukasiewicz | implies_chain | 8 | 15 | 81 | 81 |
| Łukasiewicz | equiv_chain | 8 | 33 | 125 | 125 |
| Łukasiewicz | xor_chain | 8 | 15 | 91 | 80 |
| Łukasiewicz | majority3 | 3 | 7 | 29 | 29 |
| Bochvar | implies_chain | 8 | 15 | 68 | 68 |
| Bochvar | equiv_chain | 8 | 33 | 83 | 83 |
| Bochvar | xor_chain | 8 | 15 | 51 | 45 |
| Bochvar | majority3 | 3 | 7 | 28 | 28 |

等价判定 + 反例提取（`decide_equiv` vs `equivalent_bdd_with`，均无合法域守卫；
`nodes` 是**差集图**规模，MDD 侧不计终端、BDD 侧含终端；两引擎结论一致才打印）：

| pair | verdict | mdd_nodes | bdd_nodes | mdd_wit | bdd_wit | mdd_us | bdd_us |
|---|---|---:|---:|---|---|---:|---:|
| and_vs_or_8 | differ | 142 | 57 | true | true | 70.7 | 486.8 |
| and_left_vs_right_8 | equiv | 64 | 1 | false | false | 70.5 | 371.6 |
| implies_vs_and_8 | differ | 92 | 48 | true | true | 77.6 | 464.8 |
| majority3_swap | equiv | 16 | 1 | false | false | 29.6 | 168.2 |

## 读数 2：`3^n vs 4^n` 指数墙

`mdd` = `from_truth_table` 建的 radix-3 MDD 节点数；`bdd_t / bdd_u / bdd_all` =
同一张三值真值表建的双轨 BDD 的 True 半 / Unknown 半 / 总和；`bin_bdd` =
**2n 个独立布尔变量**的随机真值表建的 BDD（表长 `4^n`，`n>10` 未跑）。

| n | 3^n | 4^n | mdd | bdd_t | bdd_u | bdd_all | bin_bdd | mdd_us | bdd_us | bin_us |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 4 | 81 | 256 | 27 | 43 | 33 | 76 | 75 | 14.8 | 9.2 | 10.7 |
| 6 | 729 | 4 096 | 145 | 226 | 228 | 454 | 733 | 68.1 | 41.6 | 92.6 |
| 8 | 6 561 | 65 536 | 1 100 | 1 364 | 1 365 | 2 729 | 8 313 | 840.3 | 313.5 | 1 352.4 |
| 10 | 59 049 | 1 048 576 | 8 849 | 8 523 | 8 471 | 16 994 | 107 070 | 8 536.6 | 2 238.6 | 19 618.4 |
| 12 | 531 441 | 16 777 216 | 48 180 | 66 320 | 66 309 | 132 629 | — | 76 783.3 | 18 933.0 | — |

## 读数 3：radix 打包宽度扫参

`Packing::packed(vars, group)`：`group=1/2/3` → 层基数 `3/9/27`。`nodes` = 可达节点数；
`bytes` = 按 `Node { level: u32, children: Box<[NodeId]> }` 的负载 `24 + 4 × 层基数`
求和（不含哈希 cons 表与分配器头）；`us` = 建图中位数。每格写 `g1 / g2 / g3`。

| family | n | nodes (g1/g2/g3) | bytes (g1/g2/g3) | us (g1/g2/g3) |
|---|---:|---|---|---|
| and_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 23.4 / 20.3 / 23.6 |
| and_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 60.6 / 42.1 / 52.1 |
| and_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 63.8 / 56.1 / 72.5 |
| or_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 21.0 / 19.2 / 23.9 |
| or_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 43.9 / 40.4 / 51.9 |
| or_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 61.3 / 54.3 / 70.4 |
| xor_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 21.1 / 19.2 / 23.6 |
| xor_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 44.0 / 40.8 / 51.9 |
| xor_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 60.5 / 54.7 / 70.9 |
| implies_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 26.4 / 22.6 / 27.9 |
| implies_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 65.1 / 58.0 / 74.0 |
| implies_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 92.1 / 80.5 / 111.1 |
| equiv_chain | 6 | 23 / 11 / 6 | 828 / 660 / 792 | 40.4 / 37.4 / 44.6 |
| equiv_chain | 10 | 43 / 21 / 15 | 1 548 / 1 260 / 1 596 | 106.0 / 90.1 / 107.3 |
| equiv_chain | 12 | 53 / 26 / 16 | 1 908 / 1 560 / 2 112 | 150.5 / 118.9 / 155.3 |
| majority3 | 3 | 7 / 4 / 1 | 252 / 168 / 132 | 15.1 / 14.7 / 14.4 |

## 读法

1. **`[A]` 口径补平后，完整三值函数的节点差比旧表更大**：26 个 Kleene 读数全部
   `mdd_nodes < bdd_best`；`and_chain n=12` 23 vs 85（3.7×）、`implies_chain n=12`
   23 vs 99（4.3×）、`or_chain n=12` 23 vs 76（3.3×）、`equiv_chain n=12` 53 vs 157（3.0×）、
   `majority3` 7 vs 29（4.1×）。旧表 `and_chain n=12` 只差 23 vs 26，是因为旧口径只算了
   「= True」带守卫的一半；完整函数必须两半都算。四种静态序最多把 BDD 拉回 20%
   （`or_chain n=12` 95→76、`xor_chain n=12` 75→65），换序救不回来。
   三种语义（Ł3 / B3）下差距同量级，`equiv_chain` 在 Ł3 是 33 vs 125（3.8×）。
2. **`[B]` 差距来自双轨表示本身**：同一个三值函数，双轨 BDD 每个 trit 要两层布尔变量、
   两半（True/Unknown）各建一份图，`bdd_all = bdd_t + bdd_u` 基本是两倍关系；
   三值原生 MDD 一层三叉、只建一张图。`and_chain` 这类每层只多一个分支的函数，
   双轨仍要 85 个节点，是实打实的编码税，不是实现慢。
3. **`[D]` 时间差在公式族上是实现红利，不是基数结论**：`Encoder` 加入记忆化后，
   Kleene 公式族 MDD 仍快 3–6×（`equiv_chain n=12` 135 vs 859 µs，`and_chain n=12`
   64 vs 405 µs）；但**从完整真值表建图时反过来**：`wall` 里 `n=12` MDD 76.8 ms、
   BDD 18.9 ms，MDD 慢 4×——`from_truth_table` 逐节点分配 `Vec` + `HashMap<Box<[NodeId]>>`，
   BDD 侧用 `u32` 节点表。这一项记实现成熟度，不是 MDD 的固有代价。
4. **`[A]` radix-9 是当前最优默认档，radix-27 只该用于叶子打包**：`group=2` 在
   全部 12 变量读数里节点约减半（`and_chain` 23→11、`equiv_chain` 53→26）、字节最低
   （660 vs 828 / 924）、耗时也最低（56.1 vs 63.8 / 72.5 µs）；`group=3` 节点再降
   （7 / 16）但 27 路 `apply` 分支让字节和耗时都回升。`majority3`（3 变量）例外：
   `group=3` 一层收成 1 个节点、132 字节。建议默认 `group=2`，变量数 ≤ 3 的短函数可用
   `group=3`。

### 负结果（留档）

- **同函数的 `3^n vs 4^n` 指数墙量不到**：`n=4..12` 上 MDD 与双轨 BDD 都随 `3^n` 增长
  （`mdd / 3^n` 从 0.33 降到 0.09，`bdd_all / 3^n` 从 0.94 降到 0.25），BDD 没有按
  `4^n` 爆掉——双轨编码里的非法码 `(1,1)` 在真值表建图时直接落到 `False`，同一三值函数
  只有 `3^n` 个合法叶子。`4^n` 只出现在把 `2n` 根导轨当**独立布尔变量**时：`bin_bdd`
  `n=10` 107 070 个节点，是同表 `bdd_all` 的 6.3×、MDD 的 12.1×；但那是另一个函数，
  不能写成「MDD 比 BDD 省 `(4/3)^n`」。Lean 的 `three_pow_lt_four_pow` 证明的是计数差距，
  不是同函数图规模的差距。
- **等价判定的节点账微缩**：差集图上 BDD 反而更小（`and_vs_or_8` 57 vs 142、
  `implies_vs_and_8` 48 vs 92），因为 MDD 差集图按三叉层展开、BDD 差集是布尔图；
  两边结论与反例有无一致（`and_left_vs_right_8`、`majority3_swap` 判等价，BDD 差集
  退化成 1 个常假终端）。耗时仍是 MDD 快 3–6×，同样含实现因素。
- **`bin_bdd` 在 n=12 未跑**：表长 `4^12 = 16.7M`，本轮跳过；`wall` 表内已标 `—`。

## 边界

- MDD 节点数不计终端（3 个终端 `F/U/T`），BDD 节点数按 `Bdd::size()` 含终端
  （差 1–2 个节点，对 3–4× 的差无影响）；两边都不是加权节点数或内存字节数。
- `wall` 随机族每个 `n` 只跑固定种子一条表；读的是该条表的节点数，不是期望值。
- 完整函数口径无合法域守卫：比较的是「同一三值函数在两种表示下的规范图」，不含
  把双轨防非法态的逻辑算进去；真实电路做双轨编码时那部分守卫还要另加（`[B]` 更多）。
- 耗时含 `trit_bench` 之外的全部实现细节（分配器、哈希表、节点表布局），只能同机复算。