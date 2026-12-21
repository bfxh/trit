# 打包三值表示进入真实路径：帧解码直吃 tryte/双平面 + `TriVec` F₃ 线性接口

状态：`[B]` 本机基准读数（2026-12-22）；`[D]` 边界见文末。承接
[`TRIT-FRAME.md`](TRIT-FRAME.md) 的剩余瓶颈：上一轮只改了帧校验与 hex，
`decode_line` 仍走 `Trytes::to_trits()` 展开 `Vec<Trit>` + 逐块标量译码。
本轮把打包表示推进到帧解码和 `TriVec` 公共 API，并对真实 F₃ 线性负载做同输入、
同输出实测；没有正收益的实现不保留。

## 问题与口径

- **同输入、同输出**：帧行格式、纠错/判错语义与异常原因全部不变；单错全位置
  自愈、同块双错确定拒绝、单块 3/4 错伪装静默 0、双块残差上界、畸形行拒帧等
  原测试全部继续通过。`TriVec::sum_mod3` / `dot_mod3` 与标量参考逐长度、逐种子
  对照，含 `Unknown = 2` 平面与全零平面。
- **环境**：Windows 11 专业版，Intel Core Ultra 7 270K Plus，rustc 1.100.1，
  `x86_64-pc-windows-gnu`，release 默认优化，未绑核。帧基准每档 5 轮取中位，
  三次独立运行再取中位；`TriVec` 基准同口径。
- **边界前置**：仍是二进制 CPU 上的位运算实现，不是原生三值硬件；收益来自
  “数据一开始就在双位平面 / tryte 打包里，解码与线性式直接消费它”。

## 改动

1. **帧解码直吃打包表示（`crates/trit-ops/src/frame/decode.rs`，新模块）**
   - 新增 `BlockReader`：每字节 tryte 码查 243 项表得到两张 5-bit 平面，跨字节用
     64-bit 缓冲直接切出每个 ECC 块的 `(one, two)` 位平面；不再调用
     `Trytes::to_trits()`，也不再分配 `Vec<Trit>`。
   - 纠错后的消息直接写回两张 `u64` 位平面（`put_planes`），随后用编译期预计算的
     6 路 m-序列**字相位权重平面**（`91` 个 64-bit 字相位 × 6 路）做 `popcount`
     线性校验，最后按 6 trit/字节从位平面还原字节。
   - `frame.rs` 从 397 行降到 360 行（预算 397 → 收紧为 360）；帧格式与错误语义
     不变。
2. **ECC 双平面译码（`crates/trit-ops/src/ecc_packed.rs`，新模块）**
   - `Golay11::decode_planes`: 11-bit `(one,two)` 查 6+5 分块伴随式表，返回判定与
     纠错后的 6-bit 消息平面；全空间 `3^11 = 177,147` 个合法字逐一与标量
     `decode_into` 对照。
   - `PackedHamming`（帧内部复用，构造一次）：从 `HammingCode` 列导出逐行双平面
     掩码，用两次 `popcount`/行算伴随式；扩展位总和也由两平面 popcount 得到。
     H13/H41 帧路径直接消费双平面，随机 4000 例 × r=3/4（0–3 错注入）与标量
     `ExtendedHamming` 对照。
3. **`TriVec` 的 F₃ 线性接口（`crates/trit-core/src/f3.rs`，新模块）**
   - `TriVec::sum_mod3(&self) -> Ternary`：`Σ x_i mod 3`（约定 `False=0, True=1,
     Unknown=2`），`ones` / `unknowns` 两张 `u64` 平面直接 `popcount` 归约。
   - `TriVec::dot_mod3(&self, weights: &Self) -> Ternary`：逐位 F₃ 点积/加权和，
     每 64-bit 字把 `(1,1)/(2,2)` 与 `(1,2)/(2,1)` 分别归并成两次 `popcount`；
     权重同样用 `TriVec` 双平面打包。长度不等直接 panic 并给出明确消息。
   - 仅新增两个公共方法；`bulk.rs` 未改行数，`TriVec` 既有 21 个 pub 方法职责面
     不变，新 `f3.rs::impl::TriVec` 登记 2。
4. **新基准 `crates/trit-ops/benches/packed_f3.rs`（已注册 `Cargo.toml`）**
   - `mdd_mod3`：65536 个三值符号的精确和 mod 3（对应
     `trit-mdd/examples/mod3_parity.rs` 的 residue/planes 负载）。
   - `f3_sketch`：16384 个 trit 的 32 行 F₃ 线性草图，比较 `TriVec::dot_mod3`、
     逐元素 `u8` 标量、2-bit/ trit 字节 LUT（二进制 CPU 式基线）；每项先断言三种
     实现输出完全一致。

## 结果一：帧解码端到端（`decode_line`，ns/次，改后三次中位）

改前取 `main` 上 `TRIT-FRAME.md` 的三次运行中位（同一台机器、同一批负载）。

