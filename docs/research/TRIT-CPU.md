# 三元 Golay 伴随式与流式 mod-3 校验：CPU 可落地性实证

状态：`[B]` 本机基准读数（2026-12-21）；`[D]` 边界见文末。承接
[`TRIT-LINEAR.md`](TRIT-LINEAR.md) 的 `[A]` 查询复杂度分离：这一轮不看抽象探针次数，
只看普通二进制 CPU 上**同输入、同输出**到底有没有可利用的时间差。

## 问题与口径

[`TRIT-LINEAR.md`](TRIT-LINEAR.md) 证明 `L_a(x)=Σ aᵢxᵢ (mod 3)` 在原生 F₃ 测量下 1 次、
只许二值 bit 查询时支撑 `k` 的行至少 `k+1` 次自适应 / `2k` 次固定。它没有回答 CPU 上
能否兑现——CPU 仍是二进制，所有实现最终都编译成位运算、查表和 `popcount`。

本轮选两条仓库真实负载，所有路径对同一批输入给出同一个值：

1. **Golay `[11,6,5]` 伴随式**：`11 trit → 5 trit` 状态索引（base-3 `0..243`），对应
   `crates/trit-ops/src/golay.rs` 的 `Golay11::syndrome`，也是 `decode_into` 的入口。
2. **流式带权 mod-3 校验**：`n = 2²⁰ = 1,048,576` trit，偶位权重 `1`、奇位权重 `2`，
   对应校验和/流式校验子场景。

二进制基线分两层：一是把输入压成 2 bit/trit 后用字节 LUT 或标量解码（同任务、同输出）；
二是位平面 `popcount`（同任务、同输出）。另外保留两个负面对照：从 `&[Trit]` 现场打包
位平面（不分配 / 经 `TriVec` 二次打包）。

## 实现与生产改动

- 新增 `crates/trit-ops/benches/f3_linear.rs`，`crates/trit-ops/Cargo.toml` 注册为
  `[[bench]] name = "f3_linear" harness = false`。程序先做正确性断言，再计时：
  - Golay：穷举全部 `3¹¹ = 177,147` 个合法 trit 字，旧标量参考、仓库
    `Golay11::syndrome`、独立位平面实现、分块查表参考四者逐一相等。
  - 流式：`want=2`，标量、预打包位平面、单遍打包位平面、经 `TriVec` 打包、2-bit 标量、
    2-bit 字节 LUT 六者逐一相等。
- `crates/trit-ops/src/golay_syn.rs` 把 6+5 分块表移出 `golay.rs`（模块预算 382 行上限）：
  前 6 trit 表 729 项、后 5 trit 表 243 项，每项是 5 路 F₃ 伴随式的 `(one, two)` 双平面；
  `add_planes` 按位完成 5 路 mod-3 加法；1024 项 `pack` 表转 base-3 索引。
  `Golay11::new()` 构造时建表一次，`Golay11::syndrome` 只做两次分块索引 + 双平面加法 + 打包。
  旧标量实现 `syndrome_of` 仅留在构造期建 243 项错误表。
- 生产代码走分块查表；位平面 `popcount` 作为独立对照留在基准里，不替换 `Golay11`。

## 结果：Golay `[11,6,5]` 伴随式

环境：Windows 11 专业版 10.0.28000，Intel Core Ultra 7 270K Plus，rustc 1.100.1
（`x86_64-pc-windows-gnu`），release 默认优化；未绑核。`iters=100_000, rounds=25`，
每批中位数；表中为三次独立运行的中位数（各次波动 ≤0.1 ns）。

| 实现 | ns/次 | 相对旧标量 |
|---|---:|---:|
| 旧标量加权线性式（冻结参考，对应改动前 `Golay11::syndrome`） | 41.15 | 1.00× |
| 仓库现 `Golay11::syndrome`（6+5 分块查表 + 5 路 F₃ 平面加法） | **5.63** | **7.31×** |
| 独立位平面实现（`&[Trit]` → `(pos, neg)` 双平面 + 运行时掩码 `popcount`） | 8.82 | 4.66× |
| 位平面 kernel（预打包 `u16` 双平面，固定掩码 `popcount`） | 4.25 | 9.68× |
| 独立分块查表参考（同算法，运行时建表） | 5.45 | 7.55× |

读法：

