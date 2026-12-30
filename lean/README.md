# trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点

> 与 [`verus/`](../verus/)（`trit-verified`，Verus/SMT）**同位**的第二个验证锚点：
> 用 Lean 4.37.1（依赖类型论内核）这套**独立证明系统**，交叉核对 `trit-core`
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
| WSP | `toInt_inj` / `ofInt_toInt` / `neg_neg` / `cycle_cycle_cycle` | 带符号三值（`trit.rs`）的编码单射、往返、取反对合、`cycle` 三阶 | `trit.rs` |
| WSP | `signOf_trichotomy` | `sign_of` 三支穷尽：零是**弃权**，不是 tie-break | `trit.rs::sign_of` |
| WSP | `signOf_mul_pos` ★ | **正 scale 不改符号判决**：`λ > 0 ⇒ sign(λ·a) = sign(a)` | `net.rs` 规范自由度 1 |
| WSP | `Layer.act_scale_indep` ★ | **改 `s` 不动任何输入上的输出**（`act` 定义里根本没有 `s`） | 同上 |
| WSP | `xorNet_is_xor` | `examples/program_xor.rs` 那台网络在四个布尔输入上就是 XOR | `program_xor.rs` |
| WSPGauge | `perm_sum_int` / `swapTwo_perm` / `swapTwo_swapTwo` | 排列保整数和；相邻换位是排列、是对合 | — |
| WSPGauge | `preAct_swapTwo` | 入边与输入同时换位 ⇒ pre-activation 不变 | `net.rs::activate` |
| WSPGauge | `Layer.act_swapRowsAdj` | 交换两层权重行 ⇒ 输出在同样两位互换 | `swap_rows` |
| WSPGauge | `Layer.act_swapColsAdj` | 列换位 + 输入换位 ⇒ 输出逐位不变 | `transplant` |
| WSPGauge | `forward_swap_units` ★ | **第 l 层两行 + 第 l+1 层两列 ⇒ 任意输入输出逐位不变** | `merge` 必须先消置换 |
| WSPGauge | `Layer.swapRowsAdj_involutive` / `swapColsAdj_involutive` | 两条边都可逆（回滚逐位还原） | `swap_rows` 对合 |
| WSPGauge | `forward_swap_units_at` ★ | **任意深度 + 任意前后缀**：第 k 层两行 + 第 k+1 层两列互换 ⇒ 整条链输出逐位不变 | `merge` 任意深度消置换 |
| WSPGauge | `preAct_of_perm_zip` ★ | **任意联合置换**：pre-activation 只依赖 `(w,x)` 配对的多重集 | 非相邻置换与复合一次覆盖 |
| WSPGaugeRow | `preAct_swapTwoAt` / `Layer.act_swapRowsAtAdj` / `forward_swap_units_row_at` / `swapTwoAt_eq_self_of_getElem?_eq` / `Layer.swapRowsAtAdj_eq_self` | 任意第 `i` / `i+1` 个单元的换位；两层与任意前缀/后缀的前向不变；相邻两位内容相同时换位在本层是**恒等**（同内容行不能靠“本层不变”在枚举阶段去重：规则还会换下一层的列） | `swapTwoAt` |
| WSPGaugePerm | `perm_reachable_by_adjacent_swaps` ★ / `signedOrbit_len` / `permsOf_nodup` / `signedOrbit_exact` / `mem_permsOf` / `mem_signedOrbit` | **任意 `List.Perm` 都能写成相邻换位的有限复合**（`swap-adjacent-row` 规则序列覆盖整条行置换轨道），且候选表恰有 `n! · 2^n` 个**两两不同**的元素、成员关系双向（枚举既讲真、不遗漏、也不重复） | `signed_permutation_rules` 的换位部分；`signed_permutation_count` 的公式与 `signed_orbit` 的穷举去重 |
| WSPGaugeIndex | `unrank_perm` / `unrank_inj` / `permAt_lex_strict` / `permAt_enumerates_lex` ★ / `allMasks_eq_map_maskBits` / `maskBits_inj` / `maskBits_surjective` / `signedCandidate_bijective` | **factoradic 反排名是精确的字典序枚举，掩码编号与 `allMasks` 逐位对齐，`signedCandidate` 把 `0..n!·2^n-1` 双射到 `signedOrbit`**：`unrank_perm` 证返回值是原表的排列，`unrank_inj` 证 `rank < n!` 时不同编号不撞同一置换；`permAt_lex_strict` 证编号越大字典序越靠后，`permAt_surjective` / `permAt_enumerates_lex` 证 `0..n!-1` 覆盖全部排列；`allMasks_eq_map_maskBits` 把数值掩码的位模式对齐到递归 `allMasks`，`maskBits_inj` / `maskBits_surjective` 给出界内掩码与布尔表的双射；`signedCandidate n index = (permAt n (index / 2^n), maskBits n (index % 2^n))` 及其 `bijective` 把 Rust 的编号路径完整接回候选表 | `permutation_at` 的 factoradic 路径、`signed_permutation_at` 的 `rank = index / 2^n` / `mask = index % 2^n`；37 向量锚点 + 0..=8 行全编号字典序与 rank 往返 + 0..=12 行掩码递归枚举 + 0..=6 行符号编号往返；满射计数带 `Classical.choice`，可执行路径不带 |
| WSPGaugeCandidate | `signedLayer_keyShape` / `candidateLayer_mem_layerCandidates` / `mem_layerCandidates` / `layerCandidates_keyShape` / `candidateLayer_zero` / `layerCandidates_length` / `candidate_first_row_filter` | **候选编号落到真实 `Layer`**：`signedLayer` 按 `p r` 取源行、按 `signs r` 决定整行取反，`candidateLayer` 用 `signedCandidate` 两段实例化；每个界内编号都在 `signedOrbit (range rows)` 的物化像里，`mem_layerCandidates` 给出双向成员刻画，任意枚举候选与本层层键等长（`KeyLengthShape`），逐层过滤前提对真实候选成立 | `signed_permutation_layer`；`candidate_layer_gather_matches_production_transform` 用 `perm` / `signs` 独立物化并与生产变换逐位对拍；`signed_candidate_zero_is_the_identity_transform` 核对编号 0 的恒等变换 |
| WSPGaugePrefilter | `fullKeyMin_implies_firstRowMin` ★ / `keptByLayerFilter_iff_fullKeyMin` ★ / `exists_fullKeyMin` / `exists_firstRowMin` | **首行预筛 + 整键最小的集合语义**：`FullKeyMin` 是整条层键的 argmin，`FirstRowMin` 是带符号首行键的 argmin；`fullKeyMin_implies_firstRowMin` 证整键最小元一定通过首行预筛，`keptByLayerFilter_iff_fullKeyMin` 证两段过滤合起来恰好保留全键最小元；`candidateKeys` 接到 `exists_argmin`，`exists_fullKeyMin` / `exists_firstRowMin` 证过滤不会剪空 | Rust `choices_at_min_layer_key` 的首行预筛与整键最小选择；逐行实现 refinement 仍未建模 |
| WSPGaugeChoice | `candidateMinKey_isLayerLowerBound` ★ / `candidateMinKey_prunes` ★ / `keptByMinKey_iff_fullKeyMin` ★ | **`min_layer_key` 的计算结果 = 层内下界，`kept` 结果 = 全键最小元集合**：`KeyLt_iff_lt` 把自定义字典序接到 `List Int` 自带 `<`，`keyLtBool` 用 `decide` 给出可执行比较；`keyMin?` 是 choice-free 的列表最小键计算，`candidateMinKey_isLayerLowerBound` 证它确实是 `candidateKeys` 的下界，`candidateMinKey_prunes` 把它代入 `layer_lower_bound_excludes_full_key`；`keptByMinKey` 按层键等于最小值收集编号，`keptByMinKey_iff_fullKeyMin` 证其成员恰为 `FullKeyMin`，`keptByMinKey_subset_firstRowMin` 证这些候选全部通过首行预筛 | Rust `min_layer_key` / `choices_at_min_layer_key` 的返回值；`keptByMinKey` 建模集合结果，逐行一遍扫描见 `WSPGaugeScan`；`layerKey` 仍不含 f32 尾部 |
| WSPGaugeScan | `scanChoices_kept_iff_fullKeyMin` ★ / `scanChoices_best_eq_candidateMinKey` ★ / `scanChoices_inv` | **`choices_at_min_layer_key` 的 best/kept 左到右一遍扫描**：`scanChoices` 维护当前最小键 `best` 与达到它的编号表 `kept`；`ScanInv` 是循环不变量，`scanChoices_kept_iff_key` 证 `kept` 恰是键等于 `best` 的候选，`scanChoices_best_eq_candidateMinKey` 把 `best` 接到 `candidateMinKey`，`scanChoices_kept_iff_fullKeyMin` 得到 `kept` 恰是 `FullKeyMin` 集合；`range_nodup_choiceFree` 避开 `List.nodup_range` 的 `Classical.choice` | Rust `choices_at_min_layer_key` 的 `best_key` / `kept` 循环；扫描本身不含首行预筛分支，预筛集合语义见 `WSPGaugePrefilter`、接进扫描见 `WSPGaugeFilterScan` |
| WSPGaugeFilterScan | `firstRowAllowed_iff_firstRowMin` ★ / `scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` ★ / `firstRowMin_strict_of_not` | **首行预筛接进 best/kept 扫描**：`firstRowKey` / `firstRowKeys` / `firstRowMinKey` / `firstRowAllowed` 给出候选首行键表、表上最小值与 allowed 表；`firstRowMin_strict_of_not` 证“`i` 首行最小、`j` 不是”时 `i` 的首行键严格更小，再用 `candidate_first_row_filter` 得整键严格更小；`filteredIndices` 先过滤再交给 `scanChoices`，`scanChoices_filtered_kept_iff_fullKeyMin` 在 `allowed ↔ FirstRowMin` 下证 `kept ↔ FullKeyMin`；`firstRowAllowed_iff_firstRowMin` 把具体 allowed 表接到 `FirstRowMin`，最终定理给出带预筛的 `kept ↔ FullKeyMin` 及存在版 | Rust `choices_at_min_layer_key` 的首行预筛 + `best_key` / `kept` 循环；allowed 按候选首行键表枚举，行键表压缩见 `WSPGaugeRowTable`，同形一遍循环见 `WSPGaugeInlineScan` |
| WSPGaugeRowTable | `firstRowMinKey_eq_rowMinKey` ★ / `exists_candidate_rowKey` ★ / `rowAllowed_eq_table_lookup` ★ | **候选首行键表 = `rows × 2` 行键表**：`rowKey` / `rowKeys` 是单行带符号键与全部行/符号键；`rowIndex` 给出首行恰为给定 `r` / `s` 的显式编号（`r * (rows-1)! * 2^rows + mask`），`permAt_mul_fact_head` / `candidatePerm_rowIndex` / `candidateSigns_rowIndex` 证它落在该行与该符号上；`exists_candidate_rowKey` 与 `firstRowKey_mem_rowKeys` 证两张表互相包含，`firstRowMinKey_eq_rowMinKey` 得最小值相同；`rowKeys_getElem?` 证行键表在 `r * 2 + sign` 位置恰是 `rowKey l r s`，`rowAllowedTable` / `rowAllowedTable_getElem?` / `rowAllowed_eq_table_lookup` 把 `rowAllowed l i` 对到 Rust `allowed[perm[0] * 2 + usize::from(signs[0])]` 的查表结果 | Rust `choices_at_min_layer_key` 的 `best_row`（`rows × 2` 行键表）与首行预筛下标算术 |
| WSPGaugeInlineScan | `scanChoicesAllowed_eq_filter` ★ / `scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin` ★ / `choicesAtMinLayerKey_skipped` | **一遍循环内跳过 `allowed=false`**：`scanChoicesAllowed` 先查 allowed，false 直接跳过，true 再走 best/kept 分支；`scanChoicesAllowed_eq_filter` 对任意初始状态证它等于对 `List.filter allowed xs` 调 `scanChoices`；`scanChoicesAllowed_rowAllowed_eq_filtered` 把行表 allowed 接到 `filteredIndices` 版结果，最终定理给出内联扫描的 `kept ↔ FullKeyMin` 及存在版；`choicesAtMinLayerKey` 按 Rust 返回 `(kept, count - kept.length)`，`scanChoicesAllowedBounded` 建模单层扫描预算拒绝 | Rust `choices_at_min_layer_key` 的实际循环（`skipped += 1; continue`）与 `skipped = count - kept.len()`；`search` 的累计扫描预算/节点预算尚未与扫描、剪枝合成同一状态机，剪枝骨架见 `WSPCanonicalSearch` |
| WSPGaugeChoiceFast | `choicesAtMinLayerKeyFast_eq` ★ / `candidateLayerFast_eq_candidateLayer` / `rowAllowedFast_eq_rowAllowed` | **`choices_at_min_layer_key` 的结构递归可执行版**：用 `unrankFuel` / `permAtFast` / `candidateLayerFast` / `rowAllowedFast` 绕开 well-founded `unrank`，`decide` 可直接归约；主定理证可执行版与原 `choicesAtMinLayerKey` 逐位一致，`GaugeChoices` 向量据此与 Rust 逐分支对拍 | `layerKey` 仍不含 scale / bias_f32 / resid 尾部，对拍夹具取尾部恒定 |
| WSPGaugeFullKey | `fullLayerKey_lt_iff` ★ / `fullLayerKey_inj_with_tail` ★ / `fullLayerKey_prefix` / `fullLayerKey_eq_iff` | **层键三值前缀 + f32 尾部**：`LayerKeyTail` 依次带 `scales` 位模式、`bias_f32` 位模式与 `resid`，`fullLayerKey l t = layerKey l ++ t.toKey`；`fullLayerKey_prefix` 证前缀就是 `layerKey l`，`fullLayerKey_lt_of_layerKey_lt` 证前缀严格更小时尾部任意，`fullLayerKey_lt_iff` 给出“前缀更小 或 前缀相等且尾部更小”的完整分解，`fullLayerKey_eq_iff` 给出相等分解；`LayerKeyTail.toKey_inj` / `fullLayerKey_inj_with_tail` 证尾部三段可拆回、完整键能同时恢复整层与 `bias_f32`/`resid` 尾部 | Rust `layer_key` 的 f32 尾部顺序与长度；实际 `f32::to_bits` / `bias_f32` / `resid` 取值仍由 Rust 测试锚定，未在 Lean 内计算 |
| WSPGaugeFullKeyScan | `choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail` ★ / `fullKeyMinWithTail_iff_fullKeyMin` / `exists_choicesAtMinLayerKey_best_and_kept_fullKeyMinWithTail` | **尾部恒定时完整键 kept = 前缀 argmin**：`FullKeyMinWithTail` 用 `fullLayerKey` 定义完整键层内最小元；`candidateLayer_key_length_eq` 证同层候选前缀等长；`fullKeyMinWithTail_iff_fullKeyMin` 证尾部逐位相同时完整键 argmin ⇔ 前缀 argmin；`choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail` 把 `choicesAtMinLayerKey` 的 `kept` 接到完整键语义，存在版不需要预先给出 `best` | Rust `normalize` 之后的普通网（scale 全 1.0、`bias_f32` 为空、`resid` 假），由 `layer_key_tail_is_constant_for_normalized_networks` 锚定；非归一化网尾部随行置换变化，不在覆盖范围 |
| WSPCanonicalSearch | `visit_sound` ★ / `visitBounded_exists_of_nodes_le` ★ / `visitBounded_result_eq_visit` / `visit_some` / `visit_none_mem` / `visit_none_no_beat` | **抽象搜索树剪枝不丢更优叶 + 节点预算完整契约**：`SearchTree` 的叶子带键、内部节点带子树全部叶子的下界 `lower`；`visit` 在 incumbent 严格小于 `lower` 时整棵剪枝，否则先左后右访问，叶子用 `keyLtBool` 更新；`visit_sound` 证从 `BestSound best seen` 出发，结果仍是 `seen ++ leaves` 上的可靠 incumbent；`visit_some` 证已有 incumbent 不会静默返回 `none`；`visit_none_mem` / `visit_none_no_beat` 证空 incumbent 出发返回的 `b` 是叶子且无键严格小于 `b`；`nodes` / `stackNodes` 数节点，`visitBounded fuel stack best` 按累计节点预算跑显式栈 DFS，`visitBounded_eq_visitStack` 证成功结果与显式栈语义一致，`visitBounded_result_eq_visit` 证成功返回的结果等于无界 `visit`，`visitBounded_some_of_stackNodes_le` / `visitBounded_exists_of_nodes_le` 证预算够必成功 | Rust `search` 的控制骨架；`Sound` 的下界证书由 `WSPCanonicalKey` 提供；节点预算完整契约已闭合，累计扫描预算仍由 `WSPBudget` / `WSPBudgetPair` 单独建模；尚未与真实 `Net` 状态合成同一状态机 |
| WSPCanonicalPrefix | `PruneAt.all_above` ★ / `Subtree.prefix_prune` / `Subtree.layer_lower_prune` / `KeyLt.append_right` | **`search` 两条早退的精确性证书**：`PrefixOf` 固定前缀关系，`KeyLt.append_right` 证前缀更小时拼任意后缀仍更小；`Subtree` 把一个搜索节点下的全部叶子连同完成前缀 `pre`、本层候选表 `level`、保留分支候选 `candidates` 一起表示，`leaf_prefix` 证每个叶子都经某个本层候选延伸 `pre`；`Subtree.prefix_prune` 证 incumbent 严格小于 `pre` 时子树没有更优叶子，`Subtree.layer_lower_prune` 用 `layer_lower_bound_excludes_full_key` 证当前层键严格小于本层下界时子树没有更优叶子；`PruneAt` 把两条早退写成证书，`PruneAt.all_above` 证任一证书都精确 | Rust `search` 的两条早退（前缀更大、层下界仍大于 `best_layer`）；`candidates` 表示已过滤到本层最小键的分支，过滤精确性由 `WSPCanonicalKey` / `WSPGaugeInlineScan` 负责；累计扫描预算与真实 `Net` 状态仍未接到同一状态机 |
| WSPCanonicalLayerSearch | `exists_layerPaths_global_min` ★ / `layerPaths_mem_global_min` / `layerPaths_pathArgmin` / `keysAtMin_min` | **逐层 argmin 过滤的可执行枚举**：`keysAtMin` 先用 `keyMin?` 算最小值，再保留全部并列最小候选；`allPaths` 是每层任取一个候选的全部完整路径，`layerPaths` 是每层只从 `keysAtMin` 取候选的全部完整路径；`keysAtMin_subset` / `keysAtMin_min` 证保留候选属于本层且本层没有更小键；`layerPaths_pathArgmin` 证每条保留路径逐层都是 argmin；`layerPaths_mem_global_min` 证它不被 `allPaths` 中任何完整路径严格击败；`exists_layerPaths` / `exists_layerPaths_global_min` 证各层非空时路径表非空，并存在一条逐层 argmin 且全局最小的路径 | Rust `search` 每层调用 `choices_at_min_layer_key` 后只递归 `kept` 候选；`levels` 仍是抽象逐层候选键表，下一层候选随上一层选择变化、`Net`/`dedup`/`stats` 与累计预算未进入模型 |
| WSPCanonicalStateSearch | `layerBranches_exists_global_min` ★ / `exists_layerPath_global_min` / `live_layerBranches` / `exists_layerPath_not_lt` | **状态依赖分支与全局最小**：`pathsFrom step finish n s` 从状态 `s` 出发按 `step` 任选分支走 `n` 步；`minBranches step s` 只保留本步最小层键的分支；`layerPathsFrom` 每步只走 `minBranches`；`Live` / `live_paths` / `live_layerPathsFrom` 证每步有分支时路径表不空；`exists_layerPath_not_lt` 证任一条完整路径都被某条保留路径严格更小或不被它更大；`exists_layerPath_global_min` 在形状不变量保住分支、且不变量状态的分支键等长时证保留子树中存在全局最小路径。`LayerShaped` / `StateShaped` 写成不变量，`candidateLayer_shaped` / `candidateNextLayer_shaped` / `live_layerBranches` 把它推到真实层栈，`layerBranches_exists_global_min` 给出实例；`keyMin?_layerPaths_eq_keyMin?_paths` / `layerBranches_min_eq` 证过滤搜索的最小键等于全路径最小键；`KeyLt.trichotomy_total` 提供无长度前提的三分；`removePair` / `dedupBranches` 按 `(分支键, 子状态键)` 保留第一次出现，`exists_mem_dedupBranches` 证被去掉的分支都有同键保留分支，`keyMin?_dedupPaths_eq_layerPaths` 在同余前提 `hcong` 下证去重不改变最小键，`live_dedupPathsFrom` 证去重不剪空，`dedupBranches_pairs_nodup` / `mem_pair_dedupBranches` 证去重后的 pair 表无重复且成员集合不变，`dedupBranches_idem` 证去重幂等，`filtered_add_deduped_add_kept` 证单节点 `扫描 = 过滤 + 去重 + 展开`，`scannedTotal_eq_sum` 把同一守恒抬到整棵过滤搜索树，`keyCostTree` / `walk_keyCostTree_contract` 把扫描预算接进 `BudgetPair.walk` 并证成功条件恰是预算覆盖 `scannedTotal`，`walk_keyCostTree_none_iff` 证预算不足恰好返回 `none`，`keys_keyCostTree` / `walk_keyCostTree_min` / `exists_walk_keyCostTree_min` 证有界返回的键表与最小键，`keyMin?_dedupPaths_eq_layerPaths_of_injective(_inv)` 用 `key` 单射消掉 `hcong` | `net_key` 去重的单射性与端到端预算最小键见 `WSPCanonicalNetKey`；`stats` 只覆盖到累计计数与扫描代价，未与真实 `Net` 控制流合成同一状态机 |
| WSPCanonicalNetKey | `netKey_inj_of_state_shaped` ★ / `layerBranches_dedup_min_eq` ★ / `layerBranches_walk_min_all` ★ / `layerFullPaths_lt_iff` | **`net_key` 单射 + 去重/预算端到端**：`weightKey_inj_aux` / `map_toInt_inj` 证行主序权重键在等宽行上单射，`layerKey_inj_of_shaped` 证形状合法的两层 `layerKey` 相等则 `rows`/`cols`/`w`/`b` 相等，`scaleKeys_inj` 证 scale 分子/分母编码单射，`fullLayerKey_inj_of_shaped` 证完整层键相等即整层相等，`netKey_inj_of_state_shaped` 证形状合法层栈上 `netKey` 相等即层栈相等；`layerBranches_dedup_min_eq` 据此让 `net_key` 去重不改变过滤搜索最小键，`layerBranches_walk_min` / `layerBranches_walk_min_all` 证有界 `walk` 返回的最小键等于过滤搜索、乃至全候选 `pathsFrom` 的最小键；`concatKeys_map_append_tail_lt_iff` / `netKey_lt_iff_skeleton_lt_of_uniform` 把整网键与骨架键的序对齐，`layerBranches_path_blocks_lt_iff` 消掉真实路径的逐位等长前提；`fullPathsFrom` / `layerFullBranches` / `layerFinishFull` 建携带 `(骨架, scale 尾)` 的路径模型，`concatKeys_map_pair_append_lt_iff` / `layerFullPaths_lt_iff` 证逐位尾相等时完整键序 = 骨架序 | Rust `net_key` 的全字段序列化；Lean `Layer` 没有 `bias_f32` / `resid`，`netKey` 覆盖 `rows`/`cols`/权重/偏置/`s`，f32 `bias_f32` 与残差仍由 `WSPGaugeFullKey` 的尾部模型与 Rust 测试锚定；逐位尾相等仍需“每层 scale 全相同”的不变量来证 |
| WSPCanonicalNormalizeSearch | `normalizeLayers_stateShaped` ★ / `normalizeLayers_length` / `normalizeLayers_layerBranches_min_eq` ★ / `normalizeNet_layerBranches_min_eq` ★ | **归一化后的栈仍可搜索，且过滤搜索最小键不变**：`layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped` 证单步归一化保 `LayerShaped`，`normalizeLayersStateful_stateShaped` 归纳到整栈，`normalizeLayers_stateShaped` 给出 `StateShaped (normalizeLayers L)`；`normalizeLayers_length` 证归一化不改变层数；`normalizeLayers_layerBranches_min_eq` 把 `layerBranches_min_eq` 实例化到 `normalizeLayers L`，`normalizeNet_layerBranches_min_eq` 再经 `normalizeNet_layers` 落到 `(normalizeNet L).layers` | 这是“规范化输出可接搜索”的形状/最小键桥，不是“规范化前后搜索最小键相同”；`layerBranches` 子状态已丢掉已完成层，逐层递归与 Rust `search(layer+1)` 对齐；从键路径恢复选中 `Net` 仍需状态路径模型 |
| WSPCanonicalStatePath | `statePathsFrom_keys` ★ / `stateLayerPathsFrom_keys` ★ / `chooseMinState?_key` ★ / `chooseMinState?_key_isLowerBound` / `layerBranches_statePaths_min_eq` ★ | **状态路径 + argmin 选择**：`statePathsFrom` 与 `pathsFrom` 同构，但每个叶子带回最终状态；`stateLayerPathsFrom` 是只走 `minBranches` 的版本；两条 `_keys` 定理把状态路径投影回原键路径；`chooseMinState?` 按整键 `concatKeys` 选最小状态（相等保留最后一个），`chooseMinState?_key` 证其整键等于 `keyMin?`，`_mem` 证状态来自原表，`_key_isLowerBound` 证没有更小整键；`layerBranches_statePaths_min_eq` 把过滤状态路径的最小整键接到全状态路径 | 这是通用状态路径/argmin 层，叶子状态目前是 `layerBranches` 的剩余后缀，尚未把已完成层累积成完整 `Net`；完整网恢复还需 zipper/前缀累积模型 |
| WSPCanonicalBestSearch | `searchBest_key_eq_keyMin` ★ / `searchBest_normalizeNet_state_eq_selected` ★ / `searchBest_zipper_state_eq_stateLayerPaths` ★ / `foldBest_key_eq_visit_ofKeys` ★ / `keyMin?_flatMap_eq_filterMap` / `layerBranches_walk_searchBest_key` ★ | **可执行 `searchBest` 与 incumbent 键/状态正确性**：`mergeBest` 只在后到分支键严格小于当前 incumbent 时替换，相等保留先到；`foldBest` 用 `foldr` 让较早分支在并列时胜出，`foldBest_eq_chooseFirstMin` 把它等价到单键路径表上的 `chooseFirstMinState?`，`foldBest_key_eq_keyMin` 给出键等于 `keyMin?`；`keyMin?_flatMap_eq_filterMap` 把整棵子树最小键拆成各分支最小键，`keyMin?_map_append_same_left` 把层键前缀提到 `keyMin?` 外；`searchBest` 递归到叶子返回 `finish s`，内部节点对每个候选递归后用 `foldBest` 合并，`searchBest_key_eq_keyMin` 证其键等于全部 `statePathsFrom` 整键的最小值；`flatStatePathsFrom` / `searchBest_eq_foldBest_flat` / `searchBest_eq_foldBest_statePaths` 把返回状态固定为全状态路径摊平后的 first-min，`searchBest_mem_statePaths` 证该状态来自某条完整路径；`foldBest_state_eq_chooseFirstMin_statePaths` / `searchBest_state_eq_chooseFirstMin_statePaths` 把扁平 `foldBest` 与分层 `chooseFirstMinState?` 的状态选择对齐；`searchBest_zipper_state_eq_stateLayerPaths` 证返回的 `(pre,cur)` 等于逐层 kept 过滤后 first-min；`searchBest_normalizeNet_state_eq_selected` 把键与状态一起落到真实 `normalizeNet` 输出；`layerBranches_walk_searchBest_key` 把 `keyCostTree` 预算成功返回的 `keyMin?` 与 `searchBest` 的选中键接上；`foldBest_key_eq_visit_ofKeys` / `visit_ofKeys_eq_keyMin` 把单层 incumbent 折叠接到 `SearchTree.visit` 的层下界剪枝 | `searchBest` 的递归分支组合、具体状态与真实 `normalizeNet` 后的 first-min 选网已在键与状态两层闭合；`PrefixOf` 前缀剪枝、`seen` 去重、`stats` / 预算截断仍未嵌进同一递归；`searchBest` 状态主定理为 `[propext, Quot.sound]`，`searchBest_normalizeNet_*_selected` 因引用规范化存在性结论带 `Classical.choice` |
| WSPCanonicalPrunedSearch | `searchBestPrunedExact_nil_eq_searchBest` ★ / `searchBestPrunedExact_eq_mergeBest` ★ / `searchBestStats_best_eq_searchBest` ★ / `searchBestBudgeted_some_iff` ★ / `keyLt_of_take_lt_of_length_le` | **前缀剪枝、统计与预算门嵌回同一个逐层递归**：`searchBestPre` 显式携带已完成层键前缀；`searchBestPruned` 用保守条件 `best < pre`，`searchBestPrunedExact` 用 Rust 原版同长前缀比较；`keyLt_of_take_lt_of_length_le` 证“incumbent 的同长前缀严格小于 `pre` ⇒ incumbent 严格小于任何以 `pre` 为前缀的完整键”；`searchBestPrunedExact_eq_mergeBest` / `..._nil_eq_searchBest` 证精确剪枝不改变键与状态；`SearchStats` 把 `nodes` / `scanned` / `pruned` / `leaves` 与 `best` 放在同一递归，`searchBestStats_best_eq` / `..._best_eq_searchBest` 证统计不改变结果；`searchBestBudgeted` 用 `WithinBudget` 做结果级预算门，`some_iff` / `none_iff` 精确刻画成功与显式失败，`..._best_eq_searchBest` 证成功时选中结果不变 | 保守版 `best < pre` 可能比 Rust 多剪；精确版在 `pre.length ≤ best.length` 时就是 Rust 的 `prefix > best_key[..prefix.len()]`。`stats.pruned` 已按“进入节点且执行前缀早退”计数；`stats.nodes` / `stats.scanned` 已进统计结构。预算门是**结果级**检查，尚未做 Rust 的逐节点早退；`seen` 去重仍未嵌进同一递归 |
| WSPCanonicalCostTree | `keys_searchCostTree` ★ / `walk_searchCostTree_some_iff` ★ / `walk_searchCostTree_none_iff` ★ / `keyMin?_walk_searchCostTree_nil_some` ★ | **未剪枝候选 DFS 的逐节点预算早退**：`searchCostTree` 把每层候选铺成 `BudgetPair.CostTree`，内部节点扫描代价是本层候选数，叶子是完整键；`keys_searchCostTree` 证叶子键表就是全部扁平状态路径键统一前拼 `pre`；`walk_searchCostTree_some_iff` / `none_iff` 把 `BudgetPair.walk` 的逐节点扣预算契约落到这棵树上：成功 ⇔ 返回全部叶子键且节点、扫描预算都够，失败 ⇔ 至少一条不足；`keyMin?_walk_searchCostTree_nil_some` 证预算成功时返回键表的最小键就是 `searchBest` 的键 | 这是**未剪枝**完整候选树，因此是精确前缀剪枝搜索的保守上界；`walk` 本身逐节点扣节点预算、再扣扫描代价并即时返回 `none`，不是结果级后检查。精确剪枝后的逐节点早退仍需把 incumbent 依赖的剪枝形状带进预算模型；`seen` 去重仍未嵌进同一递归 |
| WSPCanonicalDedupSearch | `searchBest_key_eq_dedupPaths_min` ★ / `chooseFirstMinState?_dedupStatePaths_zipper_state_eq` ★ / `searchBest_state_eq_dedupStatePaths_zipper` ★ / `walk_zipper_state_eq_searchBest` ★ / `normalizeNet_walk_state_eq_selected` ★ | **`seen` 去重不改变 `searchBest` 的最小键与选中状态**：键层定理把 `searchBest` 的键接到 `dedupPathsFrom` 的最小键；带状态版本 `dedupStatePathsFrom` 证最小键不变，并在 `fullKey` 对齐且单射时证 first-min 状态相同；sibling-local 接口把同余前提缩到同一节点的两个分支；zipper 实例用 `zipper_sibling_fullKey_inj`（兄弟共享 `pre`，整网键相等 ⇒ 子状态相等）接上，`searchBest_state_eq_dedupStatePaths_zipper` 证 `searchBest` 返回的 `(pre, cur)` 就是 `seen` 去重后的 first-min 状态。预算侧 `keys_keyCostTree_state` 把 `keyCostTree` 的叶子键表与 `dedupStatePathsFrom` 的拼接键表逐项对齐，`walk_keyCostTree_state` / `walk_keyCostTree_state_firstMin` 把 `walk` 返回键表的最小键落到 first-min 状态，`walk_zipper_state_eq_searchBest` 证该状态等于 `searchBest` 的选中状态，`normalizeNet_walk_state_eq_selected` 再落到真实 `normalizeNet` 的选中网 | 键层证明串联三条已有结论：去重路径最小键 = 过滤路径最小键、过滤路径最小键 = 全路径最小键、全路径最小键 = `searchBest` 键。状态层已闭合到 zipper 与 `normalizeNet`；预算侧已覆盖过滤/去重 + 精确 `layer_all` 扫描 + 逐节点预算，但**不含 incumbent 前缀剪枝**；剪枝感知的预算模型仍须与过滤/去重合成同一解释器 |
| WSPCanonicalFuelSearch | `searchBestBounded_some_iff_within` ★ / `searchBestBounded_none_iff_within` ★ / `searchBestFuel_mono` / `searchBestBounded_some_best` | **前缀剪枝下的逐节点预算早退**：`searchBestFuel` 在每个递归入口扣节点预算、在非剪枝节点按 `step s` 的候选数扣扫描预算、剪枝命中时不扫描；incumbent 按 DFS 顺序在兄弟间传递，剪枝形状依赖当前递归的 `best`。成功时返回的统计量与 `searchBestStats` 完全相同，剩余预算等于初始预算加已消耗统计量；根调用成功时选中键/状态就是 `searchBest`。`searchBestFuel_mono` / `searchBestBounded_mono` 证两条预算只增不减时成功结果与剩余预算不变。`searchBestFuel_some_of_within` / `searchBestFuel_some_within` 给出逐节点的“预算够 ⇔ 成功”，`searchBestBounded_some_iff_within` / `searchBestBounded_none_iff_within` 在根调用上把它写成完整双向契约 | **模型边界**：`searchBestFuel` 走的是**未做层内过滤/去重的原始候选树**，`step s` 就是全部候选，因此扫描扣费 `(step s).length` 与 Rust 非剪枝节点的 `layer_all` 一致；它不覆盖 `choices_at_min_layer_key` 的 kept/skipped 与 `seen` 去重。过滤/去重后的精确扫描成本与逐节点预算由 `WSPCanonicalStateSearch.keyCostTree` + `BudgetPair.walk` 建模（`walk_keyCostTree_contract` / `none_iff` / `min`）。把 incumbent 剪枝与过滤/去重合成**同一个**解释器仍是缺口，需要一个同时带 `all`（计扫描）与 `kept`（递归子节点）的两列表递归 |
| WSPCanonicalCostSearch | `searchBestCost_some_stats` ★ / `searchBestCost_some_used` / `searchBestCost_some_of_within` ★ / `searchBestBoundedCost_some_iff_within` ★ / `searchBestBoundedCost_none_iff_not_within` ★ / `eraseCounts_searchBestStatsCounts` ★ / `eraseResult_searchBestCostCounts` ★ / `searchBestStatsCounts_countsWithin` ★ / `searchBestCostCounts_some_stats` ★ / `searchBestBoundedCostCounts_some_statsCounts` ★ / `searchBestBoundedCostCounts_some_countsWithin` ★ | **两列表逐节点预算 DFS**：`all s` 只用于扣扫描预算（本层全部候选），`kept s` 是过滤/去重后的递归子节点；`searchBestCost` 在每个入口扣节点预算、剪枝命中不带扫描、非剪枝节点按 `(all s).length` 扣扫描；成功返回的统计量与 `searchBestStatsCost` 完全相同。`searchBestCost_some_used` 证剩余预算守恒，`searchBestCost_mono` 证预算单调，`searchBestCost_some_of_within` 证预算覆盖统计量时必成功，`searchBestCost_some_le_caps` 证成功返回的剩余预算不超过上限；根调用上给出“成功 ⇔ 两条预算都够、失败 ⇔ 至少一条不足”的完整双向契约。`searchBestStatsCost_best_eq_searchBestPrunedExact` / `searchBestBoundedCost_some_best` 把 `best` 分量接到单列表精确剪枝 `searchBest`。计数旁路：`searchBestStatsCounts` 在展开节点填 `filtered = |all|-|mid|`、`deduped = |mid|-|kept|`，`searchBestCostCounts` 把它接进同一预算 DFS；`eraseCounts_searchBestStatsCounts` / `eraseResult_searchBestCostCounts` 证擦掉计数后统计、剩余预算、成功/失败行为与原搜索完全一致；`CountsWithinScanned` / `searchBestStatsCounts_countsWithin` 证两个计数各自不超过 `scanned`；`searchBestCostCounts_some_stats` / `searchBestBoundedCostCounts_some_statsCounts` 把整条 `SearchStats`（含 `filtered` / `deduped`）对到无预算 `searchBestStatsCounts`，预算成功不再只是擦除后相等；`searchBestBoundedCostCounts_some_countsWithin` 再把计数上界提到根预算入口 | `all` / `kept` 与 Rust 的 `layer_all` / `choices_at_min_layer_key` 实例化已由 `WSPCanonicalCostZipper` 接上；`filtered` / `deduped` 已进旁路计数，但默认 `searchBestBoundedCost` 仍返回 0（换到 `searchBestBoundedCostCounts` 的整记录等式已就绪），逐访问节点与 Rust `stats` 的机械对拍已由 `WSPCanonicalTrace` 接上（事件折叠七计数 + 树形校验）；`bounded` 已在单列表 `WSPCanonicalBoundedStats` 与两列表无预算版 `WSPCanonicalCostBoundedStats` 建模计数，两列表预算版由 `searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer` 接上 |
| WSPCanonicalCostZipper | `statePathsFrom_zipperKept_eq_dedupStatePathsFrom` ★ / `searchBest_zipperKept_state_eq_searchBest` ★ / `searchBest_zipperKept_some_of_live` ★ / `searchBestBoundedCost_zipper_some_state_eq_searchBest` ★ / `searchBestBoundedCost_normalizeNet_some_state_eq_selected` ★ / `searchBestBoundedCostCounts_zipper_some_state_eq_searchBest` ★ / `searchBestBoundedCostCounts_normalizeNet_some_state_eq_selected` ★ / `searchBestStatsCounts_zipper_countsWithin` ★ / `searchBestBoundedCostCounts_zipper_some_statsCounts` ★ / `searchBestBoundedCostCounts_zipper_some_countsWithin` ★ | **两列表预算解释器实例化到真实 zipper**：`zipperKept s = dedupBranches zipperFullKey (minBranches layerZipperStep s)` 就是 Rust 递归进入的过滤 + `seen` 去重子节点，`all = layerZipperStep` 仍是本层全部候选；`statePathsFrom_zipperKept` 与 `dedupStatePathsFrom` 逐项相等；`searchBest_zipperKept_some_of_live` 从 `Live layerZipperStep` 补出去重树搜索成功；预算根调用成功时，返回 `best` 的具体 `(pre, cur)` 状态等于原始 `searchBest` 的选中状态；`searchBestBoundedCost_normalizeNet_some_state_eq_selected` 再把这个状态落到 `normalizeNet L` 的选中网。计数版把 `searchBestBoundedCostCounts` 实例化到同一 `layerZipperStep` / `minBranches` / `zipperKept`，成功返回的网仍是 `normalizeNet` 的 `chooseFirstMinState?` 选中网；`searchBestStatsCounts_zipper_countsWithin` 给出该实例上 `filtered` / `deduped` 不超过 `scanned`；`searchBestBoundedCostCounts_zipper_some_statsCounts` 把整条统计量（含计数）对到无预算 `searchBestStatsCounts`，`searchBestBoundedCostCounts_zipper_some_countsWithin` 再把计数上界提到 zipper 根预算入口 / `searchBestBoundedCostCountsLayer_zipper_some_stats` ★ / `searchBestBoundedCostCountsLayer_zipper_some_state_eq_searchBest` ★ / `searchBestBoundedCostCountsLayer_normalizeNet_some_state_eq_selected` ★ | `filtered` / `deduped` 已接到 zipper 的 `all` / `mid` / `kept` 并证扫描上界，逐访问节点与 Rust `stats.filtered` / `stats.deduped` 的机械对拍已由 `WSPCanonicalTrace` 的事件折叠覆盖；`bounded` 是 `pruned` 的层下界子集，`pruneNow` 仍只有前缀比较分支；层下界剪枝的精确性见 `WSPCanonicalBoundedSearch`，计数已进 `SearchStats`（`WSPCanonicalBoundedStats`），两列表无预算与预算计数见 `WSPCanonicalCostBoundedStats`，预算 zipper 实例已接，Rust 对拍覆盖层下界早退节点的预算边界 |
| WSPCanonicalBoundedSearch | `searchBestPrefixLayer_eq_mergeBest` ★ / `searchBestBoundedLayer_eq_mergeBest` ★ / `keyLt_of_layerLower` ★ / `layerLowerPruneExact_eq_true_iff` / `prefixPruneExact_false_of_layerLowerPruneExact` / `layerLowerPruneExact_fires_not_prefix` | **层下界早退（Rust `stats.bounded`）嵌回同一个逐层递归**：`incumbentLayer pre len best = (best.drop pre.length).take len` 把 Rust 从 `best_net` 单独取的 `best_layer` 表示成 incumbent 整键在当前深度的等长段；`layerLowerPruneExact` 是 `prefix == best[..len] && lower > best_layer` 的可执行版（多一条保守长度门槛，键不够长时不剪）；`keyLt_of_layerLower` 用 `KeyLt.trichotomy` 把“incumbent 层键更小、本层候选都不小于下界、三者等长”串成“子树全部叶子严格大于 incumbent”；`prefixPruneExact_false_of_layerLowerPruneExact` 证两条早退互斥、不会重复计 `pruned`；`searchBestBoundedLayer_eq_mergeBest` / `searchBestPrefixLayer_eq_mergeBest` 证层下界剪枝、以及两条早退合起来都不改变 `mergeBest best (searchBestPre …)`；`..._nil_eq_searchBest` 落到空 incumbent 的根调用；`layerLowerPruneExact_fires_not_prefix` 给出具体见证（`pre=[]`、`lb=[2]`、`best=[1,9]`、候选 `[[2],[3]]`），证明这条剪枝不是空条件 | 剪枝判定只依赖整键与当前深度，不需要把 `Net` 塞进 incumbent——形状一致（incumbent 与当前节点同深、同层键等长）时 `best_layer` 就是整键的等长段；形状前提 `hshape`（同一节点下所有分支层键等长）来自真实 `Layer`；`layer_choices ≤ LOOKAHEAD_MAX_CHOICES` 只是算下界的成本门槛，省略它只会多剪，不影响精确性；`stats.bounded` 计数与 `bounded ≤ pruned` 已进 `SearchStats`（见 `WSPCanonicalBoundedStats`），两列表预算 DFS 尚未接 |
| WSPCanonicalBoundedStats | `searchBestLayerStats_best_eq` ★ / `searchBestLayerStats_bounded_le_pruned` ★ / `searchBestLayerStats_nil_best_eq_searchBest` ★ / `searchBestLayerStats_layerPrune_counts` / `foldl_addStatsLayer_best` | **`stats.bounded` 计数进 `SearchStats`**：`SearchStats` 新增 `bounded`（默认 0，旧构造/定理不动），`eraseCounts` 一并清零；`addStatsLayer` 在 `addStatsCounts` 之上把 `bounded` 逐项相加；`searchBestLayerStats` 与 `searchBestPrefixLayer` 同形，层下界分支同时给 `pruned` 与 `bounded` 各记 1；`searchBestLayerStats_best_eq` 证统计折叠不改变选中键/状态，`..._nil_best_eq_searchBest` 落到根调用的 `searchBest`；`searchBestLayerStats_bounded_le_pruned` 逐节点归纳 `bounded ≤ pruned`——两条早退都只让两者同时加 1，展开节点两边都不加；`searchBestLayerStats_layerPrune_counts` 给具体见证（incumbent `[2,9]`、候选层键 `[3]`、`pre=[]`），`bounded = pruned = 1` | 只覆盖单列表（`step`）世界：`all` / `mid` / `kept` 两列表拆分、预算 DFS 与 zipper 实例是下一个增量；`bounded ≤ pruned` 目前是逐节点归纳的构造性质，还没有通用 `SearchStats` 级不变式；主定理公理面为 `[propext, Quot.sound]` |
| WSPCanonicalCostBoundedStats | `searchBestLayerKept_eq_mergeBest` ★ / `searchBestLayerKept_nil_eq_searchBest` ★ / `searchBestLayerKept_eq_mergeBest_of_inv` ★ / `searchBestLayerKept_nil_eq_searchBest_of_inv` ★ / `searchBestStatsCountsLayer_best_eq` ★ / `searchBestStatsCountsLayer_nil_best_eq_searchBest` ★ / `searchBestStatsCountsLayer_bounded_le_pruned` ★ / `searchBestCostCountsLayer_some_stats` ★ / `searchBestCostCountsLayer_some_used` ★ / `searchBestBoundedCostCountsLayer_some_stats` ★ / `searchBestStatsCountsLayer_midLayerPrune_counts` / `searchBestStatsCountsLayer_split_counts` | **两列表的 `bounded` 计数与逐节点预算版**：`searchBestLayerKept` 把 6.5.36 的层下界早退搬到 `all` / `mid` / `kept` 拆分——下界取 `(mid s).map (·.1)` 的 `keyMin?`，递归仍走 `kept`；`searchBestLayerKept_eq_mergeBest` 在 `kept ⊆ mid` 的键成员前提下用 `keyLt_of_layerLower` 逐叶子证剪枝不改变 `mergeBest best (searchBestPre kept …)`，根调用落到 `searchBest kept`；`..._of_inv` 版本只要求在不变式 `P` 成立的状态上成立，并由 `kept` 递归保持 `P`，zipper 用 `ZipperInv` 实例化。`searchBestStatsCountsLayer` 与 `searchBestStatsCounts` 同形，层下界分支给 `pruned` 与 `bounded` 各记 1，展开节点按 `all` / `mid` / `kept` 记 `scanned` / `filtered` / `deduped`；`..._best_eq` 证统计折叠的 `best` 与五字段搜索逐节点一致（两条早退同一条件，展开只差旁路计数），`..._nil_best_eq_searchBest` 落到根调用；`..._bounded_le_pruned` 逐节点证 `bounded ≤ pruned`。预算版 `searchBestCostCountsLayer` 在入口扣 1 节点，层下界早退只扣节点、不扣扫描，展开节点才扣 `(all s).length`；`..._some_stats` 证成功返回的整条统计等于无预算层下界折叠，`..._some_used` 证剩余预算 = 初始预算 + 已消耗统计；根入口 `searchBestBoundedCostCountsLayer` 有 `..._some_stats`| `filtered` / `deduped` 的 `CountsWithinScanned` 在层下界版本上尚未提升；Rust 对拍覆盖预算边界（层下界早退节点计入 `nodes`、不增加 `scanned`、`bounded` 与无界一致），逐节点完整 trace 已由 `WSPCanonicalTrace` 机械对拍；主定理公理面为 `[propext, Quot.sound]` |
| WSPCanonicalTrace | `fixture_trace_folds_nodes` / `fixture_trace_folds_scanned` / `fixture_trace_folds_pruned` / `fixture_trace_folds_leaves` / `fixture_trace_folds_filtered` / `fixture_trace_folds_deduped` / `fixture_trace_folds_bounded` / `fixture_trace_tree_ok` | **Rust 逐节点 trace 的 Lean 机械对拍**：`Event` 镜像 `SearchTraceEvent` 的七种构造；`foldTrace` 逐事件复用模型自己的 `addStatsLayer`，把 `visit` / 两条早退 / `leaf` / `expand` / `branch` / `close` 折成 `SearchStats Unit` 的七个计数；`traceTreeOk` 用 `(layer, expanded)` 栈校验节点进出、展开后才能分支、非去重分支后必须紧跟下一层 `visit`。数据文件由 Rust 生成器实跑 3×2 / 3×3 / 1×3 小网写出，7 条计数定理与树形定理均 `by decide`。`scripts/wsp_trace_align.py` 在 CI 逐字比对生成文件 | 这是**具体小网的一个 fixture**：它保证事件语言、七个计数的语义与树形约束两侧一致，不声称 Lean 用 Rust 网逐节点重算整棵搜索树；net 语义仍由 `WSPCanonicalCostZipper` 的抽象实例承担；选中规则重放见 `WSPCanonicalRuleTrace` |
| WSPCanonicalRuleTrace | `sameRule` / `sameRule_eq_true` / `sameLayer_eq_true` / `sameLayers_eq_true` / `fixture_composed_rule_matches_fold` / `fixture_composed_rule_apply` | **Rust 选中规则的 Lean 重放**：`RuleAtom` 编码 `swapAdjacent` / `swapAdjacentRow` / `negateRow` / `setScaleOne` 四类原子，`decodeRules` 映射回 `GaugeRule` 列表；生成数据同时给出原网 `fixtureBase`、Rust `canonicalize_impl` 返回的规范网 `fixtureFinal` 与选中规则 `fixtureSelectedRules`；`fixture_composed_rule_matches_fold` 证 `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)`，`fixture_composed_rule_apply` 证 `(fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers` | 这是**具体小网的跨语言规则重放**，不是对所有网的 `compose_rules` refinement；`setScaleOne` 覆盖 fixture 中 `normalize_rules` 产生的 `SetScale 1.0`，通用 `setScale` / f32 有限性未建模；通用结论仍由 `WSPCanonicalWritebackPath.selected_writeback_rule_safe` 提供 |
| WSPCanonicalSearchLoop | `loop_apply_fail` / `loop_dedup_hit` ★ / `loop_dedup_miss_ok` ★ / `loop_dedup_miss_err` / `loop_no_dedup_ok` / `loop_no_dedup_err` / `loop_ok_path` ★ / `loop_ok_events_close` / `initSeen_eq_none_of_lt` / `initSeen_eq_some_of_le` / `toy_loop_trace` / `toy_loop_no_dedup` | **`search` 循环体语句级状态机**：`applySeq` 按顺序执行规则表并在第一条失败处停止；`loop` 按 `path.extend` → `applySeq` → 可选 `seen.insert` → `branch` → 递归 → `path.truncate` 的顺序处理 `kept`。`loop_apply_fail` 证规则失败时路径已扩展；`loop_dedup_hit` 证去重命中只加 `deduped` 与 `branch true`，用原 `path` 继续（对应截断后 `continue`）；`loop_dedup_miss_ok` / `loop_dedup_miss_err` 证未命中先插入键并追加 `branch false`，递归成功用原 `path` 继续、递归失败原样返回子路径（`truncate` 未执行）；`loop_no_dedup_*` 证 1024 门槛以下关闭 `seen`；`loop_ok_path` 证成功返回时路径必恢复；`loop_ok_events_close` 证成功结束事件必以 `close layer` 收尾；`initSeen_*` 对拍 `DEDUP_MIN_CHOICES` 门槛；两个 `decide` 玩具例给出重复分支被去重 / 去重关闭时的完整事件表 | 只建模循环体控制流顺序与路径/事件契约；剪枝、键比较与递归搜索本身的正确性由 `WSPCanonicalTrace` / `WSPCanonicalStateSearch` / `WSPCanonicalCostSearch` 等模型覆盖，仍不是对所有 Rust `Net` 的逐指令 refinement |
| WSPCanonicalWriteback | `run_spec` ★ / `step_stackShaped` ★ / `run_safe` ★ / `run_forward_eq` ★ / `writeback_layers` ★ / `writeback_net` ★ | **索引路径 → 规则表 → 最终层表 + 前向不变**：`step` 把候选层追加进 `pre`、用 `candidateNextLayer` 改写下一层，`ruleAt` 追加对应的 `candidateRules`；`run` 按索引表累计规则；`PathValid` 约束每一步编号在候选数内；`run_spec` 在“当前层表 = `applyRules rules base`”的起点上证明执行后累计规则作用在 `base` 上恰好得到 `pre ++ cur`；`writeback_layers` / `writeback_net` 从 `normalizeNet L` 出发，任一条合法索引路径都存在规则表（或折成的单条 `GaugeRule`）写出路径终点的整张网；`run_safe` / `run_forward_eq` 证同一条路径的规则表整体 `Safe`、执行后整网前向逐位不变 | 只处理“给定合法索引路径”的写回与安全；选中状态的写回由 `WSPCanonicalWritebackPath` 承接；主定理公理面为 `[propext, Quot.sound]` |
| WSPCanonicalWritebackPath | `ixPathsFrom_project` ★ / `mem_ixPaths_state` ★ / `ixPaths_valid` ★ / `exists_ix_of_mem_statePaths` ★ / `selected_writeback_rules` ★ / `selected_writeback_rules_safe` ★ / `selected_writeback_rule_safe` ★ / `selected_writeback` ★ / `selected_writeback_layers` ★ | **选中状态 → `GaugeRule` 写回**：`ixStep` 给 `layerZipperStep` 的每个分支补上候选编号，`ixPathsFrom` 携带索引表、键表与叶子状态；`ixPathsFrom_project` 去掉索引后与 `statePathsFrom layerZipperStep` 逐项一致；`mem_ixPaths_state` 证叶子状态等于 `replay`，`ixPaths_valid` 证每一步编号合法；`exists_ix_of_mem_statePaths` 把任意 zipper 状态路径提升成索引路径；`selected_writeback_rules` / `selected_writeback` / `selected_writeback_layers` 证 first-min 选中的状态存在完整规则表（或折成的单条 `GaugeRule`），作用在 `normalizeNet L` 上得到选中网；`selected_writeback_rules_safe` 进一步给出整条规则表的 `RulesSafeL` 与前向逐位不变；`selected_writeback_rule_safe` 把规则表折成 Rust `compose_rules` 同形的左嵌套 `Seq`，单条规则也 `Safe` 且前向不变 | 把 #10 的“`GaugeRule` 序列 + 最终 `Net` 写回 + 前向不变”接到真实 `chooseFirstMinState?` 选中状态；通用 `compose_rules` 与 `foldSeqRules` 的等价已由 `WSPCanonicalComposeRules.composeRules_eq_foldSeqRules` 给出，具体小网的重放由 `WSPCanonicalRuleTrace.fixture_composed_rule_apply` 覆盖；`normalizeNet` 端到端结论沿用既有 `Classical.choice` 存在性证明 |
| WSPCanonicalComposeRules | `composeFrom_some` / `composeRules_cons_eq_foldl` / `composeRules_eq_foldSeqRules` ★ / `composeRules_apply` ★ / `composeRules_concat` / `composeRules_concat_of_ne_nil` / `composeRules_atomCount` / `decodeRules_atomCount` / `rulesSafeL_composeRules_safe` ★ / `composeRules_decodeRules` ★ | **Rust `compose_rules` 的通用模型**：`composeFrom` 用 `Option` 累加器把 Rust 的“空表 → `Nop`，否则 `remove(0)` 作种子 + 左折叠 `Seq`”写出来，`composeRules := composeFrom none`；`composeFrom_some` 证一旦有种子就是左折叠，`composeRules_cons_eq_foldl` 给出非空表的种子形式；`composeRules_eq_foldSeqRules` 证对**任意**规则表两写法结构相等，`composeRules_apply` 给出与逐条执行一致的语义；`composeRules_concat` / `composeRules_concat_of_ne_nil` 证表尾追加一个原子等于外层再套 `seq`（渲染器依赖的左嵌套）；`atomCount` / `composeRules_atomCount` / `composeRules_atomCount_of_atoms` 给出叶子数，`decodeRules_atomCount` 把它落到原子表（叶子数 = 原子数）；`rulesSafeL_composeRules_safe` 把整段 `RulesSafeL` 传到 `composeRules` 折出的单条规则，`composeRules_decodeRules` 是任意原子表上的实例 | 只建模折叠结构与空表分支；`fixture_composed_rule_matches_fold` 在逻辑上是 `composeRules_decodeRules` 的特例，但生成物文件本身仍是 `native_decide`，未改写；`setScale` / f32 有限性 / `bias_f32` / `resid` / `Patch` 事务与 `GaugeRule::check` 的逐位等价仍未建模 |
| WSPCanonicalEntry | `canonicalRecord_rule_apply_eq_net` ★ / `canonicalRecord_selected_wiring` ★ / `applyRules_prePath_eq_normalizeNet` | **`canonicalize_impl` 返回值状态机接线**：`CanonicalRecord` 与 Rust `Canonicalization` 同字段；`prePath` 对应 `normalize_rules` 折叠前缀，`canonicalRules` 拼上索引路径规则，`canonicalRecord` 按 `best.expect` 后的顺序装配记录；选中 wiring 证 `net` / `rule.apply` 原网等式、`candidates` 与七个计数逐字段一致 | 返回值与规则语义接线，不声称搜索树逐指令 refinement |
| WSPCanonicalWritebackChecked | `adjacentCols_step` ★ / `adjacentCols_of_stackShaped` ★ / `stackShaped_not_imp_adjacentCols` / `adjacentCols_start` ★ / `run_checked` ★ / `selected_writeback_rules_checked` ★ / `selected_writeback_rules_checked_safe` ★ | **相邻层列数对齐穿过整条 zipper 路径**：`AdjacentColsFrom` / `AdjacentCols` 逐层要求 `l.cols = prev.rows`；`adjacentColsFrom_head_congr` / `adjacentColsFrom_pair` / `adjacentColsFrom_replace` 只依赖 `rows` / `cols` 就能替换两层；`adjacentCols_split` 在任意拆分处取出 `L1.cols = l.rows`；`candidateLayer` / `candidateNextLayer` 行列数不变，因此 `adjacentCols_step` 让不变量穿过 `step`；`RowsPositive` + `cols_eq_of_shape` + `adjacentCols_of_stackShaped` 从 `StackShaped` 起出不变量，`adjacentCols_start` 落到 `normalizeNet` 起点；`run_checked` 沿合法索引路径逐项归纳，每步用 `candidateRules_checkedL`，拼出整条 `RulesCheckedL`；`selected_writeback_rules_checked` 把它接到 first-min 选中状态，`selected_writeback_rules_checked_safe` 说明它蕴含既有 `RulesSafeL` 版本 | 前提 `RowsPositive` 不能省：`stackShaped_not_imp_adjacentCols` 给两层反例（后层 `rows = 0` 时 `Shape` 约束不到 `L1.cols`）；它对应 Rust `Layer::with_scales` 的 `Error::EmptyLayer`（`rows == 0` 或 `cols == 0` 直接拒绝），因此是构造器不变量而非额外假设；`setScale` / f32 有限性 / `bias_f32` / `resid` / `Patch` 事务仍未建模 |
| WspJournal | `applyOne_undoW` ★ / `applyAllWJ_revert` ★ / `applyAllWJ_length` ★ / `applyOneWF_undo` ★ / `applyAllWFJ_revert` ★ / `applyAllWFJ_length` ★ / `journal_setBias_f32_vector` / `journal_swapRows_f32_vector` / `journal_negateRow_f32_vector` | **单层 `Journal::undo` 的逆序写回**：`WEdit` 覆盖七种 `Edit`，`undoOfW` 记“同位置旧值”（取反 / 交换记录自身），`applyAllWJ` 顺序应用并记日志；`applyAllWJ_revert` 证“成功应用 ⇒ 按日志逆序写回一定逐位还原”，`applyAllWJ_length` 证日志条数 = 编辑条数。`WF32Layer` 版本把 `biasF32` 抬进来：`SetBias` 清空整层所以记旧位模式表、`SwapRows` 连 `biasF32` 一起换、`NegateRow` 翻符号位，`applyAllWFJ_revert` 给出含 `biasF32` 的逐位还原；三条 `*_vector` 是 `decide` 关闭的位模式对拍 | 只建模写回与还原，不做 f32 算术；`NegateRow` 对 `biasF32` 的符号位翻转由 `WspF32Negate` 提供（`flipBias` / `negate_revert`），Rust 锚点 `tests/negate_bias.rs` / `tests/swap_rows_f32.rs` / `tests/journal_bias_f32.rs` |
| WspNetJournal | `applyAt_undo` ★ / `applyAllNJ_revert` ★ / `applyAllNJ_length` ★ / `applyAtF_undo` ★ / `applyAllNFJ_revert` ★ / `applyAllNFJ_length` ★ / `net_journal_f32_vector` | **多层撤销：`Edit.layer` 下标穿到 `Undo`**：`applyAt` / `undoOfAt` / `applyBackAt` 在指定层上执行、取旧值、写回，越界一律 `none`；`applyAllNJ` 跨层顺序应用并记 `(layer, 旧值)` 日志，`applyAllNJ_revert` 证多层补丁逆序撤销一定还原整张层表；`WFLayers` / `applyAtF` / `applyAllNFJ` 是含 `biasF32` 的版本，`applyAllNFJ_revert` 证整网逐层还原 | 多层只复用单层的 `applyWF` / `undoOfWF` / `applyBackWF`，所以 `WspF32Negate` 的修正自动传到这里；不做 f32 算术，Rust 锚点 `tests/journal_bias_f32.rs` / `tests/redteam_semantics.rs` |
| WspF32Negate | `flipBias_revert` ★ / `flipBias_length` / `negate_revert` ★ / `negate_bias_f32_vector` | **`NegateRow` 对 `bias_f32` 的位级写回**：`flipBias l r` 只翻第 `r` 行符号位（`r` 越界不动，对应 `bias_f32.get_mut(row)` 返回 `None`），`flipBias_revert` 用 `xor` 自反证“翻两次回原样”，`flipBias_length` 保长度；`WF32Layer.negate` 把基础层取反与符号位翻转合起来，`negate_revert` 给 `Undo::NegateRow` 的“重放即撤销”提供前提；`negate_bias_f32_vector` 钉住 `+0.0 → -0.0 → +0.0` | 只翻符号位，不做 f32 算术（舍入 / 溢出 / NaN 语义不在模型里）；Rust `Layer::negate_row` 的 `*value = -*value` 对 f32 正是符号位翻转，锚点 `tests/negate_bias.rs` |
| WSPDiffExact | `Pointwise` / `PointwisePatch` / `stepF32_eq` / `stepF32_nil` / `runF32_nil` / `runF32_eq` ★ / `feasible` / `no_patch_reaches` ★ / `unreachable_of_sign_flip` / `setBias_clears` / `clearMag` / `runF32_clear` / `feasible_iff_exists` ★ / `runF32_nil_of_mem_setBias` / `runF32_ne_self_of_setBias` ★ | **`Patch::diff` 的幅度盲区**：`Edit` 六构造子里只有 `setBias` 会碰 `bias_f32`，而且动作是清空整层（`net.rs::set_bias`）；`stepF32` 把其余五条抽象成不动，`stepF32_eq` 证单条编辑只可能"保留 / 清空"，`runF32_eq` 把结论推到**逐点**编辑序列（`Pointwise` / `PointwisePatch`：`SetTrit` / `SetBias` / `SetScale`，即 `Patch::diff` 的全部产物；`swapRows` / `negateRow` 会置换 / 取反幅度，故排除在外，Rust 锚点 `tests/diff_pointwise.rs`）；`feasible` 是目标幅度"等于原值或为空"的判据，`no_patch_reaches` 证不可行时**任何逐点补丁都到不了**；`clearMag` / `runF32_clear` 说明"空"确实可达，`feasible_iff_exists` 把它收成"可行 ⇔ 存在逐点补丁"——Rust `Patch::diff_exact` 的接受与拒绝两侧都按这条判（`edit/exact/mag.rs`，双向对拍见 `tests/diff_exact_feasible.rs`）；`runF32_nil_of_mem_setBias` 把"补丁里只要出现 `setBias`、幅度此后恒空"提到任意编辑序列，`runF32_ne_self_of_setBias` 由此得出"非空原幅度再也回不来"，对应 `reconcile` 首档新增的"已有同层 `SetBias` 就拒绝" | `bias_f32` 用 `List Int` 承载内容，只建模"保内容 / 清空"，不建模 f32 位模式（`±0` 与位级比较见 `WSPF32Bits`）；`swapRows` / `negateRow` 在 Rust 里确实会动幅度，这里按投影抽象成不动，因此可达性定理只对逐点补丁断言；`clearMag` 具体取 `setBias 0 .Unknown`，只证"幅度归空"这一面 |
| WSPDiffExactLayer | `stepM_of_not_biasAt` / `stepM_of_biasAt` / `runM_untouched` ★ / `runM_nil_preserved` / `runM_cleared` ★ / `cleared_iff` ★ / `stepM_getElem?` / `runM_getElem?` ★ / `runM_getElem?_none` / `runM_ne_of_biasAt` ★ / `layerEdits_demo` | **幅度的逐层版 + 与单层模型的对齐**：`EditL` 给 `Edit` 的六构造子加层号，`Mags := List (List Int)` 是整网幅度表；`stepM` 只把 `setBias l _` 落到第 `l` 层并置空，`runM` 顺序折叠，`BiasAt p l` 判补丁里是否点名该层；`stepM_of_not_biasAt` 证没点名的层单步不动，`stepM_of_biasAt` 证点名的层单步即空；`runM_untouched` 把逐个不点名归纳到整条序列（层与层互不影响），`runM_nil_preserved` / `runM_cleared` 给两侧极值，`cleared_iff` 收成"最终为空 ⇔ 原本为空 ∨ 补丁点名过该层"。投影侧：`stripEdit` / `layerEdits` 把补丁筛成"只含第 `l` 层、去掉层号"，`stepOpt` 把 `Option Edit` 作用到单层幅度上，`stepM_getElem?` / `runM_getElem?` 证**第 `l` 层读数 = 单层模型 `runF32` 跑投影补丁**；`runM_getElem?_none` 说越界层不会被创建，`runM_ne_of_biasAt` 把 `runF32_ne_self_of_setBias` 搬到逐层（原本非空 + 被点名 ⇒ 读数不再是原值），`layerEdits_demo` 是两层同改的 `rfl` 小例 | 与 `WSPDiffExact` 的单层模型是**口径差**：Rust `reconcile` 逐层调用、`bits::clears` 只问同层 `SetBias`，单层模型把"补丁里出现 `setBias`"当成整网清空；本模块补上"层"这一维并给出投影定理，仍只建模"保内容 / 清空"，f32 位模式与算术不在此列 |
| WSPNegateBias | `Coherent` / `negate` / `negateTritOnly` / `signOf_neg_int` / `negate_coherent` ★ / `negate_negate` ★ / `negateTritOnly_breaks` / `negateTritOnly_breaks_generic` / `negate_keeps` | **`NegateRow` 与 `bias_f32` 的同号约束**：`Row` 把一行写成三值权重 + 三值偏置 + scale + `biasF32 : Option Int`（只取符号与取反对合，不碰舍入）；`Coherent` 要求录了 `biasF32` 时三值偏置等于它的符号；`negate` 三者一起翻，`negate_coherent` 证它保同号，`negate_negate` 证对合（`Undo::NegateRow` 靠"再做一次"撤销）；`negateTritOnly` 复刻修复前的形状（只翻三值与偏置），具体行与任意非零幅度两版都证它必破 `Coherent` | `bias_f32` 用 `Int` 承载符号，不是位模式模型：本模块只关心同号与取反对合，`±0` 与舍入交给 `WSPF32Bits` 与 Rust 侧测试；Rust 锚点 `crates/trit-wspace/tests/negate_bias.rs` |
| WSPDiffExactRow | `stepMag` / `runMag` / `set_ne_nil` / `stepMag_ne_nil` / `runMag_ne_nil` ★ / `stepMag_setBias` / `runMag_nil_imp_mem_setBias` ★ / `negateRow_reaches_sign_flip` / `projection_misses_sign_flip` / `swapRows_reaches_permutation` / `projection_misses_permutation` | **行级编辑的真实幅度语义**：`WSPDiffExact` 把 `swapRows` / `negateRow` 投影成"不动"，本模块补上真实动作——`stepMag` 里 `setBias` 清空、`negateRow` 翻一行符号（`f.set i (-(f.getD i 0))`）、`swapRows` 换两行、其余逐点编辑不动，`runMag` 顺序折叠；`set_ne_nil` / `stepMag_ne_nil` / `runMag_ne_nil` 证**非空幅度在没有任何 `setBias` 的补丁下保持非空**，`runMag_nil_imp_mem_setBias` 给反向（跑成空 ⇒ 补丁里必有 `setBias`），两条合起来就是 `reconcile` 里"目标为空、源不为空 ⇒ 必须清空"的依据；末尾四条并排示例把边界摊开：`[3]` 经 `negateRow` 到 `[-3]`、`[1,2]` 经 `swapRows` 到 `[2,1]`，而 `DiffExact.runF32` 对同一输入仍报原值 | 只建模"清空 / 换位 / 取反"三种动作，不碰 f32 算术；索引合法性交给 Rust `validate_one`（Lean 的 `List.set` 越界原样返回，不会变长）；`stepMag` 对空幅度上的行级编辑返回空，与 `net.rs::swap_rows` 的 `if !bias_f32.is_empty()` 一致 |
| WSPDiffExactRowLayer | `layerOf` / `editOf` / `stepRL` / `runRL` / `getElem?_set_self_map` / `layerOf_of_stripEdit_some` / `editOf_of_stripEdit_some` / `stripEdit_eq_none_iff` / `stepRL_of_ne` / `stepRL_self_map` / `stepRL_self` / `stepRL_ne_nil` / `stepMagOpt` / `stepRL_getElem?` / `runRL_getElem?` ★ / `runRL_getElem?_none` / `runRL_nil_imp_mem_setBias` ★ / `runRL_ne_nil` ★ / `two_layers_row_demo` | **行级编辑的逐层版**：把 6.5.56 的行级动作接回“层”这一维。`layerOf` / `editOf` 取层号与去层号，`stepRL` 只 `set` 点名的那一层（越界原样返回，与 `runM` 同口径），`runRL` 顺序折叠。投影定理 `runRL_getElem?` 证**第 `l` 层读数 = 筛出同层编辑后跑单层 `runMag`**，`runRL_getElem?_none` 说越界层不会被创建。核心是双向结论：`runRL_nil_imp_mem_setBias`（某层原本非空、跑完为空 ⇒ 补丁里必有命名该层的 `setBias`）与 `runRL_ne_nil`（没有该层 `setBias` ⇒ 非空保持非空），对**任意** `EditL` 序列成立，不再依赖 6.5.54 的 `Pointwise` 前提——行级编辑既不清空也不改写别层，只在自己那层换位 / 翻符号 | 只建模“清空 / 换位 / 取反”三种动作，不碰 f32 算术与位模式；索引越界语义依赖 Lean `List.set` 原样返回，Rust 侧仍由 `validate_one` 先挡；Rust 的 `reconcile` 逐层判定停留在语义层，尚无逐节点 trace 对拍 |
| WSPDiffExactLayer | `stepM_of_not_biasAt` / `stepM_of_biasAt` / `runM_untouched` ★ / `runM_nil_preserved` / `runM_cleared` ★ / `cleared_iff` ★ / `stepM_getElem?` / `runM_getElem?` ★ / `runM_getElem?_none` / `runM_ne_of_biasAt` ★ / `layerEdits_demo` | **幅度的逐层版 + 与单层模型的对齐**：`EditL` 给 `Edit` 的六构造子加层号，`Mags := List (List Int)` 是整网幅度表；`stepM` 只把 `setBias l _` 落到第 `l` 层并置空，`runM` 顺序折叠，`BiasAt p l` 判补丁里是否点名该层；`stepM_of_not_biasAt` 证没点名的层单步不动，`stepM_of_biasAt` 证点名的层单步即空；`runM_untouched` 把逐个不点名归纳到整条序列（层与层互不影响），`runM_nil_preserved` / `runM_cleared` 给两侧极值，`cleared_iff` 收成"最终为空 ⇔ 原本为空 ∨ 补丁点名过该层"。投影侧：`stripEdit` / `layerEdits` 把补丁筛成"只含第 `l` 层、去掉层号"，`stepOpt` 把 `Option Edit` 作用到单层幅度上，`stepM_getElem?` / `runM_getElem?` 证**第 `l` 层读数 = 单层模型 `runF32` 跑投影补丁**；`runM_getElem?_none` 说越界层不会被创建，`runM_ne_of_biasAt` 把 `runF32_ne_self_of_setBias` 搬到逐层（原本非空 + 被点名 ⇒ 读数不再是原值），`layerEdits_demo` 是两层同改的 `rfl` 小例 | 与 `WSPDiffExact` 的单层模型是**口径差**：Rust `reconcile` 逐层调用、`bits::clears` 只问同层 `SetBias`，单层模型把"补丁里出现 `setBias`"当成整网清空；本模块补上"层"这一维并给出投影定理，仍只建模"保内容 / 清空"，f32 位模式与算术不在此列 |
| WSPDiffExactLayer | `stepM_of_not_biasAt` / `stepM_of_biasAt` / `runM_untouched` ★ / `runM_nil_preserved` / `runM_cleared` ★ / `cleared_iff` ★ / `stepM_getElem?` / `runM_getElem?` ★ / `runM_getElem?_none` / `runM_ne_of_biasAt` ★ / `layerEdits_demo` | **幅度的逐层版 + 与单层模型的对齐**：`EditL` 给 `Edit` 的六构造子加层号，`Mags := List (List Int)` 是整网幅度表；`stepM` 只把 `setBias l _` 落到第 `l` 层并置空，`runM` 顺序折叠，`BiasAt p l` 判补丁里是否点名该层；`stepM_of_not_biasAt` 证没点名的层单步不动，`stepM_of_biasAt` 证点名的层单步即空；`runM_untouched` 把逐个不点名归纳到整条序列（层与层互不影响），`runM_nil_preserved` / `runM_cleared` 给两侧极值，`cleared_iff` 收成"最终为空 ⇔ 原本为空 ∨ 补丁点名过该层"。投影侧：`stripEdit` / `layerEdits` 把补丁筛成"只含第 `l` 层、去掉层号"，`stepOpt` 把 `Option Edit` 作用到单层幅度上，`stepM_getElem?` / `runM_getElem?` 证**第 `l` 层读数 = 单层模型 `runF32` 跑投影补丁**；`runM_getElem?_none` 说越界层不会被创建，`runM_ne_of_biasAt` 把 `runF32_ne_self_of_setBias` 搬到逐层（原本非空 + 被点名 ⇒ 读数不再是原值），`layerEdits_demo` 是两层同改的 `rfl` 小例 | 与 `WSPDiffExact` 的单层模型是**口径差**：Rust `reconcile` 逐层调用、`bits::clears` 只问同层 `SetBias`，单层模型把"补丁里出现 `setBias`"当成整网清空；本模块补上"层"这一维并给出投影定理，仍只建模"保内容 / 清空"，f32 位模式与算术不在此列 |
| WSPF32Bits | `isFiniteb` / `isNaNb` / `isInfb` / `negative` / `checkScale` ★ / `isFiniteb_iff_not_nan_inf` ★ / `checkScale_iff` ★ / `allFinite_iff` ★ / `writeBias` / `writeBias_false` / `writeBias_true` / `writeBias_clears_same_bits` / `writeBias_eq_or_none` / `unreachable_of_ne` ★ / `posZero_ne_negZero_bits` | **`SetScale` / `bias_f32` 的 f32 判定按位模式建模**：`Bits := UInt32`，`expField` 取第 23–30 位、`mantField` 取低 23 位；`isFiniteb` 就是“指数域不是全 1”（对应 `f32::is_finite`），`isNaNb` / `isInfb` 按尾数是否为零细分；`checkScale` 是 `edit/ops.rs` 里 `!to.is_finite() 或 to <= 0.0` 取反后的位级判定，`checkScale_iff` 把它化成“有限 ∧ 符号位 0 ∧ 不是 `+0.0`”；`allFinite` / `allFinite_iff` 对应 `Layer::with_bias_f32` 的逐项有限校验；末节 `writeBias` 把 `set_bias` 对幅度的作用写成"被同层 `SetBias` 点名就清空、否则不动"（`net.rs:270` 无条件 `clear()`，不看新旧位模式），`writeBias_clears_same_bits` 钉住"位模式相同也照清"，`unreachable_of_ne` 给 `Patch::diff_exact` 的拒绝提供必要性，`isZero_posZero` / `isZero_negZero` / `posZero_ne_negZero_bits` 钉住 `±0` 数值同零而位模式不同 | 只覆盖**分类层**（`check` 真正读的那几个比特）与幅度的"保留 / 清空"两种结果，f32 算术、`setScale` 的数值大小关系、`resid` 跳连语义都不在此列；与 Rust 的对齐由同一张位模式表（本模块 `checkScale_*` 与 `crates/trit-wspace/tests/f32_scale_bits.rs`）以及“1024 条指数域样本 + 约 1.5k 条正负样本”的 Rust 抽样核对钉住，不是整段 IEEE 语义的形式化；幅度比较的 Rust 锚点是 `crates/trit-wspace/tests/bits_exact.rs` |
| WSPGaugeRule | `applySwaps_eq_signedLayer_false` ★ / `exists_applySwaps_eq_signedLayer_false` / `negateRowAt_signedLayer` / `applyNegs_eq_signedLayer` / `exists_applyNegs_eq_signedLayer` / `exists_applySwaps_applyNegs_eq_signedLayer` | **任意带符号候选层 = 相邻换位序列 + 取反序列**：`Layer.applySwaps` 依次做整行换位，`Layer.applyNegs` 依次做整行取反；单行取反化作符号位翻转，整串取反化为符号位折叠；任意 `List.Perm p (range rows)` 和任意 `signs` 都存在具体的换位、取反序列得到对应 `signedLayer` | `swap-adjacent-row` + `negate-row` 的规则序列；这是序列存在性，不直接给出 Rust 候选表按编号取序列的算法，整条序列对拍仍在 Rust `adjacent_swap_rules_realize_signed_permutation` |
| WSPGaugeRuleAlg | `permSwapsAux_eq` ★ / `candidateSwaps_applyNegs_eq_candidateLayer` ★ | **候选编号 → 具体规则序列**：`bubbleToFront` 把目标行冒泡到表头并返回换位下标，`permSwapsAux` 按置换逐项冒泡；`candidateSwaps` / `candidateNegs` 由 `candidatePerm` / `candidateSigns` 算出规则序列，两条主定理证它作用在原层上恰好得到 `candidateLayer` | 规则顺序对齐 Rust `signed_permutation_rules`（先冒泡换位、再按行号升序取反）；候选规则写回已由 `WSPCanonicalWritebackPath.selected_writeback_rules` 与 `selected_writeback_rules_safe` 接到 first-min 选中状态，具体小网的规则重放由 `WSPCanonicalRuleTrace.fixture_composed_rule_apply` 覆盖，通用 `compose_rules` 与 `foldSeqRules` 的等价见 `WSPCanonicalComposeRules` |
| WSPGaugeRuleNet | `candidateRules_apply_target` ★ / `candidateRules_apply_next` ★ / `fold_swapAdjacentRowAt_prefix_exact` / `fold_negateRowAt_prefix_exact` | **候选规则作用到 `Net` 事务层**：`candidateRules` 把两段序列包成真实 `GaugeRule` 列表；连续 `swapAdjacentRowAt` / `negateRowAt` 只把目标层换成 `applySwaps` / `applyNegs`；精确版同时给出下一层的 `applyColSwaps` / `applyColNegs`，余层不变；若 `net.layers = pre ++ l :: L1 :: post`，执行完整列表后第 `pre.length` 层就是 `candidateLayer l index`，下一层就是 `candidateNextLayer L1 l index` | 对应 Rust `adjacent_swap_rules_realize_signed_permutation` 的逐层对拍；`Safe` 前提见 `WSPGaugeRuleSafe`；最终 `Net` 写回与整条路径 `Safe` / 前向不变已由 `WSPCanonicalWritebackPath.selected_writeback_rules_safe` 接上，具体小网的 `compose_rules` 重放由 `WSPCanonicalRuleTrace.fixture_composed_rule_apply` 覆盖 |
| WSPGaugeRuleSafe | `candidateRules_safeL` ★ / `candidateRules_apply_target_and_forward_eq` ★ / `swapRules_safeL` / `negRules_safeL` / `fold_swap_shape` | **候选规则序列整体 `Safe` 且前向不变**：`Shape` 给出行长前提，`shape_swap` / `shape_negate` 保持形状，`swapRule_safe` / `negateRule_safe` 落到单条 `GaugeRule.Safe`；`RulesSafeL` 逐条推进层表，两段序列分别安全、可拼接，`candidateRules_safeL` 合成完整列表；`rulesSafeL_forward_eq` / `candidateRules_forward_eq` 接 `GaugeRule.forward_eq` 得整网前向输出逐位不变；`candidateRules_apply_target_and_forward_eq` 再把目标层 = `candidateLayer` 与前向不变合成一条结论 | `GaugeRule.Safe` / `forward_eq`；Rust 锚点 `candidate_rules_parse_and_check_before_apply` 对每个候选规则做文本解析 + `check` + `apply`；最终 `Net` 写回与整条候选路径的 `Safe` / 前向不变已由 `WSPCanonicalWritebackPath.selected_writeback_rules_safe` 接上 |
| WSPGaugeRuleCheck | `safeChecked_safe` ★ / `safeChecked_forward_eq` / `safeChecked_nonStackShaped_swap` ★ / `safeCheckedPlain_safe` / `not_safeCheckedPlain_negateRow_residual_target` / `not_safeCheckedPlain_negateRow_residual_next` / `safeCheckedPlain_setScale_residual` | **与 Rust `check` 局部边界对齐的加强版 Safe + 残差掩码**：`SafeChecked` 只要求目标相邻两层 `Shape L0 L1`（不再要求整栈 `StackShaped`），并保留 `SwapAdjacent` 的 `2 ≤ L0.rows` / `2 ≤ L1.cols`、`SwapAdjacentRow` / `NegateRow` 的行列边界与 `SetScale` 的行边界；`safeChecked_safe` 证它仍推出原 `Safe`，`safeChecked_forward_eq` 得前向逐位不变；`not_stackShaped_netNonStack` + `safeChecked_nonStackShaped_swap` 钉住非栈形网络仍可做局部检查。残差层由外部掩码 `ResidMask` 建模：`PlainPair resid k` 对应 Rust `resid::plain_layer` 同时拒绝第 `k` / `k+1` 残差层，`PlainRule` 对 `swapAdjacent` / `swapAdjacentRow` / `negateRow` 要求 `PlainPair`、`setScale` / `nop` 不限制，`SafeCheckedPlain = SafeChecked ∧ PlainRule`；`not_safeCheckedPlain_negateRow_residual_target` / `_residual_next` 与 `safeCheckedPlain_setScale_residual` 给出结构规则拒绝、`SetScale` 放行的正负例 | Rust `gauge_check_construction` 的 `non_stacked_net_is_rejected_at_construction`（形状由 `Net::new` 构造期保证）与 `resid_gauge` 的残差结构规则拒绝 / `setScale` 放行；`Patch` 事务执行、f32 有限性未建模；`candidateRules` 的逐条 `SafeChecked` 由 `WSPGaugeRuleCandidateCheck` 接上 |
| WSPGaugeScaleCheck | `scaleGate_bits_iff` ★ / `decode_pos_iff` ★ / `scaleGate_iff_safeChecked` ★ / `decode_pos` / `scaleGate_safeChecked` / `safeChecked_scaleGate` / `safeChecked_scaleGate_value` / `magnitude` / `magnitude_nonneg` / `decode` / `scaleGate_structure` / `scaleGate_negative_false` / `scaleGate_nonfinite_false` / `gate_*` / `decode_*` | **`setScale` 的位模式门接上 `SafeChecked`**：`ScaleGate n k row b` 把 Rust `check` 的两半前提并起来——层存在、`row < L0.rows`、`F32Bits.checkScale b = true`；`scaleGate_bits_iff` 把 `checkScale` 化成三条掩码事实（符号位 0、指数域非全 1、位模式非零）；`magnitude` 是 IEEE-754 binary32 绝对值（subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`），`decode` 再按 `F32Bits.negative` 取正负并补 0 给非有限位模式；`decode_pos` 与 `decode_pos_iff` 证 `0 < decode b ↔ checkScale b = true`（负号位、指数域全 1、零位模式都只能落到 `≤ 0`）；`scaleGate_safeChecked` / `safeChecked_scaleGate` / `scaleGate_iff_safeChecked` 把 `ScaleGate` 与 `SafeChecked (.setScale k row (decode b))` 双向闭合，不再带 `toRat` 正性或“位模式另有来源”的假设；值层反向 `safeChecked_scaleGate_value` 只需 `∃ b, v = decode b`——`Rat` 里的 `1/3` 没有 f32 位模式，这条界是真实的；`2×2` 单层上的行 / 层越界与 NaN 反例钉住结构项与位模式项各自独立 | `decode` 是静态值解码，不建模 f32 算术（round-to-nearest / 溢出 / NaN 传播 / 下溢）；非有限位模式越出 `checkScale` 值域，`decode` 置 0 补全，`-0.0` 与 `+0.0` 同解为 0；`gate_*` 12 条与 `decode_*` 10 条 `decide` 表与 Rust `gauge_scale_check::set_scale_rule_check_matches_lean_table` 逐条相同；`Patch` 事务执行仍不在这一层 |
| WSPGaugeRuleCandidateCheck | `bubbleToFront_swaps_succ_lt` / `permSwapsAux_swaps_succ_lt` / `candidateSwaps_succ_lt` / `swapRules_checkedL` / `negRules_checkedL` / `candidateRules_checkedL` / `rulesCheckedL_safeL` / `candidateRules_checked_forward_eq` | **候选规则逐条通过 `SafeChecked`**：冒泡 / 置换换位序列的每个下标满足 `i + 1 < rows`，因此 `swapAdjacentRow` 的 Rust 行边界成立；`RulesCheckedL` 逐条检查 `SafeChecked` 并随规则推进层表，`candidateRules` 的换位段与取反段分别由 `swapRules_checkedL` / `negRules_checkedL` 覆盖，拼成 `candidateRules_checkedL`；`rulesCheckedL_safeL` 把加强版逐条转回 `RulesSafeL`，再得 `candidateRules_checked_forward_eq` | 边界：只覆盖 `candidateRules` 产生的 `swapAdjacentRow` / `negateRow`，不覆盖 `setScale`；f32 有限性、`bias_f32`、`resid`、`Patch` 事务仍未建模 |
| WSPGaugeBubbleRust | `rustBubbleKeys_eq_sortKeys` ★ / `rustBubbleOrder_eq_bubbleOrder` ★ / `rustPass_zero_eq_pass_of_nonempty` ★ / `rustBubbleFrom_map` ★ | **Rust 冒泡循环逐 pass 全域对拍**：`rustScan` 把内层展开成携带较大者的扫描，`rustPass_zero_eq_pass_of_nonempty` 证单个 pass 的键序列 = `Bubble.pass`；`rustPass_append_suffix_pass` / `foldl_rustPass_append_shift` 固定已排好的后缀，`rustBubbleFrom_map` 对任意初始 `order` 归纳出整个外层折叠 = `Bubble.sort`，最终 `rustBubbleKeys_eq_sortKeys` 对任意行键表给出 `rustBubbleKeys keys = sortKeys keys`；`rustBubbleOrder_eq_bubbleOrder` 把最终 `order` 数组与 Lean `bubbleOrder` 逐项对齐，`applySwaps_rustBubbleOrder` 让 `permSwapsAux` 序列回到同一 `order`，`rustBubbleSwaps_ne_permSwapsAux` 用三行反例证明两套换位串本身不同；`rustPass` 上界改写成语义等价的 `order.length - 1 - pass` 以便尾部归纳 | Rust `normalize_rules` 的冒泡循环；有限证书 `rustBubbleKeys_eq_sortKeysExec_small` 保留为独立 `decide` 锚点；序列级对齐已登记为负结果 |
| WSPGaugeRowSort | `sortLayer_sorted` ★ / `sortLayer_eq_applySwaps` ★ / `structuralRulesFor_target_sorted` ★ / `normalizeRulesStateful_forward_eq` ★ | **行键字典序 + 具体排序排列 + 状态依赖多层规则表**：`RowKeyLe` / `rowKeyLeBool` 把 `row_key` 的字典序做成 choice-free 比较器（`rowKeyLe_refl` / `rowKeyLe_trans` / `rowKeyLe_total`）；`rowOrder` 用 `List.mergeSort` 排列 `range rows`，`sortLayer` 同步重排 `w` / `b` / `s`，`sortLayer_sorted` 证 `SortedRowKeys`；`sortSwaps` / `sortLayer_eq_applySwaps` 把排列实现成具体相邻换位序列；`normalizeRuleListStateful_layers` 证状态依赖规则表执行后的层表精确等于语义 `normalizeLayersStateful`，`normalizeRuleListStateful_safeL` 证整体安全，`normalizeRulesStateful_forward_eq` 证整网前向不变 | 对应 Rust `normalize_rules` 的行键排序、状态依赖 `swaps`、`normalize_rule` 的 `Seq` 折叠与 `normalize_sorts_hidden_rows_and_flips_first_nonzero`；`applySwaps_eq_sortLayer_of_sorted` 已证任意有序整行换位结果等于 `sortLayer`，逐 pass 序列见 `WSPGaugeBubbleRust` |
| WSPGaugeNeg | `preAct_negateRow` / `Layer.act_negateRowAt` / `forward_negate_units_at` | 第 `i` 个单元整行取反 + 下一层第 `i` 列取反；任意前缀/后缀前向不变 | `NegateRow` |
| WSPGaugeDsl | `GaugeRule.forward_eq` / `apply_swap_swap_row` / `apply_setScale_setScale` | 结构级 gauge DSL：换位 / 取反 / `setScale` 的语义与组合；任意位置连换两次回原网，scale 后写覆盖先写 | `forward_swap_units_at` / `forward_swap_units_row_at` / `forward_negate_units_at` |
| WSPCanonicalKey | `KeyLt.append_of_length_eq` ★ / `layer_filter_excludes_candidate` / `levelwise_argmin_not_beaten` / `layerwise_argmin_is_global_min` / `exists_global_minimum` / `first_row_filter_excludes_candidate` / `layer_lower_bound_excludes_candidate` | **等长层键严格更小 ⇒ 拼上任意后缀仍更小**：层键更大的候选不可能成为全局最小元（`canonicalize` 逐层过滤的根据）；`append_same_left` 另证层键相等时先后由后缀决定，并列候选必须全部保留；`append_same_right` 证等长键拼上相同后缀不改变序（尾部恒定 ⇒ 比较只看前缀），Rust 锚点 `layer_key_tail_is_constant_for_normalized_networks` 核对前提；`equal_length_is_necessary` 给等长前提不可去的反例；`KeyLengthShape` + 五条 `*_keyShape`（含 `Layer.swapColsAtAdj_keyShape`）证行/列换位与取反保住行长之和与偏置长度，等长前提不再是假设；`KeyLt.trichotomy_total` 给无长度前提的三分，取最小不再要求所有整键等长；`first_row_filter_excludes_candidate` 把同一论证下推到首行：首行行键更大的候选整层丢掉（Rust 预筛的根据）；`layer_lower_bound_excludes_candidate` 证层内下界：`best` 严格小于本层候选键的下界时该层没有候选能打败 `best`（`min_layer_key` 剪枝的根据）；`levelwise_argmin_not_beaten` 把结论推到整条 DFS 链；`ChoicesOf` / `LayerwiseArgmin` 把任意完整路径与逐层 argmin 分开，`layerwise_argmin_is_global_min` 证逐层 argmin 的拼接不被任意 `ChoicesOf` 路径严格击败，`exists_layerwise_argmin` / `exists_global_minimum` 证前提对任意非空等长层栈可构造；`exists_argmin` / `searchOk_singleton` 证 argmin 必存在、过滤不剪空；`dedupBySub_lower_bound` 证兄弟去重（按子树键保留首次出现）不改变任何下界与最小元 | `gauge::canonicalize` 的层内最小键过滤、首行行键预筛、层内下界剪枝、兄弟去重与递归搜索 |
| WSPBudget | `walk_contract` ★ / `walk_keys` / `walk_short_fails` / `walk_complete` | **预算只决定报错还是返回**：抽象搜索树上带 fuel 的 DFS，成功 ⇔ 燃料够且返回的键表恰为全部叶子键；燃料不足一定 `none`（不半途而废），燃料够一定成功（不假报错），多给燃料不改变结果 | `MAX_SEARCH_NODES` 节点预算的语义（`canonicalize` 的 `stats.nodes`） |
| WSPBudgetPair | `walk_contract` ★ / `walk_bounds` / `walk_short_fails` / `walk_complete` | **两条预算的联合契约**：内部节点带本层候选数当扫描代价、叶子零代价，DFS 同时扣节点与扫描；成功 ⇔ 两条预算都不低于树的总量且返回的键表恰为全部叶子键；成功自带两条预算证书，任一不足只能报错，两够必成功 | `MAX_SEARCH_NODES` + `MAX_SCAN_WORK` 的语义（`canonicalize` 的 `stats.nodes` / `stats.scanned`），Rust 锚点 `bounded_success_returns_the_unbounded_result` |
| WSPVectorsGen | `refXor_case_*` / `refMixed_case_*`（36 条） | 主库 `Net::forward` 全域实测向量，Lean 侧 `by decide` 重算 | `examples/lean_vectors.rs` |
| WSPVerify | `allInputs_length_eq` | 域大小恰好 `3^n`——`certify` 的穷举代价就是这个数 | `certify` |
| WSPVerify | `mem_allInputs` / `allInputs_length` | `allInputs n` 的成员判定恰好是「长度 = n」：域是**全的**，没有漏掉的输入 | `3^n` 输入域 |
| WSPVerify | `exact_iff` / `exactOn_iff` | **Bool 穷举判定 = 域上的全称命题**（`true ↔ ∀ x ∈ domain, f x = g x`） | `certify` / `verify` |
| WSPVerify | `exact_allInputs` ★ | **有界穷举 ⇒ 任意宽度 `n` 的输入逐位相等**（不止枚举到的那几个） | `verify --exact` |
| WSPVerify | `bounded_not_global` ★ | **有界等价推不出全域等价**：两台只差超域宽权重的网络逐位不同 | 负结果：宽度前提不可省 |
| WSPPack | `unpackTrits_packTrits` / `pack4_lt` | 2-bit 打包往返（含非 4 倍数）；打包结果不溢出 `u8` | `wsp2/bytes.rs::pack_trits` |
| WSPWire | `decLayer_encLayer` / `decLayers_flatMap` / `decFile_encFile` / `toWsp2_encFile` / `encFile_xorFile` / `decFile_biasFFile` / `toWsp2_biasFFile` / `toWsp2_residualFile` | 真实 WSP2 v2/v1 布局（v2 flags 仅 bit0 `bias_f32`，无 `resid` 位；`WLayer.resid` 为真时 `toWsp2` 返回 `none`）；2-bit 打包、FNV、分配护栏、版本/层数/尾部与跨层形状；模型独立算出的 49 字节 v2 = `to_wsp2` 实测输出；`Wsp2WireVectors` 4 条编码 + 30 条解码用 `wire_encode_agree` / `wire_decode_agree` 逐例 `decide` | `wsp2.rs` / `wsp2/bytes.rs` / `wsp2/write.rs` |
| WSPWire | `decFile_bad_checksum` / `decFile_bad_magic` / `decFile_bad_version` / `decFile_illShaped` / `encLayerCheck_ok` | 负结果：校验和、magic、版本（v0/v3 等）、跨层形状任一不对都拒绝；未知 flags、非法 scale/bias/trit、截断与尾部多余字节均拒绝 | `Error` |
| WSPPatchTx | `undo_applyAux` / `run_rolled_back_final` / `patch_must_touch_diff` | 日志精确回滚、回滚后状态严格等于执行前、diff 必要性 | `edit.rs` |
| WSPChecksum | `encFile_injective` / `fnv_ne_of_single_byte` / `fnv_not_injective` | 编码单射、单字节敏感性；负结果：FNV-1a 64 不是单射 | `to_wsp2` / `fnv` |
| WSPDiff | `diff_spec` / `diffFrom_eq_nil_iff` | diff 充分性（施加 diff 一定到位）与空补丁判定 | `Patch::diff` |
| WSPPatchDsl | `apply_eq_applyAux_patch` / `apply_write_same` / `apply_write_get?_ne` / `apply_diffTo` | 逐点 edit DSL：`nop` / `write` / `diffTo` / `seq`；同值保持、单坐标 frame、精确 diff、组合语义 | `WSPPatchTx` / `WSPDiff` |
| WSPRepair | `layerAt_sound` / `layerAt_complete` / `search_minimal_all` | BFS 逐层不漏解；候选集为全部单点编辑时给全域最小 | `repair.rs::bfs` |
| WSPRepairDedup | `anyGoal_dedupLayer` / `searchDedup_eq` / `noninjective_key_dedup_loses_goal` | 精确键逐层去重保持层内解存在性与首次命中深度；常量键反例说明非单射会丢解 | `repair.rs::bfs` 的 `visited` |
| WSPNetReadout | `readout_two` / `signQ_neg_scale_flips` / `checkedReadout_two` | f32 读数分支（raw / sign / raw_trit）与正 scale guard；负 scale 翻转符号反例 | `net.rs::readout` |
| WSPNetStateKey | `keyNetTuple_inj` / `distinct_states_distinct_bytes` / `keyNetBytes_eq_of_eq` | 无损状态键字段单射与字节布局；scale 不参与键 | `net/state.rs::state_key` |
| WSPRepairSearch | `sameCoord` / `patchSameCoord` / `applyEdit` / `candidates` / `scopedCandidates` / `sortR` / `keepOk` / `tritCount` / `repairModel` | **repair.rs 的搜索控制流**：`REdit` 覆盖搜索候选四种编辑（`SetTrit` / `SetBias` / `NegateRow` / `SwapRows`），`sameCoord` / `patchSameCoord` 对齐 `Edit::same_coord`（含 `SwapRows` 对称判等）；`applyEdit` 与 `NegateRow` / `SwapRows` 的切片翻转/交换对齐 `ops::apply_one`；`candidates` 严格按 trit `Neg→Zero→Pos` 过滤、逐行先 trit 后 bias、最后按行追加行级原语；`scopedCandidates` 保留 scope 顺序，`row_ops` 时按 `BTreeSet<(layer,row)>` 升序去重追加 `NegateRow` / 相邻 `SwapRows`；`ROpts` / `RProbe` 把 `RepairOptions` 与 Rust 真跑 `Oracle::loss` / `energy` 的探针表作为输入；`softplus` 已改为纯 f32 分段多项式（`softplus_reference`，无 libm），公式与逐位语义由 `WSPRepairCore` 独立建模，本模块仍按 `totalCmpKey` 复现 `f32::total_cmp` 的位模式全序，`sortR` 为稳定插入排序（对齐 `slice::sort_by`）；`repairModel` 覆盖 before_loss=0 的 keep 门、`max_edits=0`、`params ≤ 20 ∧ 3^params ≤ exhaustive_states` 的 BFS（visited / evaluated / 同坐标剪枝）、启发式半径 1 → 半径 2（预算跳过）、束搜索截断与 visited 去重、keep 拒绝、预算耗尽返回 `none`；`WspVectors` 的 `RepairSearchVectors` 段 18 条用例逐例 `decide`（覆盖 BFS 距离 1/2、阈值 27/26、启发式半径 1/2、skip pairs、束宽 1、深度 3、scope 顺序、`row_ops` 的 `NegateRow` / `SwapRows`、空 scope、初态精确 keep 正反、`max_edits=0`） | `repair.rs` 的 `repair` / `bfs` 与 `repair/options.rs` / `repair/scope.rs` 的候选与作用域；`repair/energy.rs` / `repair/softplus.rs` 由 `WSPRepairCore` 独立建模，搜索向量只把探针表当输入；精确键状态判等已由 `WSPNetStateKey` 覆盖 |
| WSPNetRest | `biasF32` / `layerScales` / `restoreBiasF32` / `residualF` / `isResidualF` / `checkedAreaF` / `forwardLayersF` / `forwardF` | **`net/{access,shape,residual}.rs` 与 `Net::forward` 残差跳连**：`restoreBiasF32` 直接覆盖 `bias_f32`；`checkedAreaF` 对齐 64 位 `checked_area`（零维 `empty`、乘积溢出 `overflow`、否则 `ok area`）；`forwardF` 按 `input.length == cols` 与 `resid` 分支走 `SkipConn.skipChecked`，长度不齐返回 `none`；`NetRestVectors` 段逐例对拍访问器、面积护栏与残差前向 | `net/access.rs` / `shape.rs` / `residual.rs`；未区分 `Error::Shape` 载荷 |
| WSPRepairCore | `defaultROpts` / `isGtTwenty` / `isLtNegTwenty` / `horner` / `softplusBits` / `softArg` / `addTerms` / `energyLoop` / `energyF` | **`repair/{options,softplus,energy}.rs` 独立模块模型**：`defaultROpts` 对齐 7 个默认字段；`softplusBits` 对齐 `> 20` 直通、`NaN` 规范 quiet NaN、`< -20` 取 0 与 `|x| ≤ 20` 三段 Horner 多项式（`[0,4]` 7 次、`[4,10]` 6 次、`[10,20]` 4 次，仅用 `f32Add` / `f32Mul`）；`softArg` 对齐 `Pos → -v` / `Neg → v` / `Zero → |v|`，`energyLoop` / `energyF` 对齐 `readout → 目标分支 → f32 顺序累加 → 10.0 × keep.loss`（`natToBits` 用 `roundDyad` 复现 `usize as f32`）；`RepairCoreVectors` 段逐例对拍（含边界输入） | 多项式与 Rust 同式的逐位可执行语义；近似误差（< 6e-5）不是形式化命题；`keep.loss` 失败路径以 `none` 表示 |
| WSPNetF32 | `withScalesF_some_iff` / `withBiasF32F_nil` / `withBiasF32F_cons` / `signF32_zero_iff` / `signF32_of_neg` / `signF32_of_pos` / `signF32_cases` / `permuteRowsF_output_layer` / `permuteRowsF_bad_layer` / `fnvBytes_append` | **net.rs 的 f32 读数层**：`Dyad` 精确二进有理数与 binary32 位解码 `decodeDyad`；`roundDyad` 按 round-to-nearest-ties-to-even（normal/subnormal/下溢/溢出/±0），`f32Mul` / `f32Add` 逐位建模 NaN 规范化（`0x7FC00000`）、`∞*0` / `∞-∞`、零符号与舍入；`rawRow` 严格按 `acc := f32(bias); acc += f32(w)*x; scale*acc` 顺序（不融合/不结合）；`readoutF` 对齐 `Net::readout`（单层直接 raw、多层首层 raw→sign→中间 activate→末层 raw_trit，不跳过残差——Rust 当前同实现）；`signF32` 对齐 `sign_f32`（NaN/±0→Zero、负号位含 -∞→False、+∞→True）；`withScalesF` / `withBiasF32F` 对齐 `with_scales` / `with_bias_f32` 接受条件与清空语义；`permuteRowsF` 对齐 `permute_rows` 的层越界/输出层拒绝/目标层或下一层残差跳连拒绝（`residBlocksPermute`）/perm 长度与去重及行列置换；`stateHash` 对齐 `state_hash`（FNV-1a 64，只覆盖层数/形状/resid/三值）；`WspVectors` 的 `NetF32Vectors` 段：21 条 scales、12 条 bias_f32、18 条 sign_f32 位模式、约 26 条 readout（含顺序舍入、subnormal、溢出、NaN、resid 被忽略）、13 条 permute（含 3 条残差拒绝）与 7 条 state_hash 分块证明逐例 `decide` | `net.rs` 的 `with_scales` / `with_bias_f32` / `readout` / `permute_rows` / `sign_f32` / `fnv` 与 `net/state.rs::state_hash`；`net/**` 的 access/residual 由 `WSPNetRest` 覆盖 |
| WSPRefactor | `mergeLayer_resid` / `splitLayer_join` / `splitLayer_join_total` | merge_vote 的 resid 保真；split→join 取回原层与末行总数检查 | `merge/vote.rs` / `artifact_shard` |
| WSPAudit | 追加不变量 / 单字节篡改拒绝 / `reseal_any` / `substitution_undetected` | 审计链正结果与两条负结果 | `audit.rs` |
| WSPSkip | `zero_layer_skip_identity` / `addSign_neg_self` / `skip_single_row_abstains` / `plain_negate_row_invariant` / `skip_negate_row_breaks` | 零层残差跳连是恒等（`y = sign(act + x)`）；2 层 1×1 最小反例：无跳连时整行取反是 gauge 的，开跳连后把输出从 `0` 变成 `-1` | `skip` 语义；Rust 锚点 `crates/trit-wspace/tests/residual_gauge.rs` |
| WSPSkipScale | `skip_act_scale_indep` / `skipNet_forward_scale_indep` / `resid2x2_setScale_anchor` | **跳连下改 scale 不改变三值前向**（与 `NegateRow` 在跳连下**会**改变前向相对）：`skip_act_scale_indep` 是层级定义等价（`rfl`，零公理）；`skipNet_forward_scale_indep` 是网络级一般定理（任意层、任意 scale、任意输入、任意层数），公理面 `[propext]`；`resid2x2_setScale_anchor` 是 2×2 跳连网的实跑锚点 | `net.rs::set_scale` / `net/residual.rs`；Rust 锚点 `crates/trit-wspace/tests/resid_gauge.rs::set_scale_on_residual_layer_still_allowed` 与 `tests/resid_gauge_scale.rs` |
| TritMDDPackRefines | `binary_digit_unknown` / `exists_digit_of_legal` / `legal_of_digit` / `ternary_index_inj` / `digit_injective` / `valueOf_binary_not_unknown` / `valueOf_binary_mod_radix` / `valueOf_ternary_mod_radix` / `levelRadix_all_ternary` / `levelRadix_binary_lt` / `radix_binary_ne_ternary` | **混合基数打包的二值保护**：`Unknown` 装不进二值槽位（`binary_digit_unknown` / `legal_of_digit` / `valueOf_binary_not_unknown`）；槽位编号单射（`digit_injective` / `ternary_index_inj`）；**域大小是各槽位基数之积而非 `3^n`**（`levelRadix_all_ternary` 给全三值时的 `3^n`，`levelRadix_binary_lt` 给含二值位时严格小于 `3^n`） | `crates/trit-mdd/src/domain.rs`；Rust 锚点 `crates/trit-mdd/tests/packing_domain.rs` |
| MvChainRefines | `luk_le` / `luk_gt` / `lukasiewicz_assoc` / `minimum_assoc` / `minimum_adjunction` / `lukasiewicz_adjunction` / `lukasiewicz_dual` / `drastic_no_residuum` / `residuum_le` / `residuum_nonneg` / `lukasiewicz_le` / `lukasiewicz_nonneg` / `lukasiewicz_top` / `lukasiewicz_comm` | **有限 Łukasiewicz 链的 t-norm 与伴随律**：Łukasiewicz／Minimum t-norm 在**任意 n** 上结合（`lukasiewicz_assoc` / `minimum_assoc`）；MV 蕴含的定义性性质——伴随律 `t(x,y) ≤ z ⟺ y ≤ R(x,z)`（`lukasiewicz_adjunction` / `minimum_adjunction`）；对偶律 `t_conorm = n - t(n-x, n-y)`；Drastic 无 residuum（零公理） | `crates/trit-mv/src/lib.rs`；Rust 锚点 `crates/trit-mv/tests/mv_chain_anchor.rs` |
| WSPLogic | `atLeastTwoOnes_net_eq_dfa` / `atLeastTwoOnes_traces` | L-C/L-D 最小锚点（声明域 `allWords 3`，15 个串） | `cases.rs::at_least_two_ones` |
| WSPLogic | `atLeastTwoOnes_hidden_not_injective` | 负结果：15 个串只有 8 类 hidden，L-D 是商映射 | `--trace` |
| WSPLogicXor | `xor_net_eq_dfa` / `xor_net_eq_lang` / `xor_tailPre_eq_program` | 第二案例 2-bit parity 的 L-C/L-D，独立于 benchmark 编译网络 | `program_xor.rs` |
| WSPLogicCompile | `parityNet3_eq_dfa` / `mod3Net3_eq_dfa` / `parityNet3_state_trace` | `compile.rs` 模型的 benchmark 编译网络 L-C/L-D（`max_len=3`） | `compile.rs` |
| WSPLogicCell | `parityCell_step` / `parityCell_trace` / `runCellVals_eq` | `compile_cell` + `recurrent` 的 cell 单步、串行轨迹与任意合法符号序列 | `compile.rs::compile_cell` |
| WSPLogicCell | `stateBits_inj` / `runCellAux_length` / `runCellTrace_length` / `stepVals_length` / `runCellVals_length` | **L-D 结构锚点**：one-hot 不合并界内状态；轨迹长度恰好等于步数/符号数 | `recurrent.rs::run` |
| WSPLogicCellWords | `encode3_eq_symbolsOf` / `parityCell_trace_any` / `runCellSymbols_length` | 实际 `encode3` 串的逐位置桥；任意 `w`/`n` 的轨迹；符号轨迹长度 = 符号数 | `compile.rs::encode3` |
| WSPLogicCellAccept | `parityCell_accept_any` / `mod3Cell_accept_any` / `nonSelfFalseDfa_unknown_ne` / `nonSelfFalseDfa_unknown_run3_ne` / `nonSelfFalseDfa_unknown_run_ne` | 任意三值输入的接受桥（两夹具）；负结果：`False` 非自环时 `Unknown` 不等价（单步 + 任意 `n > 0` 全 `Unknown` 族） | `recurrent.rs::run` |
| WSPLogicCellAny | `cell_step_any` / `runCellSymbols_any` / `runCellTrace_any` | 任意 DFA 的 `compile_cell` 单步；`start` 界内 + 状态闭合下的任意长度轨迹 | `compile.rs::compile_cell` |
| WSPLogicCellAccept | `stepVals_append` / `runCellSymbols_append` | **轨迹可切分（L-D）**：状态序列/轨迹按前缀切开，后缀从前缀末状态 `lastStep` / `runCellLast` 继续 | `recurrent.rs::run` |
| WSPLogicCellAny | `runCellSymbols_intervene` | **中间状态干预（L-D）**：把 cell 状态重置为任意 `q` 的 one-hot，前缀不变，后缀 = 从 `q` 出发的 DFA 状态序列 | `recurrent.rs::run` |
| WSPLogicCellAny | `runCellAccept_any` / `runCellAccept_any_binary` / `runCellAccept_any_selfFalse` | 任意 DFA 的接受桥：`hstep` 版；二值输入去掉 `hstep`；`False` 自环版覆盖 `Unknown`；均需 `d.start = 0`（显式 `Dfa.run` 从 `d.start` 起步） | `recurrent.rs::run` |
| WSPLogic | `Dfa.WF` / `Dfa.step3_lt_of_wf` | **状态闭合良构性**：起始状态界内 + 每个状态两个转移目标界内 ⇒ `step3` 仍界内；`delta` 越界默认自环 | `Dfa` |
| WSPLogicCompile | `parityDfa_wf` / `mod3Dfa_wf` | 两个既有夹具确实满足 `Dfa.WF`（不是假设） | `compile.rs` |
| WSPLogicCompile | `prefixDfa_wf` / `fromAccepts_wf` | `Dfa.WF` 的来源：`dfa.rs::from_accepts` 的前缀树模型（`pre`/`dead`/`false` 接受态）必良构；choice-free | `dfa.rs::from_accepts` |
| WSPLogicCompile | `prefixDfa_delta_getD` / `prefixDfa_accept_getD` / `fromAccepts_accept` | **精确表读数**：单行转移 = 两个子前缀查询；`accept[prefixIndex pre w] = accepts w`；`idxOf_lt_length_of_mem` 是 choice-free 的命中下标界 | `dfa.rs::from_accepts` |
| WSPLogicCompile | `fromAccepts_run_eq` / `fromAccepts_step_eq` / `fromAccepts_foldl_eq` | **整串 run 等价**：声明域 `allWords maxLen` 上 `(fromAccepts maxLen accepts).run w = accepts w`；`allWords_prefix_closed` 供给 fold 的前缀闭包；仍是模型级，不是 Rust `HashMap` 源码级 refinement | `dfa.rs::from_accepts` |
| WSPLogicCompile | `fromAccepts_program_exists` | **L-C 存在性**：对任意接受谓词和任意声明域长度，存在良构显式 DFA 程序 `P`，在 `allWords maxLen` 上逐串等于谓词 | `dfa.rs::from_accepts` |
| WSPLogicCellAny | `cell_LC_program_exists` | **L-C cell 侧**：任意良构 DFA、任意 `max_len`（含 `0`）、任意二值输入，存在同一个良构显式程序 `P = { d with start := 0 }`，使 `runCellAccept d w m = P.run (w.take m)` | `recurrent.rs::run` |
| WSPLogicCellAny | `cell_LC_program_exists_selfFalse` / `cell_LC_program_exists_hstep` | **L-C 三值版**：`delta[q][0] = q` 或显式 `hstep` 下，同一存在命题覆盖任意三值输入（含 `Unknown`），仍覆盖全部 `max_len` | `recurrent.rs::run` |
| WSPLogicCompile | `fromAccepts_run_outside_counterexample` | **负结果**：`maxLen=0`、`w=[True]` 在声明域外，`run` 落 `dead` 为 `false`，`acceptsAll` 为 `true`；域外等价不成立 | `dfa.rs::from_accepts` |
| WSPLogicCellAny | `runCellAccept_any_binary_wf` ★ / `runCellAccept_any_selfFalse_wf` / `runCellAccept_any_wf` | 良构版接受桥：`Dfa.WF` 消掉 `hstart`/`hcl`；二值输入无需 `hstep`，三值自环 DFA 走 `hfalse`；另需 `d.start = 0` | `recurrent.rs::run` |
| WSPLogicCellAny | `runCellAccept_any_binary_wf_normalized` / `runCellAccept_any_wf_normalized` / `runCellAccept_any_selfFalse_wf_normalized` | **起点归一化桥**：任意良构 `d` 的 cell 接受 = `{ d with start := 0 }.run (w.take (n+1))`；不再要求原 `d.start = 0` | `recurrent.rs::run` |
| WSPLogicCellAny | `runCellAccept_zero` / `runCellAccept_zero_eq_run` / `runCellAccept_zero_normalized` / `acceptingStartDfa_zero` | **0 步桥**：`runCellAccept d w 0` 读 `stateBits d.accept.length 0`；`Dfa.WF` + `d.start = 0` 时等于 `d.run (w.take 0)`；`runCellAccept_zero_normalized` 对任意状态数非空的 `d` 把目标换成 `{ d with start := 0 }.run` | `recurrent.rs::run` |
| WSPLogicCell | `runCellAccept_start_irrel` | **起点无关性**：改变 `d.start` 不改变 `runCellAccept` 的读数；cell 侧只依赖状态数、接受表与 delta，与 Rust 忽略 `Dfa.start` 一致 | `recurrent.rs::run` |
| WSPLogicCellRefine | `genericCellWeights` | 固定 4 状态 DFA 的 `compileCell` 权重逐位锚点：176 个整数，Rust `wsp_weights.rs` 断言同一串 | `compile.rs::compile_cell` |
| WSPLogicCompileAny | `compile_layers_eq` / `compileInit_act` / `compileAnd_act` / `compileOr_act` / `compileOut_act` | **通用 `compile` 层不变式**：任意良构 DFA、任意 `max_len`，init/AND/OR/out 四类层都精确保持 `compileLane`（状态 one-hot ++ 输入 ++ 常量） | `compile.rs::compile` |
| WSPLogicCompileAny | `compile_steps_lane` / `compile_forward_eq` / `compile_run_eq` | **整网 L-C 主体**：走任意 `n ≤ max_len` 步后的 lane = DFA 前 `n` 步状态；整网输出 = `[d.run (w.take maxLen)]`；布尔读数相等 | `compile.rs::compile` |
| WSPLogicCompileAny | `compile_LC_program_exists` | **L-C 存在形式**：任意良构 `d`、任意 `max_len`，存在良构显式程序 `P`，在 `allWords maxLen` 上 `compileRun d maxLen w = P.run w` | `compile.rs::compile` + `dfa.rs::from_accepts` |
| WSPLogicCompileAny | `compile_steps_lane_read` / `compile_suffix_lane` / `compile_suffix_forward` | **L-D 三件套**：任意前缀 lane 可读；任意 `start ≤ max_len` 重置为任意 `q < k` 后，剩余层输出 = 显式 `runFrom q` 在剩余串上的判决（可干预、可承重） | `compile.rs::compile` |
| WSPLogicCompileAny | `compile_ignores_suffix` | **负结果（长度边界）**：`max_len ≤ w.length` 时追加任意后缀不改变输出；`compile` 只读前 `max_len` 个符号，不是任意长度 DFA | `compile.rs::compile` |
| WSPLogicCompileAny | `compile_zero_init_cols` | **负结果（模型/实现分界）**：Lean `max_len=0` 仍构造 0 列层；Rust `Layer::new` 拒绝零列，所以实现侧权重检查从 `max_len=1` 起 | `compile.rs::compile` |
| WSPLogicCompileExtract | `readStart` / `readAccept` / `readTarget` / `readDfa` | **权重读回**：只读 init / OR / out 三层的偏置与第 0 行/第 `k` 行，恢复起点、接受集和 `k` 行转移表 | `compile.rs::compile` |
| WSPLogicCompileExtract | `readDfa_compile` / `extractDfa_compile` / `extractDfa_compile_exact` | 读回 `compile d maxLen` = 源 `d` 的归一化版本：起点/接受集逐项相等，缺失 `delta` 补成 `step3 q 0/1`；若 `delta` 已给满 `k` 行则精确等于 `d` | `compile.rs::compile` |
| WSPLogicCompileExtract | `readDfa_wf` / `readDfa_run_eq` / `extractDfa_wf` / `extractDfa_run_eq` | 读回结果良构；任意二值输入串上 `run` 与源 DFA 一致 | `compile.rs::compile` |

WSP 三条的读法：`signOf_mul_pos` + `act_scale_indep` 合起来是规范自由度 1
（scale 只在 f32 读数里起作用）；`forward_swap_units` 是自由度 2 的可执行版，
它证明的是「两台权重逐位不同的网络可以是同一台函数」——所以 `merge` 得先消置换、
`Oracle` 得按行为判等；`refXor/refMixed_*` 是语义模型与主库实现的对拍面，
主库前向一改，`scripts/wsp_lean_align.py` 判红。

WSPVerify 回答的是另一类问题：「`certify` 打出 `certified=true` 到底证明了什么」。
`exact_allInputs` 说它等于**该宽度下所有输入**成立（不是抽样通过），
`bounded_not_global` 说它**不等于**所有宽度成立——所以 `verify` 的结论必须带宽度。
三条主定理的 `#print axioms` 都是 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.1 状态闭合：从假设到 DFA 良构性定理（2026-12-09）

`Dfa.WF d` 的定义只有两条：`d.start < d.accept.length`，且每个
`q < d.accept.length` 的两个 `delta` 目标都在界内。`delta` 的越界默认值是
自环 `(q,q)`，所以“没有显式 delta”的状态本身不破坏良构性。
`Dfa.step3_lt_of_wf` 直接给出任意 `Fin 3` 的 `step3` 仍落在状态数内；
`parityDfa_wf` / `mod3Dfa_wf` 证明 benchmark 的两个既有夹具确实良构，
不是把闭合当假设。`Dfa.WF` 的来源也接到了 `dfa.rs::from_accepts` 的 Lean 前缀树模型：
`prefixDfa` 用 `pre`/`dead`/`pre.map accepts ++ [false]` 复刻构造，`prefixDfa_delta_bound`
给出每个子前缀下标或 `dead` 的界，`fromAccepts_wf` 证明 `fromAccepts len accepts`
必满足 `Dfa.WF`；`prefixIndex_lt_length_succ` 是自定义的 choice-free 下标界，
`prefixIndex_eq_idxOf_of_mem` / `prefixIndex_eq_length_of_not_mem` 钉住
“命中 = `idxOf`、缺失 = `dead`”的查询语义。这是**模型级**来源，不是 Rust 源码级 refinement。

同一节还补了**表读数精确性**：`prefixDfa_delta_getD` 把 `q < pre.length` 的单行转移
展开成 `pre[q]` 的两个子前缀查询；`prefixDfa_accept_getD` 证明 `w ∈ pre` 时
`accept[prefixIndex pre w] = accepts w`；`fromAccepts_accept` 把它限制到声明域
`allWords maxLen`。`idxOf_lt_length_of_mem` 用 choice-free 的
`List.findIdx_lt_length_of_exists` 替换会带 `Classical.choice` 的
`List.idxOf_lt_length_iff`。这些表读数现在接到整串 `run`：`fromAccepts_step_eq`
证明一步后的状态就是 `p ++ [b]` 的前缀下标，`fromAccepts_foldl_eq` 把它沿后缀
归纳，`fromAccepts_run_eq` 于是给出声明域上的
`(fromAccepts maxLen accepts).run w = accepts w`（`w ∈ allWords maxLen`）。
`allWords_prefix_closed` 是 fold 所需的前缀闭包；`idxOf_append_of_mem_left` 是
choice-free 的 `idxOf` 追加引理，用来证明空串下标为 `0`。边界：仍只在声明域内、
二值输入；不是 Rust `HashMap` 源码级 refinement，也不覆盖域外输入。
域外还有负结果 `fromAccepts_run_outside_counterexample`：`maxLen=0`、`w=[True]`
会落到 `dead`，`run` 为 `false` 而 `acceptsAll` 为 `true`。
`fromAccepts_program_exists` 把上述逐点等式抬成 L-C 的存在形式：对任意接受谓词，
存在一个良构显式 DFA 程序 `P`，在 `allWords maxLen` 上逐串等于谓词。

轨迹结构补了两条 L-D 锚点：`stepVals_append` 与 `runCellSymbols_append` 把状态序列/
cell 轨迹按前缀切开，后缀从前缀末状态 `lastStep` / `runCellLast` 继续；
`runCellSymbols_intervene` 进一步给出**中间状态干预**：把 cell 状态重置为任意状态
`q` 的 one-hot 后，前缀轨迹不变，后缀等于从 `q` 出发的显式 DFA 状态序列。因此中间
状态不只是可读的，还是可承重的切点；但这仍是 `compileCell` 模型层，不是 Rust
`recurrent::run` 的源码级 refinement。轨迹还核对了长度与编码：`runCellTrace_length`
证明 `runCellTrace` 长度恰好是 `maxLen`，`runCellSymbols_length` / `stepVals_length` /
`runCellVals_length` 证明符号级轨迹与状态序列长度都等于符号数；`stateBits_inj` 证明
界内不同状态的 one-hot 不会相同，所以中间状态没有被编码合并。

固定夹具的权重面也补了一条可复算锚点：`WSPLogicCellRefine.genericDfa` 是与 Rust
`wsp_tests.rs` 同构的 4 状态手写 DFA；`cellWeights` 按 `rows, cols, 行主序权重, 偏置`
平铺 `compileCell` 的两层，`genericCellWeights` 用 `decide` 证出 176 个整数与 Rust
`compile_cell` 在同一夹具上的输出逐位相等；Rust 端 `wsp_weights.rs` 断言同一串。
这把「同构造」升级成「固定夹具逐位相等」，但**仍不是任意 DFA/任意 `max_len` 的
refinement 定理**；`Layer.s` 不入锚点，因为它不参与三值行为（`Layer.act_scale_indep`）。

接受桥的当前口径：

- `runCellAccept_any_binary_wf`：`Dfa.WF` + `d.start = 0` + 二值输入（每个 `t` 是
  `False` 或 `True`）⇒ `runCellAccept d w (n+1) = d.run (w.take (n+1))`，
  **不需要 `hstep`**；这是实际 DFA 输入域上最干净的 L-C 桥。
- `runCellAccept_any_selfFalse_wf`：`Dfa.WF` + `d.start = 0` + 所有状态
  `delta[q][0] = q` ⇒ 任意三值输入（含 `Unknown`）也满足同一等式；parity/mod3 是实例。
- `runCellAccept_any_wf`：`Dfa.WF` + `d.start = 0` + 显式 `hstep`
  （`d.step q t = d.step3 q (symbolValue t)`）⇒ 任意三值输入。
- 三个桥都覆盖 `n+1` 步（至少 1 步；`n` 任意）；`runCellTrace` 已固定从状态 0
  初始化，与 Rust `initial_state(k)` 一致；`d.start = 0` 是显式 `Dfa.run` 的起点条件。
  0 步已单独补桥：`runCellAccept_zero` 读 `stateBits d.accept.length 0`，
  `Dfa.WF` + `d.start = 0` 时 `runCellAccept_zero_eq_run` 给出
  `runCellAccept d w 0 = d.run (w.take 0)`，`acceptingStartDfa_zero` 是具体实例；
  `runCellAccept_zero_normalized` 另对任意状态数非空的 `d` 给出
  `runCellAccept d w 0 = { d with start := 0 }.run (w.take 0)`。`runCellAccept_start_irrel`
  另证 cell 侧接受完全不读 `d.start`，与 Rust 忽略 `Dfa.start` 一致。它们也都不是 Lean 模型 = Rust `compile_cell` 的 refinement。
- 起点归一化：`runCellAccept_any_binary_wf_normalized` /
  `runCellAccept_any_wf_normalized` / `runCellAccept_any_selfFalse_wf_normalized`
  把目标改成 `{ d with start := 0 }.run (w.take (n+1))`，因此任意良构 `d` 都不再需要
  原 `d.start = 0`；`Dfa.wf_setStart0` 保证改起点后仍良构。
- L-C 存在形式：`cell_LC_program_exists` 对任意良构 `d` 给出一个统一的良构程序
  `P = { d with start := 0 }`，使**所有** `max_len`（含 `0`）和所有二值 `w` 都满足
  `runCellAccept d w m = P.run (w.take m)`；这把 0 步桥与 `n+1` 步归一化桥合并成一个
  论文判据式的存在命题。
- L-C 三值版：`cell_LC_program_exists_selfFalse` 在 `delta[q][0] = q` 下把同一存在命题
  扩到任意三值输入（含 `Unknown`）；`cell_LC_program_exists_hstep` 用显式 `hstep`
  覆盖更一般的三值情形。两者都不再要求二值 `w`，仍覆盖全部 `max_len`。

仍未闭合的边界：`False` 分支非自环的 DFA 上，`Unknown` 会落到
`delta[q][0]` 而不是 `step3` 的自环；`nonSelfFalseDfa_unknown_ne` 是单步反例，
`nonSelfFalseDfa_unknown_run_ne` 把同一反例扩到任意 `n > 0` 个 `Unknown` 的整串
（`nonSelfFalseDfa_unknown_run3_ne` 是 `n = 3` 的特例）。

### 6.2 任意 DFA / 任意 `max_len` 的 `compile` L-C/L-D（2026-12-09）

`WSPLogicCompileAny` 把 `WSPLogicCompile` 的固定夹具推广到**任意良构 DFA** 和
**任意 `max_len`**。第一步是把 `compile` 的层表拆成可归纳形状：
`compile_layers_eq` 证明层表就是 `init :: 每步 [AND, OR] ++ out`，于是“前 `n` 步”
和“从第 `start` 步起”都能用 `forwardLayers_append` 切开。

逐层不变式是 `compileLane d maxLen q w = stateBits q ++ encode3 w maxLen ++ 常量真`：
`compileInit_act` 从 `encode3 w maxLen` 读出 `d.start` 的 one-hot；
`compileAnd_act` 把状态 one-hot 与符号位做 AND，得到单点
`stateBits` 维度里的 one-hot；`compileOr_act` 再按 `delta` 把它推进到下一状态；
`compileOut_act` 只读最终状态并输出接受真值。四类层的点积和都拆成状态段/输入直通段/
常量段三支，`compileInit_act` / `compileAnd_act` / `compileOr_act` / `compileOut_act`
的 `#print axioms` 都是 `[propext, Quot.sound]`，无 `Classical.choice`、无 `sorry`。

整网结果是 `compile_forward_eq`：
`Net.forward (compile d maxLen) (encode3 w maxLen) = [if d.run (w.take maxLen) then .True else .False]`，
`compile_run_eq` 把它折成布尔读数 `compileRun d maxLen w = d.run (w.take maxLen)`
（二值 `w`）。L-C 的存在形式由 `compile_LC_program_exists` 给出：`P` 取
`fromAccepts maxLen (fun u => d.run u)`，用 `fromAccepts_wf` 保证良构、
`fromAccepts_run_eq` 保证声明域逐串相等；因此对任意良构 `d`、任意 `max_len`
（模型层），存在显式程序在 `allWords maxLen` 上与 `compile` 读数一致。注意 `compile`
自身读的是 `w.take maxLen`，所以 L-C 的声明域正是 `allWords maxLen`。

L-D 由三段组成。`compile_steps_lane_read` 证任意 `n ≤ max_len` 的前缀 lane 等于
`compileLane d maxLen (d.stateOf (w.take n)) w`，即每个中间状态都可读。
`compile_suffix_lane` 把“从第 `start` 步起”的剩余层拆出来；`compile_suffix_forward`
进一步允许在 `start` 处把状态**重置为任意 `q < k`**，剩余层输出等于显式
`runFrom q ((w.drop start).take (maxLen - start))` 的判决。这说明中间状态不只是可读，
还是可干预、可承重的切点：前缀改变不影响后缀层的语义，后缀结果完全由重置状态和
剩余串决定。

边界负结果是 `compile_ignores_suffix`：当 `max_len ≤ w.length` 时，
`compileRun d maxLen (w ++ extra) = compileRun d maxLen w`。也就是说 `compile`
只读前 `max_len` 个符号，追加后缀不改变输出；它**不是**任意长度 DFA，
`max_len` 之外的输入必须由外层显式处理。另一个边角是 `compile_zero_init_cols`：
Lean 在 `max_len=0` 仍构造 0 列层，但 Rust `Layer::new` 拒绝零列，
`compile.rs::compile` 对 `max_len=0` 返回 `Err`，所以 Rust 侧权重检查从
`max_len=1` 起。这仍是 `compile` 模型层；Rust 侧另有
`scripts/wsp_compile_refine.py` 的逐实例权重差分（全部 1/2 状态 DFA ×
`max_len 1..=3` 有界穷举 + 固定种子 3..8 状态随机 DFA，550 个
DFA×`max_len`、703818 个整数逐位一致），但它不是“任意 DFA 的源码级
refinement 定理”；固定 4 状态 DFA 的 176 个整数锚点仍保留。`--corpus`
可传入任意自备 DFA 语料做同一对拍。

### 6.3 从 `compile` 权重读回 DFA（2026-12-09）

`WSPLogicCompileExtract` 补的是 `compile` 的反方向。它不重新训练、不拟合，只按
`compile` 自己写下的权重位置读数：`readStart` 在 init 层偏置前 `k` 行找唯一
`.True`；`readAccept` 读 out 层第 0 行前 `k` 列；`readTarget` 在 OR 层前 `k` 行
找第 `s = q*3+a` 列为 `.True` 的行号。`readDfa` 把三者拼成 `Dfa`，
`extractDfa d maxLen` 是只给源 `d` 和 `maxLen` 的入口。

主定理 `readDfa_compile` / `extractDfa_compile` 的结论不是 `= d`，而是
`= { d with delta := normalizedDelta d }`：起点、接受集逐项相等，`delta` 的每个
状态 `q` 取 `(d.step3 q 0, d.step3 q 1)`。这是 `Dfa.WF` 的口径决定的——
`WF` 不要求 `delta.length = accept.length`，缺失项在原 `Dfa.step` 里本来就是
自环 `(q,q)`，所以读回只能恢复到语义等价的归一化转移表。对每个显式给了
`delta` 的 `d`，归一化版本与原表逐项相同；没有显式 `delta` 的状态则补自环。
若 `d.delta.length = d.accept.length`（每行都显式给满），
`extractDfa_compile_exact` 直接给 `extractDfa d maxLen = d`。

`readDfa_wf` / `extractDfa_wf` 证明读回结果仍良构；`readDfa_run_eq` /
`extractDfa_run_eq` 证明在任意二值输入串（`False`/`True`，不含 `Zero`）上
`(extractDfa d maxLen).run w = d.run w`。`readDfa_run_eq` 不需要 `w.length ≤ maxLen`：
读回的是 DFA 本身，不是展开网的前向；`compile` 自身仍只吃 `w.take maxLen`。

边界要说清：第一，`k` 由 `d.accept.length` 传入，不由层表形状反推；当前没有
`Net → Option Dfa` 的整网自动识别。第二，`maxLen=0` 时 `compile` 只有 init/out
两层、没有 OR 层；`readDfa` 仍可在分解出的 `compileOr` 子层上构造，但
`extractDfa d 0` 读的是分解函数而不是实际 `Net` 权重，不能当作 `maxLen=0` 的
净读回；实际权重里没有可读的非自环转移。Rust `Layer::new` 也拒绝零列。第三，
`extractDfa_*` 的 `#print axioms` 是 `[propext, Classical.choice, Quot.sound]`，
不是 choice-free；`WSPLogicCompileAny` 的四类层不变式和 `compile_run_eq` 仍是
`[propext, Quot.sound]`。第四，这是 Lean 模型层的读回定理，尚无对应的 Rust
权重级读回差分锚点；`scripts/wsp_compile_refine.py` 仍只比对编译输出，不比对读回。

WSPWire 按真实 WSP2 线格式建模：`from_wsp2` 接受 v1/v2，`to_wsp2` 固定写 v2，
`flags` 只使用 bit0（`bias_f32`），没有残差标志。`decLayer_encLayer` 是单层载荷的
往返（`rest` 原样返回，所以能往上层归纳），`decFile_encFile` 是容器层往返；
`decFile` 依次校验长度下限、尾部 FNV、magic、版本、层数 `1..=4096`、逐层字段与
分配护栏、尾部恰好结束以及 `Net::new` 的跨层形状。`Wsp2WireVectors` 用 Rust
实跑 `to_wsp2` / `from_wsp2` 生成 4 条编码与 30 条解码向量（含 v1、`bias_f32`、
补齐行、坏 magic/版本/校验和、层数边界、0 行/列、未知 flags、非法 scale/bias/trit、
截断、尾部垃圾与跨层形状不匹配），由 `wire_encode_agree` / `wire_decode_agree`
逐例 `decide`。真正钉住字节布局的是 `encFile_xorFile`——那 49 个字节是
`to_wsp2(&xor_net)` 写出来的，Lean 用 `encFile` 独立算一遍、`by decide` 逐字节核；
`scripts/wsp_lean_align.py` 每次 CI 都重新生成并比对，主库改布局或模型算错一个
字节都会红。

WSPNetF32 把 `net.rs` 的读数层按 binary32 位模式建模：`Dyad` 精确二进有理数 + round-to-nearest-ties-to-even 的 `f32Mul` / `f32Add`，按 Rust 顺序逐项累加；`readoutF` 的行为与当前 `Net::readout` 一致（多层忽略 residual 跳连，直接走 `activate`）。`NetF32Vectors` 覆盖 21 条 scales、12 条 bias_f32、18 条 sign 位模式、约 26 条 readout（顺序舍入、subnormal/溢出/NaN、resid 被忽略）、13 条 permute（含目标层 / 下一层 / 隐藏残差层拒绝）与 7 条 state_hash。边界：`net/**` 的 access/residual 路径由 `WSPNetRest` 覆盖，读数分支与正 scale guard 另由 `WSPNetReadout` 建模；`WSPRepairCore` 的 softplus 已是纯 f32 分段多项式并逐位建模，不再依赖 libm。

WSPRepairSearch 把 `repair.rs` 的搜索控制流（候选顺序、scope + row_ops、same_coord、visited、半径 1/2、束搜索稳定排序与截断、keep 门、预算耗尽）送进 Lean；`visited` 与 `rank` 的键已换成 `WSPNetStateKey.keyNetBytes` 投影的无损状态键（与 Rust `Net::state_key()` 字节一致，探针表哈希只作 Oracle 索引）；Oracle 的 loss 与 energy 探针表由 Rust 真跑取表；`softplus` 已改为纯 f32 分段多项式（无 libm），生成向量跨平台逐位可复现，Lean 只对 f32 位模式用 `totalCmpKey` 排序，`RepairSearchVectors` 18 条用例逐例 `decide`。边界：搜索向量只把探针表当输入，公式与逐位语义（含 `energy` 循环 / 阈值分支 / 三段多项式）由 `WSPRepairCore` 独立建模；`options.rs` / `scope.rs` 同样已建模。

### 6.4 逐点 edit DSL：把“改权重”变成可组合规则（2026-12-09）

`WSPPatchDsl` 在既有事务层上定义一个四构造子的 edit DSL：

```lean
inductive Rule where
  | nop
  | write (i : Nat) (t : Trit)
  | diffTo (target : State)
  | seq (first second : Rule)
```

`Rule.apply` 是规则的直接语义，`Rule.patch` 是它编译出的 `Patch`；`seq` 的第二段
作用在第一段的结果上。核心桥 `apply_eq_applyAux_patch` 证明两者逐坐标一致，
所以规则可以直接走 `WSPPatchTx` 的事务入口 `Rule.run`（校验 / 应用 / 后置 / 回滚）。

每条规则都有对应的语义结论：`apply_nop` 是恒等；`apply_write_same` 证明写到当前值
时状态逐坐标不变（语义保持）；`apply_write_get?_ne` 给出 frame——除目标坐标外，
其余坐标都保持原值（可预测的局部变化）；`apply_diffTo` 在等长时恰好到达 `target`
（不是“看起来像”的补丁）；`apply_seq` 是组合语义。事务侧另有
`Rule.run_applied_final` / `Rule.run_after_ok` / `Rule.run_final_cases`：成功时
最终状态就是 `Rule.apply` 的结果，失败或回滚时只可能是原状态，不会留下半改状态。
实现侧锚点 `xorBreakRule_patch` / `xorBreakRule_apply` / `xorRestoreRule_apply`
把规则编译出的补丁与既有 `breakPatch` / `xorState` 逐项对齐。

边界：当前 DSL 只覆盖逐点 `SetTrit` 语义；Rust `edit.rs` 的 `SetBias` /
`SetScale` / `SwapRows` / `NegateRow` / `SetTile` / `FillTile` 没有进模型。
它是 Lean 规则层，不是 Rust 侧 DSL 解析器；`apply_diffTo` 走 `WSPDiff`
的 `diff_spec`（`WSPPatchTx` / `WSPDiff` / `WSPPatchDsl` 的全部定理均已
choice-free，`#print axioms` 只出现 `[propext]` / `[propext, Quot.sound]`
或无公理，见 §8）。`Rule.diffTo` 的精确到达需要源与目标等长；不等长时 `diff`
只按公共前缀生成补丁，不主张到达。

### 6.5 结构级 gauge DSL：换位 / scale 规则与组合（2026-12-09）

`WSPGaugeRow` 先把底层原语从“每层前两个单元”推广到任意第 `i` / `i+1` 个单元：
`swapTwoAt i l = take i l ++ swapTwo (drop i l)`。`preAct_swapTwoAt` 证明同一个
位置换位同时作用于权重行与输入时 pre-activation 不变；`Layer.act_swapRowsAtAdj`
/ `Layer.act_swapColsAtAdj` 给出单层的行交换与列交换；`forward_swap_units_row_at`
把它们接到任意前缀 / 后缀的两层网络，结论仍是任意输入上的输出逐位不变。

`WSPGaugeDsl` 在这个结构层上定义规则：

```lean
inductive GaugeRule where
  | nop
  | swapAdjacent (layer : Nat)
  | swapAdjacentRow (layer row : Nat)
  | setScale (layer row : Nat) (value : Rat)
  | seq (first second : GaugeRule)
```

`swapAdjacent` 是第 `k` 层前两个单元；`swapAdjacentRow` 是第 `k` 层第 `row` /
`row+1` 个单元；`setScale` 只改第 `k` 层第 `row` 个 scale。`swapAdjacentAt_prefix`
/ `swapAdjacentRowAt_prefix` 证明换位只动目标两层；`forwardLayers_setScaleAt`
证明 scale 不出现在 `Layer.act` 里，所以 `setScale` 前向恒等。

组合律也已补齐：`swapTwoAt_swapTwoAt` 证明任意位置的换位是对合；
`Layer.swapRowsAtAdj_involutive` / `Layer.swapColsAtAdj_involutive` 给出单层的
行、列对合；`swapAdjacentRowAt_prefix_involutive` 把它抬到「前缀 + 目标两层 +
后缀」的层表。规则级对应 `GaugeRule.apply_swap_swap_row`：任意第 `row` 个位置
连换两次，网络逐位回到原网。`setScaleAt_setScaleAt` /
`apply_setScale_setScale` 证明同一层同一行连续改 scale 时**后写覆盖先写**；
`apply_seq_assoc` 是 `seq` 的结合律。也就是说，换位是 involution，`setScale`
是 last-write-wins，`seq` 是函数复合的结合——三条规则在语义上都能组合。

主定理 `GaugeRule.forward_eq`：在 `Safe` 前提下，规则执行后**任意输入**上的
前向输出逐位不变。对换位规则，`Safe` 要求层表能拆成 `pre ++ L0 :: L1 :: post`、
`pre.length = k`、`L0` 的行/偏置等长、目标列在两个位置上都有定义、`L1` 的每行
长度等于 `L0` 在前缀输出上的实际长度；对 `setScale`，`Safe` 要求 `0 < value`。
组合性由 `apply_seq` 和 `forward_eq` 的 `seq` 分支给出；
`GaugeRule.apply_swap_swap` 证明同一层前两个单元连换两次逐位回到原网，
`xorSwap_apply` / `xorSetScale_apply` 是 `xorNet` 上的具体展开锚点。

边界：`swapAdjacentRow` 只支持相邻的 `i` / `i+1` 对，不是任意 `i` / `j` 对；
`setScale` 的 `Safe` 只要求正数，`Rat` 的有限性自动成立，但 Rust `f32` 还会拒绝
`inf`/`NaN`，所以不是逐位相同的 guard；`Safe` 是 Lean 命题，不是 Rust 侧可执行
检查。`NegateRow` 的前向不变与两次取反回原网都已证；`SetBias` / `SetTile`
还没有结构级规则，Rust 侧 DSL 也不解析这两种。本模块关键定理 `#print axioms`
是 `[propext, Quot.sound]`，无 `Classical.choice`；`swapTwoAt_swapTwoAt` 与
`setScaleAt_setScaleAt` 只用到 `[propext]`。

### 6.5.1 规范键的前缀序：`WSPCanonicalKey`（2026-12-10）

Rust `gauge::canonicalize` 的搜索按层构造规范键：整键是各层键的拼接，已完成层就是
前缀。它在每个节点只保留“达到本层最小层键”的候选，依据是一条序论证：层键严格更大
的候选不可能成为全局最小元。`WSPCanonicalKey` 把这条论证抬成定理：

```lean
inductive KeyLt : List Int → List Int → Prop
  | head : a < b → KeyLt (a :: as) (b :: bs)
  | tail : KeyLt as bs → KeyLt (a :: as) (a :: bs)
  | nil : KeyLt [] (b :: bs)
```

`KeyLt` 与 Rust `Vec<i64>::cmp` 同序。`KeyLt.append_of_length_eq` 是核心：
`KeyLt a b` 且 `a.length = b.length` ⇒ 对任意 `x y` 有 `KeyLt (a ++ x) (b ++ y)`，
按 `KeyLt` 的推导归纳；`head` 分支直接复用首元素比较，`tail` 分支对尾部用归纳
假设（尾部等长由前提经 `Nat.add_right_cancel` 得到），`nil` 分支与等长前提矛盾。
`KeyLt.append_same_left` 是配套的另一半：`KeyLt (k ++ x) (k ++ y) ↔ KeyLt x y`，
即层键相等时先后完全由后缀决定——所以并列候选不能只留一条。
`KeyLt.append_same_right` 补上尾部相同的情形：等长键拼上同一个后缀不改变序
（`KeyLt a b ↔ KeyLt (a ++ s) (b ++ s)`）。这正是“`normalize` 后同一层所有候选的
`scale` 全是 1.0、`bias_f32` 为空、`resid` 为假，所以层键尾部逐位相同、比较完全由
三值权重 + 三值偏置前缀决定”的依据；Rust 锚点
`layer_key_tail_is_constant_for_normalized_networks` 核对这个前提。等长前提同样不能
去掉：`[0] < [0, 5]`，但拼上 `[9]` 后 `[0, 9] > [0, 5, 9]`。
`equal_length_is_necessary` 给反例说明这个前提不能去掉：`[0] < [0, -1]`，但
`[0, 5]` 与 `[0, -1]` 相比反而更大。`layerKey` 是与 Rust `layer_key` 同序的骨架
（`rows`、`cols`、行主序权重、偏置），`layerKey_length` 给出它的长度式，
`layerKey_length_eq` 把“同形状等长”写成前提。这个前提不再是外部假设：
`KeyLengthShape` 把它收成谓词（行长之和 + 偏置长度），
`Layer.swapRowsAdj_keyShape` / `Layer.swapRowsAtAdj_keyShape` /
`Layer.negateRowAt_keyShape` / `Layer.negateColAt_keyShape` 证明换位与取反都保住它，
`KeyLengthShape.trans` 让它沿有限步复合传递，`layer_filter_excludes_swapRowsAtAdj`
就是从模型内部拿到等长前提的版本。最后 `layer_filter_excludes_candidate` 把结论
接到过滤这一步。

同一论证还下推到首行：Rust 在枚举每个候选之前先用“首行行号 × 符号位”（`rows × 2`
个组合）的行键做一次查表预筛，丢掉首行严格更大的候选。`layerKey_row_decomp` 把层键
拆成 `rows :: cols :: 首行 ++ 其余`，`first_row_filter_excludes_candidate` 说明同一层内
形状相同、首行行键严格更大时整条层键也严格更大——依据仍是 `append_of_length_eq`，
只是把等长前提用在首行（`row.length = cols` 这一条 Rust `Layer` 不变量显式作为假设）。

层内下界（`min_layer_key` + `layer_lower_bound > best_layer` 的 `stats.bounded` 剪枝）
也接上了：`IsLayerLowerBound S lb` 只要求“没有候选键严格小于 `lb`”，
`layer_lower_bound_excludes_candidate` 用 `KeyLt.trichotomy` 三分证明
`KeyLt best lb` 时本层每个候选都严格大于 `best`；`layer_lower_bound_excludes_full_key`
再把结论拼上等长前缀与任意后缀——剪掉整棵子树不可能丢掉更小的整键。
`exists_layer_lower_bound` 说明 `min_layer_key` 枚举出的 argmin 确实满足这个前提，
所以剪枝的输入是模型内可构造的，不是外部假设。可执行锚点
`layer_lower_bound_is_the_true_minimum_and_prunes_nothing_smaller` 独立重算候选层键，
断言 `min_layer_key` 等于真实最小值、且末位减一的 `best` 严格小于每个候选。

再往上一步是整条 DFS 链：`KeyLt.asymm`（严格序不可逆）与 `KeyLt.trichotomy`
（等长时更小 / 相等 / 更大三分）之后，`SearchOk` 把搜索描述成一串“本层候选等长、
`c` 是本层 argmin、`a` 是任意替代”的层，`levelwise_argmin_not_beaten` 沿层数归纳
证明：只要每层都取到该层最小层键，`concatKeys` 拼出的整键就不会被任何“每层各选
一个候选”的组合严格击败。归纳的三条岔路正好对应单步引理：首层更小违背 argmin、
首层相等交给 `append_same_left` 转成后缀比较、首层更大由 `append_of_length_eq` 得到
整键更大再与假设冲突。

但 `SearchOk` 只固定了一条替代链。`ChoicesOf` 把“任意一条完整路径（每层各选一个
候选）”单独定义，`LayerwiseArgmin` 定义逐层 argmin，`LayerwiseArgmin.toSearchOk`
说明后者是前者的特例。`layerwise_argmin_is_global_min` 对**任意** `ChoicesOf` 路径
证明 `¬ KeyLt (concatKeys alt) (concatKeys chosen)`——这才是“搜索返回全局最小元”的
完整抽象表述，归纳仍是首层更小 / 相等 / 更大三条岔路。

`LayerwiseArgmin` 的前提也不再是凭空假设：`exists_argmin` 证非空、等长的候选键表
里必存在一个不被任何键严格击败的元素（`KeyLt.trans` 用来把“更小”串起来），
`searchOk_singleton` 把它接成单层 `SearchOk` 实例；`exists_layerwise_argmin` 沿层数
递归，每层用一次 `exists_argmin`，构造出任意深度的整条链；`exists_global_minimum`
再把存在性与全局最小性合成一条定理：**任意非空、等长的层栈都有一个逐层 argmin，
且不被任何完整路径严格击败**。公理面 `[propext, Quot.sound]`，无
`Classical.choice`、无 `sorry`。

边界：抽象搜索层已经证到“逐层 argmin = 全局最小”，但这不是 Rust `canonicalize`
的端到端 refinement 定理。Rust `layer_key` 还拼 `scale` 的 f32 位模式、`bias_f32`
位模式与 `resid`，Lean 模型不含 f32（它们同样是每层定长尾部，不参与这条论证）；
置换这一半由 §6.5.2 覆盖，候选编号与 `(置换, 掩码)` 的对应由 §6.5.4 的
`signedCandidate_bijective` 覆盖；首行预筛、层内下界、兄弟去重分别由
`first_row_filter_excludes_candidate` / `layer_lower_bound_excludes_candidate` /
`dedupBySub_lower_bound` 覆盖；预算的契约由下一节的 `WSPBudget` / `WSPBudgetPair`
覆盖——预算只决定报错还是返回，任何成功返回都仍是同一个精确最小元。仍未建模的是
Rust `search` 的具体状态转移、`layer_choices` 的候选数到节点代价的映射，以及
`choices_at_min_layer_key` 的首行预筛实现——这些由 Rust 侧锚点测试盯着。

兄弟去重（`search` 里的 `deduped`）现在也有模型：`dedupBySub sub l` 按“子树键”
`sub` 的首次出现保留一个代表；`mem_dedupBySub` 证去重结果是原表的子表，
`exists_mem_dedupBySub_of_mem` 证每个兄弟在去重表里都能找到同键代表，
`mem_flatMap_dedupBySub` 于是给出两张表的可达键集合相等，
`dedupBySub_lower_bound` / `dedupBySub_lower_bound_of_full` 两个方向说明任何下界、
因而最小元都不变。前提只有一条：`sub` 是状态的函数——同一状态给出同一子树键，
这正是 Rust 用 `net_key` 去重的用法。公理面 `[propext, Quot.sound]`，无
`Classical.choice`、无 `sorry`。

### 6.5.3 预算只决定报错还是返回：`WSPBudget` / `WSPBudgetPair`（2026-12-10）

`canonicalize` 的两条运行预算不是数学命题，而是行为契约：不够就报错，够就返回与
无界搜索完全相同的结果。`WSPBudget` 先建模**节点预算**：一棵抽象树 + 显式栈 DFS，
每访问一个节点消耗一格 `fuel`，耗尽返回 `none`。

```lean
inductive SearchTree where
  | leaf (key : List Int)
  | node (children : List SearchTree)

def walk : Nat → List SearchTree → Option (List (List Int))  -- 逐节点扣燃料
```

`walk_keys`：任何成功返回的键表恰好是栈上全部叶子键——预算多少都不改变内容。
`walk_short_fails`：燃料不足一定 `none`，不存在“悄悄返回一半”的路径。
`walk_mono`：多给的燃料不改变返回值。`walk_complete`：燃料够就一定成功（按
`stackWork` 强归纳，节点分支把 `cs ++ rest` 的总工作量算成 `sum + rest`）。
主定理 `walk_contract` 把三条拧成一个双向命题：

```lean
walk fuel [t] = some ks ↔ ks = t.keys ∧ t.visitCount ≤ fuel
```

`WSPBudgetPair` 再把**扫描预算**并进来：内部节点带本层候选数当扫描代价，叶子代价
为零，`walk nodes scans stack` 同时扣两条预算，任一不足返回 `none`：

```lean
inductive CostTree where
  | leaf (key : List Int)
  | node (scan : Nat) (children : List CostTree)

def walk : Nat → Nat → List CostTree → Option (List (List Int))
```

`walk_keys` / `walk_mono` 与单预算版同形；`walk_bounds` 给出“成功 ⇒ 节点数与扫描量
都不超”的两条证书（正是 Rust 在 `canonicalize_impl` 里检查的那两条）；
`walk_short_fails` 是它的逆否：任一预算不足只能报错；`walk_complete` 证两条都够时
一定成功。主定理 `walk_contract`：

```lean
walk nodes scans [t] = some ks ↔
  ks = t.keys ∧ t.visitCount ≤ nodes ∧ t.scanWork ≤ scans
```

即“成功 ⇔ 两条预算都够，且答案恰为全部叶子键”。两个文件的公理面都是
`[propext, Quot.sound]`，无 `Classical.choice`、无 `sorry`。

Rust 侧的行为锚点是 `bounded_success_returns_the_unbounded_result`：对四种形状 ×
三个种子，先无界搜索拿到 `nodes` / `scanned`，再用这两个实测值当预算——必须成功、
规范网逐位相同、两条计数相同；任一预算少一格必须报错，不能返回另一个网。

边界：`WSPBudgetPair` 的扫描代价是每个抽象节点自带的常数，模型没有把“某个具体
`Net` 的某层候选数”对应到节点代价——那是 Rust 侧的构造（`layer_choices`），由上面的
锚点测试盯着。模型也没有覆盖“报错文案与 `stats` 计数”——那几条由 Rust 测试
`node_budget_rejects_instead_of_falling_back` /
`scan_budget_rejects_instead_of_falling_back` /
`single_layer_budget_rejects_nine_rows_before_searching` 覆盖。

### 6.5.2 任意行置换 = 相邻换位 + 轨道计数：`WSPGaugePerm`（2026-12-10）

`canonicalize` 的候选枚举里有隐含前提：Rust 用 `swap-adjacent-row` 规则序列
（`signed_permutation_rules`）复现任意行置换与符号模式，所以“相邻换位能生成整个
置换群”必须成立。`WSPGaugePerm` 把它抬成定理：

```lean
def applySwaps (idxs : List Nat) (l : List α) : List α :=
  idxs.foldl (fun acc i => swapTwoAt i acc) l

theorem perm_reachable_by_adjacent_swaps {l l' : List α} (h : List.Perm l l') :
    ∃ idxs : List Nat, applySwaps idxs l = l'
```

证明按 `List.Perm` 的四个构造子归纳：`nil` 取空下标表；`cons` 保持表头、把尾部下标
整体右移一位（`applySwaps_succ_cons`，底层就是 `swapTwoAt_succ_cons`）；`swap` 取
`[0]`；`trans` 把两段下标表拼接（`applySwaps_append`，底层是 `List.foldl_append`）。

同一文件还有枚举的计数模型，把“轨道多大”抬成定理：

```lean
def inserts (a : α) : List α → List (List α)          -- 把 a 插到每个位置
def permsOf : List α → List (List α)                  -- 插入法枚举排列
def allMasks : Nat → List (List Bool)                 -- 按长度枚举符号模式
def signedOrbit (xs : List α) : List (List α × List Bool) :=
  (permsOf xs).flatMap (fun p => (allMasks xs.length).map (fun s => (p, s)))

theorem signedOrbit_len (xs : List α) :
    (signedOrbit xs).length = fact xs.length * 2 ^ xs.length
```

`flatMap_len_eq` 是计数主干（定长 `flatMap` 的长度 = 外层长度 × 块长），
`inserts_len` 证每个位置插一次恰好 +1，`permsOf_len` 归纳出 `n!`（`fact` 是自带
阶乘，core 没有 `Nat.factorial`），`allMasks_len` 归纳出 `2^n`，`signedOrbit_len`
合成 `n! · 2^n`——与 Rust `signed_permutation_count` 同一公式。可靠性两条：
`perm_of_mem_permsOf` 证枚举出的每个列表都是原表的 `List.Perm`（`inserts` 那一步
要把 `x :: q ~ x :: a :: xs` 用 `List.Perm.swap` 转成 `~ a :: x :: xs`），
`mem_allMasks` 证 `allMasks n` 的成员恰是长度为 `n` 的符号模式，`signedOrbit_sound`
把两条合成“`signedOrbit` 的每个元素都是真候选”。

反方向（不遗漏）是 §5：`perm_mem_permsOf` 对 `l` 归纳，`a :: l` 的任一排列
`p ~ a :: l` 删掉首个 `a`（`eraseFirst`）后仍是 `l` 的排列，按归纳假设落进
`permsOf l`，再把 `a` 插回原位即得 `p ∈ permsOf (a :: l)`。两块拼图：

```lean
theorem eraseFirst_perm {p q : List α} (h : List.Perm p q) :
    List.Perm (eraseFirst a p) (eraseFirst a q)

theorem eraseFirst_mem_inserts {p : List α} (h : a ∈ p) :
    p ∈ inserts a (eraseFirst a p)
```

前者按 `List.Perm` 四个构造子归纳（`swap` 分支按 `x`、`y` 是否等于 `a` 四分，
两个都等于 `a` 时两侧都退化成 `a :: l`，只有一个等于 `a` 时退化成 `y :: l`）；
后者对 `p` 归纳，非表头命中时把 `a ∈ x :: xs` 拆成 `a ∈ xs`，交给归纳假设再
`map (x :: ·)`。于是 `mem_permsOf : p ∈ permsOf l ↔ List.Perm p l` 双向成立，
`mem_signedOrbit` 得到成员刻画“原表的排列 ∧ 长度正确的符号模式”。

边界：`eraseFirst` 需要 `[DecidableEq α]`，这是本文件唯一用到可判定相等的地方。
`permsOf` 的无重复现在也证了（§6）：`inserts_nodup` 说明往不含 `a` 的无重复表里
插 `a`、各位置的结果互不相同（首元素用 `List.Pairwise.cons` 判，块内用
`List.Pairwise.map`）；`eraseFirst_inserts` 说明插进去再抹掉首个 `a` 回到原表，
于是不同源排列的插入块两两不相交，`permsOf_nodup` 由 `nodup_flatMap_of_disjoint`
拼出。`allMasks_nodup` 对长度归纳：同一 `s` 的两个模式尾相同，不同 `s` 的块必不
相交；`signedOrbit_nodup` 用“首分量就是源排列”判块间不交、块内用 `(p, ·)` 单射。
所以 `n! · 2^n` 是精确计数而不是上限（`signedOrbit_exact` 同时给出长度与
`Nodup`），Rust 侧另有两个可执行复核：`signed_permutation_enumeration_is_a_bijection`
在 `rows ≤ 6` 上物化集合查重，`signed_permutation_enumeration_is_a_bijection_at_production_sizes`
在 7、8 行上用 factoradic 编号 + 位图查重（不物化 10M 个候选），并抽样核对
`signed_permutation_at(index)` 落在编号 `index` 的槽位上。

符号位不在这里——`negate-row` 逐行取反本来就能给出任意符号模式，不需要定理。候选编号
（factoradic 排名 / odometer 游标）与 `List.Perm × Bool^n` 之间的对应由 §6.5.4 的
`WSPGaugeIndex` 补上：编号只决定遍历顺序，不决定集合内容；`layer_key` 的 f32 尾部
同样不在模型内。

### 6.5.4 候选编号 ↔ 置换：`WSPGaugeIndex`（2026-12-11）

Rust `signed_permutation_at` 把候选编号拆成两段：`rank = index / 2^n` 交给
`permutation_at` 做 factoradic 反排名，`mask = index % 2^n` 当符号位。§6.5.2 只证了
候选表的集合层面（`n! · 2^n` 个两两不同的元素），没有证“编号 → 置换”这条函数路径。
`WSPGaugeIndex` 把 `permutation_at` 抬成 `unrank`：

```lean
def removeAt : List Nat → Nat → List Nat
def unrank (l : List Nat) (r : Nat) : List Nat :=
  if l.length = 0 then []
  else
    let b := fact (l.length - 1)
    let q := r / b
    if q < l.length then l[q] :: unrank (removeAt l q) (r % b) else []

theorem unrank_perm {l} (hl : l.Nodup) (hr : r < fact l.length) :
    (unrank l r).Perm l
theorem unrank_inj {l} (hl : l.Nodup) (hr₁ : r₁ < fact l.length)
    (hr₂ : r₂ < fact l.length) (h : unrank l r₁ = unrank l r₂) : r₁ = r₂
```

`removeAt` 的长度行为是递归终止与单射证明的支点：`removeAt_length_of_lt` 证
`q < l.length` 时长度恰好减一，`removeAt_nodup` 证删元素保无重复，
`perm_cons_removeAt` 证“取出的元素 :: 剩余表”仍是原表的排列（`succ` 分支要把
取出的元素与表头 `x` 交换，再对尾部用归纳假设）。`unrank_cons` 是 `unrank` 在
`x :: xs` 上的展开方程，把 `if` 的守卫化成 `r / fact xs.length < xs.length + 1`。

`unrank_perm` 与 `unrank_inj` 都对表长归纳，但归纳假设都**显式量化整张表**
（`∀ l, l.length = n → l.Nodup → ...`），否则 `removeAt` 后的表长在 `succ` 分支
对不上。单射的 `succ` 分支先由 `List.Nodup.getElem_inj` 从“首位相同”得到
`r₁ / b = r₂ / b`，再把尾部等式交给归纳假设得到 `r₁ % b = r₂ % b`，最后用
`Nat.div_add_mod` 拼回 `r₁ = r₂`。`permAt n rank := unrank (List.range n) rank`
把定义域固定成 `range n`；`maskBits n mask := (List.range n).map (fun i =>
(mask / 2 ^ i) % 2 == 1)` 给出长度 `n` 的符号模式，`maskBits_getElem?` 证第 `i`
位就是 Rust 的 `(mask >> i) & 1`（写成除 2 的幂）；`permAt_mem_signedOrbit` 用
`mem_signedOrbit` 的“排列 ∧ 长度”判据把 `(permAt n rank, maskBits n mask)` 落回
`signedOrbit`。

**掩码编号与 `allMasks` 逐位对齐。** `maskBits` 是低位在表头（`i` 从 0 起），
`allMasks` 的递归构造也是把新位放在表头、`false` 在 `true` 前。先证头分解
`maskBits_succ : maskBits (n+1) mask = (mask % 2 == 1) :: maskBits n (mask / 2)`，
再用辅助等式 `range_two_mul_flatMap : (range n).flatMap (fun q => [2q, 2q+1]) =
range (2n)` 把 `allMasks` 的双重展开对齐到数值枚举：

```lean
theorem allMasks_eq_map_maskBits (n) :
    allMasks n = (List.range (2 ^ n)).map (maskBits n)
```

由此 `maskBits_image_nodup` 直接由 `allMasks_nodup` 得到；`maskBits_inj` 用
`List.Nodup.getElem_inj` 把“位模式相同”压回“编号相同”；反方向
`maskBits_surjective` 走 `mem_allMasks` 的“长度 = n”判据，从 `mem_map` 取出编号。
这一组四条的公理面都是 `[propext, Quot.sound]`。

**Rust 的 `signedCandidate` 索引模型。** 把 `signed_permutation_at` 写成

```lean
def signedCandidate (n index : Nat) : List Nat × List Bool :=
  (permAt n (index / 2 ^ n), maskBits n (index % 2 ^ n))
```

`Nat.div_add_mod` 给出两段拼接：`signedCandidate_mem_signedOrbit` 用
`div_lt_of_lt_mul` 把 `index < n! · 2^n` 拆成 `rank < n!` 与 `mask < 2^n`；
`signedCandidate_inj` 分别用 `permAt_inj`、`maskBits_inj` 得到两段相等，再由
`Nat.div_add_mod` 拼回 `index`；`signedCandidate_surjective` 用
`permAt_surjective` + `maskBits_surjective` 构造 `index = r · 2^n + m`，并用
`Nat.mul_add_div` / `Nat.mul_add_mod` 证两段正好还原。三条合起来即

```lean
theorem signedCandidate_bijective (n) :
    (∀ index, index < fact n * 2 ^ n →
      signedCandidate n index ∈ signedOrbit (List.range n)) ∧
    (∀ i j, i < fact n * 2 ^ n → j < fact n * 2 ^ n →
      signedCandidate n i = signedCandidate n j → i = j) ∧
    (∀ x, x ∈ signedOrbit (List.range n) →
      ∃ index, index < fact n * 2 ^ n ∧ signedCandidate n index = x)
```

也就是说 `0 .. n!·2^n-1` 与 `signedOrbit (range n)` 一一对应，编号高位就是置换
编号、低位就是符号掩码，和 Rust 的 `rank = index / 2^n`、`mask = index % 2^n`
完全同构。

两个 core 引理在这里带 `Classical.choice`，已换成局部 choice-free 版本：
`Nat.div_lt_of_lt_mul`（改用 `Nat.div_mul_le_self` + `Nat.mul_le_mul_right` 反证）
与 `List.nodup_range`（改用 `List.range_succ` + `List.nodup_append` 归纳，局部名
`range_nodup`）。另一个隐蔽来源是 `cases l` 的 `nil` 分支里 `simp at hlen`：
它用矛盾关闭目标时会引入 choice，改成 `exact Nat.noConfusion hlen` 即可。最终
`unrank_perm` / `unrank_inj` / `permAt_mem_signedOrbit` 的公理面都是
`[propext, Quot.sound]`。

**编号顺序已经补成精确的字典序枚举。** 先证严格递增：`unrank_zero` 给编号 0
返回原表；`removeAt_pairwise_lt` 证删元素保严格递增；`lex_cons_of_eq` 把首元素
相等的 `List.Lex` 抬到 `a :: ·`；对表长归纳得到 `unrank_lex_strict`，再在
`range n` 上用 `range_pairwise_lt` 实例化成

```lean
theorem permAt_lex_strict {n r r'} (hr : r < r') (hr' : r' < fact n) :
    List.Lex (· < ·) (permAt n r) (permAt n r')
```

再证覆盖：`permAt_image_nodup` 由 `permAt_inj` 得编号像无重复，
`permAt_image_subset_permsOf` 由 `permAt_perm` 得像落在 `permsOf (range n)` 里；
`permAt_mem_image_of_mem_permsOf` 用计数反证——若某个排列缺失，像就落在
`permsOf` 删掉它的子表里，而像无重复、两边长度都是 `n!`，删一个后只剩
`n!-1`，与 `List.Nodup.length_le_of_subset` 矛盾。由此

```lean
theorem permAt_surjective {n} {p} (hp : p.Perm (List.range n)) :
    ∃ r, r < fact n ∧ permAt n r = p
theorem permAt_enumerates_lex (n) :
    (∀ p, p.Perm (List.range n) → ∃ r, r < fact n ∧ permAt n r = p) ∧
    (∀ r r', r < r' → r' < fact n →
      List.Lex (· < ·) (permAt n r) (permAt n r'))
```

严格递增 + 覆盖合起来就是“`permAt n r` 恰好是全部排列按字典序的第 `r` 个（0 起）”。
`permsOf` 的插入法顺序不再是对齐障碍：这里只借它做集合计数，顺序完全由
`permAt_lex_strict` 给出。

满射的计数证明走 core `List.erase` 长度定理，公理面因此带 `Classical.choice`；
它只证明“存在某个编号”，`unrank` / `permAt` / `maskBits` 的可执行路径仍是
`[propext, Quot.sound]`。`signedCandidate_surjective` / `signedCandidate_bijective`
因为调用 `permAt_surjective` 也带 `Classical.choice`，同样只用于覆盖性存在证明；
`signedCandidate_mem_signedOrbit` / `signedCandidate_inj` 不带。`layer_key` 的 f32
尾部同样不在模型内。

Rust 侧有七个差分锚点：
`factoradic_unrank_matches_lean_model_at_small_sizes` 的期望值由 Lean `#eval permAt`
生成（3、4 行全部编号 + 5 行抽样共 37 个），逐位断言 `permutation_at` 命中；
`factoradic_unrank_is_strictly_lexicographic` 在 `0..=8` 行穷举**全部**编号，
断言 `permutation_at` 严格递增，且 `next_permutation` 正好从第 `r` 个走到第
`r+1` 个；`factoradic_rank_round_trips_at_small_sizes` 在 `0..=8` 行全编号上断言
`permutation_rank(permutation_at(rows, rank)) == rank`，是 `permAt_surjective` /
`permAt_inj` 的逆函数锚点；
`mask_bits_enumerates_all_masks_recursively` 在 `0..=12` 行用独立递归构造
（低位在表头、`false` 在 `true` 前）复算 `allMasks`，逐位断言
`signed_permutation_at(rows, mask).1` 的符号表命中，对应
`allMasks_eq_map_maskBits`；`signed_candidate_index_round_trips_at_small_sizes`
在 `0..=6` 行全编号上由 `permutation_rank` 与掩码重建
`rank · 2^n + mask == index`，对应 `signedCandidate_bijective`；
`signed_permutation_cursor_matches_index_at_seven_rows` 在 `0..=7` 行边枚举边
逐位比对生产游标 `for_each_signed_permutation` 与 `signed_permutation_at`，不物化
7 行 `645_120` 个候选，对应“过滤记编号、展开按编号复原”的顺序前提。8 行 40320
个置换全查，不是抽样；`candidate_layer_gather_matches_production_transform` 在
3/4/5 行层上按 `perm` / `signs` 独立物化候选层（输出第 `r` 行取源第 `perm[r]`
行、再按 `signs[r]` 取反），与生产 `signed_permutation_layer` 的逐步 swap +
negate 逐位对拍，对应 `WSPGaugeCandidate.signedLayer` / `candidateLayer`。

### 6.5.5 候选编号 → 真实层：`WSPGaugeCandidate`（2026-12-11）

§6.5.4 只证到“编号 ↔ `(置换, 符号模式)`”，真实 `Layer` 还没接上。`WSPGaugeCandidate`
把这一步补成模型：

```lean
def signedLayer (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) : Layer where
  rows := l.rows
  cols := l.cols
  w := (List.finRange l.rows).map (fun r =>
    signedRow (rowAt l.w (p r.val)) (signs r.val))
  b := (List.finRange l.rows).map (fun r =>
    signedBias (biasAt l.b (p r.val)) (signs r.val))
  s := (List.finRange l.rows).map (fun r => scaleAt l.s (p r.val))

def candidateLayer (l : Layer) (index : Nat) : Layer :=
  signedLayer l
    (fun r => (candidatePerm l.rows index).getD r 0)
    (fun r => (candidateSigns l.rows index).getD r false)
```

`candidateLayer_mem_layerCandidates` 用 `signedCandidate_mem_signedOrbit` 证每个
`index < rows! · 2^rows` 的候选层都落在 `signedOrbit (range rows)` 的物化像
`layerCandidates l` 里——编号、枚举表、真实层三者对齐。`mem_layerCandidates`
给出反向的精确刻画：表里每个层都恰好是某个带正确长度的 `(p, s)` 的
`signedLayer` 像。`signedLayer_keyShape` 证
`p` 覆盖全部行号时候选层与本层层键等长（`KeyLengthShape`），
`layerCandidates_keyShape` 把它推广到任意枚举候选；于是 `WSPCanonicalKey` 的
逐层过滤前提对真实候选成立，不再需要外部假设。`candidateLayer_zero` 证编号 0
在 `w` / `b` / `s` 长度一致时就是原层（恒等置换 + 全 `false` 掩码），
`layerCandidates_length` 证物化候选表仍恰有 `rows! · 2^rows` 个元素；
`candidateLayer_w_decomp` 给候选层首行分解，`candidate_first_row_filter` 把
`WSPCanonicalKey.first_row_filter_excludes_candidate` 实例化到真实候选——带符号
首行严格更大的候选整条层键也严格更大，这就是 Rust 首行预筛的 Lean 版。主定理都
只有 `[propext, Quot.sound]`，无 `Classical.choice`。

Rust 侧两个锚点：`candidate_layer_gather_matches_production_transform` 在 3/4/5 行
层上按 `perm` / `signs` 独立物化候选层，与生产 `signed_permutation_layer` 的逐步
swap + negate 逐位对拍；`signed_candidate_zero_is_the_identity_transform` 核对
`0..=8` 行的编号 0 都是恒等置换 + 全 `false`，并验证它作用到真实层上逐位不动
（含 scale）。

边界：这里没有证候选层两两不同，而且它在行内容重复时确实不成立：两行都是
`Unknown` 的 `2 × 1` 层，`candidateLayer l 0` 与 `candidateLayer l 1`（恒等置换 +
首行取反）得到同一层；这是登记在案的负结果，不当作去重前提。Rust
`canonicalize` 的端到端 refinement 仍未证；`scale` 的 f32 位模式、`bias_f32`、
`resid` 仍不在 `layerKey` 模型内。

### 6.5.6 候选层 → 相邻换位 + 取反序列：`WSPGaugeRule`（2026-12-11）

§6.5.5 已经把编号落到真实 `Layer`，但还没说这个 `Layer` 能由结构规则做出来。
`WSPGaugeRule` 补置换半条与整串符号半条：

```lean
def Layer.applySwaps (idxs : List Nat) (l : Layer) : Layer :=
  idxs.foldl (fun acc i => acc.swapRowsAtAdj i) l
```

- `Layer.applySwaps_w` / `_b` / `_s`：换位序列对三张行表的作用，恰好等于列表层
  的 `WSP.applySwaps`；
- `applySwaps_eq_signedLayer_false`：`l.w` / `l.b` / `l.s` 长度都等于 `l.rows` 时，
  `l.applySwaps idxs` 就是 `signedLayer l (applySwaps idxs (range rows)) (fun _ => false)`；
- `exists_applySwaps_eq_signedLayer_false`：任意 `List.Perm p (range rows)` 都存在
  一组 `idxs`，把原层换成 `p` 对应的无符号候选层；
- `negateRowAt_eq_signedLayer_single`：单行取反 `l.negateRowAt i` 就是恒等置换、
  只在该行置符号位的候选层；
- `negateRowAt_signedLayer`：单行取反作用在任意候选层上，等于翻转该行符号位；
- `applyNegs_eq_signedLayer`：任意一串 `negate-row` 作用在候选层上，仍是候选层，
  最终符号位由折叠翻转给出；
- `applySwaps_applyNegs_eq_signedLayer_false`：先做相邻换位、再做任意取反序列，
  结果就是置换由换位序列给出、符号位由取反折叠给出的候选层；
- `exists_applyNegs_eq_signedLayer`：任意符号位 `signs` 都能由一串 `negate-row`
  从全 `false` 的候选层得到；
- `exists_applySwaps_applyNegs_eq_signedLayer`：任意 `List.Perm p (range rows)` 和
  任意 `signs` 都存在具体的换位、取反序列，得到对应的 `signedLayer`。

这些定理的公理面都只有 `[propext, Quot.sound]`。

### 6.5.7 候选编号 → 具体规则序列：`WSPGaugeRuleAlg`（2026-12-11）

§6.5.6 只证了「某条序列存在」。`WSPGaugeRuleAlg` 把序列算出来：

```lean
def bubbleToFront (wanted : Nat) : List Nat → List Nat × List Nat
  | [] => ([], [])
  | x :: xs =>
      if x = wanted then (xs, [])
      else
        let (rest, swaps) := bubbleToFront wanted xs
        (x :: rest, swaps.map (· + 1) ++ [0])
```

- `bubbleToFront_spec`：`wanted ∈ order` 时，返回的换位序列把 `order` 变成
  `wanted :: rest`，且 `order.Perm (wanted :: rest)`；
- `permSwapsAux`：按目标置换逐项冒泡，每固定一个表头就把余下下标整体加一；
- `permSwapsAux_eq`：`perm.Perm order` 时，`permSwapsAux perm order` 把 `order`
  换成 `perm`；
- `candidateSwaps` / `candidateNegs`：由 `candidatePerm` / `candidateSigns` 算出
  候选编号的换位序列与取反序列；
- `candidateSwaps_lt` / `candidateNegs_lt`：两段序列的每个下标都 `< rows`，规则
  执行不会越界；
- `candidateNegs_nodup`：取反序列不含重复行；
- `applyNegs_candidateNegs`：取反序列把全 `false` 的符号位翻成候选符号表；
- `candidateSwaps_applyNegs_eq_candidateLayer`：编号在候选总数内、`w` / `b` / `s`
  与 `rows` 等长时，先执行 `candidateSwaps`、再执行 `candidateNegs`，得到的层与
  `candidateLayer l index` 逐位相同。

规则顺序对齐 Rust `signed_permutation_rules`：先把目标置换逐项冒泡到表头（每次从
右往左换），再按行号升序取反。边界：候选写回已由
`WSPCanonicalWritebackPath.selected_writeback_rules` / `selected_writeback_rules_safe`
接到 first-min 选中状态，整条规则路径的 `Safe` / 前向不变已证；与 Rust
`compose_rules` 的逐条对拍仍未做。整条规则序列的可复算对拍仍在 Rust 侧
`adjacent_swap_rules_realize_signed_permutation`。两条主定理仍只有
`[propext, Quot.sound]`。

### 6.5.8 候选规则作用到 `Net`：`WSPGaugeRuleNet`（2026-12-11）

§6.5.7 的序列还只在 `Layer` 上。`WSPGaugeRuleNet` 把它抬到真实事务层：

- `candidateRules`：把 `candidateSwaps` / `candidateNegs` 包成
  `GaugeRule.swapAdjacentRow` / `GaugeRule.negateRow` 列表；
- `fold_swapAdjacentRowAt_prefix`：连续 `swapAdjacentRowAt` 只把目标层换成
  `Layer.applySwaps` 的结果，后缀仍可分解为「下一层 + 余层」；
- `fold_negateRowAt_prefix`：取反序列同理，只把目标层换成 `Layer.applyNegs`；
- `fold_swapAdjacentRowAt_prefix_exact` / `fold_negateRowAt_prefix_exact`：把「下一
  层」也精确写出来——下一层分别做 `Layer.applyColSwaps` / `Layer.applyColNegs`，
  余层完全不变；
- `candidateNextLayer`：候选编号作用后下一层的列动作，先按 `candidateSwaps` 换列、
  再按 `candidateNegs` 取反；
- `candidateRules_apply_target`：若 `net.layers = pre ++ l :: L1 :: post`，执行完整
  规则列表后第 `pre.length` 层就是 `candidateLayer l index`；
- `candidateRules_apply_next`：同一规则列表还把下一层精确变成
  `candidateNextLayer L1 l index`，余层不变。

这正对应 Rust `adjacent_swap_rules_realize_signed_permutation` 的逐层对拍：规则
列表经 `GaugeRule::apply` 作用在 `Net` 上，目标层与直接构造的候选层逐位相同，
下一层的列置换 / 列取反也有了 Lean 公式。主定理只有 `[propext, Quot.sound]`；
`Safe` 前提见 §6.5.9。最终 `Net` 写回已由 §6.5.39 的
`selected_writeback_rules_safe` 接上，整条路径 `Safe` / 前向不变已证；剩与 Rust
`compose_rules` 对拍。

### 6.5.9 候选规则序列的 `Safe` 前提：`WSPGaugeRuleSafe`（2026-12-11）

§6.5.8 只证了“执行后的目标层等于 `candidateLayer`”，没有证这条规则列表真的能
执行。`WSPGaugeRuleSafe` 补上 `GaugeRule.Safe` 前提：

- `Shape l L1`：目标层 `l` 的 `w` / `b` 与 `rows` 等长，下一层 `L1` 的每个行
  长度都等于 `l.rows`；
- `shape_swap` / `shape_negate`：`Shape` 在一条换位 / 取反规则后保持；
- `swapRule_safe` / `negateRule_safe`：`Shape` 加 `i < l.rows` 时，单条
  `swapAdjacentRow` / `negateRow` 规则满足 `GaugeRule.Safe`；
- `RulesSafeL`：逐条推进层表的安全谓词；`swapRules_safeL` / `negRules_safeL`
  证整段换位 / 取反序列安全；
- `fold_swap_shape`：换位折叠后目标层与下一层仍满足 `Shape`（供取反段使用）；
- `rulesSafeL_append_intro`：两段安全序列可拼接；
- `candidateRules_safeL`：完整 `candidateRules` 列表在候选编号有界下整体安全；
- `rulesSafeL_forward_eq` / `candidateRules_forward_eq`：接 `GaugeRule.forward_eq`，
  安全序列执行后整网前向输出逐位不变；
- `candidateRules_apply_target_and_forward_eq`：把“目标层 = `candidateLayer`”与
  “整网前向不变”合成一条结论（另需 `l.s` 与 `rows` 等长）。

normalize 侧的两类块也补了安全：

- `setScaleOne_safe` / `scaleRulesUpTo_safe`：`setScale 1` 与逐行 scale 归一
  规则序列整体 `Safe`；
- `negateRows_lt` / `negateRulesFor_safeL`：`negateRows` 只在层内取行，整段
  取反规则表安全；
- `fold_negate_shape` / `applyNegs_rows`：取反折叠保持 `Shape`，且不改行数；
- `structuralRulesFor_safeL`：一层的“取反 + 任意有界相邻换位”结构块整体安全；
- `StackShaped`：整栈“每层 `LayerShaped` + 每对相邻层 `Shape`”的不变量；
  `stackShaped_swapPair` / `stackShaped_negatePair` 证明行换位、整行取反都在
  任意前缀处保持它；
- `swapRules_stackShaped` / `negRules_stackShaped` / `structuralRulesFor_stackShaped`：
  整段换位、取反、完整结构块保持 `StackShaped`；
- `scaleRulesUpTo_stackShaped` / `scaleRulesUpTo_stackShaped_single`：逐行 scale
  归一在“有下一层”与“最后一层”两种情形下都保持 `StackShaped`；
- `structRules_safeL_stackShaped`：任意只含行换位 / 行取反、且行下标有界的
  结构规则表，既整体 `RulesSafeL` 又保持 `StackShaped`；
- `scaleThenStruct_safeL_stackShaped`：把“先 scale、再任意有界结构表”合成
  一层完整的 `RulesSafeL + StackShaped` 结论；
- `applyRules_struct_prefix`：有界结构表只改当前两层，前缀与尾部 `rest`
  原样保留，并给出变换后两层的 `rows` 等式；
- `normalizeRuleListRows_safeL_stackShaped`：用 `orig`（规则表与行数来源）和
  `cur`（当前层栈）两套逐层 `rows` 相同的层表做归纳，证整条递归规则表
  既 `RulesSafeL` 又保持 `StackShaped`；
- `normalizeRuleListRows_structuralRuleTable_safeL_stackShaped`：把
  `structuralRuleTable` 直接代入上述递归定理，得到 Rust 形状规则表的
  整表安全与形状保持；
- `scaleRulesUpTo_forward_eq` / `structuralRulesFor_forward_eq`：scale 块与结构块
  分别保持任意输入上的前向输出。
- Rust `normalize_rules_check_before_apply_on_evolving_net` 逐条在 evolving
  scratch 上先 `check` 再 `apply`，并断言整串执行后前向不变。

边界：整条递归 `normalizeRuleListRows` 的 `RulesSafeL` 已闭合：`applyRules_struct_prefix`
证结构块只改当前两层、尾部 `rest` 原样保留，递归定理用 `orig` / `cur`
两套逐层 `rows` 相同的层表归纳，把 `StackShaped` 与行数等式接到 `k+1`；
`normalizeRuleListRows_structuralRuleTable_safeL_stackShaped` 直接覆盖
Rust 形状的逐层结构表。`Safe` 仍是 Lean 命题，不是
Rust `GaugeRule::check` 的逐位等价；`Shape` 只覆盖行长条件，不覆盖 `scale` 的
f32 位模式、`bias_f32`、`resid`；最终 `Net` 写回与整条候选路径的 `Safe` /
前向不变已由 §6.5.39 的 `selected_writeback_rules_safe` 接上。
这些定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.10 首行预筛与整键最小：`WSPGaugePrefilter`（2026-12-11）

`choices_at_min_layer_key` 先按首行键筛掉不可能达到本层最小键的候选，再在剩余
候选里取整条层键的最小值。`WSPGaugePrefilter` 把这两步的集合语义抬成定理：

- `FullKeyMin l i`：候选 `i` 的整条层键不被任何候选严格击败；
- `FirstRowMin l i`：候选 `i` 的带符号首行键不被任何候选严格击败；
- `fullKeyMin_implies_firstRowMin`：整键最小元一定通过首行预筛——若某候选首行键
  严格更小，`candidate_first_row_filter` 给出整条层键也严格更小，矛盾；
- `keptByLayerFilter_iff_fullKeyMin`：`FirstRowMin ∧ FullKeyMin` 恰好等价于
  `FullKeyMin`，过滤器既不丢最小元，也不把非最小元留下；
- `candidateKeys` / `candidateKeys_equal_length`：把候选键表接到
  `WSPCanonicalKey.exists_argmin`；
- `exists_fullKeyMin` / `exists_firstRowMin`：候选总数恒为正，过滤不会剪空。

边界：这里证的是过滤器的谓词语义，不是 Rust `choices_at_min_layer_key` 的逐行
实现；`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。这些定理
仍只有 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.11 计算出的最小层键：`WSPGaugeChoice`（2026-12-11）

§6.5.10 只把“整键最小”当成谓词，没有证明 Rust `min_layer_key` 真的能算出这个
下界，也没有证明 `choices_at_min_layer_key` 的 `kept` 恰好收集到这些候选。
`WSPGaugeChoice` 补上这一层计算语义：

- `KeyLt_iff_lt`：自定义字典序 `KeyLt` 与 `List Int` 自带 `<` 一致；
- `keyLtBool`：用 `decide (a < b)` 实现的键比较，`keyLtBool_eq_true_iff` 证它
  等价于 `KeyLt`，且公理面只有 `[propext]`；
- `keyMin?` / `candidateMinKey`：choice-free 的列表最小键计算，对应 Rust
  `min_layer_key`；
- `keyMin?_mem` / `keyMin?_isLowerBound`：返回值属于原表，且没有任何键严格小于
  它；
- `candidateMinKey_isLayerLowerBound`：`candidateMinKey l` 是 `candidateKeys l`
  的 `IsLayerLowerBound`；
- `candidateMinKey_prunes`：把下界代入 `layer_lower_bound_excludes_full_key`，
  得到“`best` 严格小于本层全部候选键时，整棵子树都不可能追上”的剪枝结论；
- `keptByMinKey`：按“层键等于算出的最小值”收集候选编号；
- `keptByMinKey_iff_fullKeyMin`：收集结果恰是 `FullKeyMin` 集合；
- `keptByMinKey_subset_firstRowMin`：这些候选全部通过首行预筛。

边界：`keptByMinKey` 建模的是 `choices_at_min_layer_key` 的**集合结果**，其
best/kept 左到右一遍扫描实现由 §6.5.12 的 `WSPGaugeScan` 覆盖；`layerKey` 仍
不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。上述主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.12 一遍扫描的 best/kept 循环：`WSPGaugeScan`（2026-12-11）

§6.5.11 证明了“算出的最小值”和“集合结果”，但 `choices_at_min_layer_key` 在
Rust 里是一遍从左到右的扫描：维护 `best_key`，遇到更小键就清空 `kept`，遇到
相等键就追加编号。`WSPGaugeScan` 把这个循环本身抬成定理：

- `scanChoices keys xs best kept`：按 `xs` 顺序扫描，`best` 是当前最小键，
  `kept` 是达到 `best` 的编号表；
- `ScanInv` / `scanChoices_inv`：循环不变量——`best` 是已处理前缀的最小键，
  `kept` 恰是前缀中键等于 `best` 的编号；`done` / `todo` 的 `Nodup` 与不相交
  保证编号不会重复追加；
- `range_nodup_choiceFree`：`List.range` 的 choice-free 无重复性；库中的
  `List.nodup_range` 会带 `Classical.choice`；
- `scanChoices_kept_iff_key`：扫描结束时 `kept` 恰是键等于 `best` 的候选编号；
- `scanChoices_best_mem` / `scanChoices_best_isLayerLowerBound`：`best` 是候选键
  且是层内下界；
- `scanChoices_best_eq_candidateMinKey`：`best` 就是 `candidateMinKey`，与
  `min_layer_key` 的返回值一致；
- `scanChoices_kept_iff_fullKeyMin`：`kept` 恰是 `FullKeyMin` 集合；
- `exists_scanChoices_best_and_kept_fullKeyMin`：存在版——不需要预先给出
  `best`，候选表非空时一定算出，且 `kept` 仍恰是 `FullKeyMin`。

边界：本文件建模的是**不带首行预筛**的扫描；预筛分支由 §6.5.13 的
`WSPGaugeFilterScan` 接上，预筛的集合语义另由 §6.5.10 的 `WSPGaugePrefilter`
覆盖。`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.13 首行预筛接进扫描：`WSPGaugeFilterScan`（2026-12-11）

§6.5.12 的扫描不含首行预筛；Rust 的 `choices_at_min_layer_key` 先用
`rows × 2` 行键表算出 `best_row`，只有首行键等于 `best_row` 的候选才进入
`best_key` / `kept` 循环。`WSPGaugeFilterScan` 把这个分支接进同一套编号：

- `firstRowKey l i`：候选 `i` 的带符号首行键（`candidateFirstRow` 转 `Int`）；
- `firstRowKeys` / `firstRowMinKey`：全部候选首行键表与表上最小值，choice-free；
- `firstRowAllowed l i`：界内且首行键等于 `firstRowMinKey` 的 allowed 表；
- `firstRowMin_strict_of_not`：若 `FirstRowMin l i` 且 `¬ FirstRowMin l j`，则
  `i` 的首行键严格小于 `j`；再用 `candidate_first_row_filter` 得整条层键也严格
  更小——被预筛丢掉的候选不可能达到最小层键；
- `filteredIndices` / `scanChoices_filtered_inv` / `scanChoices_filtered_kept_iff_key`：
  把预筛写成 `List.filter allowed` 后交给 `scanChoices`，过滤表仍 `Nodup`，扫描
  不变量与“`kept` 恰是键等于 `best` 的编号”保持；
- `scanChoices_filtered_kept_iff_fullKeyMin`：若 `allowed i = true ↔ FirstRowMin l i`，
  过滤后扫描的 `kept` 恰是 `FullKeyMin` 集合；反向用 `FullKeyMin` 下界 +
  `candidateKeys_equal_length` + `KeyLt.trichotomy` 证键相等；
- `firstRowAllowed_iff_firstRowMin`：具体 allowed 表与 `FirstRowMin` 等价；
- `scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` /
  `exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin`：把具体
  allowed 表接到扫描结果，后者不需要预先给出 `best`。

边界：`filteredIndices` 是“先过滤再扫描”，Rust 是在同一遍循环里跳过
`allowed=false`；成员结果相同，代价映射未建模。`firstRowAllowed` 的最小值按
`candidateCount` 个候选首行键枚举，Rust 按 `rows × 2` 行键表压缩；行键表等价见
§6.5.14，内联循环见 §6.5.15。`layerKey` 仍不含 `scale` 的 f32 位模式、
`bias_f32`、`resid`。主定理均为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.14 行键表压缩：`WSPGaugeRowTable`（2026-12-11）

§6.5.13 的 `firstRowAllowed` 枚举 `candidateCount` 个候选首行键；Rust 实际先用
`rows × 2` 的行/符号表算出 `best_row`。`WSPGaugeRowTable` 证明两种最小值相同：

- `rowKey` / `rowKeys`：单行带符号键，以及每行正、反两项的 `rows × 2` 表；
- `rowIndex n r s = r * (n-1)! * 2^n + mask`：让候选首行恰好是第 `r` 行、符号
  `s` 的显式编号；`permAt_mul_fact_head` 证 `permAt` 的首项是 `r`（用
  `unrank_cons` 直接算，不经过带 choice 的 `permAt_surjective`）；
- `candidatePerm_rowIndex` / `candidateSigns_rowIndex`：编号的置换首项与符号首项
  分别就是 `r` / `s`；
- `exists_candidate_rowKey`：每个行键都出现在候选首行键表里；
- `firstRowKey_mem_rowKeys`：每个候选首行键都出现在行键表里；
- `firstRowMinKey_eq_rowMinKey`：由互相包含 + `KeyLt.trichotomy` 得两张表最小值
  相同；
- `rowAllowed` 用行表最小值定义 allowed 表，`rowAllowed_iff_firstRowMin` 把它接到
  `FirstRowMin`。

边界：`rowKeys` 仍是 Lean `List`，没有建模 Rust 的只读切片/迭代器代价；
`rowAllowed` 仍按候选编号查 `firstRowKey`，没有把 `perm[0] * 2 + sign[0]` 的
下标算术单独建模。主定理均为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.15 一遍循环内跳过：`WSPGaugeInlineScan`（2026-12-11）

§6.5.13 把预筛写成“先过滤再扫描”；Rust 在同一遍循环里 `allowed == false` 就
`continue`。`WSPGaugeInlineScan` 补上这个字面循环：

- `scanChoicesAllowed`：每个编号先查 `allowed`，false 直接跳过，true 再走
  `best` / `kept` 分支；
- `scanChoicesAllowed_eq_filter`：对任意键表、任意初始 `best` / `kept`，内联扫描
  等于对 `List.filter allowed xs` 调 `scanChoices`；证明只按 `allowed i` 分两支，
  每支用归纳假设；
- `scanChoicesAllowed_rowAllowed_eq_filtered`：把 `rowAllowed` 接到行表最小值，
  内联结果等于 `filteredIndices` 版结果；
- `scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin`：内联扫描的 `kept`
  恰是 `FullKeyMin` 集合；
- `exists_scanChoicesAllowed_with_rowPrefilter_best_and_kept_fullKeyMin`：存在版；
- `choicesAtMinLayerKey`：按 Rust 返回 `(kept, skipped)`，`skipped` 精确取
  `candidateCount - kept.length`；它包含“通过预筛但键非最小”的候选，不只是
  预筛丢弃数；
- `choicesAtMinLayerKey_zero_rows`：`rows = 0` 时直接返回
  `(List.range (candidateCount l), 0)`，对应 Rust
  `rows == 0 || count == 0` 的早退；`candidateCount` 对任意 `rows` 都为正，因此
  `count == 0` 分支不可达；
- `scanChoicesAllowedBounded`：扫描量超过预算返回 `none`，`..._eq_none_iff`
  证明这与 `budget < xs.length` 等价，不返回部分结果。

边界：`choicesAtMinLayerKey` 的 `skipped` 与 Rust 末尾
`count - kept.len()` 同式；零行早退已由 `choicesAtMinLayerKey_zero_rows` 对齐，
`candidateCount` 的正性排除 `count == 0` 分支。`scanChoicesAllowedBounded` 只建模
单层 `scanned > max_scan_work` 的拒绝，`search` 的累计扫描预算与节点预算如何和
真实搜索状态组合仍未建模，剪枝骨架见 §6.5.18。`rowAllowed` 仍按候选编号查
`firstRowKey`，没有单独建模 `perm[0] * 2 + sign[0]` 的行表下标算术；前缀
`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`，尾部结构见
§6.5.16。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.16 层键三值前缀 + f32 尾部：`WSPGaugeFullKey`（2026-12-11）

Rust `layer_key` 在 `rows` / `cols`、三值权重、三值偏置之后，还拼 `scales` 的
f32 位模式、`bias_f32` 位模式与 `is_residual`。Lean 的 `Layer` 没有这些字段，
`WSPGaugeFullKey` 不扩展 `Layer`，而是把尾部抽成独立结构：

- `LayerKeyTail`：`scaleBits`、`biasF32Bits`、`resid`，`toKey` 按 Rust 顺序拼接；
- `fullLayerKey l t = layerKey l ++ t.toKey`；
- `fullLayerKey_prefix`：前 `(layerKey l).length` 位恰是 `layerKey l`；
- `fullLayerKey_length`：长度 = 前缀长度 + scale 位数 + bias_f32 位数 + 1；
- `fullLayerKey_lt_of_layerKey_lt`：前缀严格更小时，尾部取什么都仍更小；
- `fullLayerKey_lt_iff`：前缀等长时，完整键更小 ⇔ 前缀更小，或前缀相等且尾部
  更小；
- `fullLayerKey_eq_iff`：前缀等长时，完整键相等 ⇔ 前缀相等且尾部相等；
- `LayerKeyTail.toKey_inj`：尾部三段长度对齐时，`toKey` 相等可逐段拆回
  `scaleBits`、`biasF32Bits` 与 `resid`；
- `fullLayerKey_inj_with_tail` ★：形状合法的两层、尾部 `scaleBits` 正好编码
  `s`、且 `bias_f32` 位数相同时，完整层键相等可同时恢复整层与尾部——`bias_f32`
  与残差不再只是外部注释，而是层键里可判别的字段。

结论是 f32 尾部只在“三值前缀完全相等”的平局里参与判别；已有的候选枚举、预筛与
`kept` 精确性仍作用在 `layerKey` 前缀上。实际 `f32::to_bits`、`bias_f32` 与
`resid` 的取值由 Rust 测试 `layer_key_splits_into_trit_prefix_and_f32_tail`
锚定，不在 Lean 内计算。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.17 尾部恒定时的完整键 kept：`WSPGaugeFullKeyScan`（2026-12-11）

`WSPGaugeFullKey` 证明了完整键的字典序分解，`WSPGaugeInlineScan` 证明了前缀上的
`kept` 精确性。`WSPGaugeFullKeyScan` 把两者接起来：

- `FullKeyMinWithTail`：`fullLayerKey (candidateLayer l i) (tailOf i)` 不被任何
  同层候选严格击败；
- `candidateLayer_key_length_eq`：同层任意两个候选的三值前缀层键等长；
- `fullKeyMinWithTail_iff_fullKeyMin`：若 `tailOf` 对同层所有候选逐位相同，则
  完整键 argmin ⇔ 前缀 argmin；
- `choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail`：`kept` 在完整键语义下恰是
  `FullKeyMinWithTail` 集合；
- `exists_choicesAtMinLayerKey_best_and_kept_fullKeyMinWithTail`：存在版。

这覆盖 Rust `normalize` 之后的普通网：scale 全 1.0、`bias_f32` 为空、`resid`
假，尾部逐位恒定，所以前缀 `kept` 可以直接当成完整键的 `kept`。非归一化网的
`scales` 会随行置换移动，尾部不再恒定，必须用 §6.5.16 的完整分解，不在本模块
覆盖范围。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.18 抽象搜索树剪枝：`WSPCanonicalSearch`（2026-12-11）

`search` 是带 incumbent 的深度优先搜索：前缀比 `best` 大就整棵剪掉；有的层用
`min_layer_key` 算出下界，下界仍大于 `best` 也剪掉；叶子才用 `net_key` 更新
`best`。`WSPCanonicalSearch` 把这个控制骨架抽出来：

- `SearchTree`：`leaf key` 带叶子键，`node lower left right` 带该子树全部叶子的
  下界 `lower`；任意叉可编码成右倾二叉链；
- `leaves`：中序拼接全部叶子键；
- `Sound t`：每个节点的 `lower` 不被其子树任何叶子键严格小于；
- `SearchTree.visit t best`：`best` 是 incumbent；若 `best` 严格小于 `lower`，
  返回 `best` 并剪掉整棵子树，否则先访问左子树，再用其结果访问右子树；叶子处用
  `keyLtBool` 更新 incumbent；
- `BestSound best ks`：`some b` 要求 `b ∈ ks` 且 `ks` 中没有键严格小于 `b`；
  `none` 只允许 `ks = []`；
- `visit_sound`：`BestSound best seen → Sound t →
  BestSound (visit t best) (seen ++ leaves t)`，即剪掉的子树不可能藏着更优键；
- `visit_some`：已有 incumbent 时 `visit` 一定返回某个 incumbent，不会静默
  返回 `none`；
- `visit_none_mem` / `visit_none_no_beat`：从空 incumbent 出发，返回的 `b` 是
  叶子，且树中没有键严格小于 `b`；
- `ofKeys` / `sound_ofKeys`：把同一层候选键表铺成右倾搜索树；若 `lb` 是该表的
  `IsLayerLowerBound`，每个节点下界都可靠；
- `visit_ofKeys_no_beat`：在 `ofKeys` 上从空 incumbent 出发，返回的 `b` 是候选
  之一，且该层没有候选严格小于 `b`；
- `nodes` / `stackNodes`：单棵树与待访问栈的节点总数；
- `visitBounded fuel stack best`：累计节点预算版显式栈 DFS，每访问一个节点（含被
  剪掉的节点）扣一格，空栈返回当前 incumbent，预算为 0 且栈非空返回 `none`；
- `visitBounded_eq_visitStack`：成功返回的 incumbent 与显式栈语义 `visitStack`
  完全一致；
- `visitBounded_result_eq_visit`：任何成功返回的有界 DFS，其结果都等于无界
  `visit`；预算只决定是否继续，不会返回另一个键；
- `visitBounded_some_of_stackNodes_le` / `visitBounded_exists_of_stackNodes_le`：
  `stackNodes stack ≤ fuel` 时一定成功，不会假报错；
- `visitBounded_exists_of_nodes_le`：`nodes t ≤ fuel` 时存在成功返回，且返回的
  结果恰好是无界 `visit` 的结果。

`Sound` 对应实际搜索里的下界证书：前缀单调性、`layer_lower_bound_excludes_candidate`
与 `min_layer_key` 的性质由 `WSPCanonicalKey` 提供，本模块不重新构造 `Net`。
`visit` 不建模 `stats`、`dedup` 和规则应用；节点预算的完整契约“够则成功、成功则
同值、不足才失败”已经闭合，累计扫描预算仍由 `WSPBudget` / `WSPBudgetPair` 单独
证明，尚未与节点预算合成同一个状态机，也未与真实 `Net` 状态合成同一状态机。主定理
为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.19 `search` 两条早退的精确性：`WSPCanonicalPrefix`（2026-12-11）

`search` 在进入本层候选前有两条早退：已完成前缀严格大于 incumbent 前缀；或前缀
相等、但本层 `min_layer_key` 下界仍严格大于 incumbent 的当前层键。前一条由
`WSPCanonicalSearch.visit_sound` 的抽象下界剪枝覆盖，但没有单独的前缀语义；后一条
只证过单层候选，没有接“整棵子树”。`WSPCanonicalPrefix` 把这两条早退各自闭合：

- `PrefixOf pre k`：`pre` 是 `k` 的前缀；`PrefixOf.trans` 证传递；
- `KeyLt.append_right`：`KeyLt a b → KeyLt a (b ++ c)`，即前缀更小时拼任意后缀
  仍更小；
- `prefix_prune_leaf`：`KeyLt best pre` 且 `pre` 是叶子前缀，则 `best < leaf`；
- `Subtree`：一个搜索节点下的全部叶子，带完成前缀 `pre`、本层候选表 `level`、
  保留分支候选 `candidates`；`candidate_mem` 证保留分支都来自 `level`，
  `leaf_prefix` 证每个叶子都经某个分支候选延伸 `pre`；
- `Subtree.prefix_prune`：`KeyLt best pre` 时子树没有更优叶子；
- `Subtree.layer_lower_prune`：若 `best = pre ++ bestLayer ++ bestSuffix`，
  `level` 的全部候选等长且以 `lower` 为下界，`bestLayer < lower`，则子树没有
  更优叶子；直接复用 `layer_lower_bound_excludes_full_key`；
- `PruneAt`：把两条早退写成 `byPrefix` / `byLower` 证书；
  `PruneAt.all_above` 证任一证书都蕴含“子树全部叶子严格大于 incumbent”。

边界：`candidates` 表示已经过滤到本层最小键的分支，过滤本身的精确性仍由
`WSPCanonicalKey` 与 `WSPGaugeInlineScan` 负责；这里不重建 `Net`、`layer_choices`、
`dedup`、`stats`，也不把 `PruneAt` 与节点预算合成同一个递归状态机。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.20 逐层 argmin 过滤：`WSPCanonicalLayerSearch`（2026-12-11）

`search` 在每个节点先调用 `choices_at_min_layer_key`，只对达到本层最小层键的候选
递归。`WSPCanonicalLayerSearch` 把这一步从“一条选定路径”变成可执行枚举：

- `keysAtMin xs`：用 `keyMin?` 算出最小值，再保留全部等于最小值的候选；
- `allPaths levels`：每层任取一个候选的全部完整路径；
- `layerPaths levels`：每层只从 `keysAtMin` 取候选的全部完整路径；
- `mem_keysAtMin_of`：`k ∈ keysAtMin xs ↔ k ∈ xs ∧ k = m`（`m` 是
  `keyMin? xs` 的返回值）；
- `keysAtMin_subset` / `keysAtMin_min`：保留候选属于本层，且本层没有键严格小于
  它；
- `keysAtMin_ne_nil`：原层非空时 `keysAtMin` 非空；
- `layerPaths_pathArgmin`：`layerPaths` 中每条路径逐层都是 argmin；
- `layerPaths_mem_global_min`：`layerPaths` 中任一路径的 `concatKeys` 不被
  `allPaths` 中任何完整路径严格击败；
- `exists_layerPaths` / `exists_layerPaths_global_min`：各层非空时路径表非空，
  因而存在一条逐层 argmin 且全局最小的路径。

边界：`levels` 是抽象的逐层候选键表；真实搜索里下一层候选会随上一层选择的行置换
改变，`Net`、`layer_choices`、`dedup`、`stats` 与累计预算仍未进入模型。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.21 状态依赖分支：`WSPCanonicalStateSearch`（2026-12-11）

`WSPCanonicalLayerSearch` 的 `levels` 是固定的逐层候选表；真实搜索里，上一层选中的
行置换会经 `candidateNextLayer` 改写下一层，所以下一层的 `candidateKeys` 依赖当前
分支。`WSPCanonicalStateSearch` 把状态转移显式参数化：

- `pathsFrom step finish n s`：从状态 `s` 出发，每步按 `step` 任选分支走 `n` 步，
  叶子键由 `finish` 补齐；
- `minBranches step s`：只保留本步层键达到最小值的分支；
- `layerPathsFrom step finish n s`：每步只走 `minBranches` 的路径；
- `layerPathsFrom_subset_paths`：过滤路径仍是完整路径；
- `minBranches_best`：本步非空时至少留下一个分支，且本步没有分支的层键严格小于
  它；
- `layerBranches`：真实层表状态的分支，键是 `layerKey (candidateLayer l i)`，
  子状态是 `candidateNextLayer L1 l i :: post`（丢掉已完成的当前层，对应
  Rust `search(layer+1)`）；`layerBranches_child_length` 证每步层数减一；
- `layerBranches_keys`：分键表恰是 `candidateKeys l`；
- `layerBranches_uniform_of_shape`：本层形状合法时各分支键等长；
- `Live` / `live_paths` / `live_layerPathsFrom`：每步都有分支时两条路径表不会被
  剪空；
- `exists_layerPath_not_lt`：非最小分支可被某条保留路径严格击败；
- `exists_layerPath_global_min`：并列最小键通向不同子状态时，在保留子树中再取
  一次最小，就得到不被任何完整路径严格击败的保留路径；
- `LayerShaped` / `StateShaped`：单层与层栈的形状不变量；
- `candidateLayer_shaped` / `candidateNextLayer_shaped` / `live_layerBranches`：
  候选与列动作保住形状，层数足够时 `layerBranches` 是活的；
- `layerBranches_exists_global_min`：真实层栈上的全局最小实例；
- `keyMin?_layerPaths_eq_keyMin?_paths` / `layerBranches_min_eq`：过滤搜索的
  `keyMin?` 等于全路径的 `keyMin?`，即 Rust `search` 返回的 best 值就是全枚举
  最小键；
- `KeyLt.trichotomy_total`：无长度前提的三分，取最小不再要求所有整键等长；
- `removePair` / `dedupBranches`：按 `(分支键, 子状态键)` 的兄弟去重，保留第一次
  出现；
- `exists_mem_dedupBranches`：每个被去掉的分支都有一个同键的保留分支；
- `dedupPathsFrom` / `exists_dedupPath_value_eq` /
  `keyMin?_dedupPaths_eq_layerPaths`：在“子状态键相等蕴含子树路径集合相同”的
  同余前提下，去重前后的 `keyMin?` 相等；
- `dedupBranches_ne_nil` / `live_dedupPathsFrom`：去重不会把非空分支表或活状态的
  路径表剪空；
- `dedupBranches_length_le` / `dedupBranches_length_add_dropped`：去重不增长度，
  长度差就是 `stats.deduped` 在该层跳过的分支数；
- `dedupBranches_pairs_nodup` / `mem_pair_dedupBranches`：去重后的
  `(分支键, 子状态键)` 表无重复，且成员集合与输入完全相同；
- `removePair_eq_self_of_not_mem_pair` / `dedupBranches_eq_self_of_pairs_nodup`：
  pair 表已无重复时删除与去重都是恒等；`dedupBranches_idem`：去重幂等；
- `minBranches_length_le`：层内 argmin 过滤不增长度；
- `filteredAt` / `dedupedAt` / `keptAt` / `filtered_add_deduped_add_kept`：
  单节点 `扫描 = 过滤 + 去重 + 展开`，对应 Rust `stats` 的四个计数；
- `scannedTotal` / `filteredTotal` / `dedupedTotal` / `keptTotal` /
  `scannedTotal_eq_sum`：整棵过滤搜索树上的同一守恒；
- `keyCostTree`：把去重过滤搜索树铺成 `BudgetPair.CostTree`，内部节点扫描代价是
  本层候选总数；
- `scanWork_keyCostTree` / `walk_keyCostTree_contract`：`CostTree` 的累计扫描量
  恰是 `scannedTotal`，`BudgetPair.walk` 成功当且仅当扫描预算覆盖它（另需节点
  预算），返回值就是全部叶子键；
- `keys_keyCostTree` / `keys_keyCostTree_nil`：`CostTree.keys` 恰是去重路径表的
  拼接键（`pre ++ concatKeys p`，空前缀时就是 `concatKeys p`）；
- `walk_keyCostTree_keys` / `walk_keyCostTree_min` / `exists_walk_keyCostTree_min`：
  有界 `walk` 返回的键表就是去重路径键表；预算覆盖 `visitCount` 与 `scannedTotal`
  时，返回键表的 `keyMin?` 等于 `layerPathsFrom` 的最小键；
- `keyMin?_dedupPaths_eq_layerPaths_of_injective`：`key` 在状态上单射时，同余前提
  自动成立，去重不改变最小键。

边界：去重引理把 `key` 当作抽象代表元，`net_key` 去重还需要“键相等 ⇒ 子树相同”
的碰撞自由前提（`hcong`）；`Net` 的 `stats` 与累计预算仍未进入这个模型。主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.22 `net_key` 单射与端到端去重/预算（2026-12-11）

`WSPCanonicalNetKey` 把“`net_key` 全字段序列化单射”从 Rust 注释变成 Lean 定理：

- `map_toInt_inj` / `weightKey_inj_aux`：`Trit.toInt` 单射，因此行主序权重键在
  “行数相同、每行等宽”的层上单射；
- `layerKey_inj_of_shaped`：形状合法的两层 `layerKey` 相等时，`rows` / `cols` /
  `w` / `b` 全部相等；
- `scaleKey` / `scaleKeys_inj`：`s` 的 `(分子, 分母)` 编码单射；
- `fullLayerKey` / `fullLayerKey_inj_of_shaped`：骨架后接 scale 编码，完整层键
  相等即整层相等；
- `netKey` / `netKey_inj_of_state_shaped`：逐层完整键拼接后，在 `StateShaped`
  层栈上 `netKey` 相等即层栈相等；
- `layerBranches_dedup_min_eq`：用上面的单射性消掉 `hcong`，`net_key` 兄弟去重
  不改变过滤搜索的最小键；
- `layerBranches_walk_min` / `layerBranches_walk_min_all`：有界 `walk` 返回的
  最小键等于过滤搜索、乃至全候选 `pathsFrom` 的最小键；
- `walk_none_iff` / `walk_keyCostTree_none_iff`：预算不足恰好返回 `none`，
  不会静默回退；
- `concatKeys_map_append_tail_lt_iff`：两块表逐位等长时，给每块拼同一个 `tail`
  不改变整串拼接键的 `KeyLt`；
- `netKey_eq_concatKeys_append_tail_of_uniform`：所有层 `scaleKeys` 同尾时，
  `netKey` 等于“每层层键后接同一尾”的拼接；
- `netKey_lt_iff_skeleton_lt_of_uniform`：同尾、同层数、逐位层键等长时，
  整网 `netKey` 的严格序等价于骨架键拼接的严格序；
- `layerDims` / `StateDimsEq` / `layerBranches_child_dims`：层维度指纹与逐位同维
  不变量，`layerBranches` 的每个子状态与原状态逐位同维；
- `layerBranches_blockLengths_eq_of_dims` / `layerBranches_blockLengths_getD`：
  逐位同维的两条层栈，其固定深度路径的块长表逐位相同；
- `layerBranches_path_blocks_lt_iff`：真实路径的“逐位层键等长”前提已消掉，
  给每块拼同一个 `tail` 不改变整串键的 `KeyLt`；
- `fullPathsFrom` / `layerFullBranches` / `layerFinishFull`：携带
  `(骨架块, scale 尾)` 的路径模型，`mem_pathsFrom_of_mem_fullPathsFrom`
  把骨架投影映回 `pathsFrom`；
- `concatKeys_map_pair_append_lt_iff` / `layerFullPaths_lt_iff`：逐块尾版本，
  逐位块长和逐位尾相等时，`(骨架 ++ 尾)` 的整串序等价于骨架序；
- `layerTail_eq_scaleKeys`：路径模型里的尾与 `scaleKeys` 完全一致；
- `LayerUniformScale` / `StateUniformScale` / `candidateLayer_uniform` /
  `candidateNextLayer_uniform`：每层 scale 全相同时，候选层与下一层列动作
  都保持该不变量；`candidateLayer_tail_eq_of_uniform` 证同层候选的尾与编号无关；
- `layerFinishFull_snd_eq_of_dims_uniform`：逐位同维、两边 scale 均匀时，叶子
  尾相同；
- `layerFullPaths_tail_eq_of_dims_uniform`：把上述不变量沿 `fullPathsFrom`
  归纳到叶子，得两条完整路径逐位尾相等；
- `layerFullPaths_lt_iff_of_uniform`：真实层栈上的完整路径 `(骨架 ++ 尾)`
  整串序等价于骨架序，块长与尾相等都不再作为外部前提；
- `swapTwo_replicate` / `swapTwoAt_replicate` / `Layer.*_uniform` /
  `swapAdjacentAt_uniform` / `swapAdjacentRowAt_uniform` /
  `negateRowAt_uniform`：结构规则在“每层 scale 全相同”下保持该不变量；
- `Layer.setScale_uniform` / `setScaleAt_uniform`：把某行 scale 覆盖成 `q` 仍保持
  “每层全为 `q`”；`RulePreservesUniform` / `gaugeRule_apply_uniform` 把它抬到
  单条 `GaugeRule`，`applyRules_uniform` 再抬到任意规则表；
  `scaleRulesUpTo_preserves` 证逐行 scale 序列满足该条件。于是 normalize 的
  scale 段与其后的取反/换位规则，只要规则表中没有其他 scale 值，就不会破坏
  均匀 1；
- `PrefixUniform` / `prefixUniform_swapAdjacentAt` /
  `prefixUniform_swapAdjacentRowAt` / `prefixUniform_negateRowAt`：逐层交错时
  只需“前 `k` 层已均匀”的前缀不变量；第 `k` 层结构规则只改本层行与下一层列，
  下一层列不碰 `s`，所以 `pre ++ [l]` 前缀保持均匀；
- `structuralRules_prefixUniform` / `scaleThenStructural_prefixUniform`：把
  “本层逐行 scale 归一 + 同层结构规则”作为一个块，证块后前缀多一层且均匀
  为 1。这正对应 Rust `normalize_rules` 的逐层交错顺序；
- `applyRules_append`：规则表拼接对应函数复合，给递归拼接提供代数律；
- `swapAdjacentAt_length` / `swapAdjacentRowAt_length` / `negateRowAt_length` /
  `setScaleAt_length` / `GaugeRule.apply_layers_length` /
  `applyRules_layers_length`：结构规则与 scale 规则都不改层数，给递归时
  `take/drop` 的层数算术提供依据；
- `swapAdjacentAt_rows` / `swapAdjacentRowAt_rows` / `negateRowAt_rows` /
  `setScaleAt_rows`：结构规则与 scale 规则都不改各层的 `rows` 投影；
  `GaugeRule.apply_rows` / `applyRules_rows` 抬到任意规则表，于是递归后继层
  的 `rows` 表与原始层表逐位相同；
- `Layer.swapRowsAdj_shaped` / `Layer.swapRowsAtAdj_shaped` /
  `Layer.swapColsAdj_shaped` / `Layer.negateRowAt_shaped`：结构规则保住
  `LayerShaped`；`swapAdjacentAt_shaped` / `swapAdjacentRowAt_shaped` /
  `negateRowAt_shaped` 再抬到整栈 `StateShaped`，`structuralRules_shaped`
  证同层结构规则表整体保形状；`stateShaped_unitScaleAt_head` 单独覆盖
  “只把当前层 scale 归一”后的整栈形状；
- `normalizeRuleListRows`：只按各层 `rows` 表生成的递归规则表，每层是
  `[scaleRulesUpTo k rows] ++ struct k`，最后一层只做 scale，结构与
  Rust `normalize_rules` 的逐层交错一致；
- `normalizeRuleListRows_prefixUniform`：对任意逐层结构规则表 `struct`
  （每层只含该层的 `swapAdjacent` / `swapAdjacentRow` / `negateRow`），
  只要入口前缀均匀且整栈形状良好，执行完整递归规则表后前缀扩到
  `k + L.length`；证明用 `take (k+1)` / `drop (k+1)` 拆出块后的新前缀与
  后缀，再用 `applyRules_rows` 把后缀 `rows` 表接回 `ih`；
- `normalizeRuleListRows_stateUniform`：取空前缀与 `k = 0`，任意形状良好的
  层表经这条递归规则表归一后，所有 scale 都是 1；
- `firstNonzero`：逐行先看权重、后看偏置，取第一个非零三值量，对应 Rust
  `first_nonzero`；`negateRows` 选出首个非零为 `False` 的行，
  `negateRulesFor` 把它们变成该层的 `NegateRow` 规则表，并证其成员只能是
  `negateRow k row`；
- `structuralRulesFor`：把一层的结构规则表写成
  `negateRulesFor l k ++ swaps.map (swapAdjacentRow k)`，即“先逐行取反，
  再做一串相邻行换位”；`structuralRulesFor_allowed` 证其每条成员都落在
  该层允许的三种结构规则内；
- `structuralRuleTable`：按层表逐层取 `structuralRulesFor`，最后一层不取；
  `structuralRuleTable_allowed` 证整张逐层规则表满足递归定理的前提；
- `normalizeRuleListRows_stateUniform_rustShape`：把上述 Rust 形状的结构规则表
  直接代入递归定理，得任意形状良好的层表经该表归一后整栈 scale 均为 1；
- `StackShaped`：递归安全所需的整栈不变量，逐层 `LayerShaped` 加每对相邻层
  `Shape`；`stackShaped_swapPair` / `stackShaped_negatePair` 在任意前缀处保持它，
  `swapRules_stackShaped` / `negRules_stackShaped` / `structuralRulesFor_stackShaped`
  把保持性抬到整段结构块；
- `scaleRulesUpTo_stackShaped` / `scaleRulesUpTo_stackShaped_single`：逐行 scale
  归一在“有下一层”与“最后一层”两种情形下都保持 `StackShaped`；
- `structRules_safeL_stackShaped`：任意只含行换位 / 行取反、且行下标有界的
  结构规则表，既整体 `RulesSafeL` 又保持 `StackShaped`；
- `scaleThenStruct_safeL_stackShaped`：把“先 scale、再任意有界结构表”合成
  单层完整的 `RulesSafeL + StackShaped` 结论；
- `applyRules_struct_prefix` / `normalizeRuleListRows_safeL_stackShaped`：
  前者证结构表只改当前两层且尾部 `rest` 原样保留，后者用 `orig` / `cur`
  两套逐层 `rows` 相同的层表归纳，得到整条递归规则表的 `RulesSafeL` 与
  `StackShaped`；
- `normalizeRuleListRows_structuralRuleTable_safeL_stackShaped`：把 Rust 形状的
  `structuralRuleTable` 直接代入递归定理。

边界：Lean `Layer` 没有 `bias_f32` / `resid` 字段，`netKey` 覆盖
`rows`/`cols`/权重/偏置/`s`；`bias_f32` 与残差仍由 `WSPGaugeFullKey` 的尾部模型
和 Rust 测试锚定。完整路径的“逐位层键等长”与“逐位 scale 尾相等”现均由
`StateShaped` + `StateUniformScale` 从真实候选路径推出。`setOnes` /
`setScalesOneLayer` 逐行把 scale 改成 1，`scaleRulesUpTo` 是对应的
`setScale` 规则序列，`scaleRulesUpTo_eq_unitScale` 证它执行完恰好得到
`unitScaleLayer`；`stateUniformScale_unitScale` 再给任意层表逐层归一后
`StateUniformScale 1`，`layerFullPaths_lt_iff_unitScale` 因而不再需要入口
假设。结构规则的均匀保持已抬到 `GaugeRule` 与规则表（`gaugeRule_apply_uniform` /
`applyRules_uniform`），递归规则表也已闭合到 `normalizeRuleListRows_stateUniform`：
不再需要“前缀已经均匀”作为外部前提，任意形状良好的层表执行完整递归表后
整栈 scale 均为 1。`structuralRulesFor` / `structuralRuleTable` 进一步把
Rust 的“逐行取反 + 相邻行换位”规则形状接上，`normalizeRuleListRows_stateUniform_rustShape`
直接覆盖这一类规则表。这里有一个关键的范围区分：**scale 均匀性对
`swaps` 的具体内容不敏感**，定理对任意 `swaps : Nat → List Nat` 成立，因此
Rust 冒泡 pass 产出的真实换位序列无需在 Lean 里重新生成，也自动被覆盖。
安全侧现在已从“逐块”推进到“单层 scale + 任意有界结构表”，并进一步闭合到
整条递归规则表：`applyRules_struct_prefix` 证结构块只改当前两层、尾部 `rest`
原样保留；`normalizeRuleListRows_safeL_stackShaped` 用 `orig` / `cur`
两套逐层 `rows` 相同的层表归纳，得到整表 `RulesSafeL` 与 `StackShaped`；
`normalizeRuleListRows_structuralRuleTable_safeL_stackShaped` 把 Rust 形状的
`structuralRuleTable` 直接代入。
行序规范形已推进到“可执行比较器 + 具体排序排列”：`WSPGaugeRowSort` 把
`rowKey` 的字典序做成 `rowKeyLeBool`（`rowKeyLeBool_eq_true_iff`、
`rowKeyLe_trans` / `rowKeyLe_total`，均无 `Classical.choice`），用
`List.mergeSort` 构造 `rowOrder` / `sortLayer`，证明
`sortLayer_sorted : SortedRowKeys (sortLayer l)`；`sortLayer_eq_applySwaps`
把该排列实现成具体相邻换位序列 `sortSwaps`，`structuralRulesFor_target_sorted`
再把“取反 + `sortSwaps`”的单层结构块接到真实 `GaugeRule` 执行后的目标层。
仍未闭合的是 Rust 自己的冒泡 pass：Lean 侧排序正确性目前证的是
`mergeSort` 排列，`normalize_rules` 的逐 pass 冒泡序列尚未逐步对拍；另外
递归 `normalizeRuleListRows` 的 `struct` 仍是固定规则表，而真实 normalize
的 `swaps` 依赖当前 `scratch` 层，状态依赖的规则表生成还未接进递归模型。
Rust `normalize_sorts_hidden_rows_and_flips_first_nonzero` 继续用 oracle 测试
锚定该性质（隐藏层行键升序、首个非零不再为 Neg）；
`normalize_is_idempotent_on_random_nets` 进一步断言第二次 normalize 不再改写，
即第一遍已经到达该启发式的不动点。Rust
`normalize_rules_are_blocked_by_layer_and_phase` 现在锚定规则表的
逐层分块顺序（每层先 scale，再取反，最后换位；输出层只有 scale），正好
对应 `normalizeRuleListRows` 的拼接形状。`first_nonzero` 的取反选择与规则
形状已经建模。Rust
`normalize_rules_only_use_uniform_preserving_edits` 检查生成表确实只含
`SetScale 1`、`NegateRow` 与 `SwapAdjacentRow`，并新增断言结构规则只落在
隐藏层。Rust 侧
`layer_key_tail_is_constant_for_normalized_networks` 断言 normalize 后每层
scale 全为 1。端到端逐网相等继续由 Rust
`five_row_state_dedup_matches_exhaustive_search` 等测试锚定。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.23 行序规范形：`WSPGaugeRowSort`（2026-12-12）

`WSPGaugeRowSort` 把 `row_key` 的字典序比较从 Prop 变成可执行 Bool，并给出
一个具体的排序排列：

- `RowKeyLe`：按列表结构直接定义的字典序非严格序，避开核心
  `List.le_trans` / `List.le_total` 的 `Classical.choice`；
- `rowKeyLeBool` / `rowKeyLeBool_eq_true_iff`：可执行比较器与规范说明；
- `rowKeyLe_refl` / `rowKeyLe_trans` / `rowKeyLe_total`：自反、传递、全序，
  均 choice-free；
- `rowOrder`：`List.range l.rows` 按 `rowKey` 用 `List.mergeSort` 排序后的行号表；
  `rowOrder_perm` / `rowOrder_length` / `rowOrder_lt` 证它是 `range` 的排列；
- `sortLayer`：按 `rowOrder` 同步重排 `w` / `b` / `s`；
  `sortLayer_rowKey` 证排序后第 `k` 行的键就是原层第 `rowOrder[k]` 行的键；
- `SortedRowKeys` 用 `List.range l.rows` 上的逐对 `RowKeyLe` 表达（强于相邻序），
  以便直接接 `List.mergeSort` 的 `Pairwise` 正确性；
- `sortedRowKeys_iff_adjacent`：逐对序与“相邻行键非降”等价，后者正是 Rust
  oracle 测试检查的形状；
- `sortLayer_sorted`：`SortedRowKeys (sortLayer l)`；
- `sortSwaps` / `sortLayer_eq_applySwaps`：把 `rowOrder` 实现成
  `permSwapsAux` 产生的具体相邻换位序列，排序层恰好是 `applySwaps` 的结果；
- `exists_applySwaps_sorted`：任意形状良好层都存在一条相邻换位序列把它排成
  `SortedRowKeys`；
- `applyNegs_shaped`：整段取反保持 `LayerShaped`；
- `applyRules_negateRulesFor_layers` / `applyRules_structuralRulesFor_target`：
  一层取反规则表、以及“取反 + 换位”完整结构规则表执行后的精确层表；
- `structuralRulesFor_target_sorted`：结构块执行后目标层就是
  `sortLayer (l.applyNegs (negateRows l))`，且满足 `SortedRowKeys`；
- `rowKey_eq_w_b` / `rowKey_eq_row`：等行键意味着 `w` / `b` 相同；在均匀
  scale 下 `s` 也相同，所以等键行在排序中不可区分；
- `sortLayer_shaped` / `sortLayer_uniform`：排序保持 `LayerShaped` 与
  `LayerUniformScale 1`；
- `range_map_getD` / `map_getD_range_of_length`：`range length` 上的 `getD`
  还原整个列表；
- `rowOrder_sortLayer` / `sortLayer_idem`：已排序层的 `rowOrder` 就是
  `range`，且 `sortLayer (sortLayer l) = sortLayer l`——行序规范形是排序的
  不动点，对应 Rust `normalize_is_idempotent_on_random_nets` 的行序部分；
- `rowOrder_eq_range_of_sorted` / `sortLayer_eq_self_of_sorted`：形状良好且
  已满足 `SortedRowKeys` 的层直接是 `sortLayer` 的不动点；
- `normalizeLayer_target_sorted`：把“逐行 `setScale` 到 1 + 取反 +
  `sortSwaps` 换位”的整层块一次执行后，目标层精确等于
  `sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))`，
  且同时满足 `SortedRowKeys` 与 `LayerUniformScale 1`；
- `sortSwaps_lt`：`sortSwaps` 的每个下标都在行范围内；
- `normalizeLayerStep_safe_forward`：同一整层块既 `RulesSafeL`，又保持整网
  前向输出逐位不变。

边界：排序正确性证的是 `mergeSort` 排列，不是 Rust `normalize_rules` 的
逐 pass 冒泡；状态依赖规则表与多层递归已在 §6.5.24 接上。Rust 的冒泡结果
仍由 `normalize_sorts_hidden_rows_and_flips_first_nonzero` 锚定。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.24 状态依赖多层规则表：`WSPGaugeRowSort`（2026-12-12）

真实 Rust `normalize_rules` 的每层 `swaps` 依赖前一层列取反后的当前 `scratch`
层，固定规则表无法表达。§6.5.24 把规则表改成“已处理前缀 `pre` + 当前层 +
剩余层”的状态依赖递归：

- `layerNormalizeSwaps l`：基于 `(unitScaleLayer l).applyNegs (negateRows ...)`
  的行序换位序列；
- `layerNormalizeTarget l`：该层规范化后的目标层，即
  `sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))`；
- `layerNormalizeNext l L1`：下一层先按当前层取反结果做 `applyColNegs`，再做
  `applyColSwaps (layerNormalizeSwaps l)`；
- `normalizeLayersStateful l rest` / `normalizeLayers L`：逐层规范化的语义模型，
  隐藏层用 `layerNormalizeTarget`，最后输出层只做 `unitScaleLayer`；
- `normalizeRuleListStateful pre l rest` / `normalizeRulesStateful pre L`：状态
  依赖规则表，规则下标始终是 `pre.length`；
- `normalizeLayerBlock_layers`：单层块（scale + 取反 + 换位）执行后的整张层表
  精确结果；
- `normalizeLayerBlock_stackShaped`：整层块执行后仍保持 `StackShaped`，这是
  递归能继续的前提；
- `normalizeRuleListStateful_layers`：状态依赖规则表执行后的层表**精确等于**
  `pre ++ normalizeLayersStateful l rest`；
- `normalizeRuleListStateful_safeL`：状态依赖规则表整体 `RulesSafeL`，归纳中
  显式携带块后层栈与新的 `pre`；
- `normalizeRulesStateful_layers` / `normalizeRulesStateful_safeL` /
  `normalizeRulesStateful_forward_eq`：从空前缀开始的整表精确结果、整体安全、
  以及整网前向输出逐位不变；
- `layerNormalizeTarget_sorted` / `layerNormalizeTarget_uniform`：单层目标层
  无条件满足 `SortedRowKeys` 与 `LayerUniformScale 1`；
- `SortedExceptLast` / `normalizeLayersStateful_sortedExceptLast` /
  `normalizeLayers_uniform`：语义 normalize 的所有隐藏层有序、所有层
  scale 全为 1；
- `normalizeRulesStateful_target_sorted`：把规范形直接抬到真实规则执行后的
  层表——`SortedExceptLast` 且逐层 scale 全为 1；
- `foldl_seq_apply` / `foldSeqRules_apply`：左嵌套 `Seq { first, second }`
  折叠的 `apply` 等于按表顺序执行，对应 Rust `normalize_rule` 的折叠结构；
- `normalizeNet` / `normalizeNet_layers` / `normalizeNet_forward` /
  `normalizeNet_target_sorted`：`normalize` 的端到端模型——层表精确等于
  `normalizeLayers`、前向逐位不变、隐藏层有序且全层 scale 为 1；
- `foldl_seq_safe` / `rulesSafeL_foldSeqRules_safe` / `normalizeNet_rule_safe`：
  `RulesSafeL` 逐条安全可传到 `normalize_rule` 折出的单条规则 `Safe`，即
  Rust `GaugeRule::check` 作用的对象；
- `rowKeyLe_antisymm`：行键双向非降 ⇒ 键相等，排序唯一性的核心序性质；
- `applySwaps_perm` / `applySwaps_uniform` / `applySwaps_shaped`：整行换位是
  排列、保持均匀 scale 与层形状；
- `rowKey_eq_w_b_cross` / `rowKey_eq_row_cross`：跨层等行键在 `w` / `b` / `s`
  上同一；
- `rowKeys` / `rowKeys_sorted` / `layer_eq_of_rowKeys_eq`：行键表、逐对序，
  以及“行键表相同 + 形状/均匀 scale ⇒ 两层相等”；
- `rowKeys_sortLayer` / `rowKeys_applySwaps_perm` / `rowKeys_sortLayer_perm`：
  `sortLayer` 的行键表与整行换位后的行键表都是原表的排列；
- `applySwaps_eq_sortLayer_of_sorted` ★：均匀 scale 下，任何把行排成
  `SortedRowKeys` 的整行换位结果都等于 `sortLayer`——Rust 冒泡排序的**结果**
  与 Lean `mergeSort` 一致，不再只是 oracle 锚定；
- `layerNormalize_swaps_eq_target` ★：把这条唯一性直接接到真实单层 normalize：
  置 1 + 取反后的层，任意把它排成 `SortedRowKeys` 的换位序列，结果都等于
  `layerNormalizeTarget`。

边界：Rust `normalize_rules` 的逐 pass 冒泡序列仍未与 Lean 排列逐步对拍；但冒泡
算法本身与排序**结果**的一致已在 §6.5.25 闭合。`GaugeRule.Safe` 与 Rust
`GaugeRule::check` **不是**逐位等价：`Safe` 允许相邻层只有 1 行/1 列，而 Rust
`patch` 的 `require_cols(..., 2)` 与 `Edit::SwapRows` 会拒绝。§6.5.27 已用加强版
`SafeChecked` 把这组行列边界显式补上，并证明它仍推出 `Safe`；原 `Safe` 保持
较弱口径，候选规则序列尚未整体切换到 `SafeChecked`。`bias_f32` / 残差、端到端
`canonicalize` refinement 仍由 Rust oracle 测试锚定。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.25 冒泡排序模型：`WSPGaugeBubble`（2026-12-12）

Rust `normalize_rules` 的排序循环是“外层 `pass` 逐轮缩短内层上界 + 内层相邻
比较交换”。§6.5.25 把这条循环建模成通用列表算法，再实例化到行键：

- `goSplit le c xs`：把当前最大值一路带到尾部，返回“其余元素保持相对顺序 +
  最大值”；
- `sort le l`：每轮把当前最大值放到末尾，再递归排序剩余前缀，正是 Rust
  外层 `pass` 逐轮缩短上界的行为；
- `sort_sorted` ★：只假设 `le` 自反、传递、全序，证 `sort le l` 输出按 `le`
  有序；
- `sortKeys_sorted`：实例化 `le := rowKeyLeBool`，行键列表经冒泡排序后逐对
  `RowKeyLe`；
- `rowKeys_applySwaps` ★：整行换位串作用在行键表上，等于直接对行键表做同一
  换位串（由 `wbRows_applySwaps` 与 `applySwaps_map` 得到）；
- `keyedRows` / `sortKeyedRows` / `bubbleOrder`：把 `(行键, 行号)` 配对后冒泡，
  `bubbleOrder` 是冒泡产生的行号排列；
- `bubbleSortLayer`：按 `bubbleOrder` 用 `permSwapsAux` 重排整行；
- `bubbleSortLayer_rowKeys`：冒泡层结果的行键表等于排序后配对表的 `fst`；
- `bubbleSortLayer_sorted` ★：冒泡层结果满足 `SortedRowKeys`；
- `bubbleSortLayer_eq_sortLayer` ★：在 `LayerShaped` 与均匀 scale 下，由
  `applySwaps_eq_sortLayer_of_sorted` 直接得到冒泡层结果 = `sortLayer`。

边界：`bubbleSortLayer` 用 `permSwapsAux` 实现同一个最终行号排列，不是 Rust
逐 pass 的换位序列本身；逐步对拍仍未做。主定理均为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.26 Rust 冒泡循环：逐 pass 全域对拍与有限证书：`WSPGaugeBubbleRust`（2026-12-12）

§6.5.25 用 `permSwapsAux` 实现同一个最终排列，Rust 真实循环的逐 pass 序列仍未
逐步对拍。§6.5.26 把该循环逐字建模，先给出机器可检查的有限证书，再把单 pass
模拟与外层分解做成全域证明：

- `rustStep`：比较 `keys[order[j]]` 与 `keys[order[j+1]]`，严格逆序时交换
  `order[j] / order[j+1]`；
- `rustPass` / `rustBubbleOrder`：内层 `j ∈ [0, rows-1-pass)`，外层
  `pass ∈ [0, rows)`，初始 `order = [0, ..., rows-1]`；
- `rustBubbleKeys`：按最终 `order` 取回行键表；
- `rustStep_perm` / `rustPass_perm` / `rustBubbleOrder_perm` /
  `rustBubbleKeys_perm`：整条循环只是重排，不丢行、不重复；
- `rustScan` / `rustScan_map`：把内层循环展开成“携带当前较大者向右扫描”的
  递归版，并证明它的键序列正好是 `Bubble.passAux`；
- `rustPass_zero_eq_pass_of_nonempty` ★：任意非空 `order` 上，
  `rustPass keys order 0` 的键序列 = `Bubble.pass rowKeyLeBool (order 的键序列)`；
- `rustPass_append_suffix_pass` / `foldl_rustPass_append_shift`：外层已排好的
  后缀在后续 pass 中保持不动，剩余 pass 只作用于前缀；
- `rustBubbleFrom_map` ★：对任意初始 `order`，整个外层折叠的键序列 =
  `Bubble.sort` 对该键序列的排序；
- `rustBubbleKeys_eq_sortKeys` ★★：`rustBubbleKeys keys = sortKeys keys`，对任意
  长度、任意行键表成立；
- `rustScan_map_keyed` / `rustPass_zero_eq_pass_of_nonempty_keyed`：把行号与行键
  配对后，单 pass 的配对序列 = `Bubble.pass` 在配对表上的结果，相等键保持原
  相对顺序；
- `rustBubbleFrom_keyed` / `rustBubbleOrder_keyed`：整个外层折叠携带
  `(行键, 行号)` 配对，结果 = `Bubble.sort` 对配对表的排序；
- `rustBubbleOrder_eq_bubbleOrder` ★★：对任意层 `l`，
  `rustBubbleOrder (rowKeys l) = bubbleOrder l`，最终 `order` 数组与 Lean 冒泡
  产生的行号排列逐项相等；
- `applySwaps_rustBubbleOrder`：`permSwapsAux` 由该 `order` 生成的换位序列作用在
  `range l.rows` 上，正好回到同一个 `order`；
- `rustBubbleSwaps_ne_permSwapsAux` ★（负结果）：Rust 实际换位序列与
  `permSwapsAux` 的换位串**不相等**；三行降序键表 `[[1], [0], [-1]]` 上分别为
  `[0, 1, 0]` 与 `[1, 0, 1]`，但最终 `order` 都是 `[2, 1, 0]`；
- `sortExec` / `sortExec_eq_sort`：给抽象冒泡加显式燃料，使内核 `decide`
  可以展开；`sortExec_eq_sort` 证明它与良基版 `sort` 在 `l.length` 上一致；
- `rustBubbleKeys_eq_sortKeysExec_small` ★：在长度 ≤ 4、字母表
  `{[], [-1], [0], [1]}` 的全部 341 个行键表上，内核 `decide` 证明
  Rust 循环结果 = 抽象冒泡结果，只依赖 `[propext]`；
- `rustBubbleKeys_eq_sortKeys_of_mem_small`：从有限证书取出逐表结论。

边界：全域证明把 `rustPass` 的内层上界写成 `order.length - 1 - pass`；循环
每一步都保持 `order.length = keys.length`，所以它与 Rust 源码的
`rows - 1 - pass` 等价，且让前缀归纳直接落到尾部。有限证书保留为独立的
`decide` 锚点，不再承担“唯一证据”。全域主定理公理面
`[propext, Quot.sound]`，无 `Classical.choice`。最终 `order` 数组与
`bubbleOrder` 逐项对齐；换位序列级相等已由 `rustBubbleSwaps_ne_permSwapsAux`
证伪，因此不再把它当作待证缺口——两套实现只在最终排列上对拍。

### 6.5.27 与 Rust `check` 对齐的加强版 Safe：`WSPGaugeRuleCheck`（2026-12-12）

§6.5.24 登记了 `GaugeRule.Safe` 与 Rust `GaugeRule::check` 的行列边界差：
`Safe` 只要求前向不变所需的行长条件，Rust 还会检查 `require_cols` 与
`Edit::SwapRows` 的边界。§6.5.27 新增 `SafeChecked`，把缺口显式补上：

- `swapAdjacent`：`2 ≤ L0.rows` 与 `2 ≤ L1.cols`；
- `swapAdjacentRow`：`row + 1 < L0.rows` 与 `row + 2 ≤ L1.cols`；
- `negateRow`：`row < L0.rows` 与 `row < L1.cols`；
- `setScale`：目标层存在、`row < L0.rows`、`0 < value`；
- `seq`：第二条在第一条执行后的网上检查；
- 结构规则额外要求所在层栈 `StackShaped`，对应 Rust `Net` 构造期已保证的形状。

关键定理：

- `safeChecked_safe` ★：`SafeChecked r n x → r.Safe n x`，加强版仍落在原前向
  不变定理的适用范围内；
- `safeChecked_forward_eq`：直接由 `GaugeRule.forward_eq` 得规则执行后整网前向
  逐位不变；
- `safe_swapAdjacent_1x1` / `not_safeChecked_swapAdjacent_1x1`：`1×1` 层栈上
  `Safe` 接受、`SafeChecked` 拒绝，机器检查地复现原负结果；
- `safe_swapAdjacentRow_1x1` / `not_safeChecked_swapAdjacentRow_1x1`：同一 `1×1`
  层栈上的行换位版本；
- Rust 端 `gauge_check_bounds::swap_adjacent_check_needs_two_rows_and_cols`：`1×1`
  网络拒绝 `SwapAdjacent` / `SwapAdjacentRow`、接受 `NegateRow`；`2×2` 网络接受
  `SwapAdjacent`，但 `row = 1` 的 `SwapAdjacentRow` 越界。

边界：`SafeChecked` 只对齐 `check` 的行列边界，不建模 `Patch` 的事务执行、
`bias_f32`、`resid` 或 f32 位模式；候选规则序列的生成与整体安全证明仍走原
`Safe`，尚未切换到 `SafeChecked`。主定理均为 `[propext, Quot.sound]`，无
`Classical.choice`。

### 6.5.28 归一化输出接搜索：`WSPCanonicalNormalizeSearch`（2026-12-12）

§6.5.21 的 `layerBranches_min_eq` 需要输入层栈满足 `StateShaped`，而真实
`canonicalize` 的搜索起点是 `normalize_rule(net)` 的输出。§6.5.28 补这两端的
形状与长度桥：

- `layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped`：单层目标与下一层
  归一化都保持 `LayerShaped`；
- `normalizeLayersStateful_stateShaped` / `normalizeLayers_stateShaped`：整栈
  归一化保持 `StateShaped`，因此归一化输出可直接喂给 `layerBranches`；
- `normalizeLayers_stackShaped` ★：整栈归一化也保持 `StackShaped`。递归体里
  `target l` 后接的是递归输出的 `target (next l L1)`，所以拆成
  `shape_normalize_next`（左 `target`、右 `next`，用于只剩一层时接
  `unitScaleLayer`）与 `shape_normalize_target`（左 `target`、右 `target next`，
  用于继续递归）两条；`shape_applyColNegs_left` / `shape_applyColSwaps_left`
  负责 `next` 相对 `L1` 的列动作不改 `Shape`；
- `normalizeNet_layers_stackShaped`：经 `normalizeNet_layers` 落到真实
  `normalizeNet` 的层表，归一化输出可直接作为后续 zipper 搜索的输入；
- `normalizeNet_layers_uniform`：归一化输出每层 scale 全为 1，可直接套
  `layerFullPaths_lt_iff_unitScale` 的均匀性前提；
- `normalizeNet_zipper_chooseFirstMin_fullNet` ★：把前一条与
  `zipper_chooseFirstMin_fullNet` 组合，真实 `normalizeNet` 输出上的 first-min
  zipper 直接给出一张完整最小网；
- `zipper_statePaths_keys_eq_fullPaths`：zipper 全候选键表与
  `fullPathsFrom layerFullBranches` 的完整键表逐项相同；
- `fullPaths_map_fst_eq_pathsFrom` / `fullPaths_skeletonKeys_eq_pathsFrom_keys`：
  完整路径树投影到骨架后，恰好是过滤搜索 `pathsFrom layerBranches` 的路径树和键表；
- `normalizeLayers_length`：归一化不改变层数，`n + 1 ≤ L.length` 的搜索步数
  前提可原样搬到 `normalizeLayers L`；
- `normalizeLayers_layerBranches_min_eq` ★：在 `normalizeLayers L` 上，
  `layerPathsFrom` 的整键最小值等于 `pathsFrom` 的整键最小值；
- `normalizeNet_layerBranches_min_eq` ★：经 `normalizeNet_layers` 落到
  `(normalizeNet L).layers`，即真实 `canonicalize` 搜索起点的层表。

边界：这组定理证明“归一化输出仍满足搜索所需形状，且在该输出上过滤搜索的
最小键等于全路径最小键”，**不是**“`normalize` 前后搜索最小键相同”，也不是
“`canonicalize` 选中的 `Net` 就是全局最小网”。`layerBranches` 的子状态现已
丢掉已完成的当前层（`candidateNextLayer L1 l i :: post`），
`layerBranches_child_length` 证每步层数减一，所以 `n > 1` 的递归与 Rust
`search(layer+1)` 的逐层推进一致，不再重复处理已完成层。状态路径模型与完整网
恢复已由 §6.5.29 / §6.5.30 补上；仍未闭合的是 `normalize` 前后最小键相同。
主定理均为 `[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.29 状态路径与 argmin 选择：`WSPCanonicalStatePath`（2026-12-12）

§6.5.28 之后，搜索最小键已经能接归一化输出，但 `pathsFrom` 仍只返回键路径。
§6.5.29 补通用状态路径层：

- `statePathsFrom`：与 `pathsFrom` 同构，叶子带 `(键路径, 最终状态)`；
- `stateLayerPathsFrom`：只走 `minBranches` 的状态路径；
- `statePathsFrom_keys` / `stateLayerPathsFrom_keys`：投影回 `pathsFrom` /
  `layerPathsFrom`，状态路径没有改变原搜索树；
- `chooseMinState?`：按 `concatKeys` 的整键选最小状态，相等时保留最后一个；
- `chooseFirstMinState?`：同序扫描下并列最小键保留**第一个**，对应 Rust `search`
  的严格 `key < best_key`；
- `chooseFirstMinState?_key` / `_mem` / `_isSome`：选中键等于 `keyMin?`、来自原表、
  非空表必有选中项；
- `chooseMinState?_key`：选中状态的整键恰好等于 `keyMin?`；
- `chooseMinState?_mem` / `chooseMinState?_key_isLowerBound`：选中状态来自原表，
  且没有更小的整键；
- `layerBranches_statePaths_min_eq` ★：过滤状态路径的最小整键等于全状态路径的
  最小整键。

边界：叶子状态目前只是 `layerBranches` 的**剩余后缀**，不是完整层栈；完整
`Net` 恢复由下一节 `WSPCanonicalNetZipper` 的前缀累积模型补上。本模块只负责
“带出状态 + argmin 选择 + 最小键证书”。主定理公理面为 `[propext, Quot.sound]`，
`chooseMinState?_key` / `_mem` 只带 `[propext]`，均无 `Classical.choice`。

### 6.5.30 完整网 zipper 与选中网最小键：`WSPCanonicalNetZipper`（2026-12-12）

§6.5.29 的叶子状态仍是剩余后缀。§6.5.30 改成携带前缀的 zipper 状态
`(pre, cur)`：`pre` 是已经落定的 `candidateLayer`，`cur` 是尚未处理的层；
每步把候选层追加到 `pre`，用 `candidateNextLayer` 改写下一层，并丢掉当前层。
叶子整网就是 `pre ++ cur`，键用 Rust 同款 `netKey`。

关键定理：

- `layerZipperStep` / `layerZipperFinish`：逐字对应 Rust `search` 的候选层
  选择与叶子 `net_key`；
- `zipper_child_cur_length` / `zipper_statePaths_cur_length`：每步 `cur` 少一层，
  走 `n` 步后 `cur.length + n = L.length`；
- `zipper_statePaths_pre_length`：`pre` 恰好累积 `n` 层；
- `zipper_statePaths_fullKey` ★：`netKey pre ++ concatKeys path =
  netKey (pre ++ cur)`；根状态 `pre = []` 时，路径键就是最终整网键；
- `zipper_chooseFirstMin_fullKey` / `zipper_chooseFirstMin_fullNet` ★：
  `chooseFirstMinState?` 选中的状态给出完整整网 `pre ++ cur`，其长度等于输入层数，
  `cur` 恰剩一层，且整网 `netKey` 等于全部 zipper 路径的最小键；并列最小键时
  保留第一个，与 Rust `search` 的严格 `<` 对齐；
- `zipper_statePaths_keys_eq_fullPaths`：zipper 全候选键表与
  `fullPathsFrom layerFullBranches` 的完整键表逐项相同；
- `fullPaths_min_skeletonKey_eq_pathsFromMin`：完整键最小的路径，其骨架键也是
  `pathsFrom layerBranches` 的最小键；
- `zipper_chooseFirstMin_skeletonKey_eq_pathsFromMin`：first-min zipper 选中的网
  对应某条完整路径，该路径的骨架键同时是过滤搜索最小键；
- `normalizeNet_zipper_skeletonKey_eq_pathsFromMin`：上述结论自动落到真实
  `normalizeNet` 输出，形状与均匀 scale 前提由归一化桥提供；
- `layerZipperStep_keys_eq_range_map`：zipper 分支键表就是
  `List.range (candidateCount l)` 的升序映射，和 `keptByMinKey` 的编号升序使用
  同一个索引顺序；`keptByMinKey_pairwise_lt` / `_sublist_range` 证 Rust `kept`
  的编号严格递增且是 `range` 的子序列；
- `keyMin?_map_append_tail_of_length`：等长键拼同一尾，`keyMin?` 与 `++ tail`
  可交换；`keyMin?_map_fullLayerKey_candidates` 在 `LayerShaped` /
  `LayerUniformScale 1` 下把它落到候选层完整键；
- `zipperMinFullKey` / `layerZipperKeptStep`：zipper 只保留完整层键达到本层
  最小值的候选；`layerZipperKeptStep_eq_keptByMinKey` ★ 逐分支证它正好等于
  Rust `keptByMinKey` 编号升序展开的分支；
- `layerZipperKeptStep_eq_minBranches`：同一过滤也就是
  `minBranches layerZipperStep`；`layerZipperKeptStateStep` 把它包装成单状态
  step，`statePathsFrom_zipperKept_eq_stateLayerPaths` ★ 沿步数归纳证
  “逐层 kept 的 zipper 递归路径表”恰好等于 `stateLayerPathsFrom layerZipperStep`；
- `zipper_stateLayerPaths_min_eq` ★：过滤 zipper 与全候选 zipper 的最小整键相同；
  `zipper_chooseFirstMin_stateLayerPaths_state_eq` ★ 进一步证 first-min 选中的
  `(pre, cur)` 状态相同——最小键相同后，用 `zipper_statePaths_fullKey` 把路径键
  变成 `netKey`，再用 `netKey_inj_of_state_shaped` 与 `pre` 长度定出同一个状态；
- `normalizeNet_zipper_chooseFirstMin_stateLayerPaths_state_eq` ★：把上一条接到
  真实 `normalizeNet` 输出，均匀 scale 与形状由归一化定理自动提供；
  `normalizeNet_zipper_chooseFirstMin_filtered_fullNet` ★ 给出存在形式：过滤搜索
  选中的状态，其整网完整键就是全候选 zipper 的最小键；
- `zipper_statePaths_dims` / `zipper_statePaths_uniform`：zipper 每条状态路径的
  最终网与起始网逐位同维，并保持同一均匀 scale；`candidateLayer_dims` /
  `candidateNextLayer_dims` 是两条单步不变量；
- `netKey_lt_iff_skeleton_lt_of_dims_uniform`：同维、同均匀 scale 的两张形状合法
  网，`netKey` 严格序等价于骨架键 `concatKeys (map layerKey)` 严格序；
  `zipper_statePaths_netKey_lt_iff_skeleton` 把它落到 zipper 任意两条状态路径；
- `zipper_chooseFirstMin_skeleton_min_filtered` ★：过滤 zipper 的 first-min 选中
  状态，其骨架键就是过滤状态路径表的 `keyMin?`；证明用
  `keyMin?_map_eq_of_orderIso` 把整网键上的最小性搬到骨架键，再用
  `zipper_statePaths_fullKey` 把路径键换成整网键；
- `normalizeNet_zipper_chooseFirstMin_skeleton_min` ★：直接落到真实
  `normalizeNet` 输出，形状与单位 scale 由归一化桥自动提供；这条闭合了“选中网
  自身的骨架键 = 过滤搜索最小键”的最后一个缺口；
- `normalizeNet_zipper_chooseFirstMin_full_and_skeleton_min` ★：把上述两条最小性
  落在同一个 first-min 状态上——过滤 `stateLayerPathsFrom` 选中的 `q` 同时满足
  整网键 = 全候选 `statePathsFrom` 最小键、骨架键 = 过滤状态路径最小键，整网长度
  等于归一化层数；
- `normalizeNet_single_layer_fullKey_ne` / `normalizeNet_single_layer_searchMin_ne`
  ★：负结果。`netKey` 包含 `scaleKeys`，`normalize` 把 scale 归一为 1；单层
  `1×1`、`s = [2]` 的原始整网键与归一化整网键不同，搜索最小键也不同。因此
  “`normalize` 前后原始层栈最小键相同”不是待证命题，应删除。

公理面：`zipper_chooseFirstMin_fullNet`、`fullPaths_min_skeletonKey_eq_pathsFromMin`
与 `layerZipperStep_keys_eq_range_map` 为 `[propext, Quot.sound]`；键表桥接
`zipper_statePaths_keys_eq_fullPaths`、skeleton 最小键传递及
`normalizeNet_zipper_skeletonKey_eq_pathsFromMin` 依赖 `Classical.choice`，属于
证明级桥接，不影响可执行路径。新加的 `zipper_stateLayerPaths_min_eq` 与
`zipper_chooseFirstMin_stateLayerPaths_state_eq` 均为 `[propext, Quot.sound]`。
边界：`chooseMinState?` 旧函数仍保留（并列保留最后一个）；`chooseFirstMinState?`
在 `statePathsFrom` 的候选顺序下对应 Rust 的 first-min。单层 `kept` 过滤已由
`layerZipperKeptStep_eq_keptByMinKey` 逐分支对齐，递归路径表也由
`statePathsFrom_zipperKept_eq_stateLayerPaths` 对齐，first-min 选中状态已由
`zipper_chooseFirstMin_stateLayerPaths_state_eq` 接上；`normalize` 前后原始层栈的
最小键相同已被 `normalizeNet_single_layer_searchMin_ne` 否定，不再作为目标。
“选中网自身的骨架键 = 过滤搜索最小键”已由
`normalizeNet_zipper_chooseFirstMin_skeleton_min` 闭合：同维、同均匀 scale 下
`netKey` 与骨架键序等价，再用 `keyMin?_map_eq_of_orderIso` 搬运最小性。
已由 §6.5.31 的 `searchBest` 补上逐层递归与键正确性；仍未闭合的是搜索返回的
具体状态与 first-min 状态相等、`PrefixOf` 两条剪枝、`seen` 去重与 `stats` /
预算截断合成同一状态机。候选两两不同性不是必要前提；Rust
`choices_at_min_layer_key` 的逐行过滤顺序与首行预筛下标已由
`WSPGaugeRowTable` 的 `rowAllowed_eq_table_lookup` / `rowKeys_getElem?` 对拍。

### 6.5.31 可执行 `searchBest` 与 incumbent 键/状态正确性：`WSPCanonicalBestSearch`（2026-12-12）

Rust `search` 的 `best` / `best_key` 更新是严格 `<`：只有新叶子键严格更小时才
替换，相等保留先到的叶子。本模块先把这一层抽成可执行定义，再向上接到完整
`searchBest` 与真实 `normalizeNet` 输出：

- `mergeBest`：两个 `Option (key × state)` 的合并，比较方向固定为“后到分支键
  是否严格小于当前 incumbent”，相等保留 incumbent；
- `foldBest`：对一组已经带键的分支做 `foldr`，较早分支在并列时胜出；
- `chooseFirstMinState?_singleton_cons` / `foldBest_eq_chooseFirstMin` ★：
  `foldBest` 选出的键与状态，等于 `chooseFirstMinState?` 在单键路径表上的结果；
- `foldBest_key_eq_keyMin` / `foldBest_key_lowerBound` / `foldBest_mem`：折叠结果
  的键等于 `keyMin?`，且该键既是分支键表的成员又是下界；
- `keyMin?_map_append_same_left` / `keyMin?_flatMap_eq_filterMap`：把层键前缀
  提到 `keyMin?` 外，并把整棵子树最小键拆成各分支最小键；
- `searchBest` ★：逐层 incumbent 深度优先搜索。叶子返回 `finish s`；内部节点对
  每个候选先递归，再把本层分支键 `c.1` 拼到子搜索最小键前，用 `foldBest` 合并；
- `searchBest_key_eq_keyMin` ★：`searchBest` 返回的键就是全部 `statePathsFrom`
  整键表的最小值；证明对深度归纳，逐层用上面的 `keyMin?` 分解；
- `mergeBest_assoc` / `foldBest_append`：incumbent 合并可结合，折叠可按分支表
  拆分；`foldBest_map_prefix` / `foldBest_filterMap_foldBest_map` 把同一层键前缀
  与“先分支内折叠、再整体折叠”对齐；
- `flatStatePathsFrom` / `searchBest_eq_foldBest_flat` ★：把状态路径键直接拼成
  扁平 `List Int`，`searchBest` 正好等于整张扁平路径表上的 `foldBest`；
- `searchBest_eq_foldBest_statePaths` ★ / `searchBest_mem_statePaths`：`searchBest`
  返回的状态就是全部 `statePathsFrom` 路径按 `concatKeys` 摊平后的 first-min 状态，
  且该状态一定来自某条完整状态路径；
- `foldBest_state_eq_chooseFirstMin_statePaths` /
  `searchBest_state_eq_chooseFirstMin_statePaths` ★：把扁平 `foldBest` 与分层
  `chooseFirstMinState?` 的状态选择对齐；
- `searchBest_zipper_state_eq_stateLayerPaths` ★：`searchBest` 返回的 `(pre, cur)`
  状态，与逐层 kept 过滤后 zipper first-min 选中的状态相同；
- `searchBest_normalizeNet_state_eq_selected` ★：在栈形输入上，`searchBest` 返回的
  键与状态正好是 `normalizeNet` 后 first-min 选中网的 `netKey` 与 `(pre, cur)`；
- `foldBest_key_eq_visit_ofKeys` / `visit_ofKeys_eq_keyMin` ★：单层 incumbent
  折叠的键等于 `SearchTree.visit` 在层下界剪枝下的返回值；
- `searchBest_normalizeNet_key_eq_selected` ★：在栈形输入上，`searchBest` 的键
  等于 `normalizeNet` 后 first-min 选中网的 `netKey`。

边界：`searchBest` 的递归分支组合、具体状态与真实 `normalizeNet` 后的 first-min
选网已在键与状态两层闭合；`PrefixOf` 的前缀剪枝、`seen` 去重、`stats.nodes` /
`stats.scanned` 计数仍未嵌进同一递归。`searchBest` 状态主定理公理面为
`[propext, Quot.sound]`；`searchBest_normalizeNet_key_eq_selected` /
`searchBest_normalizeNet_state_eq_selected` 因引用规范化存在性结论带
`Classical.choice`。

### 6.5.32 前缀剪枝嵌回逐层递归：`WSPCanonicalPrunedSearch`（2026-12-13）

Rust `search` 在递归入口先比较“已完成层键前缀”与 incumbent 的同长前缀；当前
前缀更大就整棵剪掉。`WSPCanonicalPrefix` 已有 `Subtree.prefix_prune` /
`PruneAt.byPrefix` 的单步证书，本节把它嵌回同一个逐层递归，并同时给出保守版与
Rust 原版条件：

- `searchBestPre`：与 `searchBest` 相同的逐层 incumbent 搜索，但显式携带已完成
  前缀 `pre`，叶子键为 `pre ++ finish s`；
- `searchBestPre_eq_map_prefix` / `searchBestPre_nil`：显式前缀版本等于
  `searchBest` 结果统一前拼 `pre`；空前缀退化为 `searchBest`；
- `foldl_mergeBest_eq_mergeBest_foldBest`：按候选顺序从左到右的 incumbent 折叠，
  等于先整体 `foldBest` 再与初始 incumbent 合并；
- `searchBestPruned`：保守版，进入节点时若 `best < pre` 直接返回 `best`；
- `keyLt_of_take_lt_of_length_le`：若 `pre.length ≤ best.length` 且 `best` 的同长
  前缀严格小于 `pre`，则 `best` 严格小于任何以 `pre` 为前缀的完整键；
- `prefixPruneExact`：Rust 原版条件 `pre` 大于 incumbent 的同长前缀；长度不足时
  保守地不剪；
- `searchBestPrunedExact`：精确版 DFS；`searchBestPrunedExact_eq_mergeBest` ★
  证任意 incumbent 下结果等于 `mergeBest best (searchBestPre n pre s)`，
  `searchBestPrunedExact_nil_eq_searchBest` ★ 落到空 incumbent / 空前缀；
- `searchBestPrunedExactCount`：同一 DFS 上旁路累加 `stats.pruned`；
  `searchBestPrunedExactCount_fst_eq` ★ 证计数不改变结果，
  `searchBestPrunedExactCount_nil_fst_eq_searchBest` ★ 落到 `searchBest`；
- `SearchStats` / `searchBestStats`：把 `best` 与 `nodes` / `scanned` / `pruned` /
  `leaves` 放进同一个递归；`searchBestStats_best_eq` ★ 证 `best` 分量等于精确
  前缀剪枝结果，`searchBestStats_best_eq_searchBest` ★ 落到 `searchBest`；
- `WithinBudget` / `searchBestBudgeted`：结果级预算门，
  `searchBestBudgeted_some_iff` ★ / `none_iff` ★ 精确刻画“预算够 ⇒ 返回完整统计”
  与“预算不足 ⇒ 显式 `none`”，`searchBestBudgeted_best_eq_searchBest` ★ 证成功时
  选中结果不变。

边界：保守版 `best < pre` 可能比 Rust 多剪（例如 incumbent 是 `pre` 的真前缀）；
精确版在 `pre.length ≤ best.length` 的形状不变量下就是 Rust 的
`prefix > best_key[..prefix.len()]`。`stats.pruned` / `stats.nodes` /
`stats.scanned` 已进入同一统计结构；`searchBestBudgeted` 是结果级预算门。
`seen` 去重仍未嵌进同一递归。主定理公理面为 `[propext, Quot.sound]`，无
`Classical.choice`。

### 6.5.33 未剪枝候选 DFS 的逐节点预算早退：`WSPCanonicalCostTree`（2026-12-13）

`WSPBudgetPair.walk` 已经实现逐节点早退：每进一个节点扣一格节点预算，非叶子
再扣本层扫描代价，任一不足立即返回 `none`。本节把**未剪枝**候选 DFS 铺成
`CostTree`，把这条契约落到真实层表搜索上：

- `searchCostTree`：叶子键 `pre ++ finish s`，内部节点扫描代价
  `(step s).length`，每个候选一条子树；
- `keys_searchCostTree` ★：叶子键表恰是 `flatStatePathsFrom` 的键统一前拼 `pre`；
- `walk_searchCostTree_some_iff` ★：`walk` 成功 ⇔ 返回全部叶子键，且
  `visitCount ≤ nodes`、`scanWork ≤ scans`；
- `walk_searchCostTree_none_iff` ★：`walk` 返回 `none` ⇔ 至少一条预算不足；
- `keyMin?_keys_searchCostTree_nil` / `keyMin?_walk_searchCostTree_nil_some` ★：
  空前缀下，代价树叶子键表的最小键、以及预算成功时返回键表的最小键，都等于
  `searchBest` 的键。

边界：这是**未剪枝**完整候选树，因此是 Rust 精确前缀剪枝搜索的保守上界；
精确剪枝后的逐节点早退还需要把 incumbent 依赖的剪枝形状带进预算模型。
`walk` 本身是逐节点扣预算并即时返回 `none`，不是结果级后检查。主定理公理面为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.34 `seen` 去重与 `searchBest` 最小键：`WSPCanonicalDedupSearch`（2026-12-13）

`WSPCanonicalStateSearch` 已有 `dedupPathsFrom`：只走 `minBranches`，再按
`(分支键, 子状态键)` 保留第一次出现。本节把它的最小键接到 `searchBest`：

- `searchBest_key_eq_dedupPaths_min` ★：在 `key` 单射、分支键等长、可达不变量
  `Inv` 与 `Live` 前提下，
  `(searchBest step finish n s).map fst = keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)`。

证明是三条已有结论的串联：

1. `keyMin?_dedupPaths_eq_layerPaths_of_injective`：兄弟去重不改变 `layerPathsFrom`
   的最小键；
2. `keyMin?_layerPaths_eq_keyMin?_paths`：只走 `minBranches` 的过滤搜索，其最小键
   等于全路径 `pathsFrom` 的最小键；
3. `searchBest_key_eq_keyMin` 加 `statePathsFrom_keys`：`searchBest` 的键就是
   `statePathsFrom` / `pathsFrom` 的最小键。

边界：这是**键层**结论。去重后的具体选中状态还需要把 `dedupStatePathsFrom`
带状态版本接上，或直接用 `netKey` 单射把同键状态唯一化。精确前缀剪枝后的逐节点
早退仍未建模。主定理公理面为 `[propext, Quot.sound]`，无 `Classical.choice`。

同一模块补上了带状态版本：`dedupStatePathsFrom` 与 `dedupPathsFrom` 同一条遍历，
叶子带回最终状态；`dedupStatePathsFrom_keys` 证键投影就是 `dedupPathsFrom`；
`dedupStatePathsFrom_subset_stateLayerPaths` 证它仍是过滤状态路径；
`keyMin?_dedupStatePaths_eq_stateLayerPaths` 证带状态去重的最小键不变；
`chooseFirstMinState?_dedupStatePaths_state_eq` ★ 证：在键单射、存活、`fullKey`
把路径键与最终状态对齐并单射的前提下，带状态去重路径与 `stateLayerPathsFrom`
的 first-min **具体状态**相同。

另加 sibling-local 接口：`exists_dedupPath_value_eq_local` /
`keyMin?_dedupPaths_eq_layerPaths_local` 把同余前提缩到“同一节点的两个分支”，
不再要求任意状态对；`exists_dedupPath_value_eq_local_inv` /
`keyMin?_dedupPaths_eq_layerPaths_local_inv` 把它穿过 `Inv` 的递归保持。

zipper 实例已经接上：

- `zipper_sibling_fullKey_inj` ★：同一父节点的两个候选分支，若
  `zipperFullKey c.2 = zipperFullKey c'.2`，则 `c.2 = c'.2`。证明用兄弟共享
  `pre`：两个子状态都是 `pre ++ [candidateLayer l i]` 与
  `candidateNextLayer L1 l i :: post`，整网键相等后用
  `netKey_inj_of_state_shaped`，再用 `List.append_inj` 消去共享 `pre`；
- `zipper_sibling_congr`：把这条单射化成 `layerPathsFrom` 的子树同余；
- `chooseFirstMinState?_dedupStatePaths_zipper_state_eq` ★：在 `1 ≤ L.length`、
  `StateShaped L` 下，`dedupStatePathsFrom` 与 `stateLayerPathsFrom` 的 first-min
  具体状态相同；
- `searchBest_state_eq_dedupStatePaths_zipper` ★：接上
  `searchBest_zipper_state_eq_stateLayerPaths`，`searchBest` 返回的 `(pre, cur)`
  就是 `seen` 去重后的 first-min 状态；
- `searchBest_dedup_normalizeNet_state_eq_selected` ★：在栈形输入上，对
  `normalizeNet L` 的层栈做带 `seen` 去重的 first-min 选择，得到的 `(pre, cur)`
  与 `searchBest` / `canonicalize` 选中的具体网相同。该定理引用规范化存在性结论，
  带 `Classical.choice`；其余 zipper 去重定理仍是 `[propext, Quot.sound]`。

边界：精确前缀剪枝后的逐节点早退仍未建模；`seen` 去重本身已在键与具体状态两层
闭合，并已接到 `normalizeNet` 的选中网。除
`searchBest_dedup_normalizeNet_state_eq_selected` 因规范化存在性带
`Classical.choice` 外，其余 `seen` 去重主定理公理面为 `[propext, Quot.sound]`。

### 6.5.35 前缀剪枝下的逐节点预算（`WSPCanonicalFuelSearch`，2026-12-13）

`searchBestFuel` 把 Rust `search` 的递归入口检查写成 fuel 解释器：每进节点先判
`usedN + 1 > nodeCap`；精确前缀剪枝命中时只返回 incumbent，不扫描本层；非剪枝节点
先按本层候选数 `(step s).length` 扣扫描预算，再把 `usedS + ...` 传给子节点。
incumbent 仍按 DFS 顺序在兄弟间传递，因此剪枝形状依赖当前递归的 `best`，不是预先
生成的静态树。

- `searchBestFuel_some_stats`：成功返回的 `SearchStats` 与 `searchBestStats`
  完全相同（`best` / `nodes` / `scanned` / `pruned` / `leaves`）；
- `searchBestFuel_some_used`：成功时剩余预算恰好是初始预算加已消耗统计量（加法
  形式，避免 `Nat` 减法）；
- `searchBestBounded_some_stats` / `searchBestBounded_some_best`：根调用成功时，
  统计量与选中键/状态就是 `searchBest`。

边界：这是**成功侧**契约；失败侧尚未证明“预算不足 ⇔ `none`”，即还没有证明预算
足够时一定成功。Rust `filtered` / `deduped` / `bounded` 三个计数仍未进这个 fuel
结构；过滤 / 去重计数已在 `WSPCanonicalCostSearch` 的旁路计数 API 接上，`bounded`
的剪枝判定与精确性见 6.5.36，计数本身尚未进 `SearchStats`。
主定理公理面为 `[propext, Quot.sound]`。

### 6.5.36 层下界早退（`stats.bounded`）嵌回逐层递归：`WSPCanonicalBoundedSearch`（2026-12-14）

Rust `search` 的第二条早退在 `canonical.rs:256–259`：已完成层键与 incumbent 相等、
且 `min_layer_key(layer) > layer_key(best_net.layer(layer))` 时，整棵子树剪掉并记
`stats.bounded += 1`。难点在 incumbent：Lean 的 `pruneNow` 只有扁平前缀 `pre`，
看起来拿不到 `best_layer`。

这一步不需要扩 incumbent 的类型。形状一致（incumbent 与当前节点同深、同层键等长）
时，`best_layer` 就是 incumbent **整键**在 `pre.length` 之后长度为 `lb.length` 的那
一段，`incumbentLayer pre len best = (best.drop pre.length).take len` 把它写成函数。
于是剪枝判定可以完全落在 `(pre, lb, best.1)` 三个列表上：

- `layerLowerPruneExact`：`best.take pre.length = pre`（Rust 的 `ordering == Equal`）
  且 `lb.length ≤ (best.drop pre.length).length`（保守形状门槛，键不够长时不剪），
  再比较 `incumbentLayer` 与 `lb`；`layerLowerPruneExact_eq_true_iff` 把布尔为真拆
  成这三个条件。
- `keyLt_of_layerLower`：`lb` 是层下界（`¬ KeyLt c lb`）、候选与 `lb` 等长、
  incumbent 层键更小时，incumbent 严格小于任何 `pre ++ c ++ suffix`。证明把 incumbent
  拆成 `pre ++ incumbentLayer ++ rest`，用 `KeyLt.trichotomy` 把 `incumbentLayer < lb`
  与 `¬ KeyLt c lb` 串成 `incumbentLayer < c`，再按等长拼后缀。
- `prefixPruneExact_false_of_layerLowerPruneExact`：层键剪枝要求前缀相等，所以命中时
  前缀剪枝必为假——两条早退互斥，`pruned` 不会被重复计。
- `pruneWithLayer`：取本层候选键 `(step s).map (·.1)` 的 `keyMin?` 作 `lb`；空层不剪。
  `searchBestBoundedLayer` 只带这条早退，`searchBestPrefixLayer` 先前缀、再层下界，
  与 Rust 的检查顺序一致。
- `searchBestBoundedLayer_eq_mergeBest` / `searchBestPrefixLayer_eq_mergeBest`：对任意
  incumbent，两种剪枝递归的结果都等于 `mergeBest best (searchBestPre n pre s)`；
  `..._nil_eq_searchBest` 落到空 incumbent 的根调用。
- `layerLowerPruneExact_fires_not_prefix`：具体见证 `pre = []`、`lb = [2]`、
  `best = [1, 9]`、本层候选 `[[2], [3]]`——前缀剪枝为假、层下界剪枝为真，且 `[1] < [2]`
  保证子树每个叶子都严格大于 incumbent，说明这条剪枝不是空条件。

边界：`layer_choices ≤ LOOKAHEAD_MAX_CHOICES` 只是算下界的成本门槛，省略只会多剪，
不影响精确性；形状前提 `hshape`（同节点所有分支层键等长）由真实 `Layer` 的
`KeyLengthShape` 提供；`stats.bounded` 计数已由 6.5.37 接进 `SearchStats`，两列表预算
DFS 仍是下一步。主定理公理面为 `[propext, Quot.sound]`。

### 6.5.37 `stats.bounded` 计数进 `SearchStats`：`WSPCanonicalBoundedStats`（2026-12-14）

6.5.36 证了层下界早退不改变结果，但 `SearchStats` 里还没有 `bounded` 字段。这一步
把计数补上，先停在单列表（`step`）世界：

- `SearchStats` 新增 `bounded : Nat := 0`。默认值让所有旧构造器、旧 `rfl` 定理与
  7 字段字面量原样编译；`eraseCounts` 同时清零 `filtered` / `deduped` / `bounded`。
- `addStatsLayer`：在 `addStatsCounts` 之上把 `bounded` 也逐项相加（旧 `addStats` /
  `addStatsCounts` 不动，未迁移的 witness 不受影响）。`foldl_addStatsLayer_best`
  证左折只取 `best` 时与普通折叠一致；`foldl_addStatsLayer_bounded_le_pruned` 证
  “初值满足 + 每步满足 ⇒ 整条折叠满足”。
- `searchBestLayerStats`：与 `searchBestPrefixLayer` 同形的统计折叠。前缀早退记
  `pruned = 1`、`bounded = 0`；层下界早退给 `pruned` 与 `bounded` 各记 1；展开节点
  用 `addStatsLayer` 折叠子节点。三个分支等式 `..._succ_of_prefix` /
  `..._succ_of_layer` / `..._succ_of_fold` 把单步展开写成显式统计量。
- `searchBestLayerStats_best_eq`：统计折叠的 `best` 分量与 `searchBestPrefixLayer`
  逐节点一致（先对 `best` 分 `none` / `some b`，再对两条早退的 Bool 结果分情况）；
  `..._nil_best_eq_searchBest` 接 6.5.36 的根调用结论，仍落到 `searchBest`。
- `searchBestLayerStats_bounded_le_pruned`：对任意 `n / pre / s / best` 归纳，
  `bounded ≤ pruned` 逐节点保持；`..._nil_bounded_le_pruned` 是根调用特例。
- `searchBestLayerStats_layerPrune_counts`：见证树 incumbent `[2,9]`、本层候选层键
  `[3]`、`pre = []`——层下界早退命中，`bounded = pruned = 1`（`hpre` / `hlay` 两条
  Bool 等式由内核 `decide` 复核）。

边界：`all` / `mid` / `kept` 两列表拆分、逐节点预算与 zipper 实例还没接；`bounded`
目前只在构造性 DFS 上归纳，没有独立的 `SearchStats` 级不变式。主定理公理面为
`[propext, Quot.sound]`，无 `Classical.choice`。

### 6.5.38 两列表的 `bounded` 计数与预算版：`WSPCanonicalCostBoundedStats`（2026-12-14）

6.5.37 把 `bounded` 计进了单列表 `step` 世界；真实 `search` 是两套列表：`all`
扣扫描、`mid` 是层内过滤后的候选、`kept` 是去重后递归的候选，层下界按 `mid`
的最小键算。这一步先把计数接到这条**无预算**的两列表折叠，再接逐节点预算 DFS：

- `searchBestLayerKept`：层下界早退的五字段搜索，`pruneNow` 之后再看
  `pruneWithLayer pre ((mid s).map (·.1)) best`，递归仍走 `kept`。
  `searchBestLayerKept_eq_mergeBest` 在 `hshapeMid`（`mid` 内层键等长）与
  `hkept`（`kept ⊆ mid` 的键成员）下逐叶子用 `keyLt_of_layerLower` 证剪枝分支
  的整棵子树都严格大于 incumbent，因此仍等于
  `mergeBest best (searchBestPre kept …)`；根调用 `..._nil_eq_searchBest` 落到
  `searchBest kept`。
- `searchBestStatsCountsLayer`：与 `searchBestStatsCounts` 同形的统计折叠。前缀
  早退记 `pruned = 1`；层下界早退给 `pruned` 与 `bounded` 各记 1；展开节点按
  `all` / `mid` / `kept` 记 `scanned` / `filtered` / `deduped`，再以
  `addStatsLayer` 折叠子节点。三个单步等式 `..._succ_of_prefix` /
  `..._succ_of_layer` / `..._succ_of_fold` 把分支写成显式统计量。
- `searchBestStatsCountsLayer_best_eq`：统计折叠的 `best` 与五字段两列表搜索逐
  节点一致——两条早退的 Bool 条件相同，展开分支只差旁路计数；`foldl_best_congr`
  把逐点 `best` 相等提升到整条 `kept` 左折。`..._nil_best_eq_searchBest` 接
  `searchBestLayerKept_nil_eq_searchBest`，根调用仍选 `searchBest kept`。
- `searchBestStatsCountsLayer_bounded_le_pruned`：`bounded` 只在层下界分支加 1，
  同分支 `pruned` 也加 1，展开节点两边都不加；根版本 `..._nil_bounded_le_pruned`。
- 两个见证：`..._midLayerPrune_counts`（`all` 两候选、`mid` / `kept` 各一个，
  incumbent `[2,9]`、层键 `[2]`、下界 `[3]`，层下界命中，`bounded = pruned = 1`）；
  `..._split_counts`（无 incumbent、`kept = []`，`filtered = 1`、`deduped = 1`、
  `scanned = 2`、`bounded = 0`）。
- 逐节点预算版：`searchBestCostCountsLayer` 在每个入口扣 1 节点，层下界早退
  只扣节点、不扣扫描（Rust 在 `stats.scanned += layer_all` 之前返回），展开节点
  才扣 `(all s).length`；根入口 `searchBestBoundedCostCountsLayer`。
  `..._some_stats` 证成功返回的整条 `SearchStats`（含 `bounded`）等于无预算
  `searchBestStatsCountsLayer`；`..._some_used` 证剩余节点/扫描预算等于初始预算
  加已消耗统计，层下界早退只贡献 `nodes = 1`、`scanned = 0`。
  `searchBestBoundedCostCountsLayer_some_stats` 是根入口的整记录等式。
- 带状态不变量的版本：`searchBestLayerKept_eq_mergeBest_of_inv` /
  `..._nil_eq_searchBest_of_inv` 只要求在不变式 `P` 成立的状态上 `mid` 键等长、
  `kept ⊆ mid`，并由 `kept` 递归保持 `P`；zipper 用 `P = ZipperInv` 把“只在可达
  形状状态上成立”的条件接进根调用，避免对任意畸形状态假设形状。
- zipper 实例（`WSPCanonicalCostZipper`）：`searchBestBoundedCostCountsLayer_zipper_some_stats`
  把整记录统计对到无预算层下界折叠；`..._zipper_some_state_eq_searchBest` 证
  选中状态等于原 `searchBest`；`..._normalizeNet_some_state_eq_selected` 落到
  `normalizeNet L` 的 first-min 选中网。

边界：`filtered` / `deduped` 的 `CountsWithinScanned` 在层下界版本上尚未提升。
Rust 侧逐节点 trace（`canonical/trace.rs` + `p5::trace_events_fold_to_search_stats`，
PR #1360）已由 `WSPCanonicalTrace` 接成机械对拍：生成器把一次真实小网搜索的
`Visit` / 两类早退 / `Leaf` / `Expand` / `Branch` / `Close` 写成
`WSPCanonicalTraceData.lean`，Lean 用 `addStatsLayer` 逐事件折回七个计数，
并用栈校验树形；`scripts/wsp_trace_align.py` 在 CI 比对生成文件。该对拍覆盖
事件语言、计数折叠与树形约束，不声称 Lean 用 Rust 网逐节点重算整棵搜索树。
主定理公理面为 `[propext, Quot.sound]`，无 `Classical.choice`；`normalizeNet`
端到端定理沿用既有存在性证明，含 `Classical.choice`。

### 6.5.39 选中网的规则表写回：`WSPCanonicalWriteback` / `WSPCanonicalWritebackPath`（2026-12-14）

`WSPCanonicalNetZipper` 的叶子状态 `(pre, cur)` 已经给出选中的整张网，但没把它
写回成一条可执行的 `GaugeRule` 列表。两个新模块补上这条链：

- `WSPCanonicalWriteback.step` / `ruleAt`：一步把 `candidateLayer` 追加进 `pre`、
  把 `candidateNextLayer` 改写下一层，并把对应的 `candidateRules` 追加进规则表；
- `run`：按索引表执行；`PathValid` 约束每一步编号在候选数内；
- `run_spec`：若起点层表是 `applyRules rules base`，执行后累计规则作用在 `base`
  上恰好得到 `pre ++ cur`；
- `writeback_layers` / `writeback_net`：从 `normalizeNet L` 出发，任一条合法索引
  路径都存在规则表（或折成的单条 `GaugeRule`）写出路径终点的整张网；
- `step_stackShaped` / `run_safe` / `run_forward_eq`：同一条合法索引路径的规则表
  整体 `Safe`，执行后整网前向输出逐位不变；
- `WSPCanonicalWritebackPath.ixStep`：给 `layerZipperStep` 的每个分支补上候选编号；
  `ixPathsFrom` 携带索引表、键表与叶子状态；`ixPathsFrom_project` 去掉索引后与
  `statePathsFrom layerZipperStep` 逐项一致；`mem_ixPaths_state` 证叶子状态等于
  `replay`，`ixPaths_valid` 证每一步编号合法；
- `exists_ix_of_mem_statePaths`：任意 zipper 状态路径都能提升成索引路径；
- `selected_writeback_rules` / `selected_writeback` / `selected_writeback_layers`：
  first-min 选中的状态存在完整规则表（或折成的单条 `GaugeRule`），作用在
  `normalizeNet L` 上得到选中网；
- `selected_writeback_rules_safe`：同一条规则表整体 `Safe`，且执行后整网前向
  输出逐位不变；
- `selected_writeback_rule_safe`：把该规则表折成 Rust `compose_rules` 同形的
  左嵌套 `Seq`，单条规则也 `Safe` 且前向不变。

这是 #10 的“`GaugeRule` 序列 + 最终 `Net` 写回 + 前向不变”增量：它把写回接到
真实 `chooseFirstMinState?` 选中状态，证整条规则表与折成的单条 `Seq` 都 `Safe`
且逐位前向不变；通用 `compose_rules` 与 `foldSeqRules` 的等价后来在 §6.5.43
补上，具体小网由下一节的
`fixture_composed_rule_apply` 覆盖。写回等式与 `run_safe` / `run_forward_eq`
的公理面为 `[propext, Quot.sound]`；`normalizeNet` 端到端结论沿用既有
`Classical.choice` 存在性证明。

### 6.5.40 Rust 选中规则的 Lean 重放：`WSPCanonicalRuleTrace`（2026-12-14）

`WSPCanonicalTraceData.lean` 现在除事件与计数外，还带同一小网的：

- `fixtureBase`：原始 3×2 / 3×3 / 1×3 网；
- `fixtureFinal`：Rust `canonicalize_impl` 返回的规范网；
- `fixtureSelectedRules`：把 `Canonicalization.rule` 的 `Seq` 树压平成
  `RuleAtom`（`swapAdjacent` / `swapAdjacentRow` / `negateRow` / `setScaleOne`）。

`WSPCanonicalRuleTrace` 的 `decodeRules` 把这些原子映射回 `GaugeRule` 列表；
`fixtureComposedRule` 是 Rust `Canonicalization.rule` 左嵌套 `Seq` 树的逐字渲染。
两条生成定理都用 `native_decide` 关具体前提：

- `fixture_composed_rule_matches_fold`：先用 `sameRule_eq_true` 把 Bool 比较
  换成结构相等，再证
  `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)`；
- `fixture_composed_rule_apply`：先用 `sameLayers_eq_true`，再证
  `(fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers`。

这把“Rust 实际选中规则树 → Lean 规则执行”的跨语言重放落到一份可复算
fixture；`sameRule` / `sameLayers` 的可靠性定理保证 Bool 为真确实蕴含结构
相等，不再是未解释的比较器。它仍是**具体小网**，不是对所有网的
`compose_rules` refinement；`setScaleOne` 只覆盖 fixture 中出现的 `SetScale 1.0`，
f32 有限性未建模。生成文件由 `scripts/wsp_trace_align.py` 在 CI 逐字比对，
规则或网漂移会同时红 Rust 与 Lean。

### 6.5.41 候选规则逐条通过 `SafeChecked`：`WSPGaugeRuleCandidateCheck`（2026-12-14）

`WSPGaugeRuleCheck.SafeChecked` 把 Rust `GaugeRule::check` 的行列边界补进
`Safe`，但此前只证“加强版推出 `Safe`”。`WSPGaugeRuleCandidateCheck` 把
`candidateRules` 本身落到加强版：

- `bubbleToFront_swaps_succ_lt` / `permSwapsAux_swaps_succ_lt` /
  `candidateSwaps_succ_lt`：冒泡与置换产生的换位下标满足 `i + 1 < rows`，
  正是 Rust `SwapRows` 的 `a` / `b` 行边界；
- `RulesCheckedL`：逐条 `SafeChecked`，层表随规则推进；
- `swapRules_checkedL` / `negRules_checkedL`：整段换位 / 取反序列逐条通过，
  需要 `StackShaped`、`L1.cols = l.rows` 与下标边界；
- `candidateRules_checkedL`：完整候选规则序列通过；
- `rulesCheckedL_safeL` / `candidateRules_checked_forward_eq`：加强版仍推出
  `RulesSafeL`，因此执行后整网前向逐位不变。

边界：只覆盖 `candidateRules` 产生的 `swapAdjacentRow` / `negateRow`，
不覆盖 `setScale`；f32 有限性、`bias_f32`、`resid` 与 `Patch` 事务仍未建模。
因此这是 Rust `GaugeRule::check` 的**结构边界**对齐，不是含 f32 位模式的
逐位等价。

### 6.5.42 相邻层列数对齐穿过 zipper：`WSPCanonicalWritebackChecked`（2026-12-14）

§6.5.41 的 `candidateRules_checkedL` 一直带一个前提：当前相邻两层要满足
`L1.cols = l.rows`。本模块把这个前提做成沿整条 zipper 路径维护的不变量：

- `AdjacentColsFrom` / `AdjacentCols`：逐层要求 `l.cols = prev.rows`，第一层没有
  前驱；
- `adjacentColsFrom_head_congr` / `adjacentColsFrom_pair` /
  `adjacentColsFrom_replace` / `adjacentCols_replace`：只依赖相邻两层 `rows` /
  `cols` 的替换引理，用来把 `(l, L1)` 换成 `(candidateLayer l i,
  candidateNextLayer L1 l i)`；
- `adjacentCols_split`：任意 `pre ++ l :: L1 :: post` 拆分处取出 `L1.cols =
  l.rows`；
- `candidateLayer_rows/cols`、`candidateNextLayer_rows/cols`：候选层与下一层的
  行列数不变；
- `adjacentCols_step`：一步候选之后整栈仍相邻对齐；
- `RowsPositive` / `cols_eq_of_shape` / `adjacentCols_of_stackShaped`：
  `StackShaped` 加“每层 `0 < rows`”推出相邻对齐；
- `adjacentCols_start`：`normalizeNet` 的起点层栈就相邻对齐；
- `run_checked`：整条合法索引路径的规则表逐条通过 `SafeChecked`；
- `selected_writeback_rules_checked`：first-min 选中的网存在完整规则表，写回选中
  状态、逐条通过 `SafeChecked`、且前向输出逐位不变；
- `selected_writeback_rules_checked_safe`：加强版逐条通过蕴含普通 `RulesSafeL`，
  因此覆盖 §6.5.39 的 `selected_writeback_rules_safe`。

`RowsPositive` 不是额外假设。`Shape` 只约束 `L1.w` 的行长；当 `L1.rows = 0` 时
`L1.w` 为空、`L1.cols` 完全自由，而 `SafeChecked` 本身要求 `L1.cols = l.rows`。
`stackShaped_not_imp_adjacentCols` 给了具体两层反例。Rust 侧
`Layer::with_scales` 对 `rows == 0 || cols == 0` 直接返回 `Error::EmptyLayer`
（`wsp2` / `safetensors` / `gptq` / `index` 等构造入口同样），所以这条前提就是
构造器不变量。

边界：`setScale` 的**取值域判定**已按位模式补上（§6.5.44 的 `checkScale`），但 f32
算术与数值大小关系、`bias_f32` 的导出语义、`Patch` 事务仍未建模；
这是 `GaugeRule::check` 的**结构边界**对齐，不是含 f32 位模式的逐位等价。
`AdjacentCols` 系列与 `run_checked` 无 `Classical.choice`；
`selected_writeback_rules_checked` 与既有 `selected_writeback*` 一样从搜索选中
定理继承 `Classical.choice`。

### 6.5.43 `compose_rules` 的通用模型：`WSPCanonicalComposeRules`（2026-12-14）

Rust 侧（`crates/trit-wspace/src/gauge/canonical.rs:497`）是：

```rust
fn compose_rules(mut rules: Vec<GaugeRule>) -> GaugeRule {
    if rules.is_empty() { return GaugeRule::Nop; }
    let first = rules.remove(0);
    rules.into_iter().fold(first, |first, second| GaugeRule::Seq {
        first: Box::new(first), second: Box::new(second),
    })
}
```

“空表 → `Nop`；否则首元素作种子、余下左折叠 `Seq`”。Lean 侧 `foldSeqRules` 写法是
`| [] => nop | r :: rs => rs.foldl seq r`，两者**在任意规则表上**应该相等，而此前
只有 §6.5.40 的具体小网 fixture 验证过。本模块把这件事补成定理：

- `composeFrom`：Rust 控制流的直接翻译，`Option GaugeRule` 累加器就是
  `rules.is_empty()` 分支的类型化——`none` 表示还没见过规则，`some acc` 表示已折成
  `acc`；
- `composeRules rules := composeFrom none rules`；
- `composeRules_nil` / `composeRules_singleton`：空表得 `nop`、单元素得它自己；
- `composeFrom_some`：一旦有种子，`composeFrom` 就是 `List.foldl seq`；
- `composeRules_cons_eq_foldl`：非空表 = 首元素作种子 + 左折叠，
  这正是 `lean_trace_rules.rs` 注释里“保持 `compose_rules` 左嵌套”的语义；
- **`composeRules_eq_foldSeqRules`**：对任意 `rules : List GaugeRule`，
  `composeRules rules = foldSeqRules rules`。于是
  `WSPCanonicalTraceData.fixture_composed_rule_matches_fold` 在逻辑上降为该定理的
  特例（生成物文件本身未改写，仍是 `native_decide`）；
- `composeRules_apply`：`(composeRules rules).apply n = applyRules rules n`，
  折叠后的单条规则与逐条执行完全一致；
- `composeRules_concat` / `composeRules_concat_of_ne_nil`：表尾追加一个原子 =
  在外层再套一个 `seq`，即树确实左嵌套；
- 叶子数：`atomCount`（`nop` 计 0、`seq` 相加、其余计 1）、`atomCount_foldl_seq`、
  `composeRules_atomCount`、`composeRules_atomCount_of_atoms`；配上
  `toGaugeRule_atomCount` 与 `decodeRules_atomCount`，得到“原子表折出的树恰有
  `atoms.length` 个叶子”——渲染器一个原子套一层 `Seq` 的结构前提；
- `rulesSafeL_composeRules_safe`：整段 `RulesSafeL` 蕴含
  `(composeRules rules).Safe`，是 `rulesSafeL_foldSeqRules_safe` 在 Rust 命名下的
  重述；
- `composeRules_decodeRules`：任意原子表 `atoms` 上
  `composeRules (decodeRules atoms) = foldSeqRules (decodeRules atoms)`。

边界：只建模折叠结构与空表分支。`SetScale` 的 f32 有限性、`bias_f32` / `resid`、
`Patch` 事务，以及 `GaugeRule::check` 的逐位等价仍未建模；`fixture_composed_rule_apply`
那一侧的“作用后等于 Rust 规范网”也仍只有具体 fixture。

### 6.5.44 `SetScale` 的 f32 判定按位模式建模：`WSPF32Bits`（2026-12-14）

`Edit::SetScale` 的校验（`crates/trit-wspace/src/edit/ops.rs:70`）只有一条 f32 相关的
条件：

```text
if !to.is_finite() || to <= 0.0 { return Err(Error::InvalidScale { .. }); }
```

`Layer::with_bias_f32` 另外要求每个 `bias_f32` 有限。这两处就是 `#10` 里
“f32 那一层”的全部判定面。

**选型：`UInt32` 位模式，不用 Lean `Float32`，也不用定点有理数。** Rust 只读
`is_finite` / `> 0.0`，规范键本来就存 `to_bits()`；`-0.0`、subnormal、NaN 载荷只有
位模式分得开（有理数近似分不开 `±0`，也放不下 NaN/Inf）；Lean 的 `Float32 → Float`
是 C 侧 extern，当模型会把可证部分变成不透明。

- `Bits := UInt32`；`expField` = 第 23–30 位，`mantField` = 低 23 位，`negative` = 符号位；
- `isNaNb` / `isInfb`：指数域全 1 且尾数非零 / 为零；`isFiniteb`：指数域不是全 1；
- `isFiniteb_iff_not_nan_inf`：有限 ⇔ 既非 NaN 也非无穷；
- `checkScale`：`is_finite && > 0.0` 的位级形式，`checkScale_iff` 证成
  “有限 ∧ 符号位 0 ∧ 不是 `+0.0`”；派生 `checkScale_finite` / `checkScale_not_negative` /
  `checkScale_not_nan` / `checkScale_not_inf` / `checkScale_of_negative`（任何负号位模式
  一律拒绝，`-0.0` 与负 subnormal 在列）/ `checkScale_zero`；
- `allFinite` / `allFinite_iff`：`bias_f32` 全有限 ⇔ 逐项有限；
- 具体位模式引理：`1.0`（`normalize_rules` 实际产生的 `SetScale` 值）、`0.5`、最小正
  subnormal、最大有限值通过；`+0.0` / `-0.0` / 负 subnormal / `±∞` / quiet NaN / 负 NaN /
  全 1 位模式不通过；`isInfb 0x7F800000` 与 `isNaNb 0x7FC00000` 分开验证。

跨语言对齐靠同一张表：`crates/trit-wspace/tests/f32_scale_bits.rs` 逐条核对 12 个位模式，
再用 256 个指数域 × 尾数两端 × 两个符号（1024 条）核 `is_finite() ⇔ exp ≠ 0xFF`、用有限
指数字段 × 三个尾数 × 两个符号（约 1.5k 条）核 `to > 0.0 ⇔ 符号位 0 ∧ bits ≠ 0`。

边界：只覆盖**分类层**。f32 算术（round-to-nearest）、`setScale` 的数值大小关系、
`resid` 跳连的数值语义都不在这里；Lean `GaugeRule.Safe` 对 `setScale` 仍要求
`0 < value : Rat`，与位级 `checkScale` 是互补的两条边。`resid` 这一项顺带纠正：
它是 `Layer::resid: bool`（`net.rs:30`），只有一位，不属于 f32 层。

### 6.5.45 残差跳连下的 gauge 反例：`WSPSkip` 追加 + `residual_gauge.rs`（2026-12-15）

`gauge::normalize_rules` 遇到残差层直接返回 `Error::Wire`，此前只有实现、没有说明
这是必要的。§6.5.44 之后剩下的正是这个缺口：跳连会不会破坏换位/取反的 gauge 性。

反例是 2 层 1×1：第 0 层权重 `-1`、第 1 层 `+1`，输入 `+1`。无跳连时
`sign(-1·1) = -1 → sign(+1·(-1)) = -1`；把第 0 层整行取反、第 1 层整列取反后仍是
`-1`，gauge 性成立（`plain_negate_row_invariant`）。打开跳连后：原网
`sign(-1 + 1) = 0` 弃权 → 第二层收 `0` → 输出 `0`；取反后 `sign(+1 + 1) = +1` →
第二层 `-1` → 输出 `-1`。两者不同（`skip_negate_row_breaks`）。

- `addSign_neg_self`：`sign(a + (-a)) = 0`，反例左侧"正负相消即弃权"的一般形式；
- `layer1` / `twoLayer`：最小网的构造器，`twoLayer skip w0 w1` 可开关跳连；
- `skip_single_row_abstains`：`twoLayer true (-1) 1` 对输入 `1` 输出 `0`；
- `plain_negate_row_left/_right/_invariant`：无跳连时的 gauge 性；
- `skip_negate_row_left/_right/_breaks`：开跳连后同一变换把 `0` 变成 `-1`。

Rust 同数值测试 `crates/trit-wspace/tests/residual_gauge.rs` 4 条：逐条复算上面三个
数值，并断言 `normalize_rules` 对残差层报 `Error::Wire`。结论是**拒绝是必要的**，
不是实现偷懒；`SetScale` 类规则在跳连下的行为仍未建模。

### 6.5.46 `NegateRow` 与 `bias_f32` 的同号约束：`WSPNegateBias`（2026-12-15）

`Layer` 有两套偏置：三值 `bias` 是行为判据，`bias_f32` 是"只影响读数与导出"的原始
幅度（`net.rs:27`），二者必须同号。三处写偏置的地方只有一处漏了：

- `set_bias`：改了三值偏置，旧幅度不再对应 → **清空**整层 `bias_f32`；
- `swap_rows`：`bias_f32` 跟着换位；
- `negate_row`：翻了三值与 `bias`，`bias_f32` **原样留下**（本模块要钉的缺口）。

后果不是三值行为（转发只看 `bias`），而是导出的读数与行为判据符号相反，且
`canonical` 键包含 `bias_f32` 位模式（`canonical.rs:589`），规范化前后的键会错位。

模型只取符号与取反对合，所以 `biasF32 : Option Int` 就够，不需要位模式：`Coherent`
要求 `biasF32 = some m → b = signOf m`；`signOf_neg_int` 给出 `signOf (-m) = (signOf m).neg`；
`negate` 把权重、偏置、幅度一起翻，`negate_coherent` 证它保同号，`negate_negate` 证
对合（`Undo::NegateRow` 靠"再做一次"撤销，所以对合是撤销精确性的前提）；
`negateTritOnly` 复刻修复前的形状，`negateTritOnly_breaks`（偏置 `+1` / 幅度 `+3`）与
`negateTritOnly_breaks_generic`（任意非零幅度）都证它必破 `Coherent`。

Rust 侧修在 `Layer::negate_row`（`net.rs`）：`bias_f32[row]` 存在时一起取反。取反在
f32 上是对合（`-(-x) = x`，`±0` 也给回原位模式），所以撤销仍逐位精确。测试
`crates/trit-wspace/tests/negate_bias.rs` 6 条：取反后 `-3.0`、逐行同号、二次取反
`to_bits` 相同、取反结果逐字段等于手工构造的负号网、`SetBias` 仍清空、`SwapRows`
仍对齐。为守 module budget，`net.rs` 的三处 `///` 空行合并、新测试收在 112 行。

边界：`bias_f32` 的位模式分类仍归 `WSPF32Bits`；这里只证"符号跟着翻"，不证舍入。

### 6.5.47 `Patch::diff` 的幅度盲区：`WSPDiffExact`（2026-12-15）

`Patch::diff`（`edit.rs:220`）逐点比 trits / bias / scale，**不看** `bias_f32` 与
`resid`。于是有两种达不到目标的补丁：

- 只差 `bias_f32` 的两个网，`diff` 返回空补丁；
- 目标层带 `bias_f32` 又要改 bias 时，补丁里的 `SetBias` 会清空整层幅度。

`Patch` 本体没有 `SetF32` 这类编辑：六种原子编辑里只有 `SetBias` 会碰幅度，动作
是清空（`net.rs::set_bias`）。新模块 `WSPDiffExact` 把这条写成
`stepF32 : List Int → Edit → List Int`（只有 `setBias` 归零，其余不动），
`stepF32_eq` 证单条编辑只可能"保留 / 清空"，`runF32` 把它串成任意编辑序列，
`runF32_eq` 给出"整串之后要么原值、要么空"；`feasible f t := t = f ∨ t = []`
是不动点判据，`no_patch_reaches` 证不可行时任何**逐点**补丁都到不了——这就是
`diff_exact` 拒绝精确性的来源。

逐点这一限定是必要的：`swapRows` / `negateRow` 在 Rust 里会置换 / 取反 `bias_f32`，
所以"任意补丁"是错的（`[3]` 能被一条 `NegateRow` 送到 `[-3]`）。模块用
`Pointwise` / `PointwisePatch` 把范围写进类型：`SetTrit` / `SetBias` / `SetScale`
之外一律不算逐点，`runF32_eq` / `no_patch_reaches` / `feasible_iff_exists` 都带这条前提。
`Patch::diff`（`edit.rs:220`）只产这三类，Rust 侧由
`crates/trit-wspace/tests/diff_pointwise.rs`（200 张随机小网）钉住。
`unreachable_of_sign_flip`（`[3] → [-3]` 不在 `feasible` 里）与 `setBias_clears`
是两个具体反例。

Rust 侧新增 `Patch::diff_exact`（`edit/exact.rs`）：先用 `diff` 求逐点差集，再逐层
加两道门——`resid` 不同直接拒绝（跳连开关不是编辑字段），幅度门交给
`edit/exact/mag.rs::reconcile`（#1405 之后）。`diff` 的行为一个字没动——`dare.rs` /
`cli_task.rs` / `mcp_task.rs` 都依赖它返回"三值视图的最小差集"。测试
`crates/trit-wspace/tests/diff_exact.rs` 与 `tests/mag_clear.rs` 覆盖两个盲区、
残差标志、位模式与可达性。

最初的幅度门是"位模式不同就拒绝"，把**可达**的"目标为空"也算成不可达——`set_bias`
本身就会清空整层，一条把现值写回去的 `SetBias` 就能到。`feasible_iff_exists` 证完
"可行 ⇔ 存在补丁"之后，`reconcile` 改成三档：位模式相同不动、目标为空补一条清空
编辑（偏置本来要改时 `diff` 的 `SetBias` 已经顺手清空）、目标非空且位模式不同才拒绝。
后一档仍是保守的：`SwapRows` / `NegateRow` 偶发能保住幅度，但逐点差集不去搜索这种解。

### 6.5.48 幅度按位模式比：`WSPF32Bits` 末节 + `bits_exact.rs`（2026-12-15）

`diff_exact` 的第一版用 `a.bias_f32() != b.bias_f32()` 比幅度，`f32: PartialEq`
认为 `-0.0 == 0.0`，于是一个静默缺口：只差符号位的两个网被判"已到位"，而
`canonical.rs:589` 的规范键存的是 `to_bits()`，两者其实是两个键。`NegateRow`
能直接造出这种分叉——零行取反把 `+0.0` 翻成 `-0.0`，三值权重与 bias 全不动。

- Rust：`edit/exact.rs` 加 `same_bits`（`to_bits()` 逐位比），拒绝理由改成"位模式不同"；
- Lean：`WSPF32Bits` 末节把幅度写成 `Mag := Option Bits`，`writeBias touched m` 取
  "这一层有没有同层 `SetBias`"这一位：被点名就清空、没点名就不动（对应 `net.rs:270`
  的无条件清空，不看新旧位模式）；`writeBias_eq_or_none` 与 `unreachable_of_ne` 把
  "靶幅度既非原值也非空 ⇒ 不可达"钉住，`writeBias_clears_same_bits` 说位模式相同也照清
  （`reconcile` 首档的反例据此而来）；`isZero_posZero` / `isZero_negZero` 说两个零都判零，
  `posZero_ne_negZero_bits` 说位模式不同，`negZero_mag_unreachable` 是具体对照；
- 测试 `crates/trit-wspace/tests/bits_exact.rs` 5 条：`diff` 对 ±0 给空补丁（记录现状）、
  `diff_exact` 拒绝 ±0 且理由指向 `bias_f32`、两边同号 `-0.0` 放行、`NegateRow` 造
  `-0.0` 后拒绝且撤销回到 `+0.0`、无幅度网自反。

边界：这一节只修"幅度比较的位精度"。f32 算术（round-to-nearest）、`setScale` 的数值
大小关系、`bias_f32` 导出舍入仍未建模。

### 6.5.49 `NegateRow` 的 `bias_f32` 写回：`WspF32Negate`（2026-12-15）

`WspJournal.applyWF` 原来把 `NegateRow` 建模成“只改基础层（`w` / `b`），`biasF32` 原样保留”。
Rust 不是这样：`Layer::negate_row` 在翻三值偏置的同时做 `*value = -*value`，对 f32 就是翻符号位
（`+0.0 → -0.0`、`-0.0 → +0.0`，指数与尾数一位不动）。

后果不是撤销定理失效——`applyAllWFJ_revert` 照样成立——而是它证的状态转移比实现弱：
模型说“取反不碰幅度”，实际翻了一位。这类偏差只能对着实现读才发现，所以补的时候把两侧一起钉：

- `WF32Layer.flipBias l r`：只翻第 `r` 行符号位，`r` 越界不动（对应 `bias_f32.get_mut(row)` 返回 `None`）；
- `flipBias_revert`：`flipBias (flipBias l r) r = l`，走 `xor` 自反；
- `WF32Layer.negate F r`：基础层 `negateRow` + `flipBias`，`negate_revert` 给 `Undo::NegateRow` 的“重放即撤销”；
- `WspJournal` 加 `WF32Back.negateRow`，`applyWF` / `undoOfWF` / `applyBackWF` 三处接线，plain 引理补 `e ≠ negateRow` 前提；
- `journal_negateRow_f32_vector`：`biasF32 = [0x00000000, 0xbf400000]` 取反第 0 行后成 `[0x80000000, 0xbf400000]`，
  逆序撤销回原层。

Rust 侧不需要改（`negate_row` 本来就是对的），锚点仍是 `tests/negate_bias.rs`。登记 `WSP-ISSUE-0017`。

多层日志不用另修：`WspNetJournal` 的 `applyAtF` / `undoOfAtF` / `applyBackAtF` 直接复用
`applyWF` / `undoOfWF` / `applyBackWF`，所以 `applyAtF_undo` / `applyAllNFJ_revert` 自动跟着模型走。

边界：`flipBias` 只翻符号位，不做 f32 算术；舍入、溢出与 NaN 语义仍在未证明面里。

### 6.5.50 `diff_exact` 的充分方向：`WSPDiffExact` 补一条拒绝（2026-12-15）

`Patch::diff_exact` 的契约两头都要成立：拒绝的目标必须真不可达，接受的目标必须施加后逐位等于 `to`。
`#1405` 修好的是“目标为空”这一侧（可达却曾被拒），这次是反方向的漏洞：**说可达，结果到不了**。

反例由 2 层小网的随机对拍（LCG，随机 trits / bias / scale / `bias_f32` 含 `±0.0`、随机 `resid`）在第 12 轮抓到：
源层 `bias_f32 = [1.5]`、三值偏置 `Zero`，目标层 `bias_f32 = [1.5]`、三值偏置 `Pos`。`diff` 为改偏置发一条
`SetBias`，而 `net.rs::set_bias` 无条件清空整层幅度——目标要保住幅度就不可达；旧 `mag::reconcile` 只看
“位模式相同”就放行，返回了一个施加后幅度变空的补丁。

模型侧本来就把这条排除了（补丁里出现 `setBias` 后幅度恒空），只是没单独写出来。这次补两条：

- `runF32_nil_of_mem_setBias`：`∃ e ∈ p, e = setBias i t` ⇒ `runF32 f p = []`，对任意初始幅度与任意编辑序列；
- `runF32_ne_self_of_setBias`：`f ≠ []` 且补丁含 `setBias` ⇒ `runF32 f p ≠ f`——正是 `reconcile` 首档拒绝的形状。

实现侧 `reconcile` 改成：位模式相同 **且** 补丁里没有同层 `SetBias` 才不动；目标为空仍补一条清空编辑
（`ensure_clear`）；其余拒绝，错误文案点名 `SetBias`。为控行数把 `same_bits` / `clears` / `ensure_clear`
拆到 `edit/exact/mag/bits.rs`，`mag.rs` 42 → 31 行。锚点是新测 `tests/diff_exact_bias_clear.rs`（3 条：
拒绝保留幅度、没有 bias 编辑时幅度照保、目标为空照旧可达）。

边界不变：只证“保留 / 清空”这条二分，f32 位模式比较交给 `WSPF32Bits`，f32 算术仍未建模。

### 6.5.51 幅度的“层”这一维：`WSPDiffExactLayer`（2026-12-15）

`WSPDiffExact` 是**单层**模型：`Edit` 没有层号，`runF32` 把整条序列当一层看，于是“补丁里出现
`setBias`”就等于“这层幅度被清空”。Rust 侧不是这样：`reconcile` 对每一层各调一次，`bits::clears`
问的是**同层**有没有 `SetBias`——补丁可以改第 0 层的偏置而不动第 1 层的幅度。这条差别此前只写在
`mag/bits.rs` 的注释里，没有定理。

新模块把层号补进编辑语言：`EditL` 六个构造子都带 `l : Nat`，`Mags := List (List Int)` 是整网幅度表，
`stepM` 只对 `setBias l _` 动手（把第 `l` 层置 `[]`），其余五条抽象成不动；`runM` 顺序折叠；
`BiasAt p l` 判补丁里是否点名过第 `l` 层。四条主定理：

- `stepM_of_not_biasAt` / `stepM_of_biasAt`：单步的两种情形——点名的层立刻变空，没点名的层一位不动；
- `runM_untouched`：不含任何点名该层的 `setBias` 时 `runM` 之后该层幅度不变（层独立性）；
- `cleared_iff`：`runM` 之后第 `l` 层为空，当且仅当“原本就为空”或“补丁里点名过该层”；
- `two_layers_demo`：两层都有 `setBias` 的 `decide` 小例，确认只清点名那层。

这条定理让 `mag.rs` 首档的条件（"位模式相同 ∧ 目标非空 ∧ 同层有 `SetBias`"）在模型里有对应形状：
拒绝只针对被点名的那一层，未点名的层照旧保幅度。

边界与 6.5.50 相同：只建模“保内容 / 清空”，`swapRows` / `negateRow` 仍按投影抽象成不动；
`Int` 承载内容而非 f32 位模式，算术与舍入不在此列。

### 6.5.52 两个幅度模型之间：投影定理（2026-12-15）

6.5.51 的逐层模型和 6.5.50 的单层模型如果各证各的，`reconcile` 的逐层判定就还是“两个模型各说一套”。
补一条投影定理把语义对齐：把补丁里属于第 `l` 层的编辑挑出来、去掉层号，单层模型跑一遍，
就等于多层模型在第 `l` 层上的读数。

- `stripEdit l e`：同层编辑去掉层号，别层返回 `none`；`layerEdits l p := p.filterMap (stripEdit l)`；
- `stepOpt f none = f` / `stepOpt f (some e) = stepF32 f e`；
- `stepM_getElem?`：`(stepM m e)[l]? = (m[l]?).map (fun f => stepOpt f (stripEdit l e))`——
  单步层面就把“只动这一层”与“单层 `stepF32`”对齐；证明只靠 `List.getElem?_set` 的三分支；
- `runM_getElem?`：`(runM m p)[l]? = (m[l]?).map (fun f => runF32 f (layerEdits l p))`，
  对补丁归纳，逐步用上一条；
- `runM_getElem?_none`：`m[l]? = none` ⇒ 之后永远 `none`（`List.set` 不长表）；
- `runM_ne_of_biasAt`：`m[l]? = some f`、`f ≠ []`、补丁点名过第 `l` 层 ⇒ 读数 `≠ some f`，
  把 `WSPDiffExact.runF32_ne_self_of_setBias` 搬到逐层。

于是 `mag.rs` 的 `clears`（只筛同层 `SetBias`）在模型里有了闭环：单层模型证过的拒绝条件，
经投影自动适用于每一层，而不是把“补丁含 `setBias`”当成整网清空。

边界：投影只对“保内容 / 清空”这条投影成立，`swapRows` / `negateRow` 在两侧都被抽象成不动；
`Int` 承载内容、不建模 f32 位模式与算术。

### 6.5.53 `set_bias` 是无条件清空：`writeBias` 模型的修正（2026-12-15）

6.5.48 把幅度写成 `Mag := Option Bits`，但 `writeBias` 的定义带了个不进 Rust 的分支：

```lean
def writeBias (m : Mag) (b : Bits) : Mag := if m = some b then m else none
```

注释说这是 `Layer::set_bias` 的形状——“同一位模式保持，否则整层清空”。实际 `net.rs:270` 是：

```rust
self.bias[row] = to;
self.bias_f32.clear();
```

无条件清空，不读新旧位模式。也就是说模型保留了“位模式相同就放行”的分支，而这正是 #1411 在
`reconcile` 里修掉的那类误判：模型本身在暗示一个不存在的实现路径。

修正把参数从“新偏置的位模式”换成“这一层有没有同层 `SetBias`”，正好是
`edit/exact/mag/bits.rs::clears` 判的那一位：

- `writeBias true m = none`、`writeBias false m = m`（`writeBias_true` / `writeBias_false`）；
- `writeBias_clears_same_bits`：`writeBias true (some b) = none`——位模式相同也照清，
  这是 `reconcile` 首档拒绝的模型依据；
- `writeBias_eq_or_none` / `unreachable_of_ne` 结论不变（后者参数由 `Bits` 换成 `Bool`）；
- `negZero_mag_unreachable` 改成 `writeBias true (some 0x00000000) ≠ some 0x80000000`。

边界不变：仍然只建模“清空 / 不动”，f32 位模式只用来比较相等，算术与舍入不在此列。

### 6.5.54 可达性定理的适用面：`Pointwise`（2026-12-15）

6.5.47 的 `runF32_eq` 写的是“**任意**编辑序列只可能保留或清空幅度”，`no_patch_reaches`
跟着说“不可行时**任何补丁**都到不了”。按 Rust 语义这句话太宽：`SwapRows` 交换 `bias_f32`
的两行、`NegateRow` 翻一行的符号位，`[3]` 能被一条 `NegateRow` 送到 `[-3]`。模型把这两条
抽象成不动，所以定理只对**逐点补丁**成立。

这次把范围写进类型：

```lean
def Pointwise : Edit → Prop
  | .setTrit _ _ => True
  | .setBias _ _ => True
  | .setScale _ _ => True
  | _ => False

def PointwisePatch (p : List Edit) : Prop := ∀ e ∈ p, Pointwise e
```

`runF32_eq` / `no_patch_reaches` 加上 `PointwisePatch p`；`feasible_iff_exists` 改成
“可行 ⇔ 存在**逐点**补丁”，两个见证 `[]` 与 `[clearMag]` 各自补一次逐点检查。证明结构没变，
变的是断言的范围——现在它说的正是 `Patch::diff_exact` 用得到的那一类补丁。

Rust 侧前提有锚点：新测 `crates/trit-wspace/tests/diff_pointwise.rs` 造 200 张随机
1–3 层小网（trits / bias ∈ {-1,0,1}，scale ∈ {0.5, 1.0, 2.0}），断言 `Patch::diff` 与
`Patch::diff_exact` 返回的每条编辑都属于 `SetTrit` / `SetBias` / `SetScale`。

边界：`Pointwise` 只区分“逐点 / 非逐点”，不刻画 `SwapRows` / `NegateRow` 对幅度的具体作用；
要把这两条也建模，得给幅度加上置换与符号位，属于下一步。

### 6.5.55 `diff_exact` 的幅度门与 `feasible` 双向对齐（2026-12-15）

6.5.54 之后，`feasible`（目标幅度为空，或位模式与源相同）是 Lean 侧的判据。Rust 的
`edit/exact/mag.rs::reconcile` 按同一张表分派：位模式不同且目标非空就拒绝，位模式相同但
补丁里有同层 `SetBias` 也拒绝。但“两张表看起来一样”不是证据——`diff_exact` 的接受与拒绝
必须**恰好**落在 `feasible` 上，否则两个方向都会出事：

- `Ok` 却某层不可行：宣称可达、`apply` 后到不了（#1411 修的正是这一类）；
- `Err` 却全部可行：过度拒绝，把能到的目标判成不可达。

新测 `crates/trit-wspace/tests/diff_exact_feasible.rs` 把判据搬进 Rust，用 300 张确定性
随机单层网（1–3 行 × 1–3 列，幅度在 `[]` / `[0.0]` / `[-0.0]` / `±1.5` 之间轮换）逐层判可行，
断言 `Patch::diff_exact` 返回 `Ok` ⇔ 每一层都可行。拒绝分支还校验错误确实来自幅度门
（消息含 `bias_f32` / `SetBias`），并断言接受、拒绝样本各 ≥40，避免随机序列退化时用例空转。

这样 `no_patch_reaches`（不可行 ⇒ 任何逐点补丁都到不了）与 `feasible_iff_exists`（可行 ⇒
存在逐点补丁）在 Rust 侧各有一个方向的对拍锚点，`reconcile` 不再是“看起来对”的实现。

### 6.5.56 行级编辑的幅度语义：`WSPDiffExactRow`（2026-12-15）

6.5.55 把 `diff_exact` 的接受面钉在 `feasible` 上，但那条判据里的“补丁”一直只指逐点补丁
（`SetTrit` / `SetBias` / `SetScale`）。`swapRows` / `negateRow` 在 `runF32` 里被抽象成
“不动”，而 Rust 的 `net.rs::swap_rows` / `negate_row` 确实会动 `bias_f32`：前者在
`bias_f32` 非空时调 `swap`，后者对 `bias_f32.get_mut(row)` 取负。新模块补这一面：

- `stepMag`：`setBias` 清空；`negateRow i` 做 `f.set i (-(f.getD i 0))`；`swapRows a b`
  做两次 `set`；`setTrit` / `setScale` / `setTile` 不动。`runMag` 顺序折叠。
- `set_ne_nil` / `stepMag_ne_nil` / `runMag_ne_nil`：起始非空且补丁里没有 `setBias`，跑完
  仍非空。`runMag_nil_imp_mem_setBias` 是反方向：起始非空、跑完为空 ⇒ 补丁里必有 `setBias`。
  两条合起来正是 `reconcile` 第一档“目标为空、源不为空 ⇒ 必须清空”的模型依据——清空这条
  路只有 `setBias` 走得通。
- 可达性边界用四定理并排钉住：`negateRow_reaches_sign_flip`（`[3] → [-3]`）、
  `swapRows_reaches_permutation`（`[1,2] → [2,1]`）对上
  `projection_misses_sign_flip` / `projection_misses_permutation`（`DiffExact.runF32`
  对同一输入报原值）。这就是 6.5.54 里 `Pointwise` 前提要排掉的那一类，不再是口头约定。

一个实现细节值得记下：Lean 的 `List.set` 越界是原样返回（不会像 Haskell 那样补零、也不会把
表清空），所以“非空表 `set` 之后仍非空”需要显式前提 `l ≠ []`；这也与 `net.rs::swap_rows`
的 `if !bias_f32.is_empty()` 口径一致——空幅度上行级编辑仍是空。索引合法性不在模型里，
Rust 侧由 `validate_one` 先挡。

仍未覆盖：f32 算术（舍入 / 溢出 / NaN），以及行级编辑参与 `diff` 搜索这一层（`Patch::diff`
目前不产出它们）。

### 6.5.57 行级编辑的逐层版：`WSPDiffExactRowLayer`（2026-12-15）

6.5.56 把行级动作给了单层，6.5.51 把“层”补进了逐点模型，但两者没接上：`WSPDiffExactLayer`
里 `swapRows` / `negateRow` 仍然是不动的。Rust 的 `reconcile` 逐层调用，`net.rs::swap_rows`
/ `negate_row` 又确实只改自己那一层，所以缺的正是“行级动作 + 层号”这一格。新模块
`WSPDiffExactRowLayer` 补上：

- `layerOf` / `editOf` 取层号、去层号，`stepRL` 只 `set` 它点名的那一层，`runRL` 顺序折叠。
  层号越界时 `List.set` 原样返回，与 `runM` 的口径一致。
- **投影定理** `runRL_getElem?`：第 `l` 层在多层行模型里的读数，等于筛出同层编辑后跑单层
  `WSPDiffExactRow.runMag`；`runRL_getElem?_none` 说越界层不会被任何编辑创建出来。
- **双向主结论**（对任意 `EditL` 序列，不设逐点前提）：
  - `runRL_nil_imp_mem_setBias`：某层原本非空、跑完为空 ⇒ 补丁里必有命名该层的 `setBias`；
  - `runRL_ne_nil`：补丁里没有命名该层的 `setBias` ⇒ 非空层跑完仍非空。

  两条合起来就是 `reconcile` 首档判定的完整依据。此前这条只对逐点补丁成立（6.5.51 的
  `runM_cleared` 要“补丁里出现 `setBias`”），行级编辑放回去之后结论不变——因为它们既不清空
  也不改写别层，只在自己那层换位 / 翻符号。
- 辅助引理 `getElem?_set_self_map`（`set` 后在原位读到新值，越界读 `none`）、
  `layerOf_of_stripEdit_some` / `editOf_of_stripEdit_some` / `stripEdit_eq_none_iff`
  把投影与层号、去层号互推，`two_layers_row_demo` 是两层各改一处的 `decide` 小例。

边界仍是 f32 算术：换位 / 取反被建模成对 `List Int` 的 `set` / 取负，位模式与舍入不在此列。

### 6.5.58 `setScale` 的位模式门接上 `SafeChecked`：`WSPGaugeScaleCheck`（2026-12-15；2026-12-16 补符号位与双向等价）

6.5.27 把 `GaugeRule::check` 的行列边界补进了 `SafeChecked`，6.5.44 把 `SetScale` 的数值
判定按位模式建成了 `checkScale`。两半各自成立，但没有接起来：`SafeChecked` 的 `setScale`
写的是 `0 < value : Rat`，而 Rust 手里的 `value` 是 f32，能出现 `NaN` / `±∞` / `-0.0`
这些有理数里没有的位模式。新模块补这条缝：

- `ScaleGate n k row b`：Rust `check` 在 `setScale` 上真正接受的位模式集合——层存在、
  `row < L0.rows`、`F32Bits.checkScale b = true` 三条并起来。
- `scaleGate_bits_iff`：`checkScale` ⇔ 符号位 0、指数域非全 1、位模式非零。这是
  `is_finite()` / `> 0.0` 的纯掩码形式，不再依赖小数点。
- `magnitude` / `decode`：`magnitude` 是 IEEE-754 binary32 的绝对值（subnormal `m·2^-149`、
  normal `(2^23+m)·2^(e-150)`；非有限位模式越出 `checkScale` 值域，置 0 补全）；`decode` 再按
  `F32Bits.negative` 取正负（`-0.0` 与 `+0.0` 在 `Rat` 里同解为 0）。
- `decode_pos` / `decode_pos_iff`：`checkScale b = true ⇒ 0 < decode b`，反过来
  `0 < decode b ⇔ checkScale b = true`。反向里负号位由 `magnitude_nonneg` 推出
  `decode b = -magnitude b ≤ 0`，指数域全 1 与零位模式都落到 `decode b = 0`。subnormal 非零由
  `WSPF32Bits.mantField_ne_zero_of_zero` 提供（指数域 0、符号位 0、非零位模式 ⇒ 尾数非零），
  normal 由 `2^23 + m > 0` 提供。
- `scaleGate_safeChecked` / `safeChecked_scaleGate` / `scaleGate_iff_safeChecked`：
  `ScaleGate n k row b` 与 `SafeChecked (.setScale k row (decode b)) n x` 双向等价；固定位模式
  下正向、反向都不再带 `toRat` 正性或“位模式另有来源”的额外假设。
- `safeChecked_scaleGate_value`：任意 `Rat` 值 `v` 的反向只需 `∃ b, v = decode b`。`Rat` 比
  f32 宽，`1/3` 没有精确位模式，所以值层这个前提必须保留，但它不再涉及正性。
- `gate_*` 12 条 `decide` 表（`1.0` / `0.5` / 最小正 subnormal / 最大有限值 / `±0` /
  负 subnormal / `±∞` / 两种 NaN / 全 1），以及 `2×2` 单层上的行越界、层越界、NaN 三条
  反例，钉住结构项与位模式项各自独立；`decode_one` / `decode_half` / `decode_minSubnormal` /
  `decode_maxFinite` / `decode_posZero` / `decode_nan` / `decode_negZero` / `decode_negNan` /
  `decode_negOne` / `decode_negHalf` 是同一张表的 10 条解码值锚点（含四条负号位）。

Rust 侧的锚点是新测 `crates/trit-wspace/tests/gauge_scale_check.rs`：同 12 项位模式表走
`GaugeRule::check`，另加行 / 层越界与 `seq` 的逐条检查。`lake build` 326 jobs，
`lean_axioms` 169 文件 0 sorry / 0 axiom。

边界：`decode` 是“位模式 → 精确有理数值”的静态解码，不建模 f32 算术（round-to-nearest、
溢出、NaN 传播、下溢）；`Patch` 的事务执行仍在 `edit/ops.rs`，这一层只对齐“接受 / 拒绝”。

### 6.5.59 跳连下的 scale 行为无关性：`WSPSkipScale`（2026-12-30）

6.5.45 钉住了「结构 gauge 规则在跳连下会改变前向」，所以 Rust
`gauge::normalize_rules` 对残差层整网拒绝。但那条结论只覆盖**结构规则**
（`NegateRow` / `SwapAdjacentRow`）。同属 gauge 规则的 `SetScale` 不在其中，而它
此前只有 Rust 侧的一个单点例子
（`tests/resid_gauge.rs::set_scale_on_residual_layer_still_allowed`），Lean 侧没有
对应证明。

新模块 `WSPSkipScale` 补这条缝：Rust `net.rs::set_scale` 只写 `Layer::scales`，而
三值判决路径 `Layer::activate` 与 `residual::skip`（`net/residual.rs`）**都不读
`scales`**，所以改 scale 在跳连下同样逐点保持前向。

- `skip_act_scale_indep`：层级。`SkipLayer.act` 的定义里没有 `s`，所以是**定义
  等价**（`rfl`），公理面**零**。对照 `WSPNetLayers.lean` 的 `Layer.act_scale_indep`
  是**非跳连**版，跳连版此前缺失。
- `skipNet_forward_scale_indep`：网络级的一般定理——任意层数、任意层、任意 scale
  表、任意输入，只要 scale 表与层表等长，逐层改 scale 就不改变前向。这是
  `normalize_rules` 里那条 `SetScale` 规则的正确性依据：把每层每行的 scale 归一到 1
  并逐条施加，在三值 `forward` 上是**恒等**的——包括它拒绝的残差网上也一样
  （`SetScale` 不受残差层限制，只有结构规则受）。
  公理面 `[propext]`：证明里刻意**不用** `simp only [setScalesLayers, forwardLayers]`
  （同时展开两个递归定义会让 simp 走方程匹配，从而引入 `Classical.choice`），改用
  `show` 精确指定目标形状 + `cases hlen` 处理长度分支。
- `resid2x2_setScale_anchor`：2×2 跳连网的实跑锚点，把第 1 层第 0 行的 scale 从 1
  改成 2，前向不变。与 Rust 侧用同一张网、同一组输入、同一处 scale。

Rust 侧新增 `crates/trit-wspace/tests/resid_gauge_scale.rs` 3 条：逐层改 scale
（每层每行都改）后前向逐点不变、scale 确实改了（防空断言）、以及 scale 只进
**输出层**的 f32 `readout`（隐藏层走三值 `activate`，幅值被 `sign_f32` 丢弃，所以
隐藏层 scale 对读数无影响）。`resid_gauge.rs` 里的单点例子保留作对照。

边界：这条只说**三值前向**不变；scale 仍会改变 f32 `readout` 的读数（输出层）。
`bias_f32` 与 `resid` 仍不在 `Layer` 模型内。

### 6.6 整行取反：`NegateRow`（2026-12-10）

`WSPGaugeNeg` 新增第三条结构规则：把第 `k` 层第 `i` 个输出单元整行取反
（权重行与偏置一起取反），同时把下一层第 `i` 列权重取反。单行取反后输出从
`y` 变成 `-y`（零仍为 `Unknown`），下一层 `Σ v'_{r,c} y'_c` 逐项抵消，所以整网
前向不变。

关键定理：

- `preAct_negateRow`：`preAct (w.map neg) x b.neg = -preAct w x b`；
- `Layer.act_negateRowAt`：`(l.negateRowAt i).act x` 等于 `l.act x` 在第 `i`
  个位置取反，其余逐位不变；
- `preAct_negateCol` / `Layer.act_negateColAt`：下一层第 `i` 列取反、输入第 `i`
  个位置取反时，pre-activation 与整层输出逐位不变；
- `forward_negate_units_at`：任意前缀 / 后缀、任意输入上，取反两层后整条链输出
  逐位不变；
- `GaugeRule.negateRow`：结构级规则；`Safe` 要求目标层存在下一层、行索引在
  `L0.w` 与 `L0.act (forwardLayers pre x)` 内、下一层每行列数匹配。

`GaugeRule.forward_eq` 已覆盖 `negateRow` 分支；`xorNegate_apply` 是 XOR 夹具上的
具体展开锚点，`xorNegate_forward` 在四个布尔输入上由内核 `decide` 验证取反后的
XOR 网与原网逐点相同。取反规则也有对合律：`Layer.negateRowAt_involutive` /
`Layer.negateColAt_involutive` 证明单层整行、整列取反两次回到原层，
`negateRowAt_prefix_involutive` / `GaugeRule.apply_negate_negate` 把它抬到层表与
规则级——同一位置连取反两次，网络逐位回到原网。关键定理 `#print axioms` 为
`[propext, Quot.sound]`，无 `Classical.choice`。

边界：`NegateRow` 只能作用于非末层（`Safe` 要求有 `L1`）；`Layer.negateRowAt`
不检查 `rows` 元数据，只检查 `l.w.length`；Rust 侧仍没有 `NegateRow` 规则解析器
或规则级差分锚点。已补的取反对合律只证明 Lean 语义，不替代 Rust 侧执行 guard。
| BalancedString | `charToDigit?_digitToChar` / `parseDigits?_encodeChars` | 字符映射互逆；编码字符解析回数字串 | `balanced.rs::decode` |
| BalancedString | `decodeBE?_empty` / `decodeBE?_invalid` | 空串 `Empty`；非法字符 `InvalidDigit` | `balanced.rs` |
| BalancedString | `decodeBE?_overflow` / `decodeBE?_overflow_high` | 低于 `i64Min` / 高于 `i64Max` 返回 `Overflow` | `balanced.rs` |
| BalancedString | `decodeBE?_encodeBE` ★ | **i64 范围内 `decode(encode(z)) = z`** | `balanced.rs` |

⚠ = 负结果（性质**不**成立，用 `Unknown` 反例机器判定）——负结果与正结果
同样是结论，防止有人把 K3 当经典逻辑用。

### 6.6 trit-immune 同步合并：去重/收敛与命名空间分桶（`SyncMerge`，2026-12-16）

对应 `crates/trit-immune/src/sync.rs` 的 `merge_with_bases`（#1456 修完后的内核）。
模型把 HLC 全序与 Delta 载荷都抽象成 `Nat`：`put` 按戳插入按戳升序的规范日志、同戳保留
先来者（`uniq.entry(ts).or_insert_with`），`collect rs` = 对 `rs.flatten` 逐条 `put`。

| 定理 | 内容 |
|---|---|
| `lookup_put_same` / `lookup_put_ne` | `put` 的读回：先来者赢、他键不扰 |
| `sorted_put` / `nodup_put` | `put` 维持「按戳升序 + 戳唯一」 |
| `lookup_foldl_put` / `lookup_collect` | 折叠 / `collect` 的逐键读回 = 扫原始流的第一处 |
| `collect_eq_of_mem_iff` / `collect_perm` | **收敛性**：同一批日志，副本怎么排（`Perm`）输出都逐条相同（`Agree` 下） |
| `mem_collect_iff` | 不丢不重：`collect` 的输出恰好就是 `flatten` 的那批条目 |
| `merge_comm` / `merge_idem` / `merge_assoc` | 规范合并 = 交换（`Agree` 下）/ 幂等 / 结合 |
| `index_key_preserves` / `writer_key_overwrites` / `writer_key_loses` | **分桶键**：副本标号各桶互不相扰；写者 id 同写者 id 互相覆盖（F39-2 的模型版） |

边界：模型层，只证去重 / 规范序 / 分桶这一步；DAG 重放、本地 id 改写、隔离区未建模。

### 6.7 trit-immune PSK 轮换窗口状态机（`KeyRotation`，2026-12-16）

对应 `crates/trit-immune/src/sync/keys.rs` 的 `KeyRing`（主钥签、退役钥只验不签）
与 `tests/rotation_tcp.rs` 的三段轮换。`Ring = { sign : KeyId, accept : List KeyId }`，
`Verify r k` 是钥在环上，`Talks a b` 是**双向**互通（彼此的主钥帧对方都认）。

四阶段：`s0 a = new(a)` → `s1 a b = new(a).retire(b)` → `s2 a b = new(b).retire(a)`
→ `s3 b = new(b)`。

| 定理 | 内容 |
|---|---|
| `wellFormed_s0` / `s1` / `s2` / `s3` | 四阶段都良构（主钥总在环上；`retire` 保良构） |
| `verify_s0` / `verify_s1` / `verify_s2` / `verify_s3` | 四阶段各自认哪些钥；`closed_rejects_old`：关窗后旧钥必被拒 |
| `talks_same_s0..s3` / `talks_s0_s1` / `talks_s1_s2` / `talks_s2_s3` | 同阶段、相邻阶段（同步/异步差一步）都互通；`talks_s1_s2` 即轮换中段 |
| `not_talks_s0_s2` / `not_talks_s1_s3` / `not_talks_s0_s3` | **跳步就断**：跳过预置 / 提前关窗 / 一步直切，双向验证失败 |
| `talks_stage_iff` | 四阶段真值表恰好是「阶段差 ≤ 1」 |
| `reach_invariant` / `reach_talks` | 带栅栏的状态机（一次只进一格、且对端阶段 ≥ 自己才许进）：从 `(0, 0)` 任意交错都保持阶段差 ≤ 1 ⇒ 两端任意时刻都互通 |
| `reach_progress` / `reach_final` | 栅栏不会死锁，且 `(3, 3)` 可达（轮换能走完） |

边界：模型层；MAC / HMAC 与 `key_id` 哈希性质、多把退役钥、并发多轮轮换、环文件解析与
「无 KEYID 老帧逐个试钥」不建模；不声称为 Rust 实现级 refinement。

### 6.8 trit-immune 后量子混合握手 transcript 结构（`HybridTranscript`，2026-12-16）

对应 `crates/trit-immune/src/tls/provider.rs`（`kx_groups` 把 `X25519MLKEM768` 排第一）
与 `crates/trit-immune/src/tls/tests.rs` 的两条断言（`provider_offers_ml_kem_first` /
`handshake_negotiates_hybrid_group`）。模型层：`Group`（`hybrid` / `classical` / `pq`），
`select offered enabled` 按客户端 `offered` 顺序取第一个服务端启用的组，
`Components = { classical, pq }` 是两路共享秘密分量，`combine` 用带标签和长度前缀的
`frame` 把两路拼成 key schedule 的 IKM，`Transcript` 是 `[ClientHello, ServerHello]`
消息表（客户端报的组列表与两路 key share、服务端选中的组与两路回包）。

| 定理 | 内容 |
|---|---|
| `frame_inj` / `append_inj_of_length` | 带长度前缀的帧、等长前缀拼接都可唯一拆开 |
| `combine_inj` / `combine_eq_iff` | **组合单射**：合并 IKM 相等 ⇔ 两路分量逐项相等 |
| `combine_ne_of_pq_ne` / `combine_ne_of_classical_ne` | 任一分量变化都会改变合并结果，一路盖不住另一路 |
| `select_mem` / `select_head_eq` | 选中项必在 `offered` 且服务端启用；首项已启用则直接选中它 |
| `hybrid_selected_when_offered_first` | **协商主定理**：混合组排第一且服务端启用 ⇒ 必然选中混合组 |
| `classical_first_chooses_classical` | 反事实：纯经典组排第一时同条件会选经典组，说明顺序是实质条件 |
| `hybrid_supported_fallback` / `fallback_skips_unsupported_classical` | 服务端不启用混合组时按后续顺序回落，回落目标必在列表且启用 |
| `conformant_not_downgrade` | 混合组排第一且启用时，守规的 `select` 不可能返回纯经典组 |
| `respond_hybrid_when_first` / `transcript_binds_selection` | 守规应答成功时 transcript 的 `ServerHello.selected` 只能是混合组 |
| `transcript_inj` / `transcript_binds_offer` | transcript 对两端消息单射：两端字段可逐项还原 |
| `transcript_ne_of_server_diff` / `transcript_ne_of_client_share_diff` | 改服务端回包或客户端 share ⇒ transcript 必不同 |

边界：只证结构性质（协商顺序、字段可拆、transcript 字段单射），不建模 ML-KEM / X25519
算法、HKDF / SHA-256 的抗碰撞与保密性、证书签名与 Finished MAC；`rustls` 实现不在模型内，
不是 Rust 精化证明。

### 6.9 trit-mdd 三值决策图规范形（`TritMDD`，2026-12-16）

对应 `crates/trit-mdd/src/mdd.rs` 的「多进制决策图」在 `Packing` 一层一个 trit
（层基数 3）时的特例，以及 `mk` 的约简规则「小孩全同则抹掉该层」。模型层：
`Tree n` 是剩余 `n` 个 trit 变量的有序三叉决策树（`leaf v` 常量 / `node a b c`
按当前变量取 `False / Unknown / True` 走三叉 / `skip t` 这一层不看）；
`Tree.eval t x` 把 `x : Fin n → Ternary` 喂进树读回三值；`norm f` 按三个余因子
自底向上建规范形（余因子同形 ⇒ `skip`，否则 `node`）。

| 定理 | 内容 |
|---|---|
| `eval_norm` | `eval (norm f) x = f x`：规范形算的就是 `f` |
| `norm_congr` | 逐点相等的函数，规范形相同 |
| `norm_eq_iff` | **规范形刻画函数**：`norm f = norm g ↔ ∀ x, f x = g x` |
| `norm_node_self` | `mdd.rs::mk` 的约简规则：三个孩子全同 ⇒ 这一层被抹掉（退到 `skip`） |
| `norm_eval_norm` / `isCanonical_norm` | `norm (eval (norm f)) = norm f`：规范形是规范形上的左逆 |
| `canonical_unique` | **唯一性**：同一语义的两棵规范树相等 —— 固定变量序下只有一棵规范三叉决策树 |
| `reduced_norm` / `norm_eval_of_reduced` | `norm` 的输出是约简树（`Reduced`），且约简树上 `norm (eval t) = t` |
| `reduced_unique` | **结构版唯一性**：两棵约简树语义相同 ⇒ 树相同 |
| `fullLeaves_eq` | 满三叉决策树 `n` 层有 `3^n` 个叶子 |
| `three_pow_lt_four_pow` | `n > 0 ⇒ 3^n < 4^n`：原生三值是 `3^n` 个叶子，双轨（2 bit/trit）是 `4^n` 个码字 |
| `invalidCodes_pos` | 双轨里 `4^n - 3^n` 个非法码字为正（每 trit 4 个码字只有 3 个合法） |
| `two_trit_level` | `(3^2)^k = 3^(2k)`：一层装两个 trit（层基数 9）与两层 radix-3 状态数相同 |

边界：模型层；不建模 `mdd.rs` 的哈希 cons / 节点编号 / 节点预算 / `apply` 的记忆化，
也不把 `trit-mdd` / `trit-bdd` 的 Rust 实现搬进 Lean（不是精化证明）。

### 6.10 trit-gpu WGSL 分块三值点积内核（`WgslWord` / `WgslTiled`，2026-12-17）

对应 `crates/trit-gpu/src/matmul.wgsl` 的 `main_tiled`（16×16 workgroup，每次迭代
8 个 u32 word，四个 `array<u32, 144>` 共享数组，行距 9，两次 `workgroupBarrier`）。
`WgslWord` 把字级 `countOneBits` 双轨点积归约成 32 个 trit 位逐位乘积；
`WgslTiled` 把 `Params`、`wordTiles = (words + 7) / 8`、带 guard 的 `loadWord`、
`chunkAcc` / `threadSum` 与数学规格 `specDot` 编码成 Lean 模型。
`WgslTiledSource` 由 `scripts/wgsl_lean_align.py` 从真实 WGSL 抽取
`const TILED` 到 `main_tiled` 结束的片段并冻结，CI 逐字比对；WGSL 改了就红，
必须重建模型再 `--write`。

| 定理 | 内容 |
|---|---|
| `wordDot_eq_bits` ★ | 字级 popcount 双轨公式 = 32 位 `tritOf` 逐位乘积求和 |
| `tiled_thread_correct` ★ | 对任意缓冲、参数、`row < p.m`、`col < p.n`：`threadSum` 恰好等于 `specDot`（打包三值点积） |
| `a_slot_injective` / `b_slot_injective` | `lid.y*9+lid.x`（A）与 `lid.x*9+lid.y`（B）对有效写者单射，槽位不冲突 |
| `shared_slot_lt_144` / `global_row_index_lt` / `global_col_index_lt` / `output_index_lt` | 共享槽位 < 144、A/B 全局读与输出写索引都落在声明范围 |
| `words_le_wordTiles_mul8` / `sumRange_chunks` / `sumRange_prefix` | 尾块补齐到 8 的倍数、8 字分块求和 = 平坦求和、尾部补零不改变结果 |
| `tiled_safety` | `TiledSafety p`：`FitBounds p`（u32 索引不溢出）+ 槽位/读写界限 + 所有 invocation 同一 `wordTiles`（barrier 次数一致） |

边界：这是**WGSL 源级受限子集模型**，不是 WGSL 解析器 soundness 证明：模型用 `Nat`
索引，隐含假设 `FitBounds p`（`m*n`、`m*words`、`n*words`、`words+7` 均 < 2^32）
排除 u32 回绕；`countOneBits` 按数学 popcount 建模，未建模 f32/atomic；barrier 分相
只编码了「所有 invocation 同一循环次数 + 写者槽位互异」，没有建模跨 invocation 的
交错调度或内存模型；`main_tiled` 的装载已从 `select`（先求值两分支，尾块仍会越界读）
改成显式 guard 分支。Naga/SPIR-V/驱动翻译与真实 GPU 执行仍是可信基座，不在本证明
范围内；`WgslTiledSource` 只绑定源文本，不声称源码已被编译器正确翻译。

### 6.11 trit-gpu WGSL 寄存器阻塞内核（2×2 / 4×4，`WgslTiled24`，2026-12-17）

`WgslTiled24` 把余下两个分块入口纳入同一套源级口径：
- `main_tiled2`：8×8 workgroup、16×16 tile、每线程 2×2 寄存器阻塞；共享数组
  `array<u32, 144>`，64 线程各装 2 槽（`idx` 与 `idx + 64`）；
- `main_tiled4`：8×8 workgroup、32×32 tile、每线程 4×4 寄存器阻塞；共享数组
  `array<u32, 288>`，64 线程 × 4 槽（`idx + t*64`）。

两者共享槽位都由 `tileSlot s = (s / 8) * 9 + s % 8` 映射；`WgslTiled24Source` 由
`scripts/wgsl_lean_align.py` 冻结 `main_tiled2`（`@compute` 起）与 `main_tiled4`
（`const T4` 起）片段，CI 与 `WgslTiledSource` 一起逐字比对。

| 定理/定义 | 内容 |
|---|---|
| `tileSlot_injective` / `tileSlot_line_word` | `line*8 + w`（`w < 8`）到行距 9 槽位的映射单射且等于 `line*9 + w` |
| `tileSlot_lt_144` / `tileSlot_lt_288` | 2×2 的 128 个装载槽位 < 144；4×4 的 256 个装载槽位 < 288 |
| `tiled2_read_slot_lt` / `tiled4_read_slot_lt` | 两个内核累加阶段的共享读槽位都在数组界内 |
| `tiled2_thread_correct` / `tiled4_thread_correct` ★ | 每个有效输出格 `(tiled2Row, tiled2Col)` / `(tiled4Row, tiled4Col)` 的累加值 = `specDot`（打包三值点积） |
| `tiled24_safety` | `Tiled24Safety p rowBase colBase`：`FitBounds p` + `rowBase/colBase + 31 < 2^32`（u32 基址不回绕）+ 槽位界/单射 + 全局读/输出界 + barrier 次数一致 |

边界与 6.10 相同：这是 WGSL 源级受限子集模型；`main_tiled2` / `main_tiled4` 的装载
同样改成显式 guard 分支（避免 `select` eager 求值在尾行/尾块越界读），模型用
`WgslTiled.loadWord` 的 guard 语义对应；Naga/SPIR-V/驱动翻译和真实 GPU 执行不在证明内。
WGSL 的语法、全部入口和资源绑定由默认测试 `crates/trit-gpu/tests/wgsl_naga.rs` 用 Naga 30
解析/校验（不创建 GPU adapter）；这只证明源码可被 Naga 接受，仍不是翻译或执行证明。
`main_tiled4` 的 4×4 累加器只按寄存器映射到 `threadSum`，未逐个模拟 16 个局部变量
的更新顺序（与循环展开后等价，依赖 WGSL 局部变量 SSA 语义）。

### 6.12 trit-gpu WGSL 3-popc / 2-popc 变体（`WgslO23`，2026-12-17）

`WgslO23` 把 `main_tiled2` 的两个点积替换入口纳入同一套源级模型：
- `main_tiled2o3`：共享布局、chunk 循环、2×2 输出映射同 `main_tiled2`，只把每个
  word 的点积换成 `wordDot3`（`popc(ap&bp)+popc(an&bn)-popc((ap&bn)|(an&bp))`），
  依赖双导轨不交叠不变量 `ap &&& an = 0`；
- `main_tiled2o2`：同样结构，点积换成 `wordDot2`（同号项和异号项各合并一次 OR 的
  2-popc 公式），对任意输入成立，不依赖不交叠。

`WgslO23Source` 由 `scripts/wgsl_lean_align.py` 冻结从 `var<workgroup> o3_ap` 到
`main_tiled2o2` 结束的连续片段（含 `dot_word_2popc`），与 `WgslTiledSource` /
`WgslTiled24Source` 一起在 CI 逐字比对。定义复用 `WgslTiled24.tiled2Row` /
`tiled2Col` 与 `WgslTiled.threadSum`：

| 定理/定义 | 内容 |
|---|---|
| `wordDot3` / `wordDot2` | 与 `matmul.wgsl` 内联公式及 `dot_word_2popc` 对应的点积定义 |
| `wordDot3_eq_wordDot` | 双导轨不交叠下 3-popc 点积 = 4-popc `wordDot`（`popc_or_cast_of_disjoint`） |
| `wordDot2_eq_wordDot` | 2-popc 点积 = `wordDot`，无需任何额外前提（`popc_or_add_and_cast`） |
| `wordDot3` / `wordDot2` 分块桥 | `chunkDotWith_wordDot3_eq` / `threadSumWith_wordDot3_eq` 把显式 guard 的 `loadWord` 装入接到 `threadSum`；`wordDot2` 版本无前提 |
| `tiled2o3_thread_correct` ★ | `RailsDisjoint`（每个有效输入字 `pos &&& neg = 0`）前提下，`main_tiled2o3` 每个有效输出格的累加值 = `specDot` |
| `tiled2o2_thread_correct` ★ | `main_tiled2o2` 每个有效输出格的累加值 = `specDot`，不需要 `RailsDisjoint` |

边界与 6.11 相同：这是 WGSL 源级受限子集模型，不覆盖 Naga/SPIR-V/驱动翻译与真实
GPU 执行；`RailsDisjoint` 是宿主打包器（`pack_rows` / `pack_columns`）必须维持的
不变量，模型把它作为显式前提，而不是从 Rust 打包代码证明出来。`loadWord` 的 guard
语义对应 6.11 的显式 `if` 装载；3-popc / 2-popc 的代数恒等式是逐位 popcount 证明，
未依赖浮点或 atomic 语义。

### 6.13 trit-gpu WGSL Split-K 内核（`WgslSplitK`，2026-12-17）

`WgslSplitK` 覆盖 `matmul.wgsl` 的 `main_splitk`：K 维按 `SLICES = 4` 切段，
`words_per_slice = (words + 3) / 4`，每个 workgroup 用 8-word chunk 循环累加一个
slice 的部分和，最后四个 slice 通过 `atomicAdd` 汇总到输出缓冲。`WgslSplitKSource`
由 `scripts/wgsl_lean_align.py` 冻结从 `const SLICES: u32 = 4u;` 到 `main_splitk`
结束的片段（含其前置共享声明与群组索引定义），与前三份冻结源一起逐字核对。

| 定理/定义 | 内容 |
|---|---|
| `sliceChunkDot` / `sliceAcc` / `sliceThreadSum` | 单个 slice 的 8-word chunk、循环累加器与线程部分和模型（尾词守卫装载） |
| `sliceAcc_eq` / `sliceRange_chunks_eq` / `sliceThreadSum_eq_range` | 累加器展开为 chunk 求和，再化为 slice 区间上平坦的 `wordDot3` 求和 |
| `sliceThreadSum_eq_block` | slice 部分和 = 长度为 `wordsPerSlice` 的零填充块和（块外自动补 0） |
| `splitk_cover` / `splitk_disjoint` | 四个 slice 区间两两不交且覆盖 `[0, p.words)` |
| `splitkTotal_eq_specDot` ★ | `RailsDisjoint` 前提下，四个 slice 部分和的 `atomicAdd` 总和 = 有效输出格的 `specDot` |

边界与 6.12 相同：这是 WGSL 源级受限子集模型，不覆盖 Naga/SPIR-V/驱动翻译与真实
GPU 执行；`atomicAdd` 只按整数加法语义建模，不建模执行顺序、竞争或输出缓冲清零；
`RailsDisjoint` 仍是宿主打包器不变量。

### 6.14 trit-gpu WGSL 剩余 2×2 变体（`WgslTiled2VW16`，2026-12-17）

`WgslTiled2VW16` 把最后两个 2×2 变体纳入同一套源级模型：
- `main_tiled2v`：16×16 tile、8×8 workgroup、2×2 输出，8-word 段；共享内存用
  `array<vec2<u32>, 128>` 把 pos/neg 打包成 64 位读（语义上仍是四张平面）；
- `main_tiled2w16`：同结构但段宽 16 word（`W16_WORDS = 16`），共享内存为 256 槽，
  每线程装 4 个槽，屏障次数减半。

`WgslTiled2VW16Source` 由 `scripts/wgsl_lean_align.py` 冻结 `const V_TILE` 到
`main_tiled2v` 结束、`const W16_WORDS` 到 `main_tiled2w16` 结束两段源码，与其余
冻结源一起逐字比对。

| 定理/定义 | 内容 |
|---|---|
| `wideTiles` / `wideLoadWord` / `wideChunkDot` / `wideThreadSum` | 参数化段宽 `width` 的 chunk 数与显式 guard 模型 |
| `wideThreadSum_eq_specDot` ★ | 任意 `width > 0` 下每个有效输出格的线程累加值 = `specDot`，无需 `RailsDisjoint` |
| `tiled2v_thread_correct` / `tiled2w16_thread_correct` ★ | 两个变体在 2×2 寄存器映射下每个有效输出格 = `specDot` |
| `slotDivMod` / `tiled2v_read_slot_layout` / `tiled2w16_read_slot_layout` | 读槽 `line * width + w` 的除/模还原到 `(line, w)` |
| `loadSlot_decomp` / `tiled2v_load_slot_decomp` / `tiled2w16_load_slot_decomp` | 装载循环 `idx + t * 64` 覆盖 `128` / `256` 槽位 |
| `tiled2vw16_safety` | `Tiled2VW16Safety`：`FitBounds` + 基址、槽位、全局读与输出界限 + barrier 次数一致 |

边界与 6.13 相同：这是 WGSL 源级受限子集模型，不覆盖 Naga/SPIR-V/驱动翻译与真实
GPU 执行；`vec2<u32>` 只按「同槽同时读出 pos/neg 两平面」建模，不建模 ld.shared
指令数；`FitBounds` 之外不建模 u32 回绕。

### 6.15 trit-gpu 双导轨打包器不交叠不变量（`WgslPack`，2026-12-17）

`WgslO23` / `WgslSplitK` 的 3-popc 正确性依赖 `RailsDisjoint`（每个有效输入字
`pos &&& neg = 0`）。`WgslPack` 把 `crates/trit-gpu/src/lib.rs` 的
`pack_dual_rail` / `pack_rows` / `pack_columns` 建模成 32 位字（低位在前），从宿主
打包器一侧证掉这条不变量：

- `bit_packBits` 给出构造字 `packBits` 的逐位语义；`bit_packRowPos` /
  `bit_packRowNeg` / `bit_packColPos` / `bit_packColNeg` 与 Rust 的 `match value`、
  `index % 32`、`index / 32` 对齐；
- `packRow_disjoint` / `packCol_disjoint`：同一个字里 `+1` 位与 `-1` 位不可能重叠；
- `packed_railsDisjoint` ★：`p.words = packWords k` 时，`pack_rows` / `pack_columns`
  产出的双导轨满足 `RailsDisjoint`，可直接代入 `tiled2o3_thread_correct` 与
  `splitkTotal_eq_specDot`；
- `splitkTotal_packed_eq_specDot` ★：打包输入下 `main_splitk` 的四路加法总和 =
  有效输出格的 `specDot`；
- `le_packWords_mul` / `wordIndex_lt` / `bit_packRowPos_of_ge`：字数覆盖 `0..k-1`、
  `index / 32` 不越界、尾字补齐位为 0。

冻结源 `WgslPackSource.lean` 由 `scripts/wgsl_lean_align.py` 从 `TRITS_PER_WORD`、
`pack_dual_rail`、`pack_columns`、`pack_rows` 四段源码抽取并逐字核对。

| 定理/定义 | 内容 |
|---|---|
| `packWords` | 对应 `len.div_ceil(32)` 的每行/列字数 |
| `packDualRailPos` / `packDualRailNeg` | 单条行/列切片的 `pack_dual_rail` 模型 |
| `packRowPos_eq_dual` / `packColPos_eq_dual` | `pack_rows` / `pack_columns` 的每一行/列就是一次 `pack_dual_rail` |
| `bit_packBits` / `bit_packRowPos` / `bit_packColPos` | 构造函数与逐位语义 |
| `packRow_disjoint` / `packCol_disjoint` | 单字 `pos &&& neg = 0` |
| `packed_railsDisjoint` ★ | 打包结果满足 `WgslO23.RailsDisjoint` |
| `splitkTotal_packed_eq_specDot` ★ | 打包输入的 split-K 总和 = `specDot` |
| `le_packWords_mul` / `wordIndex_lt` / `bit_packRowPos_of_ge` | 字数覆盖、索引界与尾位 0 |

边界：仍是源级受限子集模型，不提取 Rust 编译语义，也不建模 `Vec` 分配/运行时；
`pack_rows` 依赖 Rust `a.chunks(k)` 的 `k > 0` 约定；`wordIndex_lt` 只证明索引不越界，
不替代运行时断言；不覆盖 Naga/SPIR-V/驱动翻译与真实 GPU 执行。

### 6.16 trit-gpu Mask2 2-popc 内核（`WgslMask2`，2026-12-17）

`crates/trit-gpu/src/matmul/mask2.wgsl` 把 `(pos, neg)` 在装载时折叠为
`mask = pos ^ neg`、`sign = neg`，用 2-popc 公式计算点积。`WgslMask2` 给出
K32 / K16 两个内核及其 S2 双片入口的源级模型：

- `mask2WordDot_eq_wordDot` ★：对任意双导轨位模式（包括两轨同时置位的非法
  输入，此时 `mask = 0`、贡献也为 0），2-popc 公式都等于 `wordDot` —— 不依赖
  `WgslPack` 的 `RailsDisjoint` 前提；
- `mask2Slot_injective` / `mask2Slot_lt_512` / `mask2Slot_lt_1024`：
  K32 swizzle `slot(line, w) = (33 * line) ^ w` 的单射与共享数组界；
- `mask2Slot_xor_row8/16/24`：`slot ^ ROW8/16/24` 正好选中 `line + 8/16/24`；
- K16 的 `mask2Slot16_injective` / `mask2Slot16_xor_bias8/16/24` 与 256/512
  half-word 界；
- `mask2ThreadSum_eq_specDot` ★：`main_mask2` / `main_mask2_k16` 的逐词
  slab 累加等于 `specDot`；`mask2S2Total_eq_specDot` ★：
  `main_mask2_s2` / `main_mask2_k16_s2` 的两片 `span = ((words + 63) / 64) * 32`
  按整数加法汇总等于 `specDot`；
- `mask2K32_safety` / `mask2K16_safety`：共享槽位界、单射、偏置寻址、全局读/
  输出下标与 barrier 次数一致组成的安全包。

冻结源 `WgslMask2Source.lean` 由 `scripts/wgsl_lean_align.py` 从
`matmul/mask2.wgsl` 与 `matmul/mask2_k16.wgsl` 全文生成并逐字核对。
K32 / K16 swizzle 的纯算术引理拆在 `WgslMask2Slots.lean`，由 `WgslMask2` 导入复用。

边界：源级受限子集模型，不建模共享内存的硬件内存序、`atomicAdd` 的并发执行
顺序、Naga/SPIR-V/驱动翻译与真实 GPU 执行；u32 索引按 `FitBounds` 不回绕，
S2 的 `words + 63` 跨度计算另要求 `p.words + 63 < 2^32`。

### 6.17 trit-gpu O23 / SplitK 安全包（`WgslO23` / `WgslSplitK`，2026-12-17）

补齐 144 槽 3-popc 两个入口的源级安全定理（数值正确性此前已由 6.12 / 6.13 覆盖）：

- `o3Slot s = (s / 8) * 9 + s % 8`：`o3Slot_lt_144` 证明 `s < 128 ⇒ o3Slot s < 144`；
  `o3Slot_injective` 证明写入槽 `s = idx + t * 64` 在 0..127 上单射（无共享槽写冲突）；
  `o3Slot_read` 证明读线程 `row * 9 + w` 等于 `o3Slot (row * 8 + w)`；
- `O23Safety` / `o23_safety`：基址加 31 不回绕、共享界与单射、读槽映射、A/B 全局读
  下标、输出下标与 barrier 次数一致；`main_tiled2o3` / `main_tiled2o2` 共用同一布局；
- `SplitKSafety` / `splitk_safety`：在 O23 共享布局之外，证明 `sliceStart` 与
  `sliceStart + wordsPerSlice` 不回绕（`p.words + 7 < 2^32` 且 `z < 4`）、
  `sliceEnd` 与 chunk 终点 `min (first + 8) stop` 界内，并把四切片两两不交、
  覆盖 `[0, p.words)` 一并收进安全包。

边界：仍为源级模型，不建模 `atomicAdd` 并发顺序、共享内存硬件内存序、Naga/驱动翻译
与真实 GPU 执行；SplitK 的切片算术安全前提是 `p.words + 7 < 2^32`（由 `FitBounds`
给出）并调用方限定 `z < SLICES`。

### 6.18 trit-gpu ternary 归约内核（`WgslTernary`，2026-12-17）

`crates/trit-gpu/src/ternary.wgsl` 用两次 popc 求三值点积，再沿 256 槽做树归约：

- `ternaryWord_eq_wordDot` ★：`popc((ap&bp)|(an&bn)) - popc((ap&bn)|(an&bp))`
  对任意双导轨位模式等于 `wordDot`，不依赖 `RailsDisjoint`；`naiveWord_eq_wordDot` /
  `popc2Word_eq_ternaryWord` 覆盖朴素四 popc 与 2-popc 两条路径；
- `popc_or_cast` / `popc_and_or_cast`：或/与聚合与 `Nat` 计数的加法恒等式；
- `treeFold_sum`：8 层共享内存树归约等于 256 槽求和（每层步长与存活槽数匹配）；
- `threadTotal_eq_sum` / `ternaryTotal_eq_sum`：`256 * grid` 步长循环对 `i < n`
  恰好覆盖一次（需 `grid > 0`）；
- `ternaryMain_eq_spec` / `naiveTotal_eq_spec`：`main` 与朴素版本的总和等于
  `ternarySpec`（需 `n ≤ 256 * grid`）。

冻结源 `WgslTernarySource.lean` 由 `scripts/wgsl_lean_align.py` 从 `ternary.wgsl` 全文生成。

边界：源级受限子集模型；不建模共享内存硬件内存序、barrier 的物理执行、atomic
并发顺序、Naga/驱动翻译与真实 GPU 执行，u32 下标不回绕由调用方约束。

### 6.19 trit-gpu int8 DP4A 内核（`WgslDp4a`，2026-12-17）

`crates/trit-gpu/src/dp4a.wgsl` 以 4 个有符号 int8 lane 打包成一个 u32，
`dp4aThreadSum` 逐 K 段累加：

- `i8x4Dot_zero_left` / `i8x4Dot_zero_right`：零填充 word 的贡献为 0；
- `u8` / `s8` 按位定义与 `i8x4Dot` 的 32 位打包点积；
- `dp4aLoadSlot_decomp` / `dp4aLoadSlot_injective` / `dp4aReadSlot_lt` /
  `dp4aReadSlot_eq_loadSlot`：256 槽共享 A/B 装载的分解、单射、读槽界与读槽映射；
- `dp4aThreadSum_eq_spec` ★：有效输出格 `(m0+line, n0+line)` 的 8-word 分段累加
  等于 `dp4aSpec`（覆盖 `dp4aSteps kw * 8` 的尾段零填充）；
- `Dp4aSafety` / `dp4a_safety`：基址与步进 word 算术不回绕、共享装载/读取界与单射、
  A/B 全局读下标、输出下标与 barrier 次数一致。

冻结源 `WgslDp4aSource.lean` 由 `scripts/wgsl_lean_align.py` 从 `dp4a.wgsl` 全文生成。

边界：源级受限子集模型；不建模 Naga/驱动翻译、真实 GPU 执行与共享内存硬件内存序；
索引算术安全前提为 `Dp4aFit`（`m*kw`、`n*kw`、`m*n` 与 `kw + 7` 均小于 `2^32`）。

### 6.20 trit-gpu Mask2 实验变体（`WgslMask2Variants`，2026-12-17）

`crates/trit-gpu/src/matmul/mask2/` 下 8 个静态 WGSL 变体部件由
`WgslMask2VariantsSource.lean` 冻结；本模块覆盖其共用语义与安全面：

- `raw4Dot_eq_wordDot` / `union2Dot_eq_wordDot` / `hot2Dot_eq_wordDot` /
  `staged2Dot_eq_wordDot` ★：`Raw4`、`Union2`、`Hot2`、`Staged2` 四条算术路径
  在任意双导轨位模式下都等于 `wordDot`；
- `colMap_lt32` / `colMap_add_lt32` / `colMap_add_injective`：`colmap` 列映射
  `x -> (x/P)*(4*P) + x%P`（P∈{1,2,4,8}）的界内与 `(x, j)` 单射；
- `clampRow_lt` / `clamped_index_lt` / `putIndex_lt`：`partial4` 的 clamp 读与
  `put1` 输出 guard 的全局下标界；
- `stripeAddr_lt` / `stripeAddr_injective` / `div64_add_eq`：`stripe_lds8`
  的 1024 槽共享地址 `plane*64 + (tid ^ (plane%8))` 界内且单射；
- `reuse_cover` / `reuse_disjoint` / `reuse_words_le_factor_mul_span` /
  `reuseBegin_add_lt_2p32`：`reuse` 的 floor/ceil split 区间覆盖 `[0, words)`、
  两两不交且终点不回绕（factor∈{2,4}）；
- `burstScalarLane_index_lt` / `burstVecWordIndex_eq` / `burstVecLane_index_lt`：
  scalar 尾块零填充索引与 vec4 展开索引在 `words` 4 对齐时一致且界内；
- `ColmapSafety` / `colmap_safety`、`StripeLdsSafety` / `stripe_lds_safety`、
  `ReuseSplitSafety` / `reuse_split_safety`：三组安全包。

边界：Rust 侧字符串拼接/模板渲染（`arith.rs`、`colmap.rs`、`reuse/render.rs`）由
Rust 测试覆盖，不在 Lean 模型内；subgroup 归约的物理 lane/shuffle 语义、共享内存
硬件内存序与真实 GPU 执行也不在证明范围内。
### 6.21 「trit 和 mod 3」的 F₂/F₃ 代数分离（`TritMod3`，2026-12-17）

对应「`n` 个 trit 之和 ≡ c (mod 3)」（双轨 2 bit/trit，`(1,1) ↦ 0` 自然零延拓）：
`val3 a b = (card a + 2·card b) % 3`，`valEq a b c` 是其指示函数。
`anf2 f Sa Sb` 是同一 `2n` 个布尔位上关于两条轨的 Möbius（ANF）系数；
`W n c` 是满足 `val3 = c` 的赋值数。读数与边界见
`docs/research/TRIT-MOD3-DEGREE.md`，数值复算 `scripts/trit_mod3_repro.py`。
结论属 [A] 表示层（同输入、同 2n 位，F₂ ANF 次数 `2n` vs F₃ 次数 ≤ 2）。

| 定理 | 内容 |
|---|---|
| `valEq_full_coeff` | `n ≥ 1`、`c = 1` 或 `2`：满单项（全部 `2n` 变量）ANF 系数为 `1` ⇒ ANF 次数 `2n` |
| `valEq_full_coeff_zero` | `n ≥ 1`、`c = 0`：满单项 ANF 系数为 `0`（次数 ≤ `2n − 1`） |
| `valEq_sparsity_ge` | `n ≥ 1`、`c = 1`：ANF 非零小项数 ≥ `2^(n−1) − 1` |
| `indicator_quadratic` | `t, c < 3`：`F3Quad.eval (indCoeff c) t == 1 ↔ t == c`（`1+2t²` / `2t²+2t` / `2t²+t`） |
| `valEq_quadratic` | 同一 `valEq` = 把 `val3` 代入上述 F₃ 二次指示多项式（次数 ≤ 2） |
| `W_succ` / `W_parity` | 计数递推 `W(n+1,c) = 2W(n,c)+W(n,c+1)+W(n,c+2)`；`n ≥ 1` 时 `W n 0` 偶、`W n 1`/`W n 2` 奇 |
| `pvec_period` | 子集大小 mod 3 计数的奇偶向量周期 3（`pvec_p1_iff` 给出 `p1` 判定） |
| `A_succ0` / `A_succ1` / `A_succ2` / `A_sum` / `A01_ge` | 按 `card mod 3` 分桶计数与 `2^n ≤ A(n+1)0 + A(n+1)1` |

边界：模型层代数结论（ANF 次数 / 单项数 / F₃ 次数），不是运行时长或吞吐读数；
`(1,1)` 取零延拓；精确单项数闭式只在 `scripts/trit_mod3_repro.py` 的 n ≤ 4 复算，
Lean 证满次数与指数下界；无 `sorry` / `axiom` / `native_decide`。

### 6.22 trit-gpu float 归约内核（`WgslFloat`，2026-12-17）

`crates/trit-gpu/src/float.wgsl` 的 256×16384 步长循环与 8 层共享树归约：

- `floatStride_pos` / `floatStride_eq`：`floatStride = 256 * 16384 = 4194304`；
- `floatLoop_index_lt` / `floatLoop_access_lt`：`gid + t * floatStride < len`
  时被读下标严格小于 `len`；`floatCount_eq_zero` / `floatCount_eq_succ` 给出
  有效迭代次数；
- `floatTreeOffsets_nonzero` / `floatTreeOffsets_length` / `floatTreeOffsets_head` /
  `floatTree_halve_step` / `floatTree_read_lt`：8 层偏移 `[128,64,32,16,8,4,2,1]`
  非零、长度 8、首项 128、逐层减半且 `lid + off < 256`；
- `FloatSafety` / `float_safety`：把上述索引界与循环覆盖打包。

冻结源 `WgslFloatSource.lean` 由 `scripts/wgsl_lean_align.py` 从 `float.wgsl` 全文生成。

边界：源级受限子集模型；f32 累加顺序与舍入不在本模块，u32 下标不回绕由
`FloatSafety` 前提给出。

### 6.23 trit-gpu wf32 矩阵乘四内核（`WgslWf32`，2026-12-17）

`matmul_wf32.wgsl`、`matmul_wf32_transpose.wgsl`、`matmul_wf32_tiled.wgsl`、
`matmul_wf32_reg4.wgsl` 共用整数索引安全包：

- `Wf32Fit` / `Wf32Safety` / `wf32_safety`：`index / n < m`、`index % n < n`、
  A 的 `row*words+w`、B 的 `col*(words*32)+kk`（`kk<words*32` 由 `k ≤ words*32`
  与分段条件给出）与输出 `row*n+col` 界；
- `Wf32TransposeFit` / `Wf32TransposeSafety` / `wf32Transpose_safety`：
  `stride = words*32` 下 `idx = c*stride+r` 分解、`c < cols`、`r < rows` 时
  `r*cols+c < rows*cols` 的 `dst -> src` 映射；
- `Wf32TiledSafety` / `wf32Tiled_safety`：`btile` 144 槽界
  （`c<16, j<8 -> c*9+j<144`）、`lid` 行列界、A/B 全局下标、
  `K=8` 槽 swizzle 的移位界；
- `Wf32Reg4Fit` / `Wf32Reg4Safety` / `wf32Reg4_safety`：`groups = (n+3)/4` 正性与
  `n ≤ groups*4`、`gid/groups < m`、`gid%groups` 界、`c0=g*4 < n`、末尾四列
  `min(c+k, n-1) < n`、A/B/输出下标界。

冻结源 `WgslWf32Source.lean` 由 `scripts/wgsl_lean_align.py` 从四个 wf32 文件全文生成。

边界：源级受限子集模型；f32 算术语义、Naga/驱动翻译与真实 GPU 执行不在本模块，
u32 算术不回绕由 `Wf32Fit` / `Wf32Reg4Fit` 前提给出。

### 6.24 trit-gpu texture / sampler / raster（`WgslTexture`，2026-12-17）

`texture.wgsl`、`sampler_common.wgsl`、`sampler_entry.wgsl`、`raster_entry.wgsl`：

- `expand5_lt_256` / `expand6_lt_256`：5/6 位通道展开到 8 位仍在 256 内；
- `pow3Loop_eq` / `pow3Loop_lt` / `pow3Loop_pos`：3 的幂循环等于 `3^n`，
  `n<5` 时 `<243` 且恒正；`tritDigit_lt` 给出 trit 数字 `<3`；
- `texelIndex_lt`、`packRGB_lt_2p32`：texel 下标 `<64`，RGB 打包不溢出 u32；
- `div8_lt_ceil8` / `blockCol_lt` / `blockRow_lt` / `texel_y_lt` /
  `texel_block_id_lt` / `texel_offsets_lt`：`ceil8` 分块、块行列与块基址+
  16 字节偏移均落在 `words*4` 内；`TextureSafety` / `texture_safety`；
- `wrapClamp_range` / `wrapMod_range` / `wrapMirror_range` / `wrapIndex_range` /
  `wrapIndex_toNat_lt` / `SamplerSafety` / `sampler_safety`：clamp、mod、mirror
  三种 wrap 模式结果恒在 `[0, n)` 内（`n>0`），转回 u32 也严格小于 `n`。

冻结源 `WgslTextureSource.lean` 由 `scripts/wgsl_lean_align.py` 从四个文件全文生成。

边界：源级受限子集模型；f32 采样权重/插值、纹理格式与硬件采样器语义不在证明范围。

### 6.25 trit-gpu f32 / f16 矩阵乘（`WgslMatmulF`，2026-12-17）

`matmul_f32.wgsl` 六个内核与 `matmul_f16.wgsl` 的源级索引安全模型：

- `MatmulF2dSafety` / `matmulF2d_safety`：`main2d` 的 vec4 路径
  `(row*k)/4 + w`（`k%4=0` 时等于 `row*(k/4)+w`）与标量路径下标；
- `MatmulFTiledSafety` / `matmulFTiled_safety`：`main_tiled` 的 128 槽共享
  switche、`tail_a/tail_b` 256 标量槽、尾段全局读与输出下标；
- `MatmulFTiled4Safety` / `matmulFTiled4_safety`：`main_tiled4` 的 `idx/2`、
  `part<2` 装载分解、`part ^ ((r>>2)&7)` 槽与 4×4 输出 guard；
- `MatmulFTiled2k8Safety` / `matmulFTiled2k8_safety` / `matmulF16_safety`：
  16×16 / 2×2 内核的 128 槽 `part ^ ((r>>1)&7)` 布局与 `main_tiled2k8_f16`
  同构复用；
- `MatmulFTiled4k32Safety` / `matmulFTiled4k32_safety`：`t<4` 分组装载
  `g = idx + t*64 < 256`、`r = g/8 < 32`、`part = g%8 < 8`、256 槽布局；
- 公共引理 `f32_swizzle_lt` / `f32_plain_slot_lt` / `f32_swizzled_slot_lt` /
  `f32_seg_lt_k4` / `f32_mul_div_four` 统一给出槽位、K 段与整数除法界。

冻结源 `WgslMatmulFSource.lean` 由 `scripts/wgsl_lean_align.py` 从
`matmul_f32.wgsl` 与 `matmul_f16.wgsl` 全文生成。

边界：源级受限子集模型；f32/f16 舍入与 fma、类型转换、共享内存数据竞争、
Naga/驱动翻译与真实 GPU 执行不在本模块；u32 算术不回绕由 `MatmulFFit` 前提给出。

### 6.26 Lean 证明三件套强制门（2026-12-17）

自 2026-12-17 起，任何新的证明模块（`lean/**/*.lean`，生成物 `*Source.lean` 与
文件头标注「自动生成 / **生成物」的数据文件除外）都必须同时给出三条**不同**的
`theorem` / `lemma`，并在文件内用以下三行登记：

```lean
-- @proof-triple positive: <正向定理名>
-- @proof-triple negative: <反例定理名>
-- @proof-triple hardened: <加固后定理名>
```

- **positive**：现有实现 / 前置条件下「没有问题」的安全或正确性定理；
- **negative**：反向证明「去掉这个前提 / 不加防护时确实有问题」，命题必须带
  `¬` / `∃` / `False` / `≠` 的反例或否定形状；
- **hardened**：加上条件、guard 或修复之后「没有问题」的独立定理。

三条定理必须两两不同、都是同文件内真实声明的定理，且继续受 `lean_axioms.py`
约束（无 `sorry` / `admit` / `axiom`）。只写正向安全包、不写反例和不变量加固
证明的 PR，`scripts/lean_proof_triple.py` 直接判红，CI 不通过。

历史已合入模块曾冻结在 `scripts/lean_proof_triple_baseline.json` 中豁免；2026-12-19 已把
192 条历史豁免全部回填并**清空基线**（`files: []`），冻结为空表且禁止再登记文件。
构建配置/转储入口/导入伞/向量生成脚本由脚本的 `NON_PROOF_FILES` /
`NON_PROOF_PREFIXES` 明确排除，不冒充证明模块；其余全部证明模块必须携带完整三件套，
PR 中新增 `theorem` / `lemma` 时同样检查（`lean.yml` 用 `--base FETCH_HEAD`）。

### 6.27 trit-gpu 并发内存模型：barrier 分相与 atomicAdd（`WgslConcurrency`，2026-12-17）

`WgslConcurrency` 补上现有 kernel 安全包边界里明确排除的并发前提，把“共享内存写入＋
`workgroupBarrier()`”和“`atomicAdd` 整数累加”从单线程数学语义推进到调度重排层：

- **共享内存分相**：同一 phase 内写入槽位两两不同（`SlotsDistinct`）时，任意写入顺序
  得到同一共享内存快照（`sharedWrites_order_independent`）；按 phase 依次经屏障隔离后，
  每一 phase 的写入重排都不改变总结果（`runSharedPhases_perm`）。`readAfterWrite`
  刻画屏障后读，反例 `missing_barrier_reads_stale` 说明屏障前读会看到旧值。
- **atomicAdd 顺序**：整数加法交换律使任意 `atomicAdd` 贡献重排得到相同总和
  （`atomicAdd_order_independent`），并具体连到 `splitkTotal` 的四个 slice 贡献表
  （`splitkTotal_eq_sumList_splitkContributions` / `splitk_atomic_order_independent`）。
- **反例与加固**：去掉原子性时两线程读-改-写丢更新（`non_atomic_lost_update_ne`，
  1 ≠ 2）；加上每 phase 槽位单射、phase 间屏障、phase 内 atomic 任意重排后，
  `barrier_atomic_safe` 证明共享内存快照与 atomic 总和都不随调度重排改变。
- **三件套**：positive `atomicAdd_order_independent`、negative
  `non_atomic_lost_update_ne`、hardened `barrier_atomic_safe`（均已登记在文件头）。
- **边界**：仍未建模硬件弱内存序、GPU 执行器调度、Naga/驱动翻译、Rust 编译器；
  `barriersUniform` 的相次数一致性由 Rust 源级测试与 kernel 模型覆盖，本模块不把
  Rust 侧定时器/调度器执行也纳入定理。

## 7. 运行

```bash
# 本机 elan 在 ~/.elan/bin（未加入 PATH 时先临时加）
export PATH="$USERPROFILE/.elan/bin:$PATH"
python3 scripts/lean_align.py       # 先核对 Rust → Lean 真值表是否逐格一致
python3 scripts/wsp_lean_align.py   # 再核对 trit-wspace 前向向量是否逐点一致
python3 scripts/wgsl_lean_align.py  # 核对 WGSL 全部 kernel 变体、Rust 打包器与 Lean 冻结源逐字一致
python3 scripts/wgsl_lean_align.py --self-test  # 抽取/比对器自测
python3 scripts/wsp_compile_refine.py --negative  # Lean/Rust compile 权重差分 + 自测
cd lean
lake build          # 零外部依赖，离线构建；全绿 = 全部定理通过内核验收
lake env lean --run CompileDump.lean  # 手工转储 compile 的层权重（stdin 读 DFA 语料）
```

工具链锁定在 `lean-toolchain`（`4.37.1`）；`lakefile.lean` 无任何
`require` 依赖（不装 Mathlib，全部用核心库 + `omega` 完成）。
改了 `crates/trit-core/src/algebra.rs` / `value.rs` 的真值表后，先运行
`python3 scripts/lean_align.py --write` 再 `lake build`；`GeneratedTables.lean`
是生成物，不要手改。改了 `crates/trit-wspace/src/net.rs` 的前向语义后，同理先跑
`python3 scripts/wsp_lean_align.py --write`；`WSPVectorsGen.lean` 也是生成物。改了
`audit.rs` 的 `canonical` / `chain_of`（字段、顺序、哈希）后同样 `--write`，
`WSPAuditVectors.lean` 也是生成物；改了 `crates/trit-gpu/src/matmul.wgsl` 的
`main_tiled` / `main_tiled2` / `main_tiled4` / `main_tiled2o3` / `main_tiled2o2` /
`main_splitk` / `main_tiled2v` / `main_tiled2w16`、`matmul/mask2.wgsl` 或
`matmul/mask2_k16.wgsl`、`ternary.wgsl`、`dp4a.wgsl`、
`matmul/mask2/` 下 8 个变体部件、`float.wgsl`、`matmul_wf32.wgsl`、
`matmul_wf32_transpose.wgsl`、`matmul_wf32_tiled.wgsl`、`matmul_wf32_reg4.wgsl`、
`texture.wgsl`、`sampler_common.wgsl`、`sampler_entry.wgsl`、`raster_entry.wgsl`、
`matmul_f32.wgsl`、`matmul_f16.wgsl`，或改了 `crates/trit-gpu/src/lib.rs` 的 `TRITS_PER_WORD` /
`pack_dual_rail` / `pack_columns` / `pack_rows`，则重跑
`python3 scripts/wgsl_lean_align.py --write` 并重新审模型，`WgslTiledSource.lean`、
`WgslTiled24Source.lean`、`WgslO23Source.lean`、`WgslSplitKSource.lean`、
`WgslTiled2VW16Source.lean`、`WgslPackSource.lean`、`WgslMask2Source.lean`、
`WgslTernarySource.lean`、`WgslDp4aSource.lean`、`WgslMask2VariantsSource.lean`、
`WgslFloatSource.lean`、`WgslWf32Source.lean`、`WgslTextureSource.lean` 与
`WgslMatmulFSource.lean`
都是生成物，不要手改。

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
- **WSP 的公理面**：WSP / WSPGauge / WSPVectorsGen / WSPVerify / WSPLogic /
  WSPLogicXor / WSPLogicCompile / WSPLogicCell / WSPLogicCellWords / WSPLogicCellAccept / WSPLogicCellAny / WSPLogicCellRefine / WSPLogicCompileAny 全部无 `sorryAx`，
  实测**只依赖 `[propext, Quot.sound]`，无 `Classical.choice`**——包括
  `forward_swap_units` / `forward_swap_units_at` / `preAct_of_perm_zip` /
  `exact_allInputs` / `bounded_not_global` / `atLeastTwoOnes_net_eq_dfa` /
  `net_forward_eq_trace_last` / `parityNet3_eq_lang` / `mod3Net3_eq_lang` /
  `parityCell_trace` / `mod3Cell_trace` / `parityCell_trace_any` /
  `mod3Cell_trace_any` / `cell_step_any` / `runCellAccept_any_binary_wf` /
  `runCellAccept_any_selfFalse_wf` / `runCellAccept_any_wf` /
  `runCellAccept_any_binary_wf_normalized` / `runCellAccept_any_wf_normalized` /
  `runCellAccept_any_selfFalse_wf_normalized` / `Dfa.wf_setStart0` / `Dfa.step3_lt_of_wf` /
  `runCellAccept_zero` / `runCellAccept_zero_eq_run` / `runCellAccept_zero_normalized` /
  `acceptingStartDfa_zero` /
  `runCellAccept_start_irrel` /
  `parityDfa_wf` / `mod3Dfa_wf` / `prefixDfa_wf` / `fromAccepts_wf` / `genericCellWeights` /
  `prefixDfa_delta_getD` / `prefixDfa_accept_getD` / `fromAccepts_accept` / `idxOf_lt_length_of_mem` /
  `fromAccepts_step_eq` / `fromAccepts_foldl_eq` / `fromAccepts_run_eq` / `allWords_prefix_closed` /
  `idxOf_append_of_mem_left` / `fromAccepts_run_outside_counterexample` /
  `fromAccepts_program_exists` / `cell_LC_program_exists` /
  `cell_LC_program_exists_selfFalse` / `cell_LC_program_exists_hstep` /
  `stepVals_append` / `runCellSymbols_append` / `runCellSymbols_intervene` /
  `stateBits_inj` / `runCellAux_length` / `runCellTrace_length` / `stepVals_length` /
  `runCellVals_length` / `runCellSymbols_length` /
  `compile_layers_eq` / `compileInit_act` / `compileAnd_act` / `compileOr_act` /
  `compileOut_act` / `compile_steps_lane` / `compile_forward_eq` / `compile_run_eq` /
  `compile_LC_program_exists` / `compile_steps_lane_read` / `compile_suffix_lane` /
  `compile_suffix_forward` / `compile_ignores_suffix`。
  代价是换位引理按用途写成两条**单态**版（值域 `Int` / `Trit`）；
  早先的全多态版本会带进 `Classical.choice`，已删除。
- **WSP 未证栏（本轮收口后）**：`.github/lean-pending.txt` 当前为空；`net/**` 与
  `repair/**` 已移入证明域。`Patch` 事务层、`repair` 最小编辑数、无损状态键与 f32
  读数分支均已建模（`WSPPatchTx` / `WSPDiff` / `WSPRepair` / `WSPRepairDedup` /
  `WSPNetStateKey` / `WSPNetReadout`），并由 `WSPNetRepairVectors` 从 Rust 实跑
  `readout` / `state_key` / `repair` 逐例对拍。仍如实保留的边界：① 大网络的
  `radius1 → radius2 → beam_width` 束搜索**没有**最小性保证（`repair.rs` 自己也没这么
  主张），模型只镜像小网络 BFS；② `WSPRepairDedup` 证明的是逐层精确键去重保持解存在性
  与首次命中深度，Rust 的全局 `visited` 跨层剪枝靠同一「等键⟺状态相同」事实与向量对拍
  支撑，未单独做跨层状态集形式化；③ f32 读数用精确有理数 `Q` 模型覆盖分支与乘法，
  IEEE-754 舍入/溢出仍由 `WSPF32Bits` 分类模型与 Rust 向量对拍承担，不是完整 IEEE 语义；
  ④ 行级编辑（`SwapRows` / `NegateRow` / tile）没有进 `WSPRepair` 模型。
  任意非相邻置换、跨多层整链、任意前后缀现在都有了（`preAct_of_perm_zip` /
  `forward_swap_units_at`），不再挂在未证栏。
- **补丁/差分/编辑 DSL 的 choice-free 面（2026-12-19）**：`WSPPatchTx` /
  `WSPDiff` / `WSPPatchDsl` 的全部定理经 `#print axioms` 实测只依赖
  `[propext]` / `[propext, Quot.sound]`（或无公理），无 `Classical.choice`。
  此前 `WSPPatchTx` §5 与 `WSPDiff` 的定理带 choice，根因是 core `List.getD` /
  `List.getElem?` 的引用，以及 `by_cases` 在列表成员命题、`omega` 上引入的
  可判定性/算术依赖；已在 `WSPPatchTx` 换成结构递归 `get` / `getD`、Bool 版
  `memCoord` 与构造性长度归纳，`WSPDiff` 去掉矛盾分支的 `simp` 与 `omega`，
  `WSPPatchDsl` 的 `apply_write_same` / `apply_write_get?_ne` / `apply_diffTo`
  也随之 choice-free（frame 改述为 `get` 读数）。新增
  `scripts/lean_choice_free.py` 在 `lean.yml` 常驻守门，防回归。
- **edit DSL 的边界（2026-12-09）**：`WSPPatchDsl` 只覆盖逐点 `SetTrit` 语义
  （`nop` / `write` / `diffTo` / `seq`），没有把 Rust `edit.rs` 的 `SetBias` /
  `SetScale` / `SwapRows` / `NegateRow` / `SetTile` / `FillTile` 建模；也没有 Rust
  侧 DSL 解析器或规则级差分锚点。`Rule.diffTo` 的精确到达以源/目标等长为前提；
  `apply_diffTo` 走 `WSPDiff.diff_spec`，已随链路 choice-free。
  这条 DSL 是“规则语义已证”，不是“任意编辑程序都已验证”。
- **结构级 gauge DSL 的边界（2026-12-10）**：`WSPGaugeDsl` 已把换位从“前两个
  单元”推广到任意第 `i` / `i+1` 个单元，并加入 `setScale`（三值前向恒等）与
  `negateRow`（整行取反 + 下一列取反）；`setScale` 的 `Safe` 要求 `0 < value`，
  Rust `Patch` 还拒绝非有限 f32；`Safe` 是 Lean 命题，不是 Rust 侧执行前的
  可判定检查。Rust 侧已有解析器、快速归一、`canonicalize` 有界轨道枚举和规则级
  差分锚点；`canonicalize` 的“最小元”只在 Rust 测试和固定三层网的
  `canonical-net` 读数锚点里验证，Lean 没有通用的最小元定理；`SetBias` /
  `SetTile` 仍未建模。这条是“结构规则族 + 固定锚点”，不是“结构编辑 DSL 已完整”
  或“任意网络规范形已证”。
- **规范键前缀序的边界（2026-12-10）**：`WSPCanonicalKey` 已证
  `KeyLt.append_of_length_eq`（等长前缀严格更小 ⇒ 拼上任意后缀仍严格更小）与
  `layer_filter_excludes_candidate`（层键更大的候选不可能成为全局最小元），
  公理面 `[propext]`（`layerKey_length` / 反例引理 / `KeyLt.trans` /
  `KeyLt.trichotomy` / `exists_argmin` / `levelwise_argmin_not_beaten` 另有
  `Quot.sound`），无 `Classical.choice`、无 `sorry`。等长前提已由模型内部给出：`KeyLengthShape` 加
  四条 `*_keyShape`（`swapRowsAdj` / `swapRowsAtAdj` / `negateRowAt` / `negateColAt`）
  证明换位与取反保住行长之和与偏置长度，`KeyLengthShape.trans` 支持有限步复合；
  置换这一半已由 6.5.2 的 `perm_reachable_by_adjacent_swaps` 证，候选表的规模、
  成员关系与两两不同由同节的 `signedOrbit_len` / `mem_signedOrbit` /
  `permsOf_nodup` / `signedOrbit_exact` 给出（`n! · 2^n` 是精确计数），未建模的是
  Rust 候选编号枚举与 `List.Perm` 的对应。它只覆盖**键拼接的序**：
  Rust `layer_key` 里 `scale` 的 f32 位模式、`bias_f32`、`resid` 段不在 Lean 模型
  内（它们只是等长定长尾部）；`exists_argmin` 证的是 argmin 存在，“Rust
  `choices_at_min_layer_key` 返回的 kept 恰为并列集”由 Rust 锚点测试覆盖，不是
  Lean 结论；首行预筛已由 `first_row_filter_excludes_candidate` 覆盖（锚点
  `first_row_prefilter_never_drops_the_minimum`）；兄弟去重由 `WSPCanonicalKey` §7
  覆盖；节点预算的"报错还是返回"由 `WSPBudget.walk_contract` 覆盖（抽象树 + fuel，
  成功 ⇔ 燃料够且返回值恰为全部叶子键），两条预算的联合契约由
  `WSPBudgetPair.walk_contract` 覆盖（内部节点带扫描代价，成功 ⇔ 两条预算都够且
  返回值恰为全部叶子键；Rust 锚点 `bounded_success_returns_the_unbounded_result`
  用无界搜索实测值当预算，少一格必报错）。模型没有把“具体 `Net` 的层候选数”对应到
  节点代价，那一层由 Rust `layer_choices` 构造 + 锚点测试覆盖。
  因此这条是“过滤 + 逐层取 min 的递归在抽象乘积上成立”，不是
  “`canonicalize` 输出全局最小元”。
- **WSPVerify 的边界**：`exact_iff` / `exact_allInputs` 把「穷举读到 `true`」与
  「域上全称命题」接上了，但域仍是**固定宽度** `n` 的**有限**输入；
  `bounded_not_global` 明确给出「不同宽度不可互推」的反例，所以 `verify` 的读数
  必须带宽度前提，不能当无条件的全域等价。此外 `allInputs n` 的枚举顺序是字典序，
  与 Rust `Oracle` 的 `.all()` 顺序一致性只在 `wsp_lean_align.py` 的向量层面核对，
  没有把「Rust 遍历顺序 = Lean `allInputs` 顺序」本身写成定理（顺序不影响 `all` 的结果，
  但影响可复算的读数序列）。
- **WSP 的形状前提**：模型只覆盖 `Layer::with_scales` 已接受的良构层（长度相符、
  scale > 0、非空）；`zip` 截断、越界 `getD`、`bias_f32` 的 f32 读数不在模型里。

- **DFA 接受桥的边界（2026-12-09）**：`runCellAccept_any_binary_wf` 已把二值输入上的
  状态闭合从假设消掉；`runCellAccept_any_selfFalse_wf` 覆盖 `False` 自环 DFA 的
  三值输入。`False` 非自环时 `Unknown` 仍不等价（单步负结果
  `nonSelfFalseDfa_unknown_ne`），任意 `n > 0` 个 `Unknown` 的整串族已写
  （`nonSelfFalseDfa_unknown_run_ne`；3 步 `nonSelfFalseDfa_unknown_run3_ne` 是特例）。`runCellAccept_any*` 都只覆盖
  `n+1` 步（至少 1 步），且均需 `d.start = 0`；0 步已由 `runCellAccept_zero` /
  `runCellAccept_zero_eq_run`（`d.start = 0`）桥到 `d.run []`；
  固定 4 状态 DFA 已有
  `WSPLogicCellRefine.genericCellWeights` 的 176 整数权重逐位锚点（对拍 Rust
  `wsp_weights.rs`），但这仍不是任意 DFA/任意 `max_len` 的 Rust `compile_cell`
  refinement 证明。三值一般 DFA 仍需 `hstep`，或先证明其 `False` 分支自环。
- **通用 `compile` 的边界（2026-12-09）**：`WSPLogicCompileAny` 已在模型层证出任意良构
  DFA / 任意 `max_len` 的整网 L-C/L-D（`compile_forward_eq` / `compile_run_eq` /
  `compile_LC_program_exists` / `compile_steps_lane_read` / `compile_suffix_forward`），
  但这不是 Rust 权重级 refinement：Rust 侧仍只有固定 4 状态 DFA 的 176 个整数锚点
  （`wsp_weights.rs`）与 `from_accepts` 的抽样锚点（`wsp_accepts.rs`），
  没有“`compile.rs::compile` 对任意 DFA 产出的权重 = Lean `compile`”的定理。
  另有长度边界负结果 `compile_ignores_suffix`：`max_len ≤ w.length` 时追加后缀
  不改变输出，所以 `compile` 只读前 `max_len` 个符号，不能冒充任意长度 DFA。
- **Rust 初始化与 `d.start`**：Rust `recurrent::run` 用 `compile::initial_state(k)`
  固定状态 0，不看 `Dfa.start`；Lean `runCellTrace` 也已固定从状态 0 起步，二者
  初始化一致。接受桥仍带 `d.start = 0`，因为被比较的显式 `Dfa.run` 从 `d.start`
  起步；benchmark 的 `from_accepts` 与既有夹具都是 `start = 0`，任意 `start` 对原
  `d.run` 的等式未证。若要覆盖任意 `start`，用 §10.5 的起点归一化桥把比较对象换成
  `{ d with start := 0 }.run`。

### 6.28 决策图的 apply / eval 语义（`TritBDD` / `TritMDDApply`，2026-12-27）

在 `TritMDD` 的「规范形唯一性」之上补齐决策图 oracle 的**运算语义**：

- `TritBDD`：剩余 `n` 个布尔变量的有序二叉决策树（`leaf` / `node` / `skip`），
  `norm` 按余因子自底向上建规范形（两个孩子同形 ⇒ `skip`），对应 `trit-bdd`
  `function.rs` 从真值表建规范 OBDD 与 `mk` 约简；`applyAux n op t s` 按层取余因子后
  `mk` 合并，对应 BDD 的逐点 `apply`。
- `TritMDDApply`：在 `TritMDD.Tree` 上定义 `cof`（三路余因子）、`mk`（三孩子全同 ⇒
  `skip`）与 `applyAux n op t s`，对应 `trit-mdd/src/mdd.rs::apply_rec` 的逐层分解；
  `diffTernary` 对应 `BinOp::Diff` 的「不等给 True、相等给 False」全函数。

| 定理 | 内容 |
|---|---|
| `eval_cof` | 余因子求值 = 补上当前变量后求值（BDD / MDD 各一份） |
| `eval_apply` | **apply 正确性**：`(apply op t s).eval x = op (t.eval x) (s.eval x)` |
| `apply_eq_norm` | `apply op t s = norm (fun x => op (t.eval x) (s.eval x))`：算法 apply = 逐点运算的规范形 |
| `isCanonical_apply` | `apply` 的输出是规范树（不依赖哈希 cons / 记忆化） |
| `apply_diff_eq_constFalse_iff` | **差集判等**：`apply diff t s = constFalse n ↔ ∀ x, t.eval x = s.eval x` |
| `canonical_unique`（`TritBDD`） | 固定变量序下同一布尔函数只有一棵规范二叉决策树 |
| `apply_diff_self_eq_constFalse` | 同一棵树与自己求 Diff 必得全 False |

Rust 锚点：`crates/trit-bdd/tests/lean_model_anchor.rs` 核对 `boolean_bdd_nodes_from_table`
的常假 / 单变量 / AND / XOR 节点数；`crates/trit-mdd/tests/lean_apply_anchor.rs` 核对
`BinOp::Diff` 逐点求值、`TERM_FALSE` 判等与反例路径。

边界：模型层；不建模 `biodivine_lib_bdd` 的节点编号 / 哈希表 / 引用计数 / 变量序
优化，不建模 `mdd.rs` 的节点编号 / 哈希 cons / 节点预算 / 记忆化 / radix-9 打包，
也不把 `trit-bdd` 的双导轨编码搬进 Lean（不是 Rust 精化证明）。

### 6.29 Belnap 多源合并（`BelnapMerge`，2026-12-27）

在 `B4` 的双轨模型之上补齐 Belnap 四值格律与多源合并模型，对应
`crates/trit-belnap/src/lib.rs` 的 `merge_truth` / `merge_knowledge` 与
`crates/trit-clean/src/merge.rs` 的 `merge_cell`：

- `B4` 格律补全：`band_idem` / `bor_idem`，`consensus_*` 与 `gullibility_*`
  的结合、交换、幂等、吸收、分配律，以及阈值真值表（`consensus_threshold` /
  `gullibility_threshold`）。
- `mergeTruth` 从首元素起 `foldl B4.bor`，空输入为 `N`；`mergeKnowledge` 从首元素起
  `foldl B4.consensus`，空输入为 `N`。`mergeTruth_perm` / `mergeKnowledge_perm`
  证结果与来源顺序无关；`mergeTruth_double` / `mergeKnowledge_double` 与幂等律
  对齐二元/重复来源。
- 声明判定：在声明只取 `N/F/T` 的前提下，`mergeTruth_eq_T_iff` 证真序结果为 `T`
  当且仅当序列中出现 `T`；`mergeKnowledge_eq_T_iff` 证知识序结果为 `T` 当且仅当
  非空且全部为 `T`。`candidateState_truth_eq_T_iff` /
  `candidateState_knowledge_eq_T_iff` 把候选状态接到观测序列：真序候选 `T` ⇔ 确有
  来源观测到该值；知识序候选 `T` ⇔ 观测非空且全为该值。
- 单元格决策：`mergeCellTruth` 按非空观测集合给出 `agreed / conflicted /
  undetermined`，`mergeCellTruth_agreed_iff` / `mergeCellTruth_conflicted_iff` /
  `mergeCellTruth_undetermined_iff` 分别刻画“恰有一个一致非空值”“出现两个不同
  非空值”“全为 `NULL`”；`mergeCellKnowledge` 仅在来源全为非空且一致时 `agreed`，
  `mergeCellKnowledge_agreed_iff` / `mergeCellKnowledge_not_conflicted` 证其永不
  产生 `Conflicted`。`mergeCellDecision` 按 `MergeStrategy` 分派。
- 反证锚点：`proofTriple_BelnapMerge_negative` 证 `mergeTruth [T,F] ≠
  mergeKnowledge [T,F]`。

Rust 锚点：`crates/trit-belnap/tests/lean_merge_anchor.rs` 穷举四值格律、3 元排列
不变性及 `T` 判定边界；`crates/trit-clean/tests/lean_merge_anchor.rs` 穷举
0–3 个观测（`NULL/1/2`）核对 `merge_cell` 的 `Truth` / `Knowledge` 决策分类与
知识序永不冲突。

边界：模型层；`CellDecision` 只建模三类结论，不建模 `merge_cell` 的 `Value`
排序/去重实现细节与冲突值列表内容，也不建模 `merge_tables` 的 schema/行校验与报告
计数；不是 Rust 实现级 refinement 证明。

### 6.30 UNSAT 证书检查器（`DratCert`，2026-12-27）

在 `trit-sat` 的独立 DRAT 检查器（`crates/trit-sat/src/cert.rs`）之上补齐规则语义的
Lean 模型，目标是把「检查器接受 ⇒ 活跃 CNF 不可满足」纳入可信基：

- 基础语义：`Lit`（有符号文字）、`Clause`、`Cnf`，完整赋值下的 `Lit.eval` /
  `Clause.Satisfied` / `Cnf.Sat` / `Cnf.Unsat`，以及 `Cnf.Entails`（`F` 蕴含子句）。
- 单位传播：部分赋值 `Partial`、`setVal`、`Clause.FalseUnder`、`Clause.UnitUnder`
  与归纳关系 `Propagates F A A'`；`unit_step_agree` / `propagates_agree` 证明
  传播保持与任何满足 `F` 的完整赋值一致，`not_sat_of_conflict` 证明传播冲突 ⇒
  无满足赋值。
- RUP：`SeedAgrees C A₀` 要求 `A₀` 恰为子句 `C` 取反的种子，`RupRefutes F C`
  表示 `C` 是重言式或从 `¬C` 种子单位传播到冲突；`rupRefutes_sound` 证
  `RupRefutes F C → F.Entails C`。
- RAT：`Cnf.RatOk F C` 要求 `C = p :: rest` 非空且对每个含 `¬p` 的活跃子句 `D`，
  消解子句 `rest ++ D.filter (· ≠ ¬p)` 都满足 `RupRefutes`；`sat_cons_of_rat` 证
  满足 `F` 且证伪 `C` 的赋值可翻转主元变量得到满足 `C :: F` 的新赋值，进而
  `unsat_of_unsat_cons_of_rat` 证 RAT 保持不可满足性反推。
- 步骤与控制流：`removeClause` 按 `cert.rs::same_clause` 的顺序无关比较删除最前相同
  子句，`unsat_of_removeClause_unsat` 证删除不会制造假 UNSAT；`CheckOK F steps` 逐条镜像
  `verify_drat` 的接受分支（初始/末尾根层冲突、添加空子句立即接受、重言式不改活跃集、
  RUP/RAT 添加、删除）。主定理 `checkOK_sound`：`CheckOK F steps → Cnf.Unsat F`。
- 反证锚点：`proofTriple_DratCert_negative` 证 `∃ p, ¬ Cnf.RatOk [[p]] [p.neg]`
  （去掉 RAT 消解子句的 RUP 检查时 `{p} ⊢ ¬p` 不成立）。

Rust 锚点：`crates/trit-sat/tests/lean_unsat_anchor.rs` 对真实 `verify_drat` 逐例对拍
RUP 核心链、根层冲突与初始空子句（含带后续步骤的初始提前接受）、初始可满足 CNF 拒绝
空子句、RAT+删除统计、重言式与空操作删除、顺序无关删除的活跃子句数、RAT 负例与篡改
CNF 拒绝；`crates/trit-ir/src/oracle.rs` 的证书入口随之进入 `.github/lean-scope.txt`，
`trit-sat` 在 `.github/lean-crates.txt` 标为 `proven`。

边界：模型层；不建模 DRAT 文本解析、CNF 初始化归一化（重复文字去重与初始重言式丢弃）、
`i32` / 变量越界检查、步骤与字面量预算、哈希出现表与带队列的 `rup_conflict` 实现优化，
也不建模 RAT 消解子句是否先去重；这些由 Rust 侧锚点与既有 `cert.rs` 测试覆盖。本文件
证明规则语义，不声称 Rust 代码 refinement。

### 6.31 混合基数打包的二值保护（`TritMDDPackSpec` / `TritMDDPackRefines`，2026-12-30）

对应 `crates/trit-mdd/src/domain.rs` 的 `SlotRadix` / `Level` / `Packing`（混合进制
打包）。这一节补的是此前完全没建模的一块：`domain.rs` 里**有二值槽位**的打包
（二值位没有 `Unknown`），而全局赋值编号与域大小的口径当时是错的。

**挖出的漏洞**：`Packing::to_index` / `Packing::from_index` 原先直接走
`trit_eval::assignment_index` / `decode_assignment` 那套**纯三进制**编号，绕过了
`Level::encode` / `Level::decode` 的二值保护：

- `assignment_count()` 无条件返回 `3^n`，二值槽位时真实域是 `2^b · 3^(n-b)`；
- `from_index()` 在二值位上解出 `Unknown`——那是该位**装不进去**的取值；
  `to_index()` 同样接受 `[Unknown, False]`。

最小反例（`names = ["a","b"]`、`binary = [true, false]`、`group = 1`）：
`assignment_count()` 给 `9`（真实 `6`）；`from_index(2)` 给 `[Unknown, False]`；
`to_index([Unknown, False])` 给 `Some(2)`（`encode` 自己会拒绝这个值）。

这不是数值问题而是**证书健全性**问题：`trit-mdd/src/lib.rs` 把
`assignment_count()` 直接写进 `TableCert.points`，二值打包下会虚高（`9` vs `6`），
于是「已检查 `points` 个点」的证书声称覆盖了域外赋值。

**修复**：全局编号改成**层 0 最低位的混合基数**，与 `Level::encode` /
`Level::decode` 同一套编码（`Ternary::index`：`False = 0`、`Unknown = 1`、
`True = 2`）；`assignment_count` 改成各层基数连乘。全三值时这套编号与纯三进制
**逐位相同**（层基数都是 3），所以既有行为不变。

Lean 侧（`TritMDDPackSpec` 是规格层，`TritMDDPackRefines` 是证明层）：

| 定理 | 内容 |
|---|---|
| `binary_digit_unknown` | 二值位装不进 `Unknown`（`SlotRadix::digit` 的同款口径） |
| `ternary_digit_unknown` | 三值位装得下 `Unknown` |
| `exists_digit_of_legal` | 装得下的取值一定能编号 |
| `legal_of_digit` | 编号出来的取值一定装得下 |
| `ternary_index_inj` | `Ternary.index` 是单射（`Trit.lean` 只给了映射，单射这里补） |
| `digit_injective` | 同号则同取值 |
| `valueOf_binary_not_unknown` | 二值位的槽位内序号只可能是 0 / 1 ⇒ `valueOf` 不给 `Unknown` |
| `valueOf_binary_mod_radix` / `valueOf_ternary_mod_radix` | 取模基数后的序号仍在界内 |
| `levelRadix_all_ternary` | 全是三值位时，层基数 = `3^(槽位数)`（零公理） |
| `levelRadix_binary_lt` | **含二值位时层基数严格小于 `3^(槽位数)`**——`assignment_count` 曾经的错 |
| `radix_binary_ne_ternary` | `2 ≠ 3` 是「域大小不等于 `3^n`」的根 |

Rust 锚点：`crates/trit-mdd/tests/packing_domain.rs` 7 条——二值域大小是 `2^b·3^(n-b)`
而不是 `3^n`、`from_index` 在二值位永不给 `Unknown`、`to_index` 拒绝二值位上的
`Unknown`、往返成立、枚举恰好覆盖全部合法赋值且不重复、全三值时编号与逐位编码
一致、分组方式不改变合法域大小。

边界：模型层；不建模 `Packing` 的层切分（`group`）与变量名查表，也不建模
`trit-mdd` 的 MDD 构造 / 约简（那是 `TritMDD` / `TritMDDApply` 的范围）。
`Ternary.index` 与 `trit_eval::assignment_index` 是**两套编码**（`Unknown = 1` vs
`Unknown = 2`），`Packing` 内部一律用前者，不能与后者混用。

### 6.32 有限 Łukasiewicz 链的 t-norm 与伴随律（`MvChainSpec` / `MvChainRefines`，2026-12-30）

对应 `crates/trit-mv/src/lib.rs` 的有限 MV-代数（Łukasiewicz 链 Ł_{n+1}）与 t-norm 族。
这一块此前**完全没有 Lean 覆盖**——`trit-mv` 在 `.github/lean-crates.txt` 里标的是
`none`。它是 63 个 crate 里少数「纯整数精确、无浮点、无副作用」的数学模块，很适合
形式化。

模型口径（`MvChainSpec`，规格层）：链取值是整数层 `0..=n`，全部运算整数精确；
`t_norm` 只收链上精确成立的四类（Minimum / Łukasiewicz / Drastic /
NilpotentMinimum——Product 不在其中：离散化后的乘法不满足结合律）；`residuum`
只对左连续 t-norm 有定义（Drastic 不是左连续 ⇒ `none`）；`neg` 是链上的否定 `n - x`；
`t_conorm` 是 `¬(¬x ⊗ ¬y)`。

证明（`MvChainRefines`）：

| 定理 | 内容 |
|---|---|
| `luk_le` / `luk_gt` | Łukasiewicz t-norm 的两支：`x+y ≤ n` 取 0，`n < x+y` 取 `x+y-n` |
| `lukasiewicz_assoc` | **Łukasiewicz t-norm 在有限链上结合**（`x ≤ n` 与 `z ≤ n` 下，`y` 不受限） |
| `minimum_assoc` | **Minimum t-norm 结合**（无前提，对任意 `x y z` 成立） |
| `minimum_adjunction` | **Minimum 的伴随律** `t(x,y) ≤ z ⟺ y ≤ R(x,z)` |
| `lukasiewicz_adjunction` | **Łukasiewicz 的伴随律**——MV 蕴含的定义性性质 |
| `lukasiewicz_dual` | **对偶律** `t_conorm(x,y) = n - t(n-x, n-y)` |
| `drastic_le` / `drastic_mid` / `drastic_low` | **Drastic 的三分支**：`y = n` 取 `x`；否则 `x = n` 取 `y`；否则取 0 |
| `drastic_no_residuum` | **Drastic 没有 residuum**（零公理，`rfl`） |
| `residuum_le` / `residuum_nonneg` | residuum 的取值落在链内且非负 |
| `lukasiewicz_le` / `_nonneg` / `_top` / `_comm` | 取值在链内、非负、单位元是链顶、交换律 |

写法：先把「取模类」收成两条引理（`luk_le` / `luk_gt`），主定理就只剩 `rw` + `omega`
——`Nat` 减法的截断语义不直接喂给 `omega`。

链内边界（Rust 的 `Chain::check`）：Lean 侧的定理带「输入在链内」的前提
（`x ≤ n` 等），对应 Rust 侧链外输入被 `Err` 拒绝；`minimum_assoc` 是例外——
`min` 的结合律对任意 `x y z` 成立，不需要边界。

Rust 锚点：`crates/trit-mv/tests/mv_chain_anchor.rs` 8 条——结合律、伴随律、对偶律
在 `n ≤ 20` 上的读数（仓库原有测试只穷举到 `n ≤ 6`）、Drastic 无 residuum、
residuum 在链内、以及链外输入被拒。

边界：Drastic 与 NilpotentMinimum 的**结合律**尚未证——两者数学上都成立（Rust 侧
实测 n ≤ 12 零违例），但 Drastic 的分支要按「内层 tnorm 的三种取值」重组，Rust 侧
`drastic_le` / `drastic_mid` / `drastic_low` 三条引理已经就位、结合律的分支组织留给
后续切片；`MAX_LEVELS` 上限、`weak_and` / `weak_or` 与三值 Kleene 语义的一致性
（`tests/kleene_parity.rs` 对拍）也不在本模块范围内。
