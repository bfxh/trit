# trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点

> 与 [`verus/`](../verus/)（`trit-verified`，Verus/SMT）**同位**的第二个验证锚点：
> 用 Lean 4.36.0（依赖类型论内核）这套**独立证明系统**，交叉核对 `trit-core`
> 的 K3 / Ł3 / B3 真值表，补上 verus 已覆盖的四值 B4、位平面 TriBit 单 lane
> 与 `TriVec` 整向量逐 lane 语义、`TriPlane` 位平面打包/尾部 mask/`set` 写入、
> `try_from_binary` 字数与尾部语义、`try_get` / `try_set` / `try_word` 索引错误与
> 64 lane 读出对齐、`and_assign` / `or_assign` 的良构不变式与原始字级整向量效果、
> `is_binary` / `to_bools` 二值解包、`from_bools` 往返、
> `from_ternary` 三值打包与 `count_unknowns` 计数，并覆盖
> verus 未及的 **L-数制层**——平衡三进制的表示唯一性、行波进位加法器正确性，
> 以及 `encode` / `decode` 全域往返、字符层空串/非法字符/i64 溢出。
>
> 本目录是**验证锚点，不是运行时依赖**：主库 `cargo build/test` 不构建它，
> 验证由本目录 `lake build` 单独驱动。它是外部形式化对齐工具，不进
> `crates/` 交付（AGENTS.md 死命令 1）；形式化证明 ≠ 实现，三进制结论
> 仍需 Rust 三进制实现 + 二进制基线（死命令 2 / `TERNARY-BOUNDARIES.md`）。

## 1. 双锚点验证架构

```text
                    ┌──────────────────────────────────────────────────┐
                    │                  trit 主库（Rust）                 │
                    │                                                  │
   L-逻辑·稳定 API  │  trit-core::value::Ternary   False │ Unknown │ True │
                    │  trit-core::algebra          K3 / Ł3 / B3        │
   L-数制·实验层    │  trit-codec::balanced        {-1,0,+1}、3ⁿ       │
                    └────────────────────────┬─────────────────────────┘
                                             │ 同一批语义，两条互不信任的验证链
                       ┌─────────────────────┴──────────────────────┐
                       ▼                                            ▼
        ┌─────────────────────────────┐              ┌─────────────────────────────┐
        │ verus/ · trit-verified      │              │ lean/ · trit-formal（本目录）│
        │ 后端：Z3/CVC（SMT）          │              │ 后端：Lean 类型论内核（构造性）│
        │ K3/Ł3/B3/B4 规格 + ensures   │              │ K3/Ł3/B3 表 + 代数律 + 负结果 │
        │ bits / bulk 逐位与整向量证明 │              │ TriBit/TriVec 逐 lane + TriPlane 位平面 + 编码往返│
        └─────────────────────────────┘              └─────────────────────────────┘
                       │                                            │
                       └──────────────┬─────────────────────────────┘
                                      ▼
                    任一侧与 trit-core 漂移 ⇒ 另一侧仍在旧语义上成立，
                    两侧结论不再兼容 ⇒ 漂移被点名（表桥接 tests/bridge.* 兜底）
```

两个锚点**互不引用、互不依赖**：同一张 3×3 表，SMT 求解器和类型论内核
各算一遍。这是"单一来源 + 双重机器核对"，不是重复劳动——任何一侧单独
出错都无法同时骗过两套内核。

## 2. 模块依赖图

```mermaid
graph TD
    ROOT["TritFormal（根模块）"]
    TRIT["TritFormal.Trit<br/>Ternary 值类型 · index 编码 · knot 共用否定"]
    K3["TritFormal.K3<br/>kand / kor / keq / kxor / kstrongAdd / kimp<br/>16 条代数律 + 4 条负结果"]
    L3["TritFormal.L3<br/>strongAdd / strongAnd / imp（MV）<br/>+ 2 条与 K3 的分歧定理"]
    B3["TritFormal.B3<br/>band / bor / bimp（毒值吸收）<br/>+ 经典退化一致性 + 分歧定理"]
    B4["TritFormal.B4<br/>Belnap 四值 N/F/T/B<br/>双轨表示 + 格律 + 知识序"]
    TB["TritFormal.TriBit<br/>位平面单 lane 语义<br/>not / and / or / 三语义分支"]
    TV["TritFormal.TriVec<br/>整向量逐 lane 语义<br/>not / 格运算 / 毒值 / 强运算"]
    TP["TritFormal.TriPlane<br/>位平面打包 · 尾部 mask<br/>ofVec 桥 · 64 lane"]
    TS["TritFormal.TriPlaneSet<br/>set 写入 · Unknown 平面<br/>isBinary 归一"]
    TBIN["TritFormal.TriPlaneBinary<br/>try_from_binary · 字数检查<br/>按字读位 · 尾部 mask · 多余字忽略"]
    TA["TritFormal.TriPlaneAccess<br/>try_get · try_set · try_word<br/>索引错误 · 64 lane 读出"]
    TBOOL["TritFormal.TriPlaneBool<br/>is_binary · to_bools · from_bools<br/>from_ternary · count_unknowns · set 计数"]
    TSHAPE["TritFormal.TriPlaneShape<br/>check_shape · ShapeError<br/>and_assign / or_assign 形状检查"]
    TASSIGN["TritFormal.TriPlaneAssign<br/>WellFormed 良构不变式<br/>原始字级 and_assign / or_assign"]
    TWORD["TritFormal.TriPlaneWord<br/>Word64 · pack · WordBits<br/>位运算 · 常量 · checked_get · bit % 64"]
    TLAST["TritFormal.TriPlaneLastMask<br/>last_mask · mask_of<br/>整字全 1 · +64 不变 · 逐位保低清零"]
    TWALG["TritFormal.TriPlaneWordAlgebra<br/>strong_add · strong_and<br/>implies · equiv"]
    TWCOUNT["TritFormal.TriPlaneWordCount<br/>BitPlane::count_ones<br/>count_unknowns 单字桥 / 跨字求和含尾字"]
    THEAP["TritFormal.TriPlaneHeap<br/>WordVec · HeapVec<br/>toPacked · u64 字列表堆布局"]
    THCOUNT["TritFormal.TriPlaneHeapCount<br/>HeapVec count_unknowns<br/>尾字清零桥"]
    THNOT["TritFormal.TriPlaneHeapNot<br/>字级 not · mask_of 清零<br/>TailZero 保持 · toPacked 桥"]
    THASSIGN["TritFormal.TriPlaneHeapAssignBinary<br/>纯二值 and_assign / or_assign<br/>mask_of 字级 · toPacked 桥"]
    THREPL["TritFormal.TriPlaneHeapReplaceUnknowns<br/>replace_unknowns 全零折回<br/>逐位读出不变"]
    THASSIGNK["TritFormal.TriPlaneHeapAssignK<br/>K3/Ł3 and_assign / or_assign<br/>f1 · f2 · x_out 字级公式"]
    THASSIGNKB["TritFormal.TriPlaneHeapAssignKBridge<br/>未知平面逐位 · TailZero<br/>andAssignRawK / orAssignRawK 桥"]
    THASSIGNB["TritFormal.TriPlaneHeapAssignB<br/>B3 毒值 and_assign / or_assign<br/>x_out 字级 · andAssignRawB / orAssignRawB 桥"]
    THASSIGND["TritFormal.TriPlaneHeapAssignDispatch<br/>Algebra 枚举分派<br/>both_binary · K3/Ł3/B3 分支"]
    THASSIGNEQ["TritFormal.TriPlaneHeapAssignDispatchEq<br/>纯二值归约<br/>K3/Ł3 · B3 等于 binary"]
    TSET["TritFormal.TriPlaneSetAt<br/>setAt · trySet<br/>写后读 · 良构保持"]
    TSFRAME["TritFormal.TriPlaneSetFrame<br/>setAt frame<br/>异位读出不变"]
    TSCOMM["TritFormal.TriPlaneSetComm<br/>不同索引写入交换<br/>ones / unknowns 位 · get"]
    TSCOMMP["TritFormal.TriPlaneSetCommPacked<br/>不同索引 setAt 的 Packed 视图<br/>toPacked · countUnknowns"]
    TSCOMMH["TritFormal.TriPlaneSetCommHeapBinary<br/>纯二值堆不同索引写入<br/>整堆结构交换 · unknowns=none"]
    TSCOMMU["TritFormal.TriPlaneSetCommHeapUnknown<br/>两步都写 Unknown<br/>整堆结构交换"]
    TSCOMMK["TritFormal.TriPlaneSetCommHeapKnown<br/>任意写入组合的整堆交换<br/>some p 归一分支"]
    TTYFRAME["TritFormal.TriPlaneTrySetFrame<br/>trySet 成功路径 frame<br/>异位 get / get? 不变"]
    TTYAPI["TritFormal.TriPlaneTrySetApi<br/>trySet 结果 iff<br/>成功/越界 · 本位写后读"]
    TTYBIND["TritFormal.TriPlaneTrySetBind<br/>trySet 双写 bind<br/>成功 iff · 越界 iff"]
    TTYCOMM["TritFormal.TriPlaneTrySetComm<br/>trySet 双写交换<br/>get · Packed · 计数 · 整堆 · bind"]
    TTAIL["TritFormal.TriPlaneHeapTail<br/>TailZero 构造<br/>setAt / trySet 保持"]
    TSUPDATE["TritFormal.TriPlaneSetUpdate<br/>同字重复写入<br/>last-write-wins · 幂等"]
    TSTRUCT["TritFormal.TriPlaneSetStruct<br/>同字重复写入结构等式<br/>整堆 · trySet"]
    TBRIDGE["TritFormal.TriPlaneSetBridge<br/>toPacked 写入桥<br/>setAt · trySet"]
    TCOUNTBRIDGE["TritFormal.TriPlaneCountBridge<br/>写入后的 countUnknowns 桥<br/>setAt · trySet"]
    TCOUNTDELTA["TritFormal.TriPlaneCountDelta<br/>写入后计数增量<br/>+1 · 不变 · -1"]
    TCOUNT2U["TritFormal.TriPlaneCountTwoUnknown<br/>两次写 Unknown 的精确增量<br/>+2 · +1 · 不变"]
    TCOUNT2K["TritFormal.TriPlaneCountTwoKnown<br/>两次写已知值的精确增量<br/>-2 · -1 · 不变"]
    TCOUNT2M["TritFormal.TriPlaneCountTwoMixed<br/>一已知一 Unknown 的精确增量<br/>+1 · 0 · -1"]
    TCOUNTTRYDELTA["TritFormal.TriPlaneCountTryDelta<br/>trySet 成功路径计数增量<br/>+1 · 不变 · -1"]
    GEN["TritFormal.GeneratedTables<br/>Rust → Lean 真值表自动镜像"]
    BAL["TritFormal.Balanced<br/>Digit · eval · cell · ripplePairs<br/>唯一性 + 加法器正确性"]
    BC["TritFormal.BalancedCodec<br/>encodeNat / encodeInt / encodeBE<br/>eval 往返 + 大端桥"]
    BS["TritFormal.BalancedString<br/>字符解析 · 空串/非法字符<br/>i64 范围检查 · decode 成功往返"]
    ROOT --> TRIT
    ROOT --> K3
    ROOT --> L3
    ROOT --> B3
    ROOT --> B4
    ROOT --> TB
    ROOT --> TV
    ROOT --> TP
    ROOT --> TS
    ROOT --> TBIN
    ROOT --> TA
    ROOT --> TBOOL
    ROOT --> TSHAPE
    ROOT --> TASSIGN
    ROOT --> TWORD
    ROOT --> TLAST
    ROOT --> TWALG
    ROOT --> TWCOUNT
    ROOT --> THEAP
    ROOT --> THCOUNT
    ROOT --> THNOT
    ROOT --> THASSIGN
    ROOT --> THREPL
    ROOT --> THASSIGNK
    ROOT --> THASSIGNKB
    ROOT --> THASSIGNB
    ROOT --> THASSIGND
    ROOT --> THASSIGNEQ
    ROOT --> TSET
    ROOT --> TSFRAME
    ROOT --> TSCOMM
    ROOT --> TSCOMMP
    ROOT --> TSCOMMH
    ROOT --> TSCOMMU
    ROOT --> TSCOMMK
    ROOT --> TTYFRAME
    ROOT --> TTYAPI
    ROOT --> TTYBIND
    ROOT --> TTYCOMM
    ROOT --> TTAIL
    ROOT --> TSUPDATE
    ROOT --> TSTRUCT
    ROOT --> TBRIDGE
    ROOT --> TCOUNTBRIDGE
    ROOT --> TCOUNTDELTA
    ROOT --> TCOUNT2U
    ROOT --> TCOUNT2K
    ROOT --> TCOUNT2M
    ROOT --> TCOUNTTRYDELTA
    ROOT --> GEN
    ROOT --> BAL
    ROOT --> BC
    ROOT --> BS
    TRIT --> TRIT
    K3 --> TRIT
    L3 --> K3
    B3 --> K3
    B4 --> B3
    TB --> B3
    TB --> L3
    TV --> K3
    TV --> B3
    TV --> L3
    TP --> TB
    TP --> TV
    TP --> K3
    TP --> B3
    TS --> TP
    TBIN --> TP
    TA --> TBIN
    TA --> TS
    TBOOL --> TS
    TSHAPE --> TP
    TASSIGN --> TSHAPE
    TWORD --> TA
    TLAST --> TWORD
    TLAST --> TBIN
    TLAST --> TP
    TWALG --> TWORD
    TWCOUNT --> TWORD
    TWCOUNT --> TBOOL
    THEAP --> TWORD
    THCOUNT --> THEAP
    THCOUNT --> TWCOUNT
    THNOT --> THEAP
    THNOT --> TLAST
    THNOT --> THCOUNT
    THASSIGN --> THEAP
    THASSIGN --> TLAST
    THASSIGN --> THCOUNT
    THREPL --> THEAP
    THASSIGNK --> THASSIGN
    THASSIGNK --> THREPL
    THASSIGNKB --> THASSIGNK
    THASSIGNB --> THASSIGNK
    THASSIGND --> THASSIGNB
    THASSIGNEQ --> THASSIGND
    THASSIGNEQ --> THASSIGNK
    THASSIGNEQ --> THASSIGNB
    THASSIGNEQ --> THASSIGN
    THASSIGND --> THASSIGNK
    THASSIGND --> THASSIGN
    TSET --> THEAP
    TSET --> TWORD
    TSFRAME --> TSET
    TSCOMM --> TSFRAME
    TSCOMMP --> TSCOMM
    TSCOMMP --> TCOUNTBRIDGE
    TSCOMMH --> TSCOMMP
    TSCOMMH --> TTAIL
    TSCOMMU --> TSCOMMH
    TSCOMMK --> TSCOMMU
    TTYFRAME --> TSFRAME
    TTYAPI --> TSET
    TTYBIND --> TTYAPI
    TTYCOMM --> TTYAPI
    TTYCOMM --> TTYBIND
    TTYCOMM --> TSCOMMP
    TTYCOMM --> TSCOMMK
    TTAIL --> THCOUNT
    TTAIL --> TSFRAME
    TSUPDATE --> TSFRAME
    TSTRUCT --> TSUPDATE
    TBRIDGE --> TSTRUCT
    TBRIDGE --> TS
    TBRIDGE --> THEAP
    TCOUNTBRIDGE --> TBRIDGE
    TCOUNTBRIDGE --> THCOUNT
    TCOUNTBRIDGE --> TTAIL
    TCOUNTDELTA --> TCOUNTBRIDGE
    TCOUNTDELTA --> TBOOL
    TCOUNT2U --> TCOUNTDELTA
    TCOUNT2U --> TSFRAME
    TCOUNT2K --> TCOUNTDELTA
    TCOUNT2K --> TSFRAME
    TCOUNT2M --> TCOUNTDELTA
    TCOUNT2M --> TSFRAME
    TCOUNT2M --> TTYAPI
    TCOUNTTRYDELTA --> TCOUNTDELTA
    GEN --> K3
    GEN --> L3
    GEN --> B3
    BAL --> TRIT
    BC --> BAL
    BS --> BC
    style ROOT fill:#e8eef7,stroke:#3b6ea5
    style BAL fill:#fdf3e3,stroke:#c98a2d
    style BC fill:#fdf3e3,stroke:#c98a2d
    style BS fill:#fdf3e3,stroke:#c98a2d
    style TV fill:#eaf5ea,stroke:#4f8a4f
    style TP fill:#eaf5ea,stroke:#4f8a4f
    style TS fill:#eaf5ea,stroke:#4f8a4f
    style TA fill:#eaf5ea,stroke:#4f8a4f
    style TBOOL fill:#eaf5ea,stroke:#4f8a4f
    style TBIN fill:#eaf5ea,stroke:#4f8a4f
    style TASSIGN fill:#eaf5ea,stroke:#4f8a4f
    style TWORD fill:#eaf5ea,stroke:#4f8a4f
    style TLAST fill:#eaf5ea,stroke:#4f8a4f
    style TWALG fill:#eaf5ea,stroke:#4f8a4f
    style TWCOUNT fill:#eaf5ea,stroke:#4f8a4f
    style THEAP fill:#eaf5ea,stroke:#4f8a4f
    style THCOUNT fill:#eaf5ea,stroke:#4f8a4f
    style TSET fill:#eaf5ea,stroke:#4f8a4f
    style TSFRAME fill:#eaf5ea,stroke:#4f8a4f
    style TSCOMM fill:#eaf5ea,stroke:#4f8a4f
    style TSCOMMP fill:#eaf5ea,stroke:#4f8a4f
    style TSCOMMH fill:#eaf5ea,stroke:#4f8a4f
    style TSCOMMU fill:#eaf5ea,stroke:#4f8a4f
    style TSCOMMK fill:#eaf5ea,stroke:#4f8a4f
    style TTYFRAME fill:#eaf5ea,stroke:#4f8a4f
    style TTYAPI fill:#eaf5ea,stroke:#4f8a4f
    style TTYBIND fill:#eaf5ea,stroke:#4f8a4f
    style TTYCOMM fill:#eaf5ea,stroke:#4f8a4f
    style TTAIL fill:#eaf5ea,stroke:#4f8a4f
    style TSUPDATE fill:#eaf5ea,stroke:#4f8a4f
    style TSTRUCT fill:#eaf5ea,stroke:#4f8a4f
    style TBRIDGE fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNTBRIDGE fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNTDELTA fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNT2U fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNT2K fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNT2M fill:#eaf5ea,stroke:#4f8a4f
    style TCOUNTTRYDELTA fill:#eaf5ea,stroke:#4f8a4f
    style GEN fill:#eaf5ea,stroke:#4f8a4f
```

## 3. 与 Rust 实现的对应关系

| Lean 定义 | 对应 Rust 实现 | 对应 verus 文件 | 说明 |
|---|---|---|---|
| `Ternary` / `index` / `knot` | `trit-core::value::Ternary` / `index()` | `table.rs` 的 `F/U/T` 编码 | 构造子名逐字对齐；编码 `0/1/2` |
| `K3.kand` / `kor` / `keq` / `kxor` | `algebra.rs @ Kleene` / `BitXor` | `table.rs::AND/OR/EQ/XOR` | 逐格同表 |
| `K3.kstrongAdd` | `algebra.rs::strong_add @ Kleene` | — | `U ⊕ U = U`（强加法不进位） |
| `K3.kimp` | `algebra.rs::implies @ Kleene` | `k3.rs`（材料蕴含） | `¬a ∨ b` |
| `L3.strongAdd` / `strongAnd` | `algebra.rs::strong_add/and @ Lukasiewicz` | `l3.rs`（双倍刻度） | `min(1,a+b)` / `max(0,a+b−1)` |
| `L3.imp` | `algebra.rs::implies @ Lukasiewicz` | `l3.rs` | MV 蕴含，`U ⇒ U = T` |
| `B3.band` / `bor` / `bimp` | `algebra.rs @ Bochvar` | `b3.rs` | 毒值吸收 |
| `B4.band` / `bor` / `bimp` / `consensus` | `verus/src/b4.rs`（Rust 主库未暴露 B4） | `b4.rs` | 四值双轨表示；与 verus 同名 |
| `TriBit.get` / `not` / `andLattice` / `poisonAnd` | `trit-core::bits::TriBit` | `bits.rs`（逐位证明在 `bits/proofs.rs`） | 单 lane 布尔公式 |
| `TriVec.Vec` / `not` / `andK` / `andB` / `strongAdd*` | `trit-core::bulk::TriVec` | `bulk.rs`（整向量逐位证明） | `Fin n → Ternary` 整向量；`n = 64` 即一个字宽 |
| `TriPlane.Packed` / `ofVec` / `not` / `andK` / `orK` / `andB` / `orB` | `trit-core::bulk::TriVec` 的 `ones` / `unknowns` 位平面 | `bulk.rs` | `len` + 两条平面 + 尾部 padding；`ofVec` 从 `Fin n → Ternary` 打包并逐位桥接 |
| `TriPlaneSet.set` / `isBinary` | `bulk.rs::TriVec::try_set` | `bulk.rs` | 已定位写入、`Unknown` 平面分配/清理，以及 `cleared_last_unknown` 的 `isBinary` 归一状态 |
| `TriPlaneBinary.tryFromBinary` / `ofWords` | `bulk.rs::TriVec::try_from_binary` | `bulk.rs` | 字数为 `ceil(len/64)`；不足返回 `PlaneTooSmall`，足够则按字拆位、做尾部 mask，多余字被忽略 |
| `TriPlaneAccess.tryGet` / `trySet` / `tryWord` | `bulk.rs::TriVec::try_get` / `try_set` / `try_word` | `bulk.rs` | 已定位成功路径与 `IndexOutOfRange` / `WordOutOfRange`；64 lane 读出的 `not` / K3 / B3 与单 lane `TriBit` 对齐 |
| `TriPlaneBool.isBinaryB` / `toBools` | `bulk.rs::TriVec::is_binary` / `to_bools` | `bulk.rs` | 只扫 `len` 个有效位的可计算二值判定；二值返回 `some (List Bool)`，含 `Unknown` 返回 `none` |
| `TriPlaneBool.ofBools` / `toBools_ofBools` | `bulk.rs::TriVec::from_bools` + `to_bools` 往返 | `bulk.rs` | 只置 `ones`、`unknowns` 全 `false`；`from_bools` / `to_bools` 在 `List Bool` 上往返 |
| `TriPlaneBool.countUnknowns` | `bulk.rs::TriVec::count_unknowns` | `bulk.rs` | 有效位计数；零未知 = 二值；`from_bools` 为 0；全 `Unknown` 常量 = 长度 |
| `TriPlaneBool.countUnknowns_set*` | `bulk.rs::TriVec::set` + `count_unknowns` | `bulk.rs` | `set` 的未知计数增量；写 `Unknown` 已知识 +1、再写不变；写已知值 -1 / 不变 |
| `TriPlaneBool.ofTernary` / `toBools_ofTernary` | `bulk.rs::TriVec::from_ternary` + `to_bools` | `bulk.rs` | 按标量逐位置置 `ones` / `unknowns`；无 `Unknown` 时解包为逐位 `t == True` |
| `TriPlaneShape.checkShape` / `andAssignK/B` / `orAssignK/B` | `bulk.rs::TriVec::check_shape` / `and_assign` / `or_assign` | `bulk.rs` | `ShapeError { left, right }`；等长走 `andK` / `andB` / `orK` / `orB`，不等长返回错误；`isOk` = 长度相等 |
| `TriPlaneAssign.WellFormed` / `wellFormed_*` | `bulk.rs` 的 `TriBit` 良构前提（`ones` / `unknowns` 不重叠） | `bulk.rs` | `ofVec`、`set`、`not`、`andK/B`、`orK/B` 与四个原始赋值公式都保持良构 |
| `TriPlaneAssign.andAssignRawK/B` / `orAssignRawK/B` | `bulk.rs::TriVec::and_assign` / `or_assign` 的逐字公式 | `bulk.rs` | K3 用 `o1∧o2` / `o1∨o2` + `¬(o_out) ∧ ¬(f1∨/∧f2)`；B3 用 `¬x_out` 掩码 + `x1∨x2` |
| `TriPlaneAssign.get_*AssignRaw*` / `get_*AssignRaw*_eq_*` | `bulk.rs::TriVec::and_assign` / `or_assign` 的读出语义 | `bulk.rs` | 良构前提下逐位读出 = `K3.kand/kor` 或 `B3.band/bor`，并与 `andK/B`、`orK/B` 的整向量读出一致 |
| `TriPlaneWord.Word64` / `pack` / `WordBits` | `bits.rs::BitPlane(u64)` / `TriBit` 的两个 `u64` 字段 | `bits.rs` | `BitVec 64` 是 `u64` 的替身；`pack` 把 64 lane 布尔按低位在前打成字；`WordBits.get` 按 unknown 优先取三值 |
| `TriPlaneWord.fromBinary` / `get_fromBinary` | `bits.rs::TriBit::from_binary` | `bits.rs` | `unknowns = 0`，逐位读出退化为 `True` / `False` |
| `TriPlaneWord.packSlice` / `packSlice_get` / `packSlice_eq` | `bulk.rs::TriVec::word` 的 `u64` 封装 | `bulk.rs` | 两条 `WordSlice` lane 平面打包成 `WordBits`；逐位读出与 `WordSlice.lane` 一致；lane 逐点相等则结构相等 |
| `TriPlaneWord.crispOnes` / `crispZeros` / `not` / `andLattice` / `orLattice` / `poisonAnd` / `poisonOr` | `bits.rs::TriBit::not` / `and_lattice` / `or_lattice` / `poison_and` / `poison_or` | `bits.rs` | `u64` 纯位运算版本：`&&&` / `|||` / `~~~` 组合；逐位读出与 `Ternary.knot` / K3 / B3 对齐 |
| `TriPlaneWord.isBinary` / `asBinary?` | `bits.rs::TriBit::is_binary` / `as_binary` | `bits.rs` | `unknowns == 0` 判定纯二值；二值时取出 `ones`，否则 `none` |
| `TriPlaneWord.ofConstant` / `allOnes` | `bits.rs::TriBit::FALSE` / `TRUE` / `UNKNOWN` / `constant` | `bits.rs` | 全假 / 全真 / 全未知的 64 位常量字；`get_ofConstant` 逐位读出为对应三值 |
| `TriPlaneWordAlgebra.strongAdd*` / `strongAnd*` | `bits.rs::TriBit::strong_add` / `strong_and` | `bits.rs` | K3/B3 的 `X` 传播强加法 / 强合取，以及 Ł3 的 `min(1,a+b)` / `max(0,a+b−1)` |
| `TriPlaneWordAlgebra.implies*` / `equiv*` | `bits.rs::TriBit::implies` / `equiv` | `bits.rs` | K3 材料蕴含、B3 毒值蕴含、Ł3 MV 蕴含；等价按 `(a⇒b) ∧ (b⇒a)` 组合 |
| `TriPlaneWord.checkedGet` / `getWrapped` / `planeBit` / `checkedPlaneBit` | `bits.rs::TriBit::get` / `checked_get` 与 `BitPlane::bit` / `checked_bit` | `bits.rs` | `bit < 64` 取有效位；`getWrapped` / `planeBit` 按 `bit % 64` 环绕；越界 `checked_*` 返回 `none` |
| `TriPlaneWord.withBit` / `checkedWithBit` | `bits.rs::BitPlane::with_bit` / `checked_with_bit` | `bits.rs` | `1u64 << (bit % 64)` 的单比特构造；`checked_with_bit` 在 `bit >= 64` 返回 `none` |
| `TriPlaneLastMask.lastMask` / `maskWidth` / `maskOf` / `lastMask_getLsbD` / `maskOf_getLsbD` / `lastMask_and_getLsbD` | `bulk.rs::last_mask` / `mask_of` | `bulk.rs` | `len % 64 = 0` 时全 1，否则 `(1 << r) - 1`；`last_mask` 的 +64 不变；`x &&& last_mask` 保低清零；`mask_of` 逐位等于全局 `active` |
| `TriPlaneWordCount.countOnes` | `bits.rs::BitPlane::count_ones` | `bits.rs` | 64 位字内 1 的个数；上界 64，零字 / 全 1 字分别 0 / 64 |
| `TriPlaneWordCount.countUnknowns_of_len_64` | `bulk.rs::TriVec::count_unknowns` 的单字分支 | `bulk.rs` | `Packed.len = 64` 时未知平面有效位计数 = 打包字 `countOnes` |
| `TriPlaneWordCount.sumCountOnes` / `countUnknowns_of_words` | `bulk.rs::TriVec::count_unknowns` 的跨字求和 | `bulk.rs` | `len = 64 * words.length` 且逐字 lane 与未知平面一致时，有效位未知计数 = 每字 `countOnes` 之和 |
| `TriPlaneWordCount.countUnknowns_of_words_of_le` | `bulk.rs::TriVec::count_unknowns` 的尾字分支 | `bulk.rs` | `len ≤ 64 * words.length` 时同样归约；`len` 之后由 `unknowns_padded` 与 lane 条件保证为零，覆盖不满 64 位的尾字 |
| `TriPlaneHeap.heapWordAt` / `heapBitAt` | `bulk.rs::TriVec` 的 `Vec<u64>` 字布局 | `bulk.rs` | 按字号 / 全局 bit 号读出 `ones`、`unknowns` 字列表；越界回落为 0 / `false` |
| `TriPlaneHeap.HeapVec` / `WellFormed` / `toPacked` | `bulk.rs::TriVec { len, ones, unknowns }` | `bulk.rs` | 字列表堆布局；良构要求两条列表恰好覆盖 `wordCount len`；按 `len` 掩码嵌入 `Packed` |
| `TriPlaneHeapCount.countUnknowns` / `TailZero` / `countUnknowns_toPacked` | `bulk.rs::TriVec::count_unknowns` 的堆布局入口 | `bulk.rs` | `unknowns = none` 为 0，`some ws` 为逐字 `countOnes` 之和；良构且尾部清零时与 `toPacked` 的计数一致 |
| `TriPlaneHeapNot.optionWordAt` / `notWord` / `not` / `not_wellFormed` / `not_tailZero` / `not_toPacked` | `bulk.rs::TriVec::not` 的逐字改写 | `bulk.rs` | 逐字 `!(ones \| unknowns) &&& mask_of(w, len, last_mask(len))`，`unknowns` 不变；良构保持、`len` 之后清零，且嵌入 `Packed` 后等于 `Packed.not` |
| `TriPlaneHeapAssignBinary.binaryAndWord` / `binaryOrWord` / `andAssignBinary` / `orAssignBinary` / `andAssignBinary_toPacked` / `orAssignBinary_toPacked` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` 分支 | `bulk.rs` | 纯二值输入下逐字 `(o1 & o2) & mask_of(w, len, last_mask(len))` / `(o1 \| o2) & mask_of(...)`，`unknowns = none`；良构保持、`len` 之后清零，嵌入 `Packed` 后分别等于 `Packed.andK` / `Packed.orK` |
| `TriPlaneHeapReplaceUnknowns.replaceUnknowns` / `heapBitAt_eq_false_of_all_zero` / `optionBit_replaceUnknowns` | `bulk.rs::TriVec::replace_unknowns` | `bulk.rs` | 全零字列表折回 `None`，否则保留 `Some planes`；归一前后逐位读出相同，`toPacked` 的未知平面视图不变 |
| `TriPlaneHeapAssignK.maskWordAt` / `andKOnesWord` / `orKOnesWord` / `kZeroWord` / `andKUnknownWord` / `orKUnknownWord` / `andAssignK` / `orAssignK` | `bulk.rs::TriVec::and_assign` / `or_assign` 的非 `both_binary`（K3/Ł3）分支 | `bulk.rs` | 逐字 `f1 = !o1 & !x1`、`f2 = !o2 & !x2`，与用 `f1 \| f2`、或用 `f1 & f2` 合成 `x_out = !(o_out \| f_out) & m`；`unknowns` 写回后走 `replace_unknowns` 全零归一 |
| `TriPlaneHeapAssignK.*_getLsbD` / `*_onesBit_of_lt` / `*_onesBit_of_ge` / `*_wellFormed` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 | `bulk.rs` | 单字逐位 `ones` / `unknowns` 公式；有效位 `ones` 等于两堆逐位与/或，`len` 之后为 `false`；字数保持 |
| `TriPlaneHeapAssignKBridge.*_unknownBit_of_lt` / `*_unknownBit_of_ge` / `*_tailZero` / `*_toPacked` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 | `bulk.rs` | 归一后未知平面有效位等于 `!(o1 & o2) & !(f1 \| f2)`（与）或 `!(o1 \| o2) & !(f1 & f2)`（或），`len` 之后为 `false`；保持 `TailZero`，嵌入 `Packed` 后等于 `Packed.andAssignRawK` / `orAssignRawK` |
| `TriPlaneHeapAssignB.b3UnknownWord` / `b3AndOnesWord` / `b3OrOnesWord` / `andAssignB` / `orAssignB` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 B3 毒值分支 | `bulk.rs` | 逐字 `x_out = (x1 \| x2) & m`，与用 `o_out = (o1 & o2) & !x_out & m`、或用 `o_out = (o1 \| o2) & !x_out & m`；`unknowns` 写回后走 `replace_unknowns` 全零归一 |
| `TriPlaneHeapAssignB.*_getLsbD` / `*_unknownBit_of_lt` / `*_onesBit_of_lt` / `*_of_ge` / `*_wellFormed` / `*_tailZero` / `*_toPacked` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 B3 毒值分支 | `bulk.rs` | 单字逐位公式；有效位未知平面等于两堆逐位或，`ones` 等于两堆逐位与/或再屏蔽未知位，`len` 之后为 `false`；保持 `TailZero`，嵌入 `Packed` 后等于 `Packed.andAssignRawB` / `orAssignRawB` |
| `TriPlaneHeapAssignDispatch.Algebra` / `bothBinary` / `andAssign` / `orAssign` / `*_of_not_both` / `*_len` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` + `Algebra` 分派 | `bulk.rs` | `both_binary` 两侧都无未知平面时走纯二值公式并忽略算法；否则 `Bochvar` 走 B3、`Kleene` / `Lukasiewicz` 走 K3/Ł3，分派结果保持 `len` |
| `TriPlaneHeapAssignDispatchEq.*_eq_zero_of_unknowns_none` / `*_OnesWord_eq_binary*` / `*_eq_binary_of_unknowns_none` / `*_eq_binary_of_bothBinary` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` 与三分支公式 | `bulk.rs` | 两侧 `unknowns = none` 时 K3/Ł3 的未知字为零、B3 的未知字为零，`ones` 等于纯二值掩码；`andAssignK` / `orAssignK` / `andAssignB` / `orAssignB` 都归约到 `andAssignBinary` / `orAssignBinary` |
| `TriPlaneHeapTail.tailZero_mk` / `setAt_tailZero` / `trySet_tailZero` | `bulk.rs::TriVec` 的 `last_mask` 尾部清零不变式 | `bulk.rs` | `len` 之后两条字平面为 `false` 时构造 `TailZero`；`setAt` / `trySet` 只改有效位，保持尾部清零 |
| `TriPlaneSetAt.setAt` / `trySet` | `bulk.rs::TriVec::try_set` | `bulk.rs` | 纯函数写入：`False` / `True` 清置 `ones` 位并清 `unknowns` 位；`Unknown` 惰性分配并置 `unknowns` 位；越界 `none` |
| `TriPlaneSetAt.get_setAt_self` / `setAt_wellFormed` | `bulk.rs::TriVec::get` + `try_set` 良构 | `bulk.rs` | 有效位写后读 = 写入值；写入保持两条字列表长度与 `wordCount` 不变式 |
| `TriPlaneSetFrame.get_setAt_ne` / `get?_setAt_ne` | `bulk.rs::TriVec::try_set` 的 frame 语义 | `bulk.rs` | 写入 `i` 不改变 `j ≠ i` 的 `get` / `get?` 读出；`ones` / `unknowns` 两条平面同证 |
| `TriPlaneSetComm.onesBit_setAt_setAt_comm` / `unknownBit_setAt_setAt_comm` / `get_setAt_setAt_comm` / `get?_setAt_setAt_comm` | `bulk.rs::TriVec::try_set` 不同索引写入的读出交换性 | `bulk.rs` | `i ≠ j` 时先写 `i` 再写 `j` 与反序，在任意 `k` 上的 `ones` / `unknowns` 位与 `get` / `get?` 读出相同 |
| `TriPlaneSetCommPacked.toPacked_setAt_setAt_comm` / `countUnknowns_setAt_setAt_comm` | `bulk.rs::TriVec::try_set` 不同索引写入的 `Packed` 视图与计数交换性 | `bulk.rs` | `i ≠ j` 时两次 `setAt` 的 `toPacked` 结果相同；`WellFormed + TailZero` 下未知计数也相同 |
| `TriPlaneSetCommHeapBinary.ones_eq_of_toPacked_ones_eq` / `setAt_setAt_heap_comm_of_unknowns_none` | `bulk.rs::TriVec::try_set` 纯二值堆不同索引写入的整堆结构 | `bulk.rs` | `unknowns = none` 且两步都写已知值时，`toPacked.ones` 相等可逐字逐位收回 `ones` 字列表相等，两次写入得到相同整堆布局 |
| `TriPlaneSetCommHeapUnknown.some_eq_of_toPacked_unknowns_eq` / `setAt_setAt_heap_comm_of_unknown_unknown` | `bulk.rs::TriVec::try_set` 两步写 `Unknown` 的整堆结构 | `bulk.rs` | 两次 `Unknown` 写入都保持 / 产生 `some` 未知平面；`toPacked.unknowns` 相等可逐字逐位收回未知字列表，两次写入得到相同整堆布局（无需额外 `some p` 前提） |
| `TriPlaneSetCommHeapKnown.setAt_normalized` / `setAt_setAt_heap_comm` / `setAt_setAt_heap_comm_of_known_known` | `bulk.rs::TriVec::try_set` 任意写入组合的整堆结构 | `bulk.rs` | 所有 `setAt` 写入后未知平面都已归一（`none` 或 `some q` 且 `q` 非全零）；逐位读出相同且两侧已归一即 `Option` 结构相同，因此任意 `x, y`、任意两个不同有效索引的两次 `setAt` 整堆结果交换，写已知值不再要求初始 `unknowns = none` |
| `TriPlaneTrySetFrame.onesBit_trySet_some_ne` / `unknownBit_trySet_some_ne` / `get_trySet_some_ne` / `get?_trySet_some_ne` | `bulk.rs::TriVec::try_set` 成功返回后的 frame 语义 | `bulk.rs` | `trySet` 成功路径同样不改 `j ≠ i` 的 `ones` / `unknowns` 位与 `get` / `get?` 读出 |
| `TriPlaneTrySetApi.trySet_eq_none_iff` / `trySet_eq_some_iff` / `get_trySet_some_self` / `get?_trySet_some_self` | `bulk.rs::TriVec::try_set` 的 `Result` 成功 / 越界分支与本位写后读 | `bulk.rs` | `none` ↔ `len ≤ i`；`some h'` ↔ `i < len` 且 `h' = setAt i x`；成功返回后本位 `get` / `get?` 读出为写入值 |
| `TriPlaneTrySetBind.trySet_trySet_some` / `trySet_trySet_eq_some_iff` / `trySet_trySet_eq_none_iff` | `bulk.rs::TriVec::try_set` 连续两次调用的 `Result` 组合 | `bulk.rs` | 两步都在界内时 `bind` 等于 `some ((setAt i x).setAt j y)`；`some` ↔ 两步都成功且结果固定；`none` ↔ 任一步越界 |
| `TriPlaneTrySetComm.get_trySet_trySet_comm` / `toPacked_trySet_trySet_comm` / `countUnknowns_trySet_trySet_comm` / `heap_trySet_trySet_comm` / `trySet_trySet_bind_comm` | `bulk.rs::TriVec::try_set` 连续两次写入 | `bulk.rs` | 先写 `i` 再写 `j` 与反序都成功后，任意 `k` 的 `get`、`toPacked` 视图与 `WellFormed + TailZero` 下的未知计数相同，两个中间堆也整堆相等；`trySet_trySet_bind_comm` 进一步覆盖任意索引：两步都成功时同上，任一步越界时正反两次 `bind` 都是 `none` |
| `TriPlaneSetUpdate.get_setAt_setAt_same` / `get?_setAt_setAt_same` | `bulk.rs::TriVec::try_set` 同字重复写入 | `bulk.rs` | 同一 `i` 写入 `x` 后再写 `y`，写后读等价于直接写 `y`（last-write-wins） |
| `TriPlaneSetStruct.setAt_setAt_ones` / `setAt_setAt_unknowns` / `setAt_setAt_structure` / `setAt_setAt_heap` / `trySet_trySet_same` / `trySet_trySet_idem` | `bulk.rs::TriVec::try_set` 同字重复写入的结构层 | `bulk.rs` | 同一 `i` 写入 `x` 后再写 `y`，后一次的 `ones` / `unknowns` 两条字平面完整覆盖前一次，并合成整堆 `setAt` 与 `trySet` 成功路径的 last-write-wins / 幂等；覆盖 `clearUnknowns` 全零折回 `None` 与 `ensureUnknowns` 惰性分配两条分支 |
| `TriPlaneSetBridge.toPacked_setAt` / `toPacked_trySet_some` | `bulk.rs::TriVec::try_set` 的堆 / `Packed` 桥 | `bulk.rs` | 先写堆再嵌入 `Packed` 与先嵌入再 `Packed.set` 结构相等；`trySet` 成功返回的堆布局同样对接 `Packed.set` 的读出、`isBinary` 与计数语义 |
| `TriPlaneCountBridge.countUnknowns_setAt` / `countUnknowns_trySet_some` | `bulk.rs::TriVec::try_set` 后的 `count_unknowns` | `bulk.rs` | `WellFormed + TailZero` 下，`setAt` / 成功 `trySet` 后的堆计数等于 `Packed.set` 后的计数，可直接复用 `TriPlaneBool.countUnknowns_set` 的计数增量 |
| `TriPlaneCountDelta.countUnknowns_setAt_unknown_of_known` / `_unknown_of_unknown` / `countUnknowns_setAt_known_of_known` / `_known_of_unknown` | `bulk.rs::TriVec::try_set` 后的 `count_unknowns` 增量 | `bulk.rs` | 已知位写 `Unknown` 计数 +1；本来未知再写 `Unknown` 不变；已知位写已知值不变；未知位写已知值 -1 |
| `TriPlaneCountTwoUnknown.countUnknowns_setAt_two_unknown_of_known_known` / `_of_known_unknown` / `_of_unknown_unknown` | `bulk.rs::TriVec::try_set` 连续两次写 `Unknown` 的计数增量 | `bulk.rs` | 两位都已知 +2；一位已知一位已未知 +1；两位都已未知不变；增量只取决于两次写入前的本位状态 |
| `TriPlaneCountTwoKnown.countUnknowns_setAt_two_known_of_unknown_unknown` / `_of_unknown_known` / `_of_known_known` | `bulk.rs::TriVec::try_set` 连续两次写已知值的计数增量 | `bulk.rs` | 两位都未知 -2；一位未知一位已知 -1；两位都已知不变；两步减一按 `Nat` 减法叠加 |
| `TriPlaneCountTwoMixed.countUnknowns_setAt_known_unknown_of_*` / `countUnknowns_trySet_trySet_known_unknown_of_*` / `countUnknowns_pos_of_unknownBit` | `bulk.rs::TriVec::try_set` 一已知一 `Unknown` 的混合计数增量 | `bulk.rs` | 先写已知值再写 `Unknown`：两位都已知 +1；一已知一未知不变；两位都未知 -1；相反顺序由计数交换性回收，成功 `trySet` 路径同样适用 |
| `TriPlaneCountTryDelta.countUnknowns_trySet_some_*` / `trySet_some_eq_setAt` | `bulk.rs::TriVec::try_set` 成功返回后的 `count_unknowns` 增量 | `bulk.rs` | 四类 `setAt` 增量提升到 `trySet` 成功路径：已知位写 `Unknown` +1、已未知不变；写已知值已知位不变、未知位 -1 |
| `GeneratedTables` | `trit-core::algebra::Algebra` 的全部三值表 | `table.rs` | **自动生成**，不再手工镜像 |
| `Balanced.Digit` / `eval` / `cell` / `ripplePairs` | `trit-codec::balanced`（实验层） | —（verus 未覆盖数制层） | 本目录独有覆盖 |
| `BalancedCodec.encodeNat/Int` / `encodeBE` / `decodeBE` | `trit-codec::balanced::encode/decode` | — | Nat/Int 全域编码求值还原；大端字符串序桥 |
| `BalancedString.charToDigit?` / `parseDigits?` / `decodeBE?` | `trit-codec::balanced::decode` 的字符与错误层 | — | 空串 `Empty`、非法字符 `InvalidDigit`、i64 范围 `Overflow`；范围内成功往返 |

> 三值真值表已是**自动镜像**：`crates/trit-core/examples/lean_tables.rs` 从
> `Algebra` 生成 `lean/TritFormal/GeneratedTables.lean`，每个格点是一条
> `example ... := by decide`；`python3 scripts/lean_align.py` 核对生成文件与
> 当前 Rust 实现逐格一致。B4/TriBit/TriVec/TriPlane 仍按 verus / bits.rs /
> bulk.rs 的人工镜像；它们没有生成器（B4 不在 Rust 主库 API 中，位平面
> 与 64 lane 也不适合逐格展开），见 §8。

## 4. 三值逻辑真值表（机器已证 = 表即定理的输入）

### K3（Kleene 强三值）——`Unknown` 是「不知道」

| `∧` | F | U | T |     | `∨` | F | U | T |     | `¬` |   |
|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|:---:|:---:|:-:|
| **F** | F | F | F |     | **F** | F | U | T |     | **F** | T |
| **U** | F | U | U |     | **U** | U | U | T |     | **U** | U |
| **T** | F | U | T |     | **T** | T | T | T |     | **T** | F |

| `⇒`（材料 ¬a∨b） | F | U | T |     | `≡` | F | U | T |     | `⊕`（奇偶） | F | U | T |
|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|
| **F** | T | T | T |     | **F** | T | U | F |     | **F** | F | U | T |
| **U** | U | U | T |     | **U** | U | U | U |     | **U** | U | U | U |
| **T** | F | U | T |     | **T** | F | U | T |     | **T** | T | U | F |

K3 是格（`F < U < T` 上的 min/max）：**16 条格律全部机器已证**
（交换、结合、幂等、De Morgan ×2、吸收 ×2、分配 ×2、单位元 ×2、
`⊕ = ¬≡`、已知值上 `≡` 自反、双重否定、编码单射）。

### Ł3（Łukasiewicz）——`Unknown` 是 0 与 1 之间的不确定值

| `⊕ = min(1,a+b)` | F | U | T |     | `⊗ = max(0,a+b−1)` | F | U | T |     | `⇒ = min(1,1−a+b)` | F | U | T |
|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|
| **F** | F | U | T |     | **F** | F | F | F |     | **F** | T | T | T |
| **U** | U | **T** | T |     | **U** | F | **F** | U |     | **U** | U | **T** | T |
| **T** | T | T | T |     | **T** | F | U | T |     | **T** | F | U | T |

**Ł3 与 K3 的两条分歧定理**（同一 `Ternary` 类型、两套代数、机器判定）：

| 命题 | Ł3 | K3 | 定理 |
|---|:-:|:-:|---|
| `U ⇒ U` | **T** | U | `L3.disagree_imp`（Ł3 蕴含自反 `L3.imp_refl` vs K3 `K3.imp_refl_fails`） |
| `U ⊕ U` | **T** | U | `L3.disagree_strongAdd`（0.5+0.5=1 vs 强加法不进位） |

### B3（Bochvar）——`Unknown` 是毒值，沾上即染

| `∧` | F | U | T |     | `∨` | F | U | T |     | `⇒` | F | U | T |
|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|:---:|:---:|:-:|:-:|:-:|
| **F** | F | U | F |     | **F** | F | U | T |     | **F** | T | U | T |
| **U** | U | U | U |     | **U** | U | U | U |     | **U** | U | U | U |
| **T** | F | U | T |     | **T** | T | U | T |     | **T** | F | U | T |

已证：毒值左/右吸收 ×3 运算（6 条）、**已知值上三套代数一致**
（`B3.band_classical` / `bor_classical` / `bimp_classical`——毒值行是
B3 与 K3 的唯一差别）、B3 的 De Morgan 仍成立、`T ∨ U` 分歧
（`B3.disagree_or`：K3 给 T，B3 给 U）。

### B4（Belnap 四值）——N / F / T / B 的双轨表示

三值 `Ternary` 只有一种「未知」；B4 把它拆成 **N（neither）** 与
**B（both）**。Lean 侧镜像 `verus/src/b4.rs` 的双轨表示：

| 值 | `tRail` | `fRail` |
|---|:-:|:-:|
| N | 0 | 0 |
| F | 0 | 1 |
| T | 1 | 0 |
| B | 1 | 1 |

`band`：`t = t₁ ∧ t₂`、`f = f₁ ∨ f₂`；`bor`：`t = t₁ ∨ t₂`、
`f = f₁ ∧ f₂`；`knot` 交换两轨；`bimp = ¬a ∨ b`。已证 `ofRails_roundtrip`、
`knot_knot`、`band/bor` 的交换、结合、分配、吸收、De Morgan、
`txor_is_not_tequiv`、`conflation_consensus`、知识序端点等；
`verus/src/b4.rs` 的同一组 proof fn 与本文件逐条对应。

## 5. 平衡三进制（L-数制层）：加法器的机器证明

### 5.1 权重阶梯与求值

```text
  位权        3³=27    3²=9    3¹=3    3⁰=1
              ─────    ────    ────    ────
  数字          Z       P       N       N          ← 小端列表 [N, N, P, Z]
  贡献           0     + 9     − 3     − 1
                                         ─────
  eval = 0 + 9 − 3 − 1 = 5                        ← theorem: eval_inj 保证表示唯一
```

```text
  取反 = 取负（eval_neg，无需符号位）：

      5  =  [ N,  N,  P ]       (−1) + 3·(−1) + 9·(+1) = 5
     −5  =  [ P,  P,  N ]       (+1) + 3·(+1) + 9·(−1) = −5
              ▲   ▲   ▲
              │   │   └─ 每个数字位各自取反：N↔P，Z 不动
              └───┴──────  没有符号位、没有补码、没有借位链
```

### 5.2 全加器单元 `cell`

```text
        a ────────▶ ┌────────────────────────┐
        b ────────▶ │      cell  a  b  c     │ ────▶  s  本位 trit ∈ {N, Z, P}
     cin ────────▶ │   （平衡三进制全加器）   │ ────▶  k  进位 trit ∈ {N, Z, P}
                    └────────────────────────┘

     不变式（cell_correct，27 种输入组合逐格全证）：

         s.val + 3 · k.val  =  a.val + b.val + cin.val

     关键行（进位为 ±1 的六种）：
        和 = −3 → (Z, N)      和 = −2 → (P, N)      和 = +2 → (N, P)      和 = +3 → (Z, P)
        即 ±2 与 ±3 都会向高位进 ±1 ——平衡三进制的进位规则与二进制同构
```

### 5.3 行波进位加法：5 + 7 = 12（`add_correct` 端到端已证）

```text
     5 = ( P₉ N₃ N₁ )₃          7 = ( P₉ N₃ P₁ )₃           小端输入
                                                              as  = [ N, N, P ]
                                                              bs  = [ P, N, P ]
                                                              zip = [(N,P), (N,N), (P,P)]

     ┌───────┐   ┌───────┐   ┌───────┐
     │ cell  │   │ cell  │   │ cell  │        进位链（cin → k）：
  Z ─▶│N P  Z │──▶│N N  P │──▶│P P  Z │──▶ Z   Z → Z → N → Z
  (cin)│s = Z  │   │s = P  │   │s = P  │  (cout)
     └───────┘   └───────┘   └───────┘
       逐格： s = −1+1+0 = 0   s = −1−1+0 = −2   s = 1+1−1 = 1

     输出（小端） [ Z, P, P, Z ]   →   0 + 3·(+1) + 9·(+1) + 27·0 = 12  ✓
```

同一套加法器直接吃负数（−5 + (−7) = −12，`Balanced` 示例 6）：**没有
符号位分支、没有补码转换**——这是平衡三进制表示的免费午餐，
也是 `trit-codec::balanced` 实验层的语义根基。

### 5.4 编码/解码往返（`BalancedCodec`）

`crates/trit-codec/src/balanced.rs` 的 `encode` 用欧几里得余数生成
**大端**数字串（`digits.iter().rev().collect()`），`decode` 从左到右
按 `3·acc + digit` 收敛。Lean 侧把两层拆开：

```text
encodeNat : Nat → List Digit      -- 小端，和 eval 同向；0 → []
eval_encodeNat : eval (encodeNat n) = n          -- Nat 全域
encodeInt : Int → List Digit      -- 负号由 Digit.neg 承担
eval_encodeInt : eval (encodeInt z) = z          -- Int 全域
encodeBE z = if z = 0 then [Z] else (encodeInt z).reverse
                                                  -- Rust 大端字符顺序；0 → [Z]
decodeBE ds = eval ds.reverse
decodeBE_encodeBE : decodeBE (encodeBE z) = z    -- 大端往返
```

`encodeNat` 的 `termination_by n` 证明与编码算法同构：`q = n / 3` 下降；
`q + 1` 分支只在 `n % 3 = 2` 时进入，由 `Nat.div_add_mod` 与 `Nat.mod_lt`
证明 `q + 1 < n`。`encodeInt` 非负走 `Nat`，负数先取绝对值再逐位
`Digit.neg`，由 `eval_neg` 把求值还原为 `-|z|`。这闭合了数制层
“编码器写出的串解码回来还是原值”的缺口。

### 5.5 字符与错误层（`BalancedString`）

`BalancedCodec` 只覆盖数字串 `List Digit`；Rust 对外暴露的是 `&str`，
`decode` 还要处理空串、非法字符与 i64 溢出。`BalancedString` 把这一层补上：

```text
charToDigit? : Char → Option Digit       -- '+' / '0' / '-'，其余 none
parseDigits? : List Char → Except CodecError (List Digit)
  []      → ok []                        -- 空串交给外层判 Empty
  c :: cs → none ⇒ error (invalidDigit c)
            some d ⇒ 继续解析 cs 并前插 d

decodeBE? cs =
  if cs = [] then error Empty
  else match parseDigits? cs with
       | error e ⇒ error e
       | ok ds   ⇒ let z := decodeBE ds
                   if i64Min ≤ z ∧ z ≤ i64Max then ok z else error Overflow
```

已证：

- `charToDigit?_digitToChar`：字符映射互逆；
- `parseDigits?_map_digitToChar`：任意数字串的字符形式解析回原串；
- `parseDigits?_encodeChars`：`encodeChars z` 解析回 `encodeBE z`；
- `encodeNat_ne_nil` / `encodeInt_ne_nil` / `encodeBE_ne_nil` / `encodeChars_ne_nil`：
  编码结果非空（`0` 编成 `[Z]`，非零至少一位）；
- `decodeBE?_empty`：空串返回 `Empty`；
- `decodeBE?_invalid`：非法字符返回 `InvalidDigit`；
- `decodeBE?_overflow` / `decodeBE?_overflow_high`：解析成功但值低于 `i64Min`
  或高于 `i64Max` 时返回 `Overflow`；
- `decodeBE?_encodeBE` ★：`i64Min ≤ z ≤ i64Max` 时
  `decodeBE? (encodeChars z) = .ok z`。

边界：`decodeBE?` 用**最终值**是否落在 i64 范围判断 `Overflow`，与 Rust
“剥零后字符数 > 41 直接拒绝”的扫描顺序不同，但接受/拒绝集合在 i64 范围内
一致；`String` 的 UTF-8/堆布局、线性扫描成本、`i128` 中间溢出仍未建模。

### 5.6 单 trit 乘法：无进位（`mulByDigit` / `eval_mulByDigit`）

```text
     {-1,0,+1} × {-1,0,+1} ⊆ {-1,0,+1}      ← 数字位对乘法封闭（Digit.val_mul）

     5 = [N, N, P]  ×  N(−1)：
        N·N = +1     N·N = +1     P·N = −1        ← 逐位相乘，没有进位链
        ─────────                       ─────
        [P, P, N]  =  (+1) + 3·(+1) + 9·(−1) = −5  ✓

     对比：加法器需要行波进位链（§5.3），乘法器逐位独立——
     这是三值权重层「x·{-1,0,+1} 退化成加减」在数制层的镜像。