- 仓库查询路径相对改动前在同输入、同输出上快约 **7.3×**；这是当前可复算的正面读数。
- 位平面 kernel 的 `9.7×` 需要调用方**已经持有** `u16` 双平面；把 11 个 `Trit` 现场
  压成双平面会吃掉 4 ns 左右，落到独立位平面的 `4.7×`，但仍快于旧标量。
- 分块查表在查询侧略快于现场打包的位平面，因为 6+5 两块表把 11 次 trit 分类压缩成
  两次索引构造；代价是 `Golay11` 每次构造约 4 KB 表，构造只发生一次（`frame.rs` 用
  `OnceLock` 缓存 `FrameCodec`）。

## 结果：流式带权 mod-3 校验

`n = 2²⁰`，`rounds=101`，每次整段计时取中位；输入在循环外准备好，不计分配。

| 实现 | ns/轮 | 相对标量 |
|---|---:|---:|
| 标量 `&[Trit]`（1 B/trit） | 102,500 | 1.00× |
| 位平面 + `popcount`（预打包，2 bit/trit） | **23,000** | **4.46×** |
| 位平面单遍从 `&[Trit]` 打包（不分配） | 753,100 | 0.14× |
| 位平面经 `TriVec` 二次打包 | 664,000 | 0.15× |
| 2-bit 打包标量解码（2 bit/trit） | 58,700 | 1.75× |
| 2-bit 打包 + 字节 LUT（每字节 4 trit，2 bit/trit） | **33,700** | **3.04×** |

读法：

- 只要数据**保持**在 2 bit/trit 打包表示里，位平面 `popcount` 4.5×、2-bit 字节 LUT 3.0×，
  都是同任务同输出的真实 CPU 正收益。
- 如果输入是现成的 1 B/trit `&[Trit]` 且每轮都要重新打包，两种打包路径都只有 **0.14–0.15×**：
  逐 trit 打包循环的成本超过 mod-3 计算本身。这是明确的负结果，不能拿“预打包 4.5×”去
  宣称任意 `&[Trit]` 流都更快。
- `frame.rs::checksum` 与 `encode_line` / `decode_line` 的端到端优化已另见
  [`TRIT-FRAME.md`](TRIT-FRAME.md)；本轮只测独立流式校验内核与 `Golay11::syndrome`。
  后续帧解码直接消费 tryte/双平面与 `TriVec` F₃ 线性接口的实测见
  [`TRIT-PACKED-F3.md`](TRIT-PACKED-F3.md)；把三值从“二进制 CPU 上模拟”推进到
  原生三值指令集的 NTVM-1 见 [`TRIT-NATIVE-MACHINE.md`](TRIT-NATIVE-MACHINE.md)。

## 如何复算

```bash
cargo test --locked -p trit-ops -- --test-threads=1
cargo bench --locked -p trit-ops --bench f3_linear
```

基准每次先跑全空间/全路径断言，任一不一致直接 panic；输出的 `ns/次`、`ns/轮` 与相对
倍数均由程序自行计算。生产改动的回归门另见 `crates/trit-ops/src/golay.rs` 中
`full_space_up_to_two_errors_truth_table`（穷举 `729×243=177,147` 个输入）。

## 边界与未证栏

- `[B]` 只是这一台机器、这一版 rustc、这两个负载的读数；没有其他 CPU 架构、绑核、
  P/E 核、电源模式或多次跨日复测，不外推到一般 F₃ 线性式或所有流式任务。
- 没有证明“三进制”在 CPU 上打败最优二进制算法：所有路径都是二进制 CPU 实现，比较对象是
  改动前标量实现、2-bit 打包基线和位平面实现；`TRIT-LINEAR` 的 `[A]` 分离仍在查询模型，
  需要原生 F₃ 测量/累加通道才谈得上模型层面的胜利。
- 没有 Lean 证明 Rust 位运算/查表实现等于数学伴随式；正确性证据是穷举 `3¹¹` 全部合法字
  的测试与基准断言，不是形式化精化证明。
- `Golay11` 构造内存从 0 增到约 4 KB，未测大数量实例并发时的缓存/内存影响；当前仓库只
  缓存一个 `FrameCodec`。
- 流式负结果只说明“从 1 B/trit 现场重打包不划算”，并不否定“从一开始就按 2 bit/trit
  存储”的收益；两条路径的边界是本轮最值得保留的结论。