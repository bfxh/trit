# TriVec bulk：语义、字级模型与主库之间的界线

**Lean 定理不等于 Rust `TriVec` 实现正确。** 本桥证明一个可执行的 Lean 编码/读回性质，并用同一输入到达实际的 `trit-core`，不把两个语言的对象或运行时等同。任务：[S+ 卡](S-PLUS-TRIVEC-BRIDGE.md)；机器证据：[本卡回执](S-PLUS-TRIVEC-BRIDGE.evidence.json)。

## Lean 已证

1. 现有锚点在实际源码中名为 `TritFormal.fromTernary_view`（不在 `Bulk` 子命名空间）：从标量列表构造的 `TVec` 在有效下标处等于原标量；`fromTernary_wf` 保证两平面在逻辑长度内互斥。`wf` 定义未改。
2. 新主定理 `TritFormal.Bulk.bulkBridge_view`：对**任意有限** `v.len : Nat`、`wf v` 和 `i < v.len`，`read (encode v) i = .ok (view v i)`。`encode` 真的创建 `ceil(len/64)` 对 `BitVec 64`；每个字从 64 个低位在前的 Bool 构造，超出逻辑长度补零。`read` 查表、取 `i % 64` 位，再调用可失败的 `K3.ofBits`，没有直接返回 `view`。证明用 LSB 列表索引、`64*(i/64)+i%64=i` 与 `bits_of_wf`；涵盖 0..130 及以上，不靠长度或四位穷举。
3. `bulkBridge_overlap`：任意范围内位置上两位均置位，**该位置**的读回报 `invalid_bitplane`；`bulkBridge_outOfRange`：任意 Wire 在 `i ≥ len` 时读回报 `index_out_of_range`。空向量没有有效下标；对它做 `get 0` 是有内容的错例。以上均在 `TritFormal.Bulk`。`lake env lean AuditBulk.lean` 实测主定理及 overlap 依赖 `[propext, Quot.sound]`，越界及原标量锚点依赖 `[propext]`；本改动未声明新公理。

## Verus 已证（原锚点，非生产源码的全程序验证）

| 代码 | 已证明的合同 | 不在合同中 |
|---|---|---|
| `verus/src/bulk.rs`、`bulk/b3_ops.rs`、`bulk/padding.rs`、`bulk/proofs.rs`、`bulk/proofs/b3_proofs.rs` | 两平面字数、字内互斥的 `wf` 前提下，`not_view_equiv`、`and_view_equiv`、`or_view_equiv` 及 B3 两个二元版本在 `i<len` 等于标量语义；逐字 exec 计算带 `last_mask`/`mask_of` 掩码的指定平面公式，并在输入 `padded` 时证输出两平面仍 `padded`（`len` 之外全零）。 | 不是对主库 `crates/trit-core/src/bulk.rs` 函数体逐字 refine；`wf` 本身不要求尾位为 0，`padded` 是额外的输入前提与输出结论；主库实现的 padding 清零仍由 `tests/bridge_bulk.rs` 对拍覆盖。 |
| `verus/src/point.rs`、`point/from_ternary.rs`、`point/proofs.rs` | `get_at` 在 `wf`、有效下标下实现 `get_at_spec`；`from_ternary_planes` 产生 `wf` 平面且 `view == values`；`set_planes` 保持 `wf`、指定点替换、其他点不变。 | 不是对 `crates/trit-core/src/bulk.rs` 原函数体跑 Verus；不承诺主库惰性分配、物理缓冲或所有错误路径。 |

按仓库固定 Verus/Z3 及 Rust 1.100.0 重跑，整库 **2354 verified, 0 errors**（不是新增 2354 条）；`bridge_bulk` 4/4、`bridge_point` 3/3 是执行主库的测试，不是上述证明。

## JSONL 和独立差分

固定数据：[bulk.json](../../interop/vectors/bulk.json)，实验 profile `bulk`、`encoding: bitplane`，不改变原四个 profile 的契约。每个输入有 `len`、`ones`、`unknowns`；两个数组按字序从零递增，每个字是 **16 位小写十六进制字符串**（避免 JSON 数字精度差异），字内 bit 0 对应最小下标。两数组须各有 `ceil(len/64)` 个字、尾 padding 为零，重叠位报错。`view` 输出按索引排序的 `F/U/T` 数组；`get` 另带 `index`，返回单值或越界错误。记录用 `{id,expected}` 或 `{id,error}`，不混用；黄金文件中的错误字段名是 `expect_error`。