| 码 | 负载 B | 改前 dec | 改后 dec | 解码倍数 | 改后吞吐 MB/s |
|---|---:|---:|---:|---:|---:|
| G11 | 64 | 1684 | 875 | 1.92× | 73.1 |
| G11 | 413 | 10088 | 4671 | 2.16× | 88.5 |
| G11 | 4096 | 154862 | 80654 | 1.92× | 50.8 |
| G11 | 65536 | 2456950 | 1492270 | 1.65× | 43.9 |
| H13 | 64 | 2733 | 782 | 3.49× | 81.9 |
| H13 | 413 | 16978 | 4217 | 4.03× | 98.1 |
| H13 | 4096 | 188163 | 63100 | 2.98× | 64.9 |
| H13 | 65536 | 3263470 | 1215000 | 2.69× | 53.9 |
| H41 | 64 | 3348 | 567 | 5.90× | 112.9 |
| H41 | 413 | 20339 | 2716 | 7.49× | 152.0 |
| H41 | 4096 | 213160 | 27815 | 7.66× | 147.3 |
| H41 | 65536 | 3731100 | 853890 | 4.37× | 76.7 |

读法：

- 默认 `G11 413 B` 解码 **10.1 → 4.67 µs（2.16×）**；`H41 413 B` 20.3 →
  2.72 µs（7.49×）。`encode_line` 未改，三次中位与改前保持同一水平（噪声内）。
- 分码差异符合算法结构：Golay 块短（k=6、414 块），每块仍要查一次 6+5 分块
  表；Hamming 块长（k=10/36、块数分别约 249 / 69），逐行 `popcount` 的双平面
  收益更容易摊薄 tryte 解包与 hex 解码的固定成本。G11 64 KiB 档仍有 1.65×，
  但绝对吞吐低于小包档，边界不外推到大帧长。
- 本轮仍是二进制 CPU 实现；相对改前的增益来自“直接消费打包表示”，没有把
  通用 hex 解码（上一轮已改）重复算作本轮收益。

## 结果二：`TriVec` F₃ 线性接口（三次中位，ns/次或 ns/整次探针）

| 负载 | 规模 | `TriVec` 接口 | 字节标量 | 2-bit LUT 基线 | 相对标量 | 相对 LUT |
|---|---:|---:|---:|---:|---:|---:|
| `mdd_mod3`（和 mod 3） | n=65536 | 659 ns | 3050 ns | — | 4.63× | — |
| `f3_sketch`（32 行点积） | n=16384 × 32 | 7961 ns | 41450 ns | 34896 ns | 5.21× | 4.38× |

读法：

- 只要向量**已经保持**在 `TriVec` 双位平面里，MDD 精确 mod 3 奇偶和 F₃ 线性草图
  都有稳定正收益；线性草图相对 2-bit/ trit 字节 LUT 也有 4.38×。
- 如果每轮把现成的 1 B/trit `&[Trit]` 现场打成 `TriVec`，上一轮
  [`TRIT-CPU.md`](TRIT-CPU.md) 的 0.14–0.15× 负结果仍然成立，本轮没有把那条
  路重新包装成正收益；接口文档也明确要求预打包数据。

## 真实负载扫描结果（如实写）

- **帧 ECC（`golay.rs` / `gf3.rs` / `frame.rs`）**：适合打包三值表示；本轮已接
  入并保留正收益（见上表）。
- **MDD 归约（`trit-mdd/examples/mod3_parity.rs`）**：该示例此前已有手写双平面
  `planes(x)` 公式，本轮把这条 F₃ 线性接口提升为 `TriVec::sum_mod3`，基准
  `mdd_mod3` 直接量它相对逐元素标量的收益；示例文件本身未改，保持可读性。
- **线性草图**：仓库当前没有独立的线性草图生产模块；`f3_sketch` 用公共
  `TriVec::dot_mod3` 按真实调用方式（32 行权重逐行点积）对二进制式基线实测，
  不宣称存在未接线的新生产消费方。
- 其余搜索到的 `% 3` 热点是编解码/编码换算或小规模采样逻辑，没有成块的 F₃
  加权线性式可换，未发现应强行改写的第二处生产路径；没有保留任何纯粹为了
  展示三进制而引入的负收益实现。

## 如何复算

```bash
cargo test --locked -p trit-core --lib -- --test-threads=1
cargo test --locked -p trit-ops -- --test-threads=1
cargo bench --locked -p trit-ops --bench frame_codec
cargo bench --locked -p trit-ops --bench packed_f3
```

`frame_codec` 每档先断言干净帧往返；`packed_f3` 每项先断言 `TriVec` 接口、
字节标量与 2-bit LUT 三者输出完全一致，任一不一致直接 panic。

## 边界与未证栏

- `[B]` 仅这一台机器、这一版 rustc、这份确定性 xorshift 负载与四档帧长；
  未绑核、未做跨 CPU 架构 / 多次跨日复测。`TriVec` 基准不含从 `&[Trit]` 现场
  打包的成本（该成本已有负结果）。
- 帧长 >64 KiB 与错误帧密集的负载未单独做吞吐扫描；纠错路径吞吐会高于干净帧
  之外的额外分支，但错误帧的判定顺序与原因和改前一致。
- 没有 Lean 精化证明 Rust 位平面/查表实现与数学 ECC/线性式等价；正确性证据是
  全空间 Golay 对照、Hamming 随机错误对照、帧全量回归测试与基准前断言。
- 新增 `frame/decode.rs`（370 行）、`ecc_packed.rs`（392 行）、`trit-core/f3.rs`
  （136 行）与 `packed_f3.rs`（193 行）已登记模块预算；`frame.rs` 从 397 收紧到
  360；`frame/tests.rs` 与 `trit-ops/src/lib.rs` 未抬高上限。职责面台账新增
  `f3.rs::impl::TriVec = 2` 与 5 个新模块 0 计数条目，未抬任何旧上限。