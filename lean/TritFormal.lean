import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3
import TritFormal.B4
import TritFormal.TriBit
import TritFormal.TriVec
import TritFormal.TriPlane
import TritFormal.TriPlaneSet
import TritFormal.TriPlaneBinary
import TritFormal.TriPlaneAccess
import TritFormal.TriPlaneBool
import TritFormal.TriPlaneShape
import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneWord
import TritFormal.TriPlaneWordAlgebra
import TritFormal.TriPlaneWordCount
import TritFormal.TriPlaneLastMask
import TritFormal.TriPlaneHeap
import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneHeapNot
import TritFormal.TriPlaneHeapAssignBinary
import TritFormal.TriPlaneHeapReplaceUnknowns
import TritFormal.TriPlaneHeapAssignK
import TritFormal.TriPlaneHeapAssignKBridge
import TritFormal.TriPlaneHeapAssignB
import TritFormal.TriPlaneHeapAssignDispatch
import TritFormal.Spec.BulkSpec
import TritFormal.BulkRefines
import TritFormal.Spec.BulkOrSpec
import TritFormal.BulkOrRefines
import TritFormal.Spec.BulkNotSpec
import TritFormal.BulkNotRefines
import TritFormal.Spec.BulkQuerySpec
import TritFormal.BulkQueryRefines
import TritFormal.Spec.BulkApiSpec
import TritFormal.BulkApiRefines
import TritFormal.Spec.EvalEntrySpec
import TritFormal.EvalEntryRefines
import TritFormal.Spec.EvalEnumSpec
import TritFormal.EvalEnumRefines
import TritFormal.Spec.EnumerateSpec
import TritFormal.EnumerateRefines
import TritFormal.Spec.PipelineSpec
import TritFormal.PipelineRefines
import TritFormal.TriPlaneHeapAssignDispatchEq
import TritFormal.TriPlaneSetAt
import TritFormal.TriPlaneSetFrame
import TritFormal.TriPlaneSetComm
import TritFormal.TriPlaneSetCommPacked
import TritFormal.TriPlaneSetCommHeapBinary
import TritFormal.TriPlaneSetCommHeapUnknown
import TritFormal.TriPlaneSetCommHeapKnown
import TritFormal.TriPlaneTrySetFrame
import TritFormal.TriPlaneTrySetApi
import TritFormal.TriPlaneTrySetBind
import TritFormal.TriPlaneTrySetComm
import TritFormal.TriPlaneHeapTail
import TritFormal.TriPlaneSetUpdate
import TritFormal.TriPlaneSetStruct
import TritFormal.TriPlaneSetBridge
import TritFormal.TriPlaneCountBridge
import TritFormal.TriPlaneCountDelta
import TritFormal.TriPlaneCountTwoUnknown
import TritFormal.TriPlaneCountTwoKnown
import TritFormal.TriPlaneCountTwoMixed
import TritFormal.TriPlaneCountTryDelta
import TritFormal.GeneratedTables
import TritFormal.WspCore
import TritFormal.WspRow
import TritFormal.WspSwap
import TritFormal.WspTile
import TritFormal.WspPatch
import TritFormal.WspPatchAll
import TritFormal.WspNetEdit
import TritFormal.WspNetEditChecked
import TritFormal.WspUsize
import TritFormal.WspTileChecked
import TritFormal.WspTileLoop
import TritFormal.WspJournal
import TritFormal.WspNetJournal
import TritFormal.WspNet
import TritFormal.WspVectorsPlan
import TritFormal.WspVectorsRuntime
import TritFormal.Balanced
import TritFormal.BalancedCodec
import TritFormal.WSP
import TritFormal.WSPGauge
import TritFormal.WSPVectorsGen
import TritFormal.WSPVerify
import TritFormal.WSPPack
import TritFormal.WSPWire
import TritFormal.WSPNetF32
import TritFormal.WSPNetRest
import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSP2IndexRead
import TritFormal.WSP2IndexJson
import TritFormal.WSP2IndexIO
import TritFormal.WSPPatchTx
import TritFormal.WSPChecksum
import TritFormal.WSPDiff
import TritFormal.WSPPatchDsl
import TritFormal.WSPGaugeRow
import TritFormal.WSPGaugePerm
import TritFormal.WSPGaugeIndex
import TritFormal.WSPGaugeNeg
import TritFormal.WSPGaugeDsl
import TritFormal.WSPCanonicalKey
import TritFormal.WSPGaugeCandidate
import TritFormal.WSPGaugePrefilter
import TritFormal.WSPGaugeChoice
import TritFormal.WSPGaugeScan
import TritFormal.WSPGaugeFilterScan
import TritFormal.WSPGaugeRowTable
import TritFormal.WSPGaugeInlineScan
import TritFormal.WSPGaugeChoiceFast
import TritFormal.WSPGaugeFullKey
import TritFormal.WSPGaugeFullKeyScan
import TritFormal.WSPCanonicalSearch
import TritFormal.WSPCanonicalPrefix
import TritFormal.WSPCanonicalLayerSearch
import TritFormal.WSPCanonicalStateSearch
import TritFormal.WSPCanonicalNetKey
import TritFormal.WSPGaugeRule
import TritFormal.WSPGaugeRuleAlg
import TritFormal.WSPGaugeRuleNet
import TritFormal.WSPGaugeRuleSafe
import TritFormal.WSPGaugeRuleCheck
import TritFormal.WSPGaugeScaleCheck
import TritFormal.WSPGaugeRuleCandidateCheck
import TritFormal.WSPGaugeRowSort
import TritFormal.WSPCanonicalNormalizeSearch
import TritFormal.WSPCanonicalStatePath
import TritFormal.WSPCanonicalNetZipper
import TritFormal.WSPCanonicalDedupSearch
import TritFormal.WSPCanonicalFuelSearch
import TritFormal.WSPCanonicalCostTree
import TritFormal.WSPCanonicalCostSearch
import TritFormal.WSPCanonicalCostZipper
import TritFormal.WSPCanonicalBoundedSearch
import TritFormal.WSPCanonicalBoundedStats
import TritFormal.WSPCanonicalCostBoundedStats
import TritFormal.WSPCanonicalTrace
import TritFormal.WSPCanonicalSearchLoop
import TritFormal.WSPCanonicalTraceData
import TritFormal.WSPCanonicalRuleTrace
import TritFormal.WSPCanonicalWriteback
import TritFormal.WSPCanonicalWritebackPath
import TritFormal.WSPCanonicalWritebackChecked
import TritFormal.WSPCanonicalComposeRules
import TritFormal.WSPCanonicalEntry
import TritFormal.WSPF32Bits
import TritFormal.WSPGaugeBubble
import TritFormal.WSPGaugeBubbleRust
import TritFormal.WSPBudget
import TritFormal.WSPBudgetPair
import TritFormal.WSPRepair
import TritFormal.WSPNetReadout
import TritFormal.WSPNetStateKey
import TritFormal.WSPRepairDedup
import TritFormal.WSPNetRepairVectors
import TritFormal.WSPRepairSearch
import TritFormal.WSPRepairCore
import TritFormal.WSPAudit
import TritFormal.WSPAuditVectors
import TritFormal.WSPSkip
import TritFormal.WSPSkipVectors
import TritFormal.WSPNegateBias
import TritFormal.WSPDiffExact
import TritFormal.WSPDiffExactLayer
import TritFormal.WSPDiffExactRow
import TritFormal.WSPDiffExactRowLayer
import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanGauge
import TritFormal.WSPPlanRow
import TritFormal.WSPPlanCandidates
import TritFormal.WSPPlanLift
import TritFormal.WSPPlanSearchTypes
import TritFormal.WSPPlanSearch
import TritFormal.WSPPlanRowSearch
import TritFormal.WSPPlanTypes
import TritFormal.WSPWeightProgram
import TritFormal.WSPProgram
import TritFormal.WSPPlanErrors
import TritFormal.WSPRefactor
import TritFormal.WSPLogic
import TritFormal.WSPLogicXor
import TritFormal.WSPLogicCompile
import TritFormal.WSPLogicCompileReadout
import TritFormal.WSPLogicCell
import TritFormal.WSPLogicCellWords
import TritFormal.WSPLogicCellAccept
import TritFormal.WSPLogicCellAny
import TritFormal.WSPLogicCellRefine
import TritFormal.WSPLogicCompileAny
import TritFormal.WSPLogicCompileExtract
import TritFormal.WSPLogicAddition
import TritFormal.BalancedString
import TritFormal.IrCert
import TritFormal.ProveCert
import TritFormal.ModNCert
import TritFormal.WitnessCert
import TritFormal.MachinesRefines
import TritFormal.IrRoundtripRefines
import TritFormal.Spec.IrRoundtripSpec
import TritFormal.SimplifyDerivedRefines
import TritFormal.Spec.SimplifyDerivedSpec
import TritFormal.AssignmentMetaRefines
import TritFormal.Spec.AssignmentMetaSpec
import TritFormal.EquivCert
import TritFormal.IrSemantics
import TritFormal.Spec.IrEvalSpec
import TritFormal.IrEvalRefines
import TritFormal.Spec.PackRowSpec
import TritFormal.PackRowRefines
import TritFormal.Spec.MaskLutSpec
import TritFormal.MaskLutRefines
import TritFormal.Spec.RailSpec
import TritFormal.RailRefines
import TritFormal.Spec.TrytesSpec
import TritFormal.TrytesRefines
import TritFormal.Spec.RailBitsSpec
import TritFormal.RailBitsRefines
import TritFormal.Spec.RailDotSpec
import TritFormal.RailDotRefines
import TritFormal.IrFold
import TritFormal.IrCse
import TritFormal.Spec.EvalSpec
import TritFormal.EvalRefines
import TritFormal.Spec.IrPassSpec
import TritFormal.IrPassRefines
import TritFormal.Spec.SimplifySpec
import TritFormal.SimplifyRefines
import TritFormal.SyncMerge
import TritFormal.KeyRotation
import TritFormal.HybridTranscript
import TritFormal.TritMDD
import TritFormal.TritMod3
import TritFormal.TritParity
import TritFormal.TritSketch
import TritFormal.TritLinear
import TritFormal.NativeMachine
import TritFormal.NativeCodec
import TritFormal.WgslWord
import TritFormal.WgslTiledSource
import TritFormal.WgslTiled
import TritFormal.WgslTiled24Source
import TritFormal.WgslTiled24
import TritFormal.WgslO23Source
import TritFormal.WgslO23
import TritFormal.WgslSplitKSource
import TritFormal.WgslSplitK
import TritFormal.WgslTiled2VW16Source
import TritFormal.WgslTiled2VW16
import TritFormal.WgslPackSource
import TritFormal.WgslPack
import TritFormal.WgslMask2Source
import TritFormal.WgslMask2Slots
import TritFormal.WgslMask2
import TritFormal.WgslTernarySource
import TritFormal.WgslTernary
import TritFormal.WgslDp4aSource
import TritFormal.WgslDp4a
import TritFormal.WgslMask2VariantsSource
import TritFormal.WgslMask2Variants
import TritFormal.WgslFloatSource
import TritFormal.WgslFloat
import TritFormal.WgslWf32Source
import TritFormal.WgslWf32
import TritFormal.WgslTextureSource
import TritFormal.WgslTexture
import TritFormal.WgslMatmulFSource
import TritFormal.WgslMatmulF
import TritFormal.WgslConcurrency
import TritFormal.Spec.CheckerAnchorSpec
import TritFormal.CheckerAnchorRefines
import TritFormal.Spec.EmitSpec
import TritFormal.EmitRefines
import TritFormal.Spec.SpecCheckerSpec
import TritFormal.SpecCheckerRefines
import TritFormal.Spec.CorePackSpec
import TritFormal.CorePackRefines
import TritFormal.Spec.F3Mod3Spec
import TritFormal.F3Mod3Refines
import TritFormal.Spec.LimitsSpec
import TritFormal.LimitsRefines
import TritFormal.Spec.TriStateSpec
import TritFormal.TriStateRefines

/-!
# trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点
与 `verus/`（trit-verified）同位：用 Lean 4 这套**独立证明系统**交叉核对
`trit-core` 的 K3 / Ł3 / B3 真值表，补上 verus 已覆盖的四值 B4、位平面
`TriBit` 单 lane 语义、`TriVec` 整向量逐 lane 语义，以及 `TriPlane` 位平面
打包、尾部 mask、`set` 写入与 `try_from_binary` 字数/尾部语义，`try_get` /
`try_set` / `try_word` 的索引错误与 64 lane 读出对齐、`is_binary` / `to_bools`
二值解包、`from_bools` / `from_ternary` 打包与 `count_unknowns` 计数，以及
`and_assign` / `or_assign` 的长度检查、良构不变式与整向量原始字级效果、`WordSlice` 的 `u64` 打包、位运算、常量、索引、强运算、蕴含/等价、popcount、`Vec<u64>` 堆布局视图、`count_unknowns` 的跨字求和（含尾字）与堆布局桥、`TailZero` 的构造与写入保持、`last_mask` / `mask_of` 的位运算模型（整字全 1、`+64` 不变、逐位保低清零）、`not` 的 `Vec<u64>` 字级掩码实现与尾部清零保持，以及 `try_set` 的纯函数写入 / 写后读 / 良构保持 / `setAt` frame / 不同索引写入的位与读出交换性 / `Packed` 视图与计数交换性 / 纯二值堆 `unknowns = none` 上不同索引写已知值的整堆结构交换 / 任意写入组合的整堆结构交换（统一 `some p` 归一分支） / 两步都写 `Unknown` 的整堆结构交换 / `trySet` 成功路径异位 frame / `trySet` 结果 iff 与本位写后读 / `trySet` 两次成功写入的读出、`Packed`、计数与整堆交换性 / `trySet` 双写 `bind` 的成功与越界 iff 及正反顺序归零 / 同字 last-write-wins 与 `ones` / `unknowns` 两平面结构覆盖、`setAt` / `trySet` 与 `toPacked` 的写入桥、写入后的 `countUnknowns` 桥、`setAt` 四类增量与 `trySet` 成功路径四类增量，两个不同索引连续写 `Unknown` 的精确 +2 / +1 / 不变增量，连续写已知值的 -2 / -1 / 不变增量，以及一已知一 `Unknown` 混合写入的 +1 / 0 / -1 增量，并覆盖 verus 未及的
**L-数制层**（平衡三进制求值唯一性、行波加法器正确性、`encode` / `decode`
全域往返、字符层空串/非法字符/i64 溢出）。三值表由 `GeneratedTables` 自动从 Rust 生成，
`scripts/lean_align.py` 负责比对。
本目录是验证锚点，不是运行时依赖：主库 `cargo build/test` 不构建它，
验证由本目录的 `lake build` 单独驱动。

模块图：

```text
TritFormal
├── TritFormal.Trit      三值公共类型（对应 value.rs::Ternary）与共用否定
├── TritFormal.K3        Kleene 强三值（algebra.rs @ Kleene + table.rs）
├── TritFormal.L3        Łukasiewicz 强运算 / MV 蕴含（algebra.rs @ Lukasiewicz）
├── TritFormal.B3        Bochvar 毒值（algebra.rs @ Bochvar）
├── TritFormal.B4        Belnap 四值 N/F/T/B（verus/src/b4.rs 的 Lean 镜像）
├── TritFormal.TriBit    位平面单 lane 语义（对应 bits.rs::TriBit）
├── TritFormal.TriVec    整向量逐 lane 语义（对应 bulk.rs::TriVec）
├── TritFormal.TriPlane  位平面打包 / 尾部 mask / ofVec 桥（对应 bulk.rs::TriVec 存储）
├── TritFormal.TriPlaneSet  set 写入 / Unknown 平面 / isBinary 归一
├── TritFormal.TriPlaneBinary  try_from_binary / 字数检查 / 尾部 mask
├── TritFormal.TriPlaneAccess  try_get / try_set / try_word 索引错误
├── TritFormal.TriPlaneBool  is_binary / to_bools / from_bools / from_ternary / count_unknowns / set 计数
├── TritFormal.TriPlaneShape  and_assign / or_assign 形状检查 / ShapeError
├── TritFormal.TriPlaneAssign  WellFormed / 原始字级 and_assign / or_assign
├── TritFormal.TriPlaneWord  u64 字打包 / 位运算 / 常量 / 索引 / WordBits
├── TritFormal.TriPlaneWordAlgebra  strong_add / strong_and / implies / equiv
├── TritFormal.TriPlaneWordCount  BitPlane::count_ones / count_unknowns 单字桥 / 整字跨字求和
├── TritFormal.TriPlaneLastMask  last_mask / mask_of 位运算 / 整字全 1 / +64 不变
├── TritFormal.TriPlaneHeap  Vec<u64> 堆布局 / HeapVec / toPacked
├── TritFormal.TriPlaneHeapCount  堆布局 count_unknowns / 尾字清零桥
├── TritFormal.TriPlaneHeapNot  字级 not / mask_of 清零 / TailZero 保持 / toPacked 桥
├── TritFormal.TriPlaneHeapAssignBinary  纯二值 and_assign / or_assign 字级掩码 / toPacked 桥
├── TritFormal.TriPlaneHeapReplaceUnknowns  replace_unknowns 全零折回 / 逐位读出不变
├── TritFormal.TriPlaneHeapAssignK  K3/Ł3 and_assign / or_assign 字级 f1 / f2 / x_out
├── TritFormal.TriPlaneHeapAssignKBridge  K3/Ł3 未知平面逐位 / TailZero / andAssignRawK 桥
├── TritFormal.TriPlaneHeapAssignB  B3 毒值 and_assign / or_assign 字级 x_out / andAssignRawB 桥
├── TritFormal.TriPlaneHeapAssignDispatch  Algebra 枚举分派 / both_binary 与 K3/Ł3/B3 分支选择
├── TritFormal.Spec.BulkSpec  隔离规格：and_assign 标量语义 / Canonical / AndRefines（纯定义）
├── TritFormal.BulkRefines  端到端 refinement：HeapVec → toPacked → 标量 K3/Ł3/B3 语义定理链
├── TritFormal.Spec.BulkOrSpec  隔离规格：or_assign 标量语义 / Canonical / OrRefines（纯定义）
├── TritFormal.BulkOrRefines  端到端 refinement：or_assign 堆布局 → orScalar
├── TritFormal.Spec.BulkNotSpec  隔离规格：not 标量语义 / Canonical / NotRefines（纯定义）
├── TritFormal.BulkNotRefines  端到端 refinement：not 堆布局 → notScalar
├── TritFormal.TriPlaneHeapAssignDispatchEq  纯二值归约 / K3/Ł3/B3 等于 binary
├── TritFormal.TriPlaneSetAt  try_set 纯函数写入 / 写后读 / 良构保持
├── TritFormal.TriPlaneSetFrame  写入 frame / 异位读出不变
├── TritFormal.TriPlaneSetComm  不同索引写入 / ones · unknowns 位与 get 交换
├── TritFormal.TriPlaneSetCommPacked  不同索引 setAt 的 Packed 视图 / 计数交换
├── TritFormal.TriPlaneSetCommHeapBinary  纯二值堆不同索引写入 / 整堆结构交换
├── TritFormal.TriPlaneSetCommHeapUnknown  两步写 Unknown 的整堆结构交换
├── TritFormal.TriPlaneSetCommHeapKnown  写已知值的整堆结构交换（含 some p 归一分支）
├── TritFormal.TriPlaneTrySetFrame  trySet 成功路径 frame / 异位 get / get?
├── TritFormal.TriPlaneTrySetApi  trySet 结果 iff / 成功 vs 越界 / 本位写后读
├── TritFormal.TriPlaneTrySetBind  trySet 双写 bind / 成功 iff / 越界 iff
├── TritFormal.TriPlaneTrySetComm  trySet 双写交换 / 读出 / Packed / 计数 / 整堆 / bind
├── TritFormal.TriPlaneHeapTail  TailZero 构造 / setAt / trySet 保持
├── TritFormal.TriPlaneSetUpdate  同字重复写入 / last-write-wins / 幂等
├── TritFormal.TriPlaneSetStruct  同字重复写入结构等式 / 整堆 / trySet
├── TritFormal.TriPlaneSetBridge  toPacked 与 setAt / trySet 桥
├── TritFormal.TriPlaneCountBridge  写入后的 countUnknowns 桥
├── TritFormal.TriPlaneCountDelta  写入后的 countUnknowns 增量
├── TritFormal.TriPlaneCountTwoUnknown  两次写 Unknown 的精确计数增量
├── TritFormal.TriPlaneCountTwoKnown  两次写已知值的精确计数增量
├── TritFormal.TriPlaneCountTwoMixed  一已知一 Unknown 的精确计数增量
├── TritFormal.TriPlaneCountTryDelta  trySet 成功路径的 countUnknowns 增量
├── TritFormal.GeneratedTables  Rust → Lean 真值表自动镜像
├── TritFormal.WspCore  权重工件：三值权重 / 层良构 / 写下标 / 逐位回滚
├── TritFormal.WspRow   行取反：逐元素对合 / 整行两次取反回原层
├── TritFormal.WspSwap  行交换：w 分段对合 / b 与 f32 payload 同型置换 / 两次交换回原层
├── TritFormal.WspTile  块编辑：矩形索引按行主序 / 无重复 / 旧值写回逐位还原
├── TritFormal.WspTileChecked  tile 的 checked apply：溢出拒在门口，成功时与旧块写逐位相同
├── TritFormal.WspTileLoop  撤销循环：逐行逐列 set_trit 与块写逐项一致
├── TritFormal.WspPatch  补丁事务：整批越界即 `none`，不写半张
├── TritFormal.WspJournal  撤销日志：`Journal::undo` 逆序写回，逐位还原
├── TritFormal.WspNetJournal  多层撤销：`Edit.layer` 定位，跨层日志逆序还原
├── TritFormal.WspNet   前馈：相邻层相接 + `sign(Σ w·x + b)` 逐层
├── TritFormal.WspVectors  Rust 实跑向量（examples/lean_vectors.rs 生成）
├── TritFormal.Balanced  平衡三进制数制（对应 trit-codec::balanced，实验层）
├── TritFormal.BalancedCodec  encode / decode 往返证明
├── TritFormal.WSP       权重空间编程语义（对应 trit-wspace::net 的前向）
├── TritFormal.WSPGauge  两条规范自由度（正 scale / 隐藏单元置换）
├── TritFormal.WSPGaugeRow  任意第 i/i+1 个单元的换位与两层前向不变
├── TritFormal.WSPGaugePerm  任意行置换 = 相邻换位的有限复合（规则序列覆盖置换轨道）
├── TritFormal.WSPGaugeIndex  候选编号 ↔ 置换：factoradic 精确字典序枚举、掩码双射与符号编号
├── TritFormal.WSPGaugeNeg  第 i 个单元整行取反 + 下一层第 i 列取反的前向不变
├── TritFormal.WSPGaugeDsl  结构级 gauge edit DSL（换位 / 取反 / scale 的语义与组合）
├── TritFormal.WSPCanonicalKey  规范键拼接的字典序单调性（逐层过滤为何不丢最小元）
├── TritFormal.WSPGaugeCandidate  候选编号 → 真实 Layer 变换（signedLayer / candidateLayer，层键形状保持）
├── TritFormal.WSPGaugePrefilter  首行预筛 + 整键最小的集合语义（不丢最小元、不剪空）
├── TritFormal.WSPGaugeChoice  min_layer_key 下界 + choices_at_min_layer_key 的 kept 精确性
├── TritFormal.WSPGaugeScan  choices_at_min_layer_key 的 best/kept 左到右一遍扫描（kept = FullKeyMin）
├── TritFormal.WSPGaugeFilterScan  首行预筛接进扫描（allowed 表 → kept = FullKeyMin）
├── TritFormal.WSPGaugeRowTable  候选首行键表 = rows × 2 行键表（best_row 等价）
├── TritFormal.WSPGaugeInlineScan  一遍循环内跳过 allowed=false（kept = FullKeyMin）
├── TritFormal.WSPGaugeChoiceFast  结构递归可执行版 choices_at_min_layer_key（与 Rust 逐分支对拍）
├── TritFormal.WSPGaugeFullKey  层键三值前缀 + f32 尾部（尾部只在平局时判别）
├── TritFormal.WSPGaugeFullKeyScan  尾部恒定时完整键 kept = 前缀 argmin
├── TritFormal.WSPCanonicalSearch  抽象搜索树：下界剪枝 + incumbent 更新不丢更优叶
├── TritFormal.WSPCanonicalPrefix  带完成前缀的搜索子树：前缀剪枝 + 层下界剪枝证书
├── TritFormal.WSPCanonicalLayerSearch  逐层 argmin 过滤的可执行枚举 + 全局最小性
├── TritFormal.WSPCanonicalStateSearch  状态依赖分支：candidateKeys + candidateNextLayer
├── TritFormal.WSPGaugeRule  候选层 = 相邻换位 + 取反序列（applySwaps / applyNegs → signedLayer）
├── TritFormal.WSPGaugeRuleAlg  候选编号 → 具体规则序列（bubble/permSwapsAux → candidateSwaps / candidateNegs）
├── TritFormal.WSPGaugeRuleNet  候选规则作用到 Net 事务层（candidateRules → 目标层 = candidateLayer）
├── TritFormal.WSPGaugeRuleSafe  候选规则序列的 Safe 前提（Shape → RulesSafeL → 整网前向不变）
├── TritFormal.WSPGaugeRuleCheck  与 Rust `GaugeRule::check` 局部形状/行列边界 + 残差掩码 `SafeCheckedPlain`
├── TritFormal.WSPGaugeScaleCheck  `setScale` 的位模式门：`ScaleGate` → `SafeChecked`，`checkScale` 掩码三条件
├── TritFormal.WSPGaugeRuleCandidateCheck  候选规则序列逐条通过 `SafeChecked`（换位下标上界减一）
├── TritFormal.WSPCanonicalWritebackChecked  `AdjacentCols` 穿过 zipper 的 step/run：选中规则表逐条 `SafeChecked`
├── TritFormal.WSPCanonicalSearchLoop  `search` 循环体语句级顺序：`seen.insert` / `branch` / 递归 / `path.truncate` 与成功路径恢复
├── TritFormal.WSPCanonicalComposeRules  Rust `compose_rules` 的通用模型：与 `foldSeqRules` 在任意规则表上相等、左嵌套与叶子数
├── TritFormal.WSPCanonicalEntry  `canonicalize_impl` 返回值接线：`CanonicalRecord` 字段、`prePath` + 选中索引路径规则与 `rule.apply` 原网 = 最终 `net`
├── TritFormal.WSPF32Bits  `SetScale` / `bias_f32` 的 f32 判定按位模式建模：`isFiniteb`、`checkScale`、`allFinite`
├── TritFormal.WSPNegateBias  `NegateRow` 与 `bias_f32` 的同号约束：取反保 `Coherent`、只翻三值即破约束
├── TritFormal.WSPDiffExact  `Patch::diff` 的幅度盲区：编辑只能保留或清空 `bias_f32`，故精确差集必须能拒绝
├── TritFormal.WSPDiffExactLayer  幅度模型的逐层版：`setBias` 只清它点名的层，别的层一位不动
├── TritFormal.WSPDiffExactRow  行级编辑的真实幅度语义：换位 / 取反不清空，`[]` 只能由 `setBias` 造出来
├── TritFormal.WSPDiffExactRowLayer  行级编辑的逐层版：任何 `EditL` 序列下，某层跑成空仍只可能由点名该层的 `setBias` 造成
├── TritFormal.WSPPlanVerify  proof-carrying edit plan 的 Lean 小内核：`verifyPlan` 接受 ⇒ 补丁可应用且最终 oracle exact
├── TritFormal.WSPPlanGauge   gauge 对齐层：贪心行匹配 + 残差耦合 / 输出层约束的置换表可靠性
├── TritFormal.WSPPlanRow     行求解层：目标约束转换等价、max_gain 剪枝界、穷举参照、RowSolveOutcome 与节点预算协议对拍
├── TritFormal.WSPPlanCandidates 隐藏候选层：激活收集、翻转模式去重、评分与排序截断
├── TritFormal.WSPPlanLift    计划构建与复核门：`makeStep` 字段 / 见证 / 复核、`planEditsResult` 独立 `verifyPlan` 门与 `outputConstraints` 约束装配
├── TritFormal.WSPPlanSearch  搜索控制流：输出层逐行求解、隐藏候选回推、节点预算与失败原因分类
├── TritFormal.WSPPlanRowSearch  solve_row 内部搜索状态机：迭代加深、分支排序、去重、精确节点数与 RowSolverContract
├── TritFormal.WSPPlanTypes  plan::types 数据类型：EditPlan / PlanOutcome / 默认选项与字段定理
├── TritFormal.WSPWeightProgram  权重程序协议：步骤/程序证据级别、探针验收规则与证书见证检查
├── TritFormal.WSPProgram  程序与脚本控制流：前置/后置检查、补丁事务、原子回滚、条件分支与错误传播
├── TritFormal.WSPPlanErrors  错误门：check_arch / rowError 优先级与 planGate / apply 失败分支
├── TritFormal.WSPVectorsGen  主库实测向量的逐条读数（生成物）
├── TritFormal.WSPVerify 穷举判定 = 域上全称命题，及有界穷举的边界
├── TritFormal.WSPPack  wsp2 的 2-bit 打包往返（编解码层）
├── TritFormal.WSPWire  整文件 WSP2 编解码往返 + 与实现逐字节对照
├── TritFormal.WSP2Geom WSP2 块索引区间几何校验（段相接 / 行块覆盖 / 层间不重叠）
├── TritFormal.WSP2Scan WSP2 块索引扫描模型（BlockIndex::scan / build_blocks 与向量对拍）
├── TritFormal.WSP2IndexRead WSP2 索引随机读取模型（read_layer / read_rows / check_source 与向量对拍）
├── TritFormal.WSP2IndexJson WSP2 索引 JSON 模型（to_json / from_json 字段与几何校验与向量对拍）
├── TritFormal.WSP2IndexIO WSP2 索引流式读取模型（Read + Seek 的 read_layer_io / read_rows_io 与向量对拍）
├── TritFormal.WSPPatchTx Patch 事务语义（校验零改动 / 日志精确回滚 / diff 必要性）
├── TritFormal.WSPChecksum  WSP2 编码单射 + FNV 单字节敏感性 + 非单射（整族碰撞）
├── TritFormal.WSPDiff   Patch::diff 充分性（施加 diff 一定到位 / 空补丁 ⟺ 无差异）
├── TritFormal.WSPPatchDsl  逐点 edit DSL（nop / write / diffTo / seq 的语义规则）
├── TritFormal.WSPRepair 逐层搜索的最小性（首次命中的层号 = 最小编辑数）
├── TritFormal.WSPNetF32 net.rs 的 f32 读数层：binary32 舍入、raw/readout、permute_rows、state_hash
├── TritFormal.WSPRepairSearch repair.rs 搜索控制流：候选/scope/same_coord/半径 1、2/束搜索/keep 与能量表排序
├── TritFormal.WSPAudit  审计链（追加不变量 + 不重算链的单字节篡改；重封/碰撞两条反证）
├── TritFormal.WSPRefactor  merge_vote 的 resid 保真 + 分片 split/join 的结构保真
├── TritFormal.WSPLogic  L-C/L-D 最小锚点（DFA 程序等价 + 前激活轨迹）
├── TritFormal.WSPLogicXor  第二案例：2-bit parity（xorNet）的 L-C/L-D + 干预
├── TritFormal.WSPLogicCompile  `compile.rs` 模型 + benchmark 的 parity/mod3 编译网络锚点 + `from_accepts` 的 WF 来源
├── TritFormal.WSPLogicCompileReadout  展开式层读数与支撑集计数工具
├── TritFormal.WSPLogicCell  `compile_cell` + `recurrent` 串行 cell 模型（parity/mod3）
├── TritFormal.WSPLogicCellWords  `encode3` ↔ `symbolsOf` 桥与实际串的任意长度轨迹
├── TritFormal.WSPLogicCellAccept  实际接受：任意步数的最后状态与 DFA `run`（parity/mod3）
├── TritFormal.WSPLogicCellAny  任意 DFA 的 compile_cell 单步 + 条件版任意长度轨迹 + 实际接受桥（choice-free；含 Dfa.WF 良构版）
├── TritFormal.WSPLogicCellRefine  固定 4 状态 DFA 的 compile_cell 权重逐位锚点（176 个整数，对拍 Rust `wsp_weights.rs`）
├── TritFormal.WSPLogicCompileAny  任意良构 DFA / 任意 `max_len` 的 `compile` 整网 L-C/L-D（含长度边界负结果）
├── TritFormal.WSPLogicCompileExtract  从 `compile` 的 init / OR / out 三层权重读回 DFA（归一化 `delta`）
├── TritFormal.WSPLogicAddition  #11 三位数加法的行族/逐列进位语义锚点（L-C / 强制进位加固 / 负结果；模型级）
└── TritFormal.BalancedString  字符解析 / 空串 / 非法字符 / i64 溢出
```

`TritFormal.WSPSkip` 是残差**跳连**（`y = sign(act + x)`）的语义锚点，`WSPSkipVectors`
是它的生成物（`lean_vectors.rs --skip`，`scripts/wsp_lean_align.py` 第四项比对）。

`TritFormal.WSPRefactor` 把两条重构路径的保真约束抬成定理：`merge_vote` 的
逐层 `resid` 一致/保留，以及 `artifact_shard` 的 `split → join` 取回原层。

`TritFormal.WSPGaugePerm` 补上“规则序列覆盖置换轨道”这一半：`applySwaps` 把下标表
折成相邻换位的复合，`perm_reachable_by_adjacent_swaps` 证 `List.Perm l l'` 蕴含存在
下标表把 `l` 换成 `l'`——所以 `swap-adjacent-row` 规则能复现任意行置换（符号位由
`negate-row` 直接给出）。证明按 `List.Perm` 的 `nil` / `cons` / `swap` / `trans`
四个构造子归纳，`cons` 分支把尾部下标整体右移一位，`trans` 分支拼接两段下标表。
同一文件还给了枚举的计数模型：`inserts` / `permsOf` 逐个位置插入枚举排列，
`allMasks` 按长度枚举符号模式，`signedOrbit` 取二者笛卡尔积；
`permsOf_len` 证 `permsOf l` 恰有 `l.length!` 个元素（`fact` 为自带阶乘，
core 无 `Nat.factorial`），`allMasks_len` 证 `allMasks n` 恰有 `2^n` 个，
`signedOrbit_len` 合起来得 `n! · 2^n`——与 Rust `signed_permutation_count` 同一公式。
可靠性一并给了：`perm_of_mem_permsOf` 证枚举出的每个列表都是原表的 `List.Perm`，
`mem_allMasks` 证 `allMasks n` 的成员恰是长度为 `n` 的符号模式，
`signedOrbit_sound` 把两条合成“每个候选都是真候选”。反方向（不遗漏）由
`perm_mem_permsOf` 给出：对 `l` 归纳，`a :: l` 的任一排列删掉首个 `a`
（`eraseFirst`）后仍是 `l` 的排列——`eraseFirst_perm` 证置换保持这一步，
`eraseFirst_mem_inserts` 证把 `a` 插回原位能复现原表——于是每个排列都落在
`permsOf l` 里；`mem_permsOf` 因此是双向的，`mem_signedOrbit` 把成员关系写成
“原表的排列 ∧ 长度正确的符号模式”。注意：这条链没有证 `permsOf` 无重复，
去重由 Rust 侧 `signed_permutation_enumeration_is_a_bijection` 在 `rows ≤ 8`
穷举断言。

`TritFormal.WSPGaugeIndex` 把 Rust `permutation_at` 的 factoradic 反排名抬成模型：
`removeAt` 删掉第 `q` 个剩余元素（`removeAt_length_of_lt` 证长度恰好减一，
`removeAt_nodup` 保无重复），`unrank` 按 `r / (n-1)!` 选首位、余数递归；
`unrank_cons` 是它的展开方程。`unrank_perm` 证界内编号返回的确实是原表的一个
`List.Perm`，`unrank_inj` 证 `rank < n!` 时反排名单射——不同编号不会撞到同一个
置换。`permAt` 把定义域固定成 `List.range n`，`maskBits` 按低位优先展开长度 `n`
的符号模式（`maskBits_getElem?` 证第 `i` 位就是 `(mask >> i) & 1`），
`permAt_mem_signedOrbit` 把 `(置换, 掩码)` 落回 `signedOrbit`
（用 `mem_signedOrbit` 的“排列 ∧ 长度”判据）。

顺序也已经补齐：`unrank_zero` 给编号 0 返回原表，`unrank_lex_strict` /
`permAt_lex_strict` 证编号越大字典序越靠后；`permAt_surjective` 与
`permAt_enumerates_lex` 证 `0 .. n!-1` 的编号覆盖 `range n` 的全部排列。
两者合起来就是“第 `r` 个恰好等于字典序第 `r` 个”，不再只是单射。

掩码侧也接了同一条编号链：`maskBits_succ` 给头分解，
`range_two_mul_flatMap` 把 `[2q, 2q+1]` 的平坦映射对齐到 `range (2n)`，
`allMasks_eq_map_maskBits` 证 `allMasks n = (range (2^n)).map (maskBits n)`
（低位在表头、`false` 在 `true` 前）；`maskBits_image_nodup`、`maskBits_inj`、
`maskBits_mem_allMasks`、`maskBits_surjective` 给出界内掩码与长度 `n` 布尔表的
双射。于是 `signedCandidate n index = (permAt n (index / 2^n), maskBits n (index % 2^n))`
把 Rust `signed_permutation_at` 的高位 / 低位拆分抬成模型，
`signedCandidate_mem_signedOrbit`、`signedCandidate_inj`、`signedCandidate_surjective`
合成 `signedCandidate_bijective`：`0 .. n!·2^n-1` 与 `signedOrbit (range n)` 一一对应。

`TritFormal.WSPGaugeCandidate` 把编号继续接到真实 `Layer` 变换：`signedLayer` 按
`p r` 取源行、按 `signs r` 决定是否整行取反，`candidateLayer` 用
`signedCandidate` 的两段直接实例化；`candidateLayer_mem_layerCandidates` 证每个界内
编号都落在 `signedOrbit (range rows)` 的物化像里；`mem_layerCandidates` 给出反向的
精确成员刻画——表里每个层都恰好是某个带正确长度 `(p, s)` 的 `signedLayer` 像。
`signedLayer_keyShape` /
`layerCandidates_keyShape` 进一步证任意候选层与本层层键等长
（`KeyLengthShape`），于是 `WSPCanonicalKey` 的逐层过滤前提对真实候选成立，不再
是外部假设；`candidateLayer_zero` 证编号 0 在 `w` / `b` / `s` 长度一致时就是原层，
`layerCandidates_length` 证物化候选表仍恰有 `rows!·2^rows` 个元素，
`candidateLayer_w_decomp` + `candidate_first_row_filter` 把首行预筛实例化到真实
候选：带符号首行严格更大的候选整条层键也严格更大。这几条只有
`[propext, Quot.sound]`。Rust 侧新增
`candidate_layer_gather_matches_production_transform` 与
`signed_candidate_zero_is_the_identity_transform`：前者用 `perm` / `signs` 独立按
“输出第 `r` 行取源第 `perm[r]` 行”物化，和生产 `signed_permutation_layer` 的
逐步 swap + negate 逐位对拍；后者核对编号 0 的恒等变换。

`TritFormal.WSPGaugePrefilter` 把 `choices_at_min_layer_key` 的两段过滤抬成集合
语义：`FullKeyMin l i` 表示候选 `i` 的整条层键不被任何候选严格击败，
`FirstRowMin l i` 表示其带符号首行键不被任何候选严格击败；
`fullKeyMin_implies_firstRowMin` 用 `candidate_first_row_filter` 证明首行预筛不会
丢掉全键最小元，`keptByLayerFilter_iff_fullKeyMin` 把“首行预筛通过 ∧ 整键最小”
精确化成 `FullKeyMin`。`candidateKeys` / `candidateKeys_equal_length` 把候选键表
接到 `exists_argmin`，`exists_fullKeyMin` / `exists_firstRowMin` 证过滤不会剪空。
这些定理仍只有 `[propext, Quot.sound]`，无 `Classical.choice`；首行预筛的谓词
语义已建模，但把预筛分支接进同一遍扫描仍未建模。

`TritFormal.WSPGaugeChoice` 把**计算出的最小值**接到同一套候选编号上：
`KeyLt_iff_lt` 证自定义 `KeyLt` 与 `List Int` 自带字典序一致，`keyLtBool` 用
`decide` 给出可执行比较；`keyMin?` / `candidateMinKey` 是不带 `Classical.choice`
的最小键计算，`candidateMinKey_isLayerLowerBound`
证它确实是 `candidateKeys` 的层内下界，`candidateMinKey_prunes` 把它代入
`layer_lower_bound_excludes_full_key`，成为 Rust `min_layer_key` 剪枝的 Lean 版。
`keptByMinKey` 按“层键等于算出的最小值”收集编号，`keptByMinKey_iff_fullKeyMin`
证收集结果恰是 `FullKeyMin` 集合，`keptByMinKey_subset_firstRowMin` 进一步说明
这些候选全部通过首行预筛。这些定理仍只有 `[propext, Quot.sound]`；`keptByMinKey`
建模的是集合结果，其一遍扫描实现由 `WSPGaugeScan` 覆盖。

`TritFormal.WSPGaugeScan` 把 `choices_at_min_layer_key` 的 **best/kept 循环**抬成
从左到右的扫描：`scanChoices` 维护当前最小键 `best` 和达到它的编号表 `kept`，
`ScanInv` / `scanChoices_inv` 是循环不变量，`scanChoices_kept_iff_key` 证扫描
结束时 `kept` 恰是键等于 `best` 的候选，`scanChoices_best_eq_candidateMinKey`
把 `best` 接到 `candidateMinKey`，最后 `scanChoices_kept_iff_fullKeyMin` 得到
`kept` 恰是 `FullKeyMin` 集合。`range_nodup_choiceFree` 避开库中
`List.nodup_range` 的 `Classical.choice`；主定理仍只有 `[propext, Quot.sound]`。
边界是扫描本身不含首行预筛分支；预筛的集合语义仍由 `WSPGaugePrefilter` 覆盖。

`TritFormal.WSPGaugeFilterScan` 把首行预筛接进扫描：`firstRowKey` / `firstRowKeys` /
`firstRowMinKey` / `firstRowAllowed` 给出候选首行键表、表上最小值与 allowed 表；
`firstRowMin_strict_of_not` 证“`i` 首行最小、`j` 不是”时 `i` 的首行键严格更小，
再用 `candidate_first_row_filter` 得整条层键也严格更小。`filteredIndices` 把预筛
写成 `List.filter allowed` 后交给 `scanChoices`；`scanChoices_filtered_kept_iff_fullKeyMin`
在 `allowed` 刻画 `FirstRowMin` 时证 `kept` 恰是 `FullKeyMin`，
`firstRowAllowed_iff_firstRowMin` 把具体 allowed 表接到 `FirstRowMin`，
`scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` /
`exists_scanChoices_with_firstRowPrefilter_best_and_kept_fullKeyMin` 给出最终结果。
边界是 allowed 的最小值按候选首行键表枚举，行键表压缩由
`WSPGaugeRowTable` 接上；主定理仍只有 `[propext, Quot.sound]`。

`TritFormal.WSPGaugeRowTable` 证明 Rust 的 `rows × 2` 行键表压缩与候选首行键表
等价：`rowKey` / `rowKeys` 是单行带符号键与全部行/符号键；`rowIndex` 给出首行
恰为给定 `r` / `s` 的显式候选编号（`r * (rows-1)! * 2^rows + mask`），
`permAt_mul_fact_head` 证其置换首项为 `r`，`candidatePerm_rowIndex` /
`candidateSigns_rowIndex` 证编号确实落在该行与该符号上。`exists_candidate_rowKey`
证每个行键都出现在候选首行键表里，`firstRowKey_mem_rowKeys` 证反向包含，
`firstRowMinKey_eq_rowMinKey` 证两张表的最小值相同；`rowAllowed` 用行表最小值
定义 allowed 表，`rowAllowed_iff_firstRowMin` 把它接到 `FirstRowMin`。主定理仍
只有 `[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPGaugeInlineScan` 补上 Rust 字面的一遍循环：`scanChoicesAllowed`
先查 `allowed`，false 直接跳过，true 再走 `best` / `kept` 分支；
`scanChoicesAllowed_eq_filter` 证它与对 `List.filter allowed xs` 调 `scanChoices`
完全相同，`scanChoicesAllowed_rowAllowed_eq_filtered` 把行表 allowed 接到
`filteredIndices` 版结果，`scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin`
与存在版给出内联扫描的 `kept ↔ FullKeyMin`；`choicesAtMinLayerKey` 按 Rust 返回
`(kept, count - kept.length)`，`scanChoicesAllowedBounded` 建模单层扫描预算拒绝。
边界是 `search` 的累计扫描预算、节点预算尚未与这里的扫描接到同一个状态机；剪枝
骨架见 `WSPCanonicalSearch`；主定理为
`[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPGaugeFullKey` 把 Rust `layer_key` 的 f32 尾部显式抽出来：
`LayerKeyTail` 依次带 `scales` 位模式、`bias_f32` 位模式与 `resid`，
`fullLayerKey l t = layerKey l ++ t.toKey`。`fullLayerKey_prefix` 证前
`(layerKey l).length` 位就是三值前缀；`fullLayerKey_lt_of_layerKey_lt` 证前缀
严格更小时拼任意尾部仍更小；`fullLayerKey_lt_iff` 给出完整判别：前缀更小，或
前缀相等且尾部更小；`fullLayerKey_eq_iff` 给出相等分解。也就是说，f32 尾部只在
前缀完全相等的平局里参与；实际 `f32::to_bits`、`bias_f32` 与 `resid` 的取值仍由
Rust 侧锚定。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPGaugeFullKeyScan` 把完整键接回 `choicesAtMinLayerKey`：若同层
全部候选共享同一个 f32 尾部（`normalize` 之后的普通网），
`FullKeyMinWithTail` 与三值前缀的 `FullKeyMin` 等价，
`choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail` 证 `kept` 在完整键语义下仍精确；
存在版不需要预先给出 `best`。非归一化网的尾部随行置换变化，必须用
`WSPGaugeFullKey.fullLayerKey_lt_iff` 的完整分解，不在这个模块的覆盖范围内。

`TritFormal.WSPCanonicalSearch` 抽出 `search` 的控制骨架：`SearchTree` 的叶子带键，
内部节点带子树全部叶子的下界 `lower`；`visit` 先看 incumbent 是否严格小于
`lower`，是就剪掉整棵子树，否则先左后右访问，叶子处用 `keyLtBool` 更新 `best`。
`Sound` 要求每个节点的 `lower` 不被其子树任何叶子严格小于；实际搜索里由
`WSPCanonicalKey` 的前缀单调性、`layer_lower_bound_excludes_candidate` 与
`min_layer_key` 提供。`visit_sound` 证从任意可靠的 `BestSound best seen` 出发，
访问后仍是 `seen ++ leaves` 上的可靠 incumbent，因此剪掉的子树不可能藏着更优键；
`visit_some` 证已有 incumbent 时不会静默返回 `none`；`visit_none_mem` /
`visit_none_no_beat` 证从空 incumbent 出发返回的 `b` 是叶子且树中没有键严格小于
`b`。`ofKeys` 把同层候选键表铺成右倾搜索树，`sound_ofKeys` 用
`IsLayerLowerBound` 直接构造 `Sound`，`visit_ofKeys_no_beat` 给出该层候选中的
最小元。`nodes` / `stackNodes` 数节点；`visitBounded fuel stack best` 是累计节点预算版
显式栈 DFS，每访问一个节点（含被剪掉的节点）扣一格，空栈返回当前 incumbent，预算
为 0 且栈非空返回 `none`；`visitBounded_eq_visitStack` 证成功结果与显式栈语义一致，
`visitBounded_result_eq_visit` 证任何成功返回的有界 DFS 都等于无界 `visit`，预算只
决定是否继续、不会返回另一个键；`visitBounded_some_of_stackNodes_le` /
`visitBounded_exists_of_nodes_le` 证预算不少于节点数时一定成功。节点预算已在这里
建模；累计扫描预算仍由 `WSPBudget` / `WSPBudgetPair` 单独建模，尚未与节点预算合成
同一个状态机。本模块尚未把 `visit` 与真实 `Net`、`layer_choices` 状态逐步对应。
主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPCanonicalPrefix` 补 `search` 的两条早退：`PrefixOf` 与
`KeyLt.append_right` 固定“前缀更小则拼任意后缀仍更小”；`Subtree` 把一个搜索
节点下的全部叶子连同完成前缀 `pre`、本层候选表 `level`、保留分支候选
`candidates` 一起表示，`leaf_prefix` 证每个叶子都经某个本层候选延伸 `pre`。
`Subtree.prefix_prune` 证 incumbent 严格小于 `pre` 时子树没有更优叶子；
`Subtree.layer_lower_prune` 用 `layer_lower_bound_excludes_full_key` 证当前层键
严格小于本层下界时子树没有更优叶子；`PruneAt` 把两条早退写成证书，
`PruneAt.all_above` 证任一证书都精确。主定理为 `[propext, Quot.sound]`，无
`Classical.choice`。

`TritFormal.WSPCanonicalLayerSearch` 把 `search` 的逐层状态转移变成一个可执行
枚举：`keysAtMin` 先用 `keyMin?` 算最小值，再保留全部并列最小候选；
`allPaths` 是每层任取一个候选的全部完整路径，`layerPaths` 是每层只从
`keysAtMin` 取候选的全部完整路径。`keysAtMin_subset` / `keysAtMin_min` 证保留
候选属于本层且本层没有更小键；`layerPaths_pathArgmin` 证 `layerPaths` 中每条路径
逐层都是 argmin；`layerPaths_mem_global_min` 证任一条这样的路径都不被 `allPaths`
中任何完整路径严格击败；`exists_layerPaths` 与
`exists_layerPaths_global_min` 证各层非空时路径表非空，并存在一条逐层 argmin 且
全局最小的路径。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPCanonicalStateSearch` 把“下一层候选依赖上一层选择”显式参数化：
`pathsFrom step finish n s` 从状态 `s` 出发按 `step` 任选分支走 `n` 步，
`minBranches step s` 只保留本步最小层键的分支，`layerPathsFrom` 是每步只走
`minBranches` 的路径。`layerPathsFrom_subset_paths` 证过滤路径仍是完整路径；
`minBranches_best` 证本步非空时至少留下一个最小分支，且本步没有分支的层键严格
小于它。具体层表实例 `layerBranches` 把分支键取成
`layerKey (candidateLayer l i)`，子状态取成
`candidateNextLayer L1 l i :: post`（丢掉已完成的当前层，对齐 Rust
`search(layer+1)`）；`layerBranches_child_length` 证每步层数减一；
`layerBranches_keys` 证分支键表恰是 `candidateKeys l`，
`layerBranches_uniform_of_shape` 在层形状合法时证各分支键等长。
`Live` / `live_paths` / `live_layerPathsFrom` 证每步都有分支时两条路径表不会被剪空；
`exists_layerPath_not_lt` 证任一条完整路径都被某条保留路径严格更小，或至少不被它
更大；`exists_layerPath_global_min` 在不变量保住分支、且不变量状态的分支键等长时，
把“并列最小键通向不同子状态”的缺口补上：在保留子树中再取一次最小，就得到不被任何
完整路径严格击败的保留路径。`LayerShaped` / `StateShaped` 把形状写成不变量，
`candidateLayer_shaped` / `candidateNextLayer_shaped` 证候选与列动作都保住它，
`live_layerBranches` 证层数足够时状态机是活的，`layerBranches_exists_global_min`
给出真实层栈上的全局最小实例，`layerBranches_min_eq` 进一步证过滤搜索的 `keyMin?`
等于全路径的 `keyMin?`——Rust `search` 返回的 best 值就是全枚举最小键。
`KeyLt.trichotomy_total` 提供无长度前提的三分。
主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。

`TritFormal.WSPCanonicalStatePath` 再补“带状态”的路径：`statePathsFrom` 与
`pathsFrom` 同构，但叶子带回最终状态；`stateLayerPathsFrom` 只走 `minBranches`；
`statePathsFrom_keys` / `stateLayerPathsFrom_keys` 投影回原键路径。
`chooseMinState?` 按 `concatKeys` 选最小状态（相等保留最后一个），
`chooseFirstMinState?` 则保留第一个，对应 Rust 的严格 `<`；
`chooseMinState?_key` / `chooseFirstMinState?_key` 证其整键等于 `keyMin?`，
`_mem` 证状态来自原表，`chooseFirstMinState?_isSome` 给非空表的存在性；
`layerBranches_statePaths_min_eq` 把过滤状态路径的最小整键接到全状态路径。
边界：叶子状态仍是 `layerBranches` 的剩余后缀，完整 `Net` 恢复由
`WSPCanonicalNetZipper` 的前缀累积模型补上；主定理公理面为
`[propext, Quot.sound]`，`chooseMinState?_key` / `_mem` 只带 `[propext]`。

`TritFormal.WSPCanonicalNetZipper` 把搜索状态改成 `(pre, cur)`：每步把候选层追加
到 `pre`、改写并丢掉 `cur` 的当前层，叶子整网就是 `pre ++ cur`。
`layerZipperStep` / `layerZipperFinish` 逐字对应 Rust `search` 的候选层与
`netKey` 叶子；`zipper_statePaths_fullKey` 证路径键恰好等于最终整网键，
`zipper_statePaths_pre_length` / `_cur_length` 证 `pre` 累积 `n` 层、`cur` 剩
`L.length - n` 层。`zipper_chooseFirstMin_fullKey` /
`zipper_chooseFirstMin_fullNet` 给出：`chooseFirstMinState?` 选中状态的整网长度
等于输入层数，且其 `netKey` 等于全部 zipper 路径的最小键；并列最小键保留第一个。
公理面为 `[propext, Quot.sound]`，无 `Classical.choice`。边界：Rust `search` 的
真实分支顺序 / 原地改写顺序是否与 zipper 的 `List.range (candidateCount l)` 完全
一致尚未逐分支对拍，当前结论是“同序下选中同一张最小网”。

`TritFormal.WSPGaugeRule` 再把候选层接到结构规则：`Layer.applySwaps` 依次做
`swap-adjacent-row` 的整行换位，`applySwaps_eq_signedLayer_false` 证
`w` / `b` / `s` 长度一致时，换位结果就是 `p = applySwaps idxs (range rows)` 的
无符号候选层；`exists_applySwaps_eq_signedLayer_false` 把任意
`List.Perm p (range rows)` 变成一组具体换位。`Layer.applyNegs` 再做任意一串
`negate-row`：`negateRowAt_signedLayer` 把单行取反化成符号位翻转，
`applyNegs_eq_signedLayer` 把整串取反化成符号位的折叠，最后
`applySwaps_applyNegs_eq_signedLayer_false` 把换位与取反拼成同一个候选层；
`exists_applyNegs_eq_signedLayer` 与 `exists_applySwaps_applyNegs_eq_signedLayer`
进一步证明任意 `signs`、任意 `List.Perm p (range rows)` 都存在具体的取反序列和
换位序列。这些主定理都只有 `[propext, Quot.sound]`，不依赖 `Classical.choice`。

`TritFormal.WSPGaugeRuleAlg` 把上述存在性变成可执行序列：`bubbleToFront` 把目标行
从当前位置冒泡到表头并返回途中换位，`permSwapsAux` 按置换逐项冒泡，
`permSwapsAux_eq` 证它把 `order` 变成任意 `perm`；`candidateSwaps` 与
`candidateNegs` 直接由 `candidatePerm` / `candidateSigns` 生成规则序列，
`candidateSwaps_lt` / `candidateNegs_lt` 证两段序列的每个下标都 `< rows`，
`candidateNegs_nodup` 证取反序列不含重复行，`applyNegs_candidateNegs` 证它把全
`false` 的符号位翻成候选符号表，
`candidateSwaps_applyNegs_eq_candidateLayer` 证「候选编号 → 具体 swap + negate
序列 → 真实候选层」逐位相同。规则顺序与 Rust `signed_permutation_rules` 一致
（先逐项冒泡换位，再按行号升序取反），两条主定理仍只有
`[propext, Quot.sound]`。边界：端到端 `canonicalize` refinement 仍未证，整条规则
序列的可复算对拍仍在 Rust 侧 `adjacent_swap_rules_realize_signed_permutation`。

`TritFormal.WSPGaugeRuleNet` 再把序列抬到事务层：`candidateRules` 把
`candidateSwaps` / `candidateNegs` 包成真实 `GaugeRule` 列表，
`fold_swapAdjacentRowAt_prefix` / `fold_negateRowAt_prefix` 证连续规则只把目标层
换成 `Layer.applySwaps` / `Layer.applyNegs`，后缀仍可分解为「下一层 + 余层」；
精确版 `fold_swapAdjacentRowAt_prefix_exact` / `fold_negateRowAt_prefix_exact` 同时
给出下一层的 `Layer.applyColSwaps` / `Layer.applyColNegs`，余层完全不变。
`candidateRules_apply_target` 证若 `net.layers` 在 `pre` 之后是目标层 `l` 和下一层
`L1`，执行完整规则列表后第 `pre.length` 层就是 `candidateLayer l index`；
`candidateRules_apply_next` 进一步证下一层就是 `candidateNextLayer L1 l index`
（先按 `candidateSwaps` 换列，再按 `candidateNegs` 取反）。这直接对应 Rust
`adjacent_swap_rules_realize_signed_permutation` 的逐层对拍；主定理仍只有
`[propext, Quot.sound]`，端到端 `canonicalize` refinement 仍未证。

`TritFormal.WSPGaugeRuleSafe` 补上这条规则列表的 **`Safe` 前提**：`Shape l L1` 要求
目标层 `l` 的 `w` / `b` 与 `rows` 等长、下一层每个行长度都等于 `l.rows`；
`shape_swap` / `shape_negate` 证形状在单条换位 / 取反后保持，`swapRule_safe` /
`negateRule_safe` 把单条规则落到 `GaugeRule.Safe`。`RulesSafeL` 是逐条推进层表的
安全谓词，`swapRules_safeL` / `negRules_safeL` 证整段序列安全，`fold_swap_shape`
给出换位折叠后的下一层形状，`rulesSafeL_append_intro` 拼接两段，
`candidateRules_safeL` 合成完整候选规则列表的安全。最后 `rulesSafeL_forward_eq` /
`candidateRules_forward_eq` 接 `GaugeRule.forward_eq`：安全序列执行后整网前向输出
逐位不变；`candidateRules_apply_target_and_forward_eq` 再把目标层 =
`candidateLayer` 与前向不变合成一条结论（另需 `l.s` 与 `rows` 等长）。这些定理仍
只有 `[propext, Quot.sound]`，无 `Classical.choice`。

可执行部分（`unrank` / `permAt` / `maskBits` / `signedCandidate`）的公理面仍是
`[propext, Quot.sound]`；满射的存在性证明走 core `List.erase` 的长度定理，带
`Classical.choice`，`signedCandidate_surjective` / `signedCandidate_bijective`
继承同一公理面，只影响覆盖性计数，不影响反排名与掩码计算本身。Rust 侧有七个
锚点：`factoradic_unrank_is_strictly_lexicographic` 在 `0..=8` 行穷举全部编号，
断言 `permutation_at` 严格递增且 `next_permutation` 正好走到下一个；
`factoradic_rank_round_trips_at_small_sizes` 在同一范围断言 rank 往返；
`mask_bits_enumerates_all_masks_recursively` 在 `0..=12` 行用独立递归构造复算
`allMasks`；`signed_candidate_index_round_trips_at_small_sizes` 在 `0..=6` 行由
`permutation_rank` 与掩码重建 `rank · 2^n + mask == index`；
`signed_permutation_cursor_matches_index_at_seven_rows` 在 `0..=7` 行边枚举边比对
生产游标与 `signed_permutation_at`，不物化 7 行 `645_120` 个候选；
`candidate_layer_gather_matches_production_transform` 在 3/4/5 行层上用
`perm` / `signs` 独立物化候选层，与生产 `signed_permutation_layer` 逐位对拍。

`TritFormal.WSPCanonicalKey` 把 `gauge::canonicalize` 逐层过滤用的那条论证抬成定理：
`KeyLt` 是与 Rust `Vec<i64>::cmp` 同序的字典序，`KeyLt.append_of_length_eq` 证等长前缀
严格更小 ⇒ 拼上任意后缀仍严格更小，`layer_filter_excludes_candidate` 用真实 `Layer`
的层键骨架实例化“层键更大的候选不可能成为全局最小元”，`KeyLt.append_same_left` 证
层键相等时先后由后缀决定（并列候选必须全部保留），`equal_length_is_necessary` 用反例
说明等长前提不能去掉。等长前提本身也已证：`KeyLengthShape` 加四条 `*_keyShape`
（换位 / 取反保行长之和与偏置长度），`exists_argmin` 证非空等长候选表必有 argmin，
`levelwise_argmin_not_beaten` 把结论沿层数归纳到整条 DFS 链。
`ChoicesOf` / `LayerwiseArgmin` 把“任意一条完整路径”与“逐层 argmin”分开定义，
`layerwise_argmin_is_global_min` 证逐层 argmin 的拼接不被任意完整路径严格击败，
`exists_layerwise_argmin` / `exists_global_minimum` 证这一前提对任意非空等长层栈
都可构造——抽象搜索层的“逐层 argmin = 全局最小”已经闭合。
`layerKey_row_decomp` + `first_row_filter_excludes_candidate` 把同一序论证下推到首行：
同层同形状、首行行键严格更大的候选整条层键也严格更大，这就是 Rust 预筛
（按首行行号 × 符号位查表）的依据。公理面无 `Classical.choice`；新增全局最小性
为 `[propext, Quot.sound]`。边界：这不是 Rust `canonicalize` 的端到端 refinement
定理；`layer_key` 的 `scale` / `bias_f32` / `resid` 段不在模型内，兄弟去重与层内
下界已由 `dedupBySub_lower_bound` / `exists_layer_lower_bound` 覆盖，但 `search`
的具体状态转移、`layer_choices` 的代价映射与首行预筛实现仍由 Rust 锚点盯着。
`TritFormal.WSPLogicXor` 是第二个 L-C/L-D 案例：`WSP.lean` 的 `xorNet`（2-bit parity）
在四个布尔输入上 = 2 状态 DFA，并带 hidden→state 与 2 单元 × 三值干预锚点。
它是独立夹具，不是 `benchmarks/wsp-internal-logic` 的编译 parity 网络。

`TritFormal.WSPLogicCompile` 把 `benchmarks/wsp-internal-logic/src/compile.rs::compile`
照进 Lean，并用它求值 benchmark 自己的 `parity` / `mod3` 程序（`max_len = 3`）：
两条 L-C、两条逐层状态轨迹、两条承重干预。本模块只固定这两条夹具；任意良构 DFA /
任意 `max_len` 由 `TritFormal.WSPLogicCompileAny` 覆盖（见下）。
同一模块还把 `Dfa.WF` 的来源接到 `dfa.rs::from_accepts`：`prefixDfa` 是前缀树
`pre` + `dead` 的 Lean 模型，`prefixDfa_delta_bound` / `fromAccepts_wf` 证明
`from_accepts len accepts` 的转移目标全在 `pre.length + 1` 内、起始状态在界内；
这是模型级来源，不是 Rust 源码级 refinement。同一节还证表读数精确性：
`prefixDfa_delta_getD` 展开单行转移，`prefixDfa_accept_getD` / `fromAccepts_accept`
把 `accept[prefixIndex pre w]` 化成 `accepts w`，`idxOf_lt_length_of_mem` 用
choice-free 的 `List.findIdx_lt_length_of_exists` 避开 `List.idxOf_lt_length_iff` 的
`Classical.choice`。表读数再接到整串 `run`：`fromAccepts_step_eq` 给单步状态，
`fromAccepts_foldl_eq` 沿后缀归纳，`fromAccepts_run_eq` 证明声明域
`allWords maxLen` 上 `(fromAccepts maxLen accepts).run w = accepts w`；仍是模型级，
不是 Rust `HashMap` 源码级 refinement，也不覆盖域外输入。域外另有负结果
`fromAccepts_run_outside_counterexample`：`maxLen=0` 的 `[True]` 落 `dead`，`run`
与 `acceptsAll` 相反。`fromAccepts_program_exists` 把逐点等式抬成 L-C 存在形式：
任意接受谓词都存在一个良构显式 DFA 程序，在 `allWords maxLen` 上逐串相等。

`TritFormal.WSPLogicCompileReadout` 给任意长度桥备好逐行读数与支撑集计数：
`Layer.act_getD`、`preAct_mkLayer` 把展开式层的第 `i` 行化到 `range cols` 上的
点积和；`sum_range_support` 再把只在支撑集上非零的和化到支撑集。它是工具，
不是桥本身：`compile` 的 OR 行仍要按 `sourcesFor` 做符号计数，这部分尚未成定理。

`TritFormal.WSPLogicCompileAny` 把 `compile` 从固定夹具推到任意良构 DFA / 任意
`max_len`：`compile_layers_eq` 把层表拆成 `init :: 每步 [AND, OR] ++ out`；
`compileInit_act` / `compileAnd_act` / `compileOr_act` 逐层证不变式
`compileLane d maxLen q w = DFA 状态 q 的 one-hot ++ encode3 ++ 常量`；
`compile_steps_lane` 对任意 `n ≤ max_len` 给出走前 `n` 步后的精确 lane，
`compile_forward_eq` 证整网输出 = `[d.run (w.take maxLen)]`，`compile_run_eq`
给出布尔读数，`compile_LC_program_exists` 把声明域 `allWords maxLen` 上的 L-C
抬成存在显式 DFA `P`。L-D 由三段组成：`compile_steps_lane_read` 可读任意前缀轨迹；
`compile_suffix_lane` / `compile_suffix_forward` 证在任意 `start ≤ max_len` 处把状态
重置为任意 `q` 后，剩余层输出 = 显式 `runFrom q` 在剩余串上的判决（可干预、可承重）。
负结果 `compile_ignores_suffix` 登记长度边界：`max_len ≤ w.length` 时追加后缀不改变
输出，因此 `compile` 只覆盖前 `max_len` 个符号，不是任意长度 DFA。
`compile_zero_init_cols` 另钉住 `max_len=0` 的模型/实现分界：Lean 模型仍构造 0 列层，
Rust `Layer::new` 拒绝零列，故实现侧权重检查从 `max_len=1` 起。
仍是 `compile` 模型层，不是 Rust `HashMap` 源码级 refinement。

`TritFormal.WSPLogicCompileExtract` 补反方向：`readStart` / `readAccept` / `readTarget`
只读 `compileInit` / `compileOr` / `compileOut` 的权重，`readDfa` 拼回起点、接受集和
`k` 行转移表；`readDfa_compile` 证明读回结果 = 源 `d` 的**归一化版本**（缺失
`delta` 项补成 `step3 q 0/1`，因为 `Dfa.WF` 不要求 `delta.length = accept.length`），
`readDfa_wf` / `readDfa_run_eq` 证良构与任意二值串上的 `run` 等价，`extractDfa` 是
只给 `d` / `maxLen` 的入口；若 `d.delta` 已显式给满 `k` 行，
`extractDfa_compile_exact` 进一步给 `extractDfa d maxLen = d`。边界：`k` 由
`d.accept.length` 传入，不由层表形状反推；`maxLen=0` 时实际 `compile` 没有 OR 层，
`extractDfa d 0` 读的是分解出的 `compileOr` 子层，不是实际 `Net` 权重（Rust
`Layer::new` 也拒绝零列）。
这是层表 API 的读回，不是任意 `Net` 自动识别 `k` / `maxLen` 的整网 `extract`。

`TritFormal.WSPLogicCell` 补上另一条执行路径：`compile_cell` 的单步 cell 与
`recurrent::run` 的同一组权重复用。`parityCell_step` / `mod3Cell_step` 证单步
`(q,a)` 转移，`parityCell_trace` / `mod3Cell_trace` 证 3 步串行轨迹 = DFA 状态
one-hot，`*Cell_accept_eq_lang` 接到参考语言；`*Cell_trace_eq_compile4` 把
cell ↔ 展开式 `compile` 的固定桥从 3 步推到 4 步；`runCellVals_eq` /
`*Cell_run_any` 另证任意合法符号序列的任意长度轨迹。仍只覆盖 `parity`/`mod3`。

`TritFormal.WSPLogicCellWords` 把 `encode3` 拆成 `symbolsOf` + `symBits`，并证
`runCellTrace` 的任意长度轨迹 = `stepVals` 的 DFA 状态序列；`parityCell_trace_any` /
`mod3Cell_trace_any` 对 `w` 与 `n` 都任意成立。它补的是实际编码串这一侧，
仍不是任意 DFA/cell 的通用正确性，也不是 Rust refinement。

`TritFormal.WSPLogicCellAccept` 再把实际接受接到最后状态：`runCellAccept` 的任意
`n+1` 步等于最终 one-hot 状态的 `acceptsState`；**任意三值输入**（含 `Unknown`）时，
`parityCell_accept_any` / `mod3Cell_accept_any` 等于显式 DFA 在 `w.take (n+1)`
上的 `run`。这一步靠两 DFA 的 `delta` 在 `False` 上自环；对 `False` 目标非自环的
一般 DFA，`Unknown` 仍不等价（负结果 `nonSelfFalseDfa_unknown_ne` 给单步反例，
`nonSelfFalseDfa_unknown_run_ne` 给任意 `n > 0` 个 `Unknown` 的整串族）。
仍只覆盖两个 DFA。

`TritFormal.WSPLogicCellAny` 把 `compile_cell` 的单步正确性从 parity/mod3 推广到**任意 DFA**：
`cell_step_any` 对任意 d、`q < accept.length`、`a < 3` 证
`Net.forward (compileCell d) (cellInput ...) = stateBits ... (d.step3 q a)`。证明链
`cellL1_sum` / `cellL2_sum` 改用 `Nat.div_lt_iff_lt_mul`、自定义 `hasTarget` 与支撑集计数，
公理面 `[propext, Quot.sound]`，无 `Classical.choice`、无 `sorry`。单步无条件；
任意长度轨迹由 `runCellSymbols_any` / `runCellTrace_any` 在 **状态数非空 + 状态闭合**
前提下给出（初始状态固定 0；任意合法 `Fin 3` 序列、实际 `encode3` 串）；
`runCellAccept_any` 把
`runCellAccept d w (n+1)` 接到 `d.run (w.take (n+1))`（另需 `d.start = 0` 与 `hstep`），
`runCellAccept_any_binary` 在二值 `w` 上去掉 `hstep` 并对 `d.start = 0` 的 DFA 成立，
`runCellAccept_any_selfFalse` 用 `delta[q][0] = q` 覆盖 parity/mod3 与所有 `False`
分支自环的 DFA（含 `Unknown`），同样需 `d.start = 0`。
轨迹结构还补了 L-D 的两条结构定理：`stepVals_append` / `runCellSymbols_append` 把状态
序列与 cell 轨迹按前缀切开，后缀从前缀末状态继续；`runCellSymbols_intervene` 证中间
状态可干预——重置为任意 `q` 的 one-hot 后，前缀不变、后缀 = 从 `q` 出发的 DFA 状态
序列。轨迹长度与编码也钉住：`runCellTrace_length` = `maxLen`，
`runCellSymbols_length` / `stepVals_length` / `runCellVals_length` = 符号数，
`stateBits_inj` 证界内不同状态的 one-hot 不同。仍是 `compileCell` 模型层，不是 Rust refinement。仍不是无条件 L-C，也不是
Rust refinement。
0 步已单独补桥：`runCellAccept_zero` 读 `stateBits d.accept.length 0`；
`Dfa.WF` + `d.start = 0` 时 `runCellAccept_zero_eq_run` 给出
`runCellAccept d w 0 = d.run (w.take 0)`，`acceptingStartDfa_zero` 是具体实例；
`runCellAccept_zero_normalized` 对任意状态数非空的 `d` 改接
`{ d with start := 0 }.run`。`runCellAccept_start_irrel` 另证 cell 侧接受完全不读
`d.start`，与 Rust 忽略 `Dfa.start` 一致。
这条对齐 Rust `initial_state(k)` 固定状态 0。`runCellTrace` 已固定从状态 0 初始化，与 Rust `initial_state(k)` 一致；
`n+1` 接受桥仍带 `d.start = 0`，因为显式 `Dfa.run` 从 `d.start` 起步。

状态闭合已从假设抬成 `Dfa.WF`（`start` 界内 + 每个状态两个 `delta` 目标界内），
`Dfa.step3_lt_of_wf` 直接把任意三符号的 `step3` 拉回界内，`parityDfa_wf` /
`mod3Dfa_wf` 证明两个既有夹具确实良构。良构版接受桥
`runCellAccept_any_binary_wf`（二值输入，无需 `hstep`）、
`runCellAccept_any_selfFalse_wf`（`delta[q][0] = q`，覆盖 `Unknown`）与
`runCellAccept_any_wf`（需显式 `hstep`）已消掉 `hstart`/`hcl`，但均需 `d.start = 0`；三个桥都仍是
`n+1` 步（至少 1 步）；0 步由 `runCellAccept_zero` / `runCellAccept_zero_eq_run`
（`d.start = 0`）桥到 `d.run []`，不是 Rust `compile_cell` 的 refinement。
起点归一化版 `runCellAccept_any_binary_wf_normalized` /
`runCellAccept_any_wf_normalized` / `runCellAccept_any_selfFalse_wf_normalized`
把目标改成 `{ d with start := 0 }.run (w.take (n+1))`，任意良构 `d` 不再需要原
`d.start = 0`；`Dfa.wf_setStart0` 保证改起点后仍良构。
`cell_LC_program_exists` 把 0 步与 `n+1` 步归一化桥合并成 L-C 存在形式：对任意
良构 `d`，同一个 `P = { d with start := 0 }` 对全部 `max_len`（含 `0`）和全部二值
`w` 满足 `runCellAccept d w m = P.run (w.take m)`。三值版由
`cell_LC_program_exists_selfFalse`（`delta[q][0] = q`）与
`cell_LC_program_exists_hstep`（显式 `hstep`）覆盖含 `Unknown` 的任意输入。
三值一般 DFA 的 `False` 非自环情形有单步负结果
`nonSelfFalseDfa_unknown_ne` 与任意 `n > 0` 的整串族
`nonSelfFalseDfa_unknown_run_ne`（`nonSelfFalseDfa_unknown_run3_ne` 是 `n = 3` 特例）。

`TritFormal.WSPLogicCellRefine` 新加一条**固定夹具的权重逐位锚点**：
`genericDfa` 是 4 状态、每目标 2 源的手写 DFA，`cellWeights` 按
`rows, cols, 行主序权重, 偏置` 平铺 `compileCell` 的两层；`genericCellWeights` 用
`decide` 证出 176 个整数与 Rust `compile_cell` 在同一夹具上的输出逐位相等，
Rust 端 `wsp_weights.rs` 断言同一串。它把「模型同构造」升级成「固定夹具逐位相等」，
但仍不是任意 DFA/任意 `max_len` 的 refinement 定理；`Layer.s` 不入锚点，因为它
不参与三值行为（`Layer.act_scale_indep`）。

`TritFormal.WSPAuditVectors` 是生成物（`lean_vectors.rs --audit`，由
`scripts/wsp_lean_align.py` 比对）：主库审计日志的 `canonical(entry,false)` 字节
与链值，逐字节钉住 `audit.rs::chain_of`。
-/