- **固定**：原 738 行与实际基线程序逐字节相同（SHA-256 `fbbe1bcc53a931adc9e0b79e15fd179a399dcc292d73c33e0e4198a349bc0c4e`）。新增 30/30：18 条正常结果，528 个有效元素读数；7 个越界，5 个非法重叠，位置 0/63/64/128/129。边界长度 0/1/63/64/65/130，含无 U 的二值向量、跨字稀疏 U/T。Lean 从语义构造向量，不读取 golden 答案；runner 从固定字平面构造真实 `TriVec`，合法位置调 `get`，越界调 `try_get`，并独立核对 golden。固定记录 **DIFF 0**。
- **随机**：Rust 以固定种子 `0xb017cafed15ca11e` 产生 10,000 对标量向量，将输入（不是答案）送给运行中的 Lean。Rust 另走 `TriVec::from_ternary` 和 `get`，还用原标量检查主库每个物理位、尾 padding 和无 U 时的 `None`。实际 **20,000 向量、131 种长度、1,302,140 项，其中 434,573 项为 U；DIFF 0**。缺行、错 ID、错长度、多余尾行及子进程非零均拒绝。
- **反证**：删行、插入新 ID、重复 ID、U 改 F、同时把 golden 和 Lean 都改成 F、同一行同时写 `expected/error`、篡改稀疏向量的字内位序，七种改动均触发 runner rc 1。尤其「两份答案同错」仅比较两个文件会错放；本桥的真实 `TriVec::get` 会判红。

## 仍 assumed / 未证，以及反例搜索

| 假设或缺口 | 搜索、反例或不能推出的原因 |
|---|---|
| Lean `BitVec 64` 的观察与主库 `Vec<u64>` 的位序/索引在所有程序状态上相符。 | 定理量化的是 Lean 对象；Rust 没有导入该证明，Verus 也没有把主库源码精化进 Lean。用固定稀疏位、字边界、全长度随机与物理位断言搜错；任意 `usize` 长度的生产实现等价未证。 |
| 边界规范只接收规范化的平面。 | 具体反例：长度 1、`ones=8000000000000000` 有脏尾位。Rust `from_binary` 按 API 掩掉它，而 wire 适配器拒绝 `nonzero_padding`。`(1,1)` 在 Lean 原总函数 `ofBitsView` 落 F，Verus `tri_at` 优先 U，主库 `try_get` 的兜底也落 F；不允许据此解释非法值。桥对非法输入报错，不把它纳入 `wf`。Rust 边界验证整个输入，Lean 的单点定理只论所读位，不宣称两个校验器在任意坏包上完全相等。 |
| `None` 与全零 unknown 平面的语义可对应，但物理表示、分配与 padding 清理不由视图唯一决定。 | 主库已有 OOB、清掉最后一个 U、重分配/归一化测试；随机另查物理尾位，非法形状/非零 padding 单测判红。不同缓冲区可得到同一视图，不能由 `view` 推回内存表示。 |
| 解析器、编译器、运行时忠实执行；可成功分配，且宿主大小可表示。 | 字长度与十六进制形态检查、重/缺/多行攻击、有限随机实跑；这些测试不能证明 JSON 解析器、编译器无错，也没有模拟地址空间耗尽、所有平台的 `usize` 或 FFI。没有 runtime FFI，未验证生产库的所有 bulk 运算组合。 |

## 复算

```sh
(cd interop/lean && lake build && lake exe tritLean > /tmp/lean-vectors.jsonl && lake env lean AuditBulk.lean)
(cd interop/runner && cargo test --locked && cargo run --release --locked -- --bridge /tmp/lean-vectors.jsonl)
(cd interop/runner && cargo run --release --locked -- --bulk-random ../lean/.lake/build/bin/tritLean)
cargo test -p trit-core --lib bulk --locked
cargo test --manifest-path verus/Cargo.toml --locked --test bridge_point --test bridge_bulk
python -I scripts/verify.py --json  # 仓库固定的 Verus/Z3 工具链
python -I scripts/task_card_lint.py --root .
python -I scripts/module_budget.py
python -I scripts/task_evidence.py --all --root .
cargo test -p trit-policy --test frontier_design
```

**预算**：主库实现、原 golden 和主工作区锁文件未改；旧 runner `main.rs` 上限 574 → 442，仅为新 Rust 文件登记上限。用相同 738 行及显式原四 profile，基线/本版 release CLI 交错 24 对：每样本 20 次进程，墙钟中位 2.593 → 2.659 ms（+2.57%），独立 `wait4` 峰值 RSS 中位 3870 → 3952 KiB（+2.12%），本机未触及 10% 阈值。这是旧 CLI 工作负载，不是 `TriVec` 内核加速或通用内存保证；逐对原样本收在机器证据中。