```

## 6. 已证定理清单（`lake build` 全绿 = 每一条都被内核验收）

| 模块 | 定理 | 内容 | 对应 verus |
|---|---|---|---|
| Trit | `knot_knot` | 双重否定 `¬¬a = a` | `k3.rs` 同款 |
| Trit | `knot_eq_NOT` / `knot_index_table` | 否定 = `NOT` 表逐格一致 | `table.rs::NOT` |
| Trit | `index_inj` | 编码单射 | `k3.rs` rank 单射 |
| K3 | `kand/kor_comm` ×2 | 交换律 | ✓ |
| K3 | `kand/kor_assoc` ×2 | 结合律 | ✓ |
| K3 | `kand/kor_idem` ×2 | 幂等律 | ✓ |
| K3 | `de_morgan_and/or` ×2 | De Morgan | ✓ |
| K3 | `absorb_or/and` ×2 | 吸收律 | — |
| K3 | `kand_distrib_or` / `kor_distrib_and` | 分配律（K3 是分配格） | — |
| K3 | `kand_top` / `kor_bot` | 单位元 | — |
| K3 | `kxor_eq_not_keq` | `⊕ = ¬≡` | `table.rs::XOR` 注释 |
| K3 | `keq_self_known` | `≡` 在已知值上自反 | `k3.rs` teq 自反 |
| K3 | `lem_fails` ⚠ | **排中律失效**：`U ∨ ¬U = U` | — |
| K3 | `lnc_fails` ⚠ | **矛盾律失效**：`U ∧ ¬U = U` | — |
| K3 | `imp_refl_fails` ⚠ | K3 蕴含**不自反**：`U ⇒ U = U` | — |
| K3 | `strongAdd_unknown_fails` ⚠ | K3 强加法不进位 | — |
| L3 | `imp_refl` ✓ | **Ł3 蕴含自反**（与 K3 分界） | `l3.rs` |
| L3 | `imp_false_left` / `imp_true_right` / `mp_known` | 已知值上 MV 蕴含退化经典 | — |
| L3 | `strongAdd_unknown` / `strongAnd_unknown` | `U⊕U=T`、`U⊗U=F` | `l3.rs` |
| L3 | `strongAdd/And_comm` ×2 | 强运算交换律 | — |
| L3 | `strong_de_morgan` | `¬(a⊕b) = ¬a⊗¬b` | — |
| L3 | `disagree_imp` / `disagree_strongAdd` | **两套代数分歧点**（机器判定） | — |
| B3 | `*_poison_left/right` ×6 + `band_poison` | 毒值吸收 | `b3.rs` |
| B3 | `band/bor/bimp_classical` ×3 | **已知值上与 K3 一致** | `bridge_algebra.rs` |
| B3 | `de_morgan_and/or` ×2 | B3 的 De Morgan | `b3.rs` |
| B3 | `disagree_or` ⚠ | `T ∨ U`：K3=T，B3=U | — |
| B4 | `ofRails_roundtrip` / `knot_knot` | 双轨往返、否定对合 | `b4.rs` 同名 proof |
| B4 | `band/bor_comm`、`band/bor_assoc` | 合取/析取交换与结合 | `b4.rs` 同名 proof |
| B4 | `de_morgan_band/bor`、`band/bor_distrib`、`band/bor_absorb` | B4 的 De Morgan / 分配 / 吸收 | `b4.rs` 同名 proof |
| B4 | `txor_is_not_tequiv` / `conflation_consensus` | 异或展开、共轭对偶 | `b4.rs` 同名 proof |
| B4 | `conflation_endpoints` / `knowledge_endpoints` | 知识序端点 | `b4.rs` 同名 proof |
| TriBit | `get_not` | 位平面取反 lane = `Ternary.knot` | `bits/proofs.rs` |
| TriBit | `get_andLattice` / `get_orLattice` | 位平面格序运算 lane = K3 | `bits/proofs.rs` |
| TriBit | `get_poisonAnd` / `get_poisonOr` | 位平面毒值运算 lane = B3 | `bits/proofs.rs` |
| TriBit | `get_strongAddKleene` / `get_strongAddLuk` | 强加法 K3/Ł3 lane | `bits/proofs.rs` |
| TriBit | `get_strongAndLuk` / `get_impliesKleene` / `get_impliesBochvar` / `get_impliesLuk` | 强合取与三语义蕴含 lane | `bits/proofs.rs` |
| TriVec | `get_not` / `get_andK` / `get_orK` / `get_andB` / `get_orB` | 整向量逐 lane 与标量运算同值 | `bulk.rs` |
| TriVec | `not_not` / `andK_comm` / `orK_comm` / `andK_assoc` / `orK_assoc` | 整向量双重否定、交换、结合 | `bulk.rs` |
| TriVec | `de_morgan_andK` / `de_morgan_orK` / `de_morgan_andB` / `de_morgan_orB` | K3/B3 的整向量 De Morgan | `bulk.rs` |
| TriVec | `andB_unknown` / `orB_unknown` / `strongAddK_comm` / `strongAddL_comm` / `strongAndL_comm` | 毒值吸收与强运算交换 | `bulk.rs` |
| TriPlane | `get_of_padded` | 尾部 mask 之后读出必为 `False` | `bulk.rs::last_mask` |
| TriPlane | `get_not` / `get_andK` / `get_orK` / `get_andB` / `get_orB` | 位平面逐位运算与标量 K3/B3 同值 | `bulk.rs` |
| TriPlane | `get_ofVec` / `get_ofVec_not` / `get_ofVec_andK` / `get_ofVec_orK` / `get_ofVec_andB` / `get_ofVec_orB` | `Fin n → Ternary` 打包后运算逐位交换 | `bulk.rs` |
| TriPlaneSet | `get_set_self` / `get_set_other` | 写入本位读出、其他位保持 | `bulk.rs::try_set` |
| TriPlaneSet | `set_unknown_unknowns` / `set_unknown_ones` / `set_known_unknowns` | `Unknown` 平面分配、真平面清除、已知值清未知平面 | `bulk.rs::try_set` |
| TriPlaneSet | `set_known_isBinary` / `set_unknown_not_isBinary` | 最后一个 `Unknown` 清掉后归一为二值 | `bulk.rs::cleared_last_unknown` |
| TriPlaneBinary | `div64_lt_wordCount` | `len` 内的 bit 下标一定落在 `ceil(len/64)` 个字内 | `bulk.rs::try_from_binary` |
| TriPlaneBinary | `tryFromBinary_too_small` / `tryFromBinary_ok` | 字数不足返回 `PlaneTooSmall`；足够返回打包结果 | `bulk.rs::try_from_binary` |
| TriPlaneBinary | `get_ofWords` / `get_ofWords_padded` | 成功按字/位读出；`len` 之后为 `False` | `bulk.rs::try_from_binary` |
| TriPlaneBinary | `bitAt_append` / `get_ofWords_append` | 追加额外字不改变任何读出（超长平面按值等价） | `bulk.rs::from_binary_normalizes_oversized_planes` |
| TriPlaneAccess | `tryGet_ok` / `tryGet_out_of_range` | `i < len` 返回 `ok (get i)`；越界返回 `IndexOutOfRange` | `bulk.rs::try_get` |
| TriPlaneAccess | `trySet_ok` / `trySet_out_of_range` | `i < len` 返回 `ok (set ...)`；越界返回 `IndexOutOfRange` | `bulk.rs::try_set` |
| TriPlaneAccess | `tryWord_ok` / `tryWord_out_of_range` | `w < ceil(len/64)` 返回字视图；越界返回 `WordOutOfRange` | `bulk.rs::try_word` |
| TriPlaneAccess | `wordAt_get` | 字的第 `j` 个 lane 与全局第 `w*64+j` 位同值 | `bulk.rs::try_word` |
| TriPlaneAccess | `lane_get` | 字视图 lane 读出 = 全局位读出 | `bulk.rs::try_word` |
| TriPlaneAccess | `wordAt_not_get` / `wordAt_andK_get` / `wordAt_orK_get` / `wordAt_andB_get` / `wordAt_orB_get` | 64 lane 读出的 `not` / K3 / B3 与单 lane `TriBit` 一致 | `bits.rs` |
| TriPlaneBool | `isBinaryB_iff` | 有限 `range len` 判定 = `isBinary` 命题 | `bulk.rs::is_binary` |
| TriPlaneBool | `toBools_none` / `toBools_some` / `toBools_isSome_iff` | 二值返回 `some`，含 `Unknown` 返回 `none` | `bulk.rs::to_bools` |
| TriPlaneBool | `toBools_length` / `toBools_getD` | 解包长度 = `len`；第 `i` 位 = `get i == True` | `bulk.rs::to_bools` |
| TriPlaneBool | `ofBools` / `get_ofBools` / `isBinary_ofBools` | 反打包只置 `ones`，逐位读出 | `bulk.rs::from_bools` |
| TriPlaneBool | `boolList_ofBools` / `toBools_ofBools` | `from_bools` / `to_bools` 往返 | `bulk.rs::from_bools` |
| TriPlaneBool | `get_ofBools_boolList` | 二值向量解包再反打包，逐位读出不变 | `bulk.rs::from_bools` |
| TriPlaneBool | `countUnknowns_eq_zero_iff` | 未知计数为 0 ↔ 二值 | `bulk.rs::count_unknowns` |
| TriPlaneBool | `countUnknowns_ofBools` / `countUnknowns_constant_*` | `from_bools` 计数为 0；全 `Unknown` = 长度；全 `True` / `False` = 0 | `bulk.rs::count_unknowns` |
| TriPlaneBool | `countUnknowns_set` | `set` 后计数 = 旧计数 − 本位旧未知 + 新值未知 | `bulk.rs::set` / `count_unknowns` |
| TriPlaneBool | `countUnknowns_set_unknown_of_false` / `..._of_true` | 写 `Unknown`：已知识 +1；本来未知则不变 | `bulk.rs::set` / `count_unknowns` |
| TriPlaneBool | `countUnknowns_set_known_of_false` / `..._of_true` | 写已知值：本来已知不变；本来未知则 -1 | `bulk.rs::set` / `count_unknowns` |
| TriPlaneBool | `get_ofTernary` | `from_ternary` 打包后逐位读出原标量 | `bulk.rs::from_ternary` |
| TriPlaneBool | `isBinary_ofTernary` / `isBinaryB_ofTernary` | 列表不含 `Unknown` → 二值 | `bulk.rs::from_ternary` |
| TriPlaneBool | `boolList_ofTernary` / `toBools_ofTernary` | 打包后解包 = 逐位 `t == True` | `bulk.rs::from_ternary` |
| TriPlaneShape | `checkShape_ok` / `checkShape_error` | 等长 `ok`；不等长 `ShapeError { left, right }` | `bulk.rs::check_shape` |
| TriPlaneShape | `andAssignK_*` / `andAssignB_*` | 等长走 `andK` / `andB`；不等长返回 `ShapeError`；`isOk` = 长度相等 | `bulk.rs::and_assign` |
| TriPlaneShape | `orAssignK_*` / `orAssignB_*` | 等长走 `orK` / `orB`；不等长返回 `ShapeError`；`isOk` = 长度相等 | `bulk.rs::or_assign` |
| TriPlaneAssign | `wellFormed_ofVec` / `wellFormed_set` / `wellFormed_not` / `wellFormed_andK/B` / `wellFormed_orK/B` | 良构在构造、写入、取反、格序 / 毒值运算后保持 | `bulk.rs` 的 `TriBit` 不重叠前提 |
| TriPlaneAssign | `wellFormed_andAssignRawK/B` / `wellFormed_orAssignRawK/B` | 四个原始字级赋值公式保持良构 | `bulk.rs::and_assign/or_assign` |
| TriPlaneAssign | `get_andAssignRawK/B` / `get_orAssignRawK/B` | 良构前提下原始字级公式逐位读出 = K3 / B3 语义 | `bulk.rs::and_assign/or_assign` |
| TriPlaneAssign | `get_*AssignRaw*_eq_*` | 良构前提下原始字级公式与 `andK/B` / `orK/B` 的整向量读出一致 | `bulk.rs::and_assign/or_assign` |
| TriPlaneWord | `pack_getLsbD` / `pack_getElem` | 打包后第 `j` 位 = 原 lane | `bits.rs::BitPlane` |
| TriPlaneWord | `get_fromBinary` | `from_binary` 的逐位读出：`unknowns = 0`，输入位真则 `True` | `bits.rs::TriBit::from_binary` |
| TriPlaneWord | `packSlice_get` | 两条 lane 平面打包后的逐位读出 = `WordSlice.lane` 的 `TriBit.get` | `bulk.rs::TriVec::word` |
| TriPlaneWord | `packSlice_ones_eq` / `packSlice_unknowns_eq` / `packSlice_eq` | lane 逐点相等 → 两个 `u64` 分量相等 → `WordBits` 结构相等 | `bulk.rs::TriVec::word` |
| TriPlaneWord | `wordAt_pack_get` | 字视图打包后的第 `j` 位 = 全局 `get (w*64+j)` | `bulk.rs::try_word` |
| TriPlaneWord | `fromBinary_pack_get` | `from_binary` + 打包组合的逐位读出 | `bits.rs::TriBit::from_binary` |
| TriPlaneWord | `crispOnes_getLsbD` / `crispZeros_getLsbD` | 确定真 / 确定假平面的逐位读出 | `bits.rs::TriBit::crisp_ones/zeros` |
| TriPlaneWord | `get_not` | 字级 `not` 的逐位读出 = `Ternary.knot` | `bits.rs::TriBit::not` |
| TriPlaneWord | `get_andLattice` / `get_orLattice` | 字级 K3 与 / 或的逐位读出 = `K3.kand` / `K3.kor` | `bits.rs::TriBit::and_lattice/or_lattice` |
| TriPlaneWord | `get_poisonAnd` / `get_poisonOr` | 字级 B3 毒值与 / 或的逐位读出 = `B3.band` / `B3.bor` | `bits.rs::TriBit::poison_and/or` |
| TriPlaneWord | `isBinary_iff` / `isBinary_fromBinary` / `isBinary_not` | `unknowns == 0` 判定纯二值；`from_binary` 二值；`not` 保持二值性 | `bits.rs::TriBit::is_binary` |
| TriPlaneWord | `asBinary?_fromBinary` | 二值时 `as_binary` 取回 `ones` | `bits.rs::TriBit::as_binary` |
| TriPlaneWord | `get_ofConstant` | `FALSE` / `TRUE` / `UNKNOWN` 常量的逐位读出 | `bits.rs::TriBit::constant` |
| TriPlaneWord | `checkedGet_of_lt` / `checkedGet_of_ge` | `checked_get` 的有效位 `some` 与越界 `none` | `bits.rs::TriBit::checked_get` |
| TriPlaneWord | `allOnes_getElem` / `planeBit_of_lt` | 全 1 平面逐位为真；`bit` 在有效位等于原平面位 | `bits.rs::BitPlane::bit` |
| TriPlaneWord | `withBit_getLsbD` / `withBit_getLsbD_of_lt` / `planeBit_withBit` | `with_bit` 只在第 `bit % 64` 位为真，其余位为假 | `bits.rs::BitPlane::with_bit` |
| TriPlaneWord | `withBit_mod` / `checkedWithBit_of_lt` / `checkedWithBit_of_ge` | `bit % 64` 环绕；`checked_with_bit` 的 `some` / `none` 分支 | `bits.rs::BitPlane::checked_with_bit` |
| TriPlaneLastMask | `lastMask_of_mod_zero` / `lastMask_of_mod_ne_zero` / `lastMask_add_64` | 整字全 1；否则 `(1 << (len % 64)) - 1`；掩码只依赖 `len % 64` | `bulk.rs::last_mask` |
| TriPlaneLastMask | `lastMask_getLsbD` / `lastMask_getLsbD_of_lt` / `lastMask_getLsbD_of_le` / `lastMask_and_getLsbD` | 低 `maskWidth` 位为真、尾部为假；`x &&& last_mask` 保低清零 | `bulk.rs::last_mask` / `try_from_binary` |
| TriPlaneLastMask | `maskOf_getLsbD` | 最后一个字用 `last_mask`，其余全 1；逐位等于全局 `active len (w*64+j)` | `bulk.rs::mask_of` |
| TriPlaneWordCount | `countOnes_le_64` / `countOnes_zero` / `countOnes_allOnes` | popcount 上界与零字 / 全 1 字边界 | `bits.rs::BitPlane::count_ones` |
| TriPlaneWordCount | `countOnes_eq_zero_iff` / `countUnknowns_of_len_64` | popcount 为零的逐位判定；`len = 64` 时与 `countUnknowns` 的单字桥 | `bits.rs::BitPlane::count_ones` / `bulk.rs::count_unknowns` |
| TriPlaneWordCount | `countP_flattenWords` / `countUnknowns_of_words` | 每字展开后的 `countP` = 逐字 `countOnes` 之和；整字 `len` 下 `count_unknowns` 的跨字求和 | `bulk.rs::count_unknowns` |
| TriPlaneWordCount | `countP_range_eq_of_padded` / `countUnknowns_of_words_of_le` | 尾部补零把有效位计数延拓到整字边界；`len ≤ 64 * words.length` 时含尾字的跨字求和 | `bulk.rs::count_unknowns` |
| TriPlaneHeap | `heapWordAt_of_lt` / `heapWordAt_of_ge` | 字列表有效索引读出原字，越界读 0 | `bulk.rs::TriVec::words` |
| TriPlaneHeap | `heapBitAt_mul_add` / `toPacked_get` / `toPacked_get_padded` | `64*w+j` 位读出；有效位与 `Packed` 一致，尾部位为 `False` | `bulk.rs::TriVec::get` |
| TriPlaneHeap | `get?_of_lt` / `get?_of_ge` / `toPacked_len` / `words_eq_wordCount` | 越界 `none`；`toPacked` 保长；良构字数等于 `wordCount` | `bulk.rs::TriVec::try_get` / `words` |
| TriPlaneHeapCount | `countUnknowns_toPacked_none` / `countUnknowns_toPacked_some` / `countUnknowns_toPacked` | `None` 为 0；`Some` 逐字求和；良构与尾部清零下堆布局计数等于 `toPacked` | `bulk.rs::TriVec::count_unknowns` |
| TriPlaneHeapNot | `notWord_getLsbD` / `not_onesBit_of_lt` / `not_onesBit_of_ge` | 单字逐位等于 `!(ones \| unknowns) &&& active`；有效位等于全局取反，`len` 之后恒为 `false` | `bulk.rs::TriVec::not` |
| TriPlaneHeapNot | `not_wellFormed` / `not_tailZero` / `not_toPacked` | 取反保持字数；`WellFormed + TailZero` 下保持尾部清零；字级结果嵌入 `Packed` 等于 `Packed.not` | `bulk.rs::TriVec::not` |
| TriPlaneHeapAssignBinary | `binaryAndWord_getLsbD` / `binaryOrWord_getLsbD` / `*_onesBit_of_lt` / `*_onesBit_of_ge` | 单字逐位等于 `(o1 & o2) & active`（或 `(o1 \| o2) & active`）；有效位等于两堆 `ones` 的逐位与/或，`len` 之后恒为 `false` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` |
| TriPlaneHeapAssignBinary | `*_wellFormed` / `*_tailZero` / `andAssignBinary_toPacked` / `orAssignBinary_toPacked` | 纯二值输入下保持字数与尾部清零；字级结果嵌入 `Packed` 后分别等于 `Packed.andK` / `Packed.orK` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` |
| TriPlaneHeapReplaceUnknowns | `replaceUnknowns_some_of_all` / `replaceUnknowns_some_of_not_all` / `replaceUnknowns_idempotent` | 全零字列表折回 `None`，否则保留 `Some`；重复归一幂等 | `bulk.rs::TriVec::replace_unknowns` |
| TriPlaneHeapReplaceUnknowns | `heapBitAt_eq_false_of_all_zero` / `optionBit_replaceUnknowns` | 全零字列表任意位读出为 `false`；归一前后未知平面逐位读出相同 | `bulk.rs::TriVec::replace_unknowns` |
| TriPlaneHeapAssignK | `andKOnesWord_getLsbD` / `orKOnesWord_getLsbD` / `andKUnknownWord_getLsbD` / `orKUnknownWord_getLsbD` | 单字 `ones` / `unknowns` 逐位展开成 `o1`、`o2`、`x1`、`x2` 的布尔组合，末尾统一 `&&& active` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 |
| TriPlaneHeapAssignK | `*_wellFormed` / `*_onesBit_of_lt` / `*_onesBit_of_ge` | K3/Ł3 结果保持字数；有效位 `ones` 等于两堆逐位与/或，`len` 之后恒为 `false` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 |
| TriPlaneHeapAssignKBridge | `*_unknownBit_of_lt` / `*_unknownBit_of_ge` / `*_tailZero` | 归一后未知平面有效位等于 `!(o1 & o2) & !(f1 \| f2)`（与）或 `!(o1 \| o2) & !(f1 & f2)`（或），`len` 之后恒为 `false`；保持尾部清零 | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 |
| TriPlaneHeapAssignKBridge | `andAssignK_toPacked` / `orAssignK_toPacked` | 字级结果嵌入 `Packed` 后分别等于 `Packed.andAssignRawK` / `orAssignRawK` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 K3/Ł3 分支 |
| TriPlaneHeapAssignB | `b3UnknownWord_getLsbD` / `b3AndOnesWord_getLsbD` / `b3OrOnesWord_getLsbD` | 单字 `unknowns` 逐位等于 `(x1 \| x2) & active`；`ones` 逐位等于 `(o1 & o2)` 或 `(o1 \| o2)` 再与 `!(x1 \| x2) & active` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 B3 分支 |
| TriPlaneHeapAssignB | `*_wellFormed` / `*_unknownBit_of_lt` / `*_onesBit_of_lt` / `*_of_ge` / `*_tailZero` / `*_toPacked` | B3 结果保持字数与尾部清零；有效位未知平面等于两堆逐位或，`ones` 等于两堆逐位与/或再屏蔽未知位；嵌入 `Packed` 后等于 `Packed.andAssignRawB` / `orAssignRawB` | `bulk.rs::TriVec::and_assign` / `or_assign` 的 B3 分支 |
| TriPlaneHeapAssignDispatch | `bothBinary_eq_true_iff` / `andAssign_binary` / `orAssign_binary` / `*_of_not_both` / `*_len` | `bothBinary` 为真时忽略算法走纯二值公式；非二值时 `Bochvar` 精确落到 B3、`Kleene` / `Lukasiewicz` 精确落到 K3/Ł3；分派保长 | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `Algebra` 分派 |
| TriPlaneHeapAssignDispatchEq | `*_eq_binary_of_unknowns_none` / `*_eq_binary_of_bothBinary` | 两侧 `unknowns = none` 时 K3/Ł3 与 B3 的 `andAssign` / `orAssign` 字级实现都等于纯二值分支；`bothBinary = true` 时 `andAssign` / `orAssign` 的分派结果也等于纯二值分支 | `bulk.rs::TriVec::and_assign` / `or_assign` 的 `both_binary` 与 `Algebra` 分支一致性 |
| TriPlaneHeapTail | `tailZero_mk` | 用两条字平面构造 `HeapVec` 时，`len` 之后均为 `false` 即得 `TailZero` | `bulk.rs::TriVec` 的 `last_mask` |
| TriPlaneHeapTail | `setAt_tailZero` / `trySet_tailZero` | 有效位 `setAt` 与成功的 `trySet` 保留 `len` 之后的尾部清零 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetAt | `trySet_of_lt` / `trySet_of_ge` | `i < len` 返回 `some (setAt ...)`，否则 `none` | `bulk.rs::TriVec::try_set` |
| TriPlaneSetAt | `get_setAt_self` / `get?_setAt_self` | 良构且有效位写入后，`get` / `get?` 读回写入值 | `bulk.rs::TriVec::get` / `try_get` |
| TriPlaneSetAt | `setAt_wellFormed` / `trySet_wellFormed` | 写入保持 `ones` / `unknowns` 长度与 `wordCount len` 不变式 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetAt | `setAt_unknown_unknowns_isSome` / `setAt_known_unknowns_none` | 写 `Unknown` 后未知平面存在；原 `unknowns = none` 时写已知仍为 `none` | `bulk.rs::TriVec::try_set` |
| TriPlaneSetFrame | `heapBitAt_set_and_ne` / `heapBitAt_set_or_ne` | `p.set (i / 64)` 只改第 `i % 64` 位，`j ≠ i` 时第 `j` 位读出不变 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetFrame | `onesBit_setAt_ne` / `unknownBit_setAt_ne` | `setAt i x` 对 `j ≠ i` 的两条平面位读出不变 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetFrame | `get_setAt_ne` / `get?_setAt_ne` | `j ≠ i` 时写入前后 `get` / `get?` 读出相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetComm | `onesBit_setAt_setAt_comm` / `unknownBit_setAt_setAt_comm` | `i ≠ j` 时两次 `setAt` 的 `ones` / `unknowns` 位读出在任意 `k` 上交换 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetComm | `get_setAt_setAt_comm` / `get?_setAt_setAt_comm` | `i ≠ j` 时两次 `setAt` 的 `get` / `get?` 结果在任意 `k` 上交换 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommPacked | `toPacked_setAt_setAt_comm` | `i ≠ j` 时两次 `setAt` 的 `toPacked` 结果相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommPacked | `countUnknowns_setAt_setAt_comm` | `WellFormed + TailZero` 下两次 `setAt` 的未知计数交换 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapBinary | `ones_eq_of_toPacked_ones_eq` | 良构 + 尾部清零下，`toPacked.ones` 相等蕴含两条 `ones` 字列表相等 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapBinary | `setAt_setAt_heap_comm_of_unknowns_none` | `unknowns = none` 且两步都写已知值时，不同索引两次 `setAt` 的整堆结构相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapUnknown | `some_eq_of_toPacked_unknowns_eq` | 两侧 `unknowns = some p`、良构且尾部清零时，`toPacked.unknowns` 相等蕴含未知字列表相等 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapUnknown | `setAt_setAt_heap_comm_of_unknown_unknown` | 两步都写 `Unknown` 时，不同索引两次 `setAt` 的整堆结构相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapKnown | `allZero_of_forall_heapBitAt_false` / `normalizeUnknowns_normalized` / `setAt_known_normalized` / `allZero_eq_false_of_heapBitAt_true` / `setAt_normalized` | 所有位读出为 `false` 的字列表必全零；归一结果要么 `none`，要么 `some q` 且 `q` 非全零；写已知值保持该形状，写 `Unknown` 因写入位为真也保持该形状 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetCommHeapKnown | `unknowns_eq_of_unknownBit_eq_normalized` / `setAt_setAt_heap_comm` / `setAt_setAt_heap_comm_of_known_known` | 两个已归一、良构、尾部清零且逐位读出相同的堆，未知平面结构相等；任意 `x, y` 在不同有效索引上的两次 `setAt` 整堆结构相同，写已知值特例如旧 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetFrame | `onesBit_trySet_some_ne` / `unknownBit_trySet_some_ne` | `trySet` 成功后 `j ≠ i` 的两条平面位读出不变 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetFrame | `get_trySet_some_ne` / `get?_trySet_some_ne` | `trySet` 成功后 `j ≠ i` 的 `get` / `get?` 结果与写入前相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetApi | `trySet_eq_none_iff` / `trySet_eq_some_iff` | `none` ↔ `len ≤ i`；`some h'` ↔ `i < len` 且 `h' = setAt i x` | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetApi | `get_trySet_some_self` / `get?_trySet_some_self` | `trySet` 成功后本位 `get` / `get?` 读出为写入值 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetBind | `trySet_trySet_some` | 两步都在界内时 `bind` 等于 `some ((setAt i x).setAt j y)` | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetBind | `trySet_trySet_eq_some_iff` / `trySet_trySet_eq_none_iff` | `some` ↔ 两步都成功且结果固定；`none` ↔ 任一步越界 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetComm | `get_trySet_trySet_comm` / `toPacked_trySet_trySet_comm` | 两步 `trySet` 都成功时，正反写入后的任意 `k` 读出与 `toPacked` 视图相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetComm | `countUnknowns_trySet_trySet_comm` | `WellFormed + TailZero` 下两步 `trySet` 都成功时正反写入后的未知计数相同 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetComm | `heap_trySet_trySet_comm` | 两步 `trySet` 都成功时，正反写入得到的两个中间堆 `h₂` / `h₄` 整堆结构相等 | `bulk.rs::TriVec::try_set` |
| TriPlaneTrySetComm | `trySet_trySet_bind_comm` | 任意索引下正反两次 `trySet` 的 `bind` 结果相同：两步都成功时同一整堆，任一步越界时两边都是 `none` | `bulk.rs::TriVec::try_set` |
| TriPlaneSetUpdate | `get_setAt_setAt_same` / `get?_setAt_setAt_same` | 同字先写 `x` 再写 `y`，写后读等价于直接写 `y` | `bulk.rs::TriVec::try_set` |
| TriPlaneSetUpdate | `get_setAt_setAt_idem` / `get?_setAt_setAt_idem` | 同一值重复写入的 `get` / `get?` 幂等 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetStruct | `setAt_setAt_ones` / `setAt_setAt_unknowns` / `setAt_setAt_structure` / `setAt_setAt_heap` | 同字先写 `x` 再写 `y`，两条字平面与整堆都等于直接写 `y`（含全零归一与惰性分配分支） | `bulk.rs::TriVec::try_set` |
| TriPlaneSetStruct | `trySet_trySet_same` / `trySet_trySet_idem` | `trySet` 成功路径上两次 bind 等于直接写后一次；同一值重复 `trySet` 幂等 | `bulk.rs::TriVec::try_set` |
| TriPlaneSetBridge | `toPacked_setAt` / `toPacked_trySet_some` | 堆层 `setAt` / `trySet` 成功后嵌入 `Packed` 与直接 `Packed.set` 结构相等 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountBridge | `countUnknowns_setAt` / `countUnknowns_trySet_some` | `WellFormed + TailZero` 下，写入后的堆计数等于 `Packed.set` 后的计数 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountDelta | `countUnknowns_setAt_unknown_of_known` / `_unknown_of_unknown` / `countUnknowns_setAt_known_of_known` / `_known_of_unknown` | 写 `Unknown` 已知位 +1、已未知不变；写已知值已知位不变、未知位 -1 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountTwoUnknown | `countUnknowns_setAt_two_unknown_of_known_known` / `_of_known_unknown` / `_of_unknown_unknown` | 两次写 `Unknown`：两位都已知 +2、一位已知 +1、两位已未知不变 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountTwoKnown | `countUnknowns_setAt_two_known_of_unknown_unknown` / `_of_unknown_known` / `_of_known_known` | 两次写已知值：两位都未知 -2、一位未知 -1、两位都已知不变 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountTwoMixed | `countUnknowns_pos_of_unknownBit` / `countUnknowns_setAt_known_unknown_of_known_known` / `_of_known_unknown` / `_of_unknown_known` / `_of_unknown_unknown` | 先写已知值再写 `Unknown`：两位都已知 +1、一已知一未知不变、两位都未知 -1；相反顺序由计数交换性回收 | `bulk.rs::TriVec::try_set` |
| TriPlaneCountTwoMixed | `countUnknowns_trySet_trySet_known_unknown_of_known_known` / `_of_known_unknown` / `_of_unknown_known` / `_of_unknown_unknown` | 同一张混合增量表提升到连续两次成功的 `trySet` | `bulk.rs::TriVec::try_set` |
| TriPlaneCountTryDelta | `trySet_some_eq_setAt` / `countUnknowns_trySet_some_unknown_of_known` / `_unknown_of_unknown` / `_known_of_known` / `_known_of_unknown` | `trySet` 成功返回的堆就是 `setAt` 结果；四类计数增量直接接到对外写入 API | `bulk.rs::TriVec::try_set` |
| TriPlaneWord | `checkedPlaneBit_of_lt` / `checkedPlaneBit_of_ge` | `checked_bit` 的有效位 `some` 与越界 `none` | `bits.rs::BitPlane::checked_bit` |
| TriPlaneWord | `getWrapped_of_lt` | `get` 的环绕语义在有效位上退化为原 `get` | `bits.rs::TriBit::get` |
| TriPlaneWordAlgebra | `get_strongAddKleene` / `get_strongAddLuk` | 字级 K3/B3 强加法 / Ł3 强加法逐位读出 | `bits.rs::TriBit::strong_add` |
| TriPlaneWordAlgebra | `get_strongAndKleene` / `get_strongAndLuk` | 字级 K3/B3 强合取 / Ł3 强合取逐位读出 | `bits.rs::TriBit::strong_and` |
| TriPlaneWordAlgebra | `get_impliesKleene` / `get_impliesBochvar` / `get_impliesLuk` | 三种蕴含逐位读出 = `K3.kimp` / `B3.bimp` / `L3.imp` | `bits.rs::TriBit::implies` |
| TriPlaneWordAlgebra | `get_equivKleene` / `get_equivBochvar` / `get_equivLuk` | 三种等价逐位读出为两个蕴含的 K3 / B3 合取 | `bits.rs::TriBit::equiv` |
| GeneratedTables | 12 张三值 3×3 表 + 否定表 | **Rust `Algebra` 自动生成**，逐格 `decide` | `table.rs` / `algebra.rs` |
| Balanced | `Digit.val_bound` / `val_inj` / `val_neg` / `neg_neg` | 数字位代数 | — |
| Balanced | `eval_app` / `eval_append_zero` | 拼接与高位补零 | — |
| Balanced | `eval_shift` | 高位添零位 = ×3 | — |
| Balanced | `eval_neg` | **按位取反即取负** | — |
| Balanced | `Digit.val_mul` | 数字位乘法 = 整数乘法（封闭性） | — |
| Balanced | `eval_mulByDigit` ★ | **单 trit 乘法（无进位）正确** | —（verus 未覆盖） |
| Balanced | `eval_inj` ★ | **表示唯一性**（等长 ⇒ 逐位相等） | —（verus 未覆盖） |
| Balanced | `cell_correct` | **全加器 27 格不变式全证** | —（verus 未覆盖） |
| Balanced | `zip_eval` / `ripplePairs_correct` / `add_correct` ★ | **行波加法器端到端正确** | —（verus 未覆盖） |
| BalancedCodec | `eval_encodeNat` ★ | **Nat 全域编码求值还原** | — |
| BalancedCodec | `eval_encodeInt` ★ | **Int 全域编码求值还原**（负数逐位取反） | — |
| BalancedCodec | `decodeBE_encodeBE` ★ | **大端 `decode(encode(z)) = z`** | `balanced.rs` |
| BalancedString | `charToDigit?_digitToChar` / `parseDigits?_encodeChars` | 字符映射互逆；编码字符解析回数字串 | `balanced.rs::decode` |
| BalancedString | `decodeBE?_empty` / `decodeBE?_invalid` | 空串 `Empty`；非法字符 `InvalidDigit` | `balanced.rs` |
| BalancedString | `decodeBE?_overflow` / `decodeBE?_overflow_high` | 低于 `i64Min` / 高于 `i64Max` 返回 `Overflow` | `balanced.rs` |
| BalancedString | `decodeBE?_encodeBE` ★ | **i64 范围内 `decode(encode(z)) = z`** | `balanced.rs` |

⚠ = 负结果（性质**不**成立，用 `Unknown` 反例机器判定）——负结果与正结果
同样是结论，防止有人把 K3 当经典逻辑用。

## 7. 运行

```bash
# 本机 elan 在 ~/.elan/bin（未加入 PATH 时先临时加）
export PATH="$USERPROFILE/.elan/bin:$PATH"
python3 scripts/lean_align.py   # 先核对 Rust → Lean 真值表是否逐格一致
cd lean
lake build          # 零外部依赖，离线构建；全绿 = 全部定理通过内核验收
```

工具链锁定在 `lean-toolchain`（`4.36.0`）；`lakefile.lean` 无任何
`require` 依赖（不装 Mathlib，全部用核心库 + `omega` 完成）。
改了 `crates/trit-core/src/algebra.rs` / `value.rs` 的真值表后，先运行
`python3 scripts/lean_align.py --write` 再 `lake build`；`GeneratedTables.lean`
是生成物，不要手改。

## 8. 边界与未证栏（缺口当场说明）

- **三值真值表已自动镜像**：`GeneratedTables.lean` 由 Rust 生成器产出，
  `scripts/lean_align.py` 做逐格比对。B4/TriBit/TriVec/TriPlane 仍按
  `verus/src/b4.rs` / `bits.rs` / `bulk.rs` 人工镜像；它们没有生成器
  （B4 不在 Rust 主库 API 中，位平面与 64 lane 也不适合逐格展开）。
- **TriVec / TriPlane 的语义边界**：`TriVec` 用 `Fin n → Ternary` 证明整向量
  逐 lane 运算（`n = 64` 覆盖一个字宽）；`TriPlane` 把 `ones` / `unknowns`
  抽成 `Nat → Bool` 的逐位平面，证明 `len` 之后的 padding 必为 0、`not`
  的尾部 mask 行为，以及 `ofVec` 打包后与 `TriVec` 的 `not` / K3/B3
  `and` / `or` 逐位交换。`TriPlaneSet` 再补 `try_set` 的已定位写入与
  unknown 平面归一，`TriPlaneBinary` 补 `try_from_binary` 的字数检查、
  尾部 mask 与多余字忽略，`TriPlaneAccess` 补 `try_get` / `try_set` / `try_word` 的已定位
  成功路径、`IndexOutOfRange` / `WordOutOfRange`，以及 64 lane 读出的
  `not` / K3 / B3 对齐。`TriPlaneBool` 补 `is_binary` 的有限判定、
  `to_bools` 的长度/逐位读出，以及 `from_bools` 的反打包与
  `from_bools` / `to_bools` 往返、`from_ternary` 三值打包、`count_unknowns`
  的有效位计数与 `set` 的计数加减；`TriPlaneShape` 补 `check_shape` 与 `and_assign` / `or_assign`
  的 `ShapeError` 分支；`TriPlaneAssign` 补 `WellFormed` 良构不变式与四个
  `and_assign` / `or_assign` 逐字原始公式，证良构在构造/写入/取反/运算后保持、
  原始公式逐位读出对齐 K3/B3、并与 `andK/B` / `orK/B` 的整向量读出一致；
  `TriPlaneWord` 把 `WordSlice` 的两条 lane 平面打包成
  `BitVec 64`（`u64` 的替身），证 `pack` / `packSlice` 的逐位读出与 `WordSlice.lane`
  一致、lane 逐点相等则结构相等，并补 `crispOnes` / `crispZeros` / `not` /
  `andLattice` / `orLattice` / `poisonAnd` / `poisonOr` / `isBinary` / `asBinary?` /
  `ofConstant` / `checkedGet` / `getWrapped` / `planeBit` / `checkedPlaneBit` /
  `withBit` / `checkedWithBit`
  的 `u64` 纯位运算、常量、环绕/越界索引与单比特构造语义；`TriPlaneWordAlgebra` 继续补
  `strongAdd*` / `strongAnd*` / `implies*` / `equiv*` 的 `u64` 纯位运算模型，
  证逐位读出分别对齐 K3 / B3 / L3 的强运算与蕴含；`TriPlaneWordCount` 补
  `countOnes` 的上界 / 零字 / 全 1 字边界，证 `len = 64` 时未知平面有效位计数
  等于打包字的 `countOnes`，并用 `sumCountOnes` 把 `count_unknowns` 扩到
  `len = 64 * words.length` 的整字跨字求和，`countUnknowns_of_words_of_le`
  再借助尾部补零把结论延拓到任意 `len`（含最后一个不满 64 位的尾字）；`TriPlaneLastMask`
  把 `last_mask` / `mask_of` 固定成位运算：整字全 1、非整字 `(1 << (len % 64)) - 1`、
  `+64` 不变，`x &&& last_mask` 保低清零，`mask_of` 逐位等于全局 `active`；`TriPlaneHeap` 补 `Vec<u64>` 字列表、
  `len + ones + Option unknowns` 堆布局、`WellFormed` 的 `wordCount` 字数不变式，
  以及按 `len` 掩码嵌入 `Packed` 后有效位 / 尾部位的读出桥；`TriPlaneHeapCount`
  再把 `count_unknowns` 接到堆布局：`None` 为 0、`Some` 为逐字 `countOnes` 之和，
  并在 `WellFormed` 与 `TailZero` 下证明与 `toPacked` 的计数一致；`TriPlaneHeapNot`
  把 `not` 落成逐字 `!(ones | unknowns) &&& mask_of(w, len, last_mask(len))`，
  证字数保持、有效位逐位等于 `Packed.not`、`len` 之后由 `mask_of` 清零，并在
  `WellFormed + TailZero` 下保持尾部清零、嵌入 `Packed` 后与 `Packed.not` 相等；`TriPlaneHeapAssignBinary` 先把
  `and_assign` / `or_assign` 的 `both_binary` 分支落成逐字掩码与 / 或，证良构保持、
  `len` 之后清零，并在 `WellFormed + unknowns = none` 下嵌入 `Packed` 后分别等于
  `Packed.andK` / `Packed.orK`；`TriPlaneHeapReplaceUnknowns` 把
  `replace_unknowns` 的 `None` / 全零 `Some` 归一固定成纯函数，证全零字列表
  逐位为零、归一前后 `optionBit` 读出相同且重复归一幂等；`TriPlaneHeapAssignK`
  继续补非 `both_binary` 的 K3/Ł3 分支：逐字 `f1 = !o1 & !x1` / `f2 = !o2 & !x2`，
  与用 `f1 | f2`、或用 `f1 & f2` 合成 `x_out = !(o_out | f_out) & mask_of(...)`，
  证单字逐位公式、字数保持与有效位 `ones` 的逐位与 / 或，并把未知平面全零结果
  交给 `replace_unknowns` 归一；`TriPlaneHeapAssignKBridge` 再补归一后的未知平面
  全局逐位读出（有效位等于 `!(o1 & o2) & !(f1 | f2)` 或 `!(o1 | o2) & !(f1 & f2)`）、
  `len` 之后清零与 `TailZero` 保持，并证字级结果嵌入 `Packed` 后分别等于
  `Packed.andAssignRawK` / `orAssignRawK`；`TriPlaneHeapAssignB` 再补 B3 毒值分支：
  逐字 `x_out = (x1 | x2) & mask_of(...)`，与用 `o_out = (o1 & o2) & !x_out`、
  或用 `o_out = (o1 | o2) & !x_out`，证单字逐位公式、字数保持、有效位未知平面
  等于两堆逐位或、`ones` 再屏蔽未知位，并把全零未知平面交给 `replace_unknowns`
  归一；同时证 `len` 之后清零、`TailZero` 保持与嵌入 `Packed` 后等于
  `Packed.andAssignRawB` / `orAssignRawB`；`TriPlaneHeapAssignDispatch` 再补控制流：
  `bothBinary` 判两侧是否都无未知平面，真时忽略 `Algebra` 走纯二值公式，
  假时 `Bochvar` 走 B3、`Kleene` / `Lukasiewicz` 走 K3/Ł3，并证分派结果保长；
  `TriPlaneHeapAssignDispatchEq` 再把纯二值选择与三个公式接上：两侧
  `unknowns = none` 时 K3/Ł3 与 B3 都归约到 `andAssignBinary` / `orAssignBinary`，
  因此 `bothBinary = true` 时忽略 `Algebra` 与 Rust 三分支的公式结果一致；
  `TriPlaneSetAt` 补
  `try_set` 的纯函数写入 `setAt` / `trySet`、写后读 `get_setAt_self` /
  `get?_setAt_self`、良构保持 `setAt_wellFormed` / `trySet_wellFormed`，以及
  `Unknown` 惰性分配与纯二值 `unknowns = none` 保持；`TriPlaneSetFrame` 补
  `get_setAt_ne` / `get?_setAt_ne` 的异位 frame；`TriPlaneTrySetFrame` 再把同一
  frame 接到 `trySet` 成功路径：`onesBit_trySet_some_ne` /
  `unknownBit_trySet_some_ne` / `get_trySet_some_ne` / `get?_trySet_some_ne`；
  `TriPlaneTrySetApi` 再把结果精确成 iff：`trySet_eq_none_iff` / `trySet_eq_some_iff`
  证 `none ↔ 越界`、`some ↔ i < len 且 h' = setAt`，并补本位
  `get_trySet_some_self` / `get?_trySet_some_self` 的写后读；
  `TriPlaneTrySetBind` 再把连续两次 `trySet` 的 `bind` 结果固定下来：
  `trySet_trySet_some` 证两步都在界内时等于 `some (setAt 嵌套)`，
  `trySet_trySet_eq_some_iff` / `trySet_trySet_eq_none_iff` 把成功与越界精确成 iff；
  `TriPlaneSetComm` 补不同索引写入的读出交换性：`i ≠ j` 时两次 `setAt`
  在任意 `k` 上的 `ones` / `unknowns` 位与 `get` / `get?` 结果相同，
  只证读出层；`TriPlaneSetCommPacked` 再把同一交换性
  提升到 `Packed` 视图：`toPacked_setAt_setAt_comm` 证两次写入的 `toPacked`
  相同，`countUnknowns_setAt_setAt_comm` 在 `WellFormed + TailZero` 下证计数相同；
  `TriPlaneSetCommHeapBinary` 进一步在纯二值分支（`unknowns = none` 且两步都写已知值）
  证整堆结构相等：`ones_eq_of_toPacked_ones_eq` 把 `toPacked.ones` 的相等逐字逐位
  收回 `ones` 字列表，`setAt_setAt_heap_comm_of_unknowns_none` 合成整堆等式；
  `TriPlaneSetCommHeapUnknown` 再覆盖两步都写 `Unknown` 的整堆分支：
  `some_eq_of_toPacked_unknowns_eq` 把 `toPacked.unknowns` 的相等逐字逐位收回未知
  字列表，`setAt_setAt_heap_comm_of_unknown_unknown` 合成整堆等式（无需 `some p`
  前提）；`TriPlaneSetCommHeapKnown` 把最后一条“写已知值 + 初始 `some p` 折回
  `none`”的归一分支补齐：`allZero_of_forall_heapBitAt_false` 从逐位读出反推全零
  字列表，`normalizeUnknowns_normalized` / `setAt_known_normalized` 固定写已知值后的
  归一形状，`unknowns_eq_of_unknownBit_eq_normalized` 在逐位读出相同且两侧都已归一
  时代替 `toPacked` 单射收回 `Option` 结构，`setAt_setAt_heap_comm_of_known_known`
  合成写已知值的整堆等式（不再要求初始 `unknowns = none`）；
  `allZero_eq_false_of_heapBitAt_true` / `setAt_normalized` 再把归一形状推广到写
  `Unknown`（写入位必为真，结果非全零），于是 `setAt_setAt_heap_comm` 不再区分
  `x, y`：任意写入组合、任意两个不同有效索引都得到相同整堆布局，三条受限分支
  由此统一；
  `TriPlaneTrySetComm` 再把同一交换性接到对外 `trySet` 的连续两次成功写入：
  `get_trySet_trySet_comm` / `toPacked_trySet_trySet_comm` / `countUnknowns_trySet_trySet_comm`
  证正反两步写入后的读出、`Packed` 视图与未知计数相同；`heap_trySet_trySet_comm`
  把两个中间堆也证到整堆相等，`trySet_trySet_bind_comm` 再覆盖任意索引：两步都
  成功时同一整堆，任一步越界时正反两次 `bind` 都归 `none`；仍不建模
  `IndexOutOfRange` 的错误负载与短路求值顺序；
  `TriPlaneHeapTail` 补
  `tailZero_mk` 的构造与 `setAt_tailZero` / `trySet_tailZero` 的写入保持，
  把 `countUnknowns_toPacked` 的尾部清零前提接到构造 / 写入路径；`TriPlaneSetUpdate` 补
  `get_setAt_setAt_same` / `get?_setAt_setAt_same` 的同字 last-write-wins 与
  重复写入幂等；`TriPlaneSetStruct` 再把同字重复写入抬到结构层：
  `setAt_setAt_ones` / `setAt_setAt_unknowns` / `setAt_setAt_structure` 证两条字平面
  与直接写 `y` 完整相等，`setAt_setAt_heap` 合成整堆等式，
  `trySet_trySet_same` / `trySet_trySet_idem` 把同一结论接到 `trySet` 成功路径；
  `TriPlaneSetBridge` 再把堆层 `setAt` / `trySet` 接到 `Packed.set`：
  `toPacked_setAt` / `toPacked_trySet_some` 证“先写堆再嵌入”与“先嵌入再写”
  结构相等；`TriPlaneCountBridge` 进一步在 `WellFormed + TailZero` 下证
  `countUnknowns_setAt` / `countUnknowns_trySet_some`：写入后的堆计数等于
  `Packed.set` 后的计数；`TriPlaneCountDelta` 再把四类增量固定到堆层：
  写 `Unknown` 已知位 +1、已未知不变，写已知值已知位不变、未知位 -1；
  `TriPlaneCountTryDelta` 先把 `trySet` 成功返回的 `h'` 还原为 `setAt`，
  再把同一张增量表提升到对外写入 API；`TriPlaneCountTwoUnknown` 把单次增量
  叠加到两个不同索引的连续 `Unknown` 写入：两位都已知 +2、一位已知 +1、
  两位已未知不变，且与写入顺序无关；`TriPlaneCountTwoKnown` 补对称的另一半：
  两步都写已知值时两位都未知 -2、一位未知 -1、两位都已知不变；
  `TriPlaneCountTwoMixed` 再补一已知一 `Unknown` 的混合：先写已知值再写 `Unknown`
  时两位都已知 +1、一已知一未知不变、两位都未知 -1，相反顺序由计数交换性回收，
  并提升到连续两次成功的 `trySet`。覆盖 `clearUnknowns` 的全零折回 `None` 与
  `ensureUnknowns` 的惰性分配分支。**没有**建模
  `Option<Vec<u64>>` 的堆分配与 `Vec` 容量/扩容、`&mut self` 的原地写回时序
  （`and_assign` / `or_assign` 的 `both_binary`、K3/Ł3、B3 三个分支与 `Algebra` 枚举
  分派均已建模；`replace_unknowns`
  的全零归一已由 `TriPlaneHeapReplaceUnknowns` 建模）、`u64` 的通用算术移位/溢出
  （`last_mask` 的 `(1 << (len % 64)) - 1` 已在 `TriPlaneLastMask` 中建模）、`last_mask` 的原地写回与 `&mut self` 的别名 / 借用 / 写回时序
  与 `ShapeError` 的 `Display` / `Error` trait；这些仍由 `verus` 的 bulk 证明承担。
- **编码层边界**：`encodeNat` / `encodeInt` 证的是**数学编码函数**与
  `eval` 的往返；`BalancedString` 进一步把字符解析、空串、非法字符与 i64
  上下界 `Overflow` 建模，并证明范围内 `decode(encode(z)) = z`。仍未建模
  Rust `String` 的 UTF-8/堆布局、线性扫描成本、`i128` 中间溢出、41 位字符
  计数上限与 `range` 的 `i128::MAX` 饱和；这些仍是实现层断言（由
  `balanced.rs` 单测覆盖）。
- **表示唯一性口径**：`eval_inj` 是"等长 ⇒ 唯一"；高位补零的表示由
  `eval_append_zero` 吸收，"去掉冗余高位零的规范化形式"唯一这一条
  未单独立定理。
- **仅证明语义，不证明性能**：本目录不含任何"更快/更省"主张；性能口径
  归 `TERNARY-BOUNDARIES.md` 的 A/B/C/D 归因，需二进制基线。
- **零依赖代价**：不装 Mathlib，因此没有分数域、多项式域工具；平衡三进制
  浮点（`trit-float`）的误差界证明需要更重的算术库，未做。
