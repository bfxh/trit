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
import TritFormal.WspVectors
import TritFormal.Balanced
import TritFormal.BalancedCodec
import TritFormal.BalancedString
import TritFormal.IrCert
import TritFormal.ProveCert
import TritFormal.ModNCert
import TritFormal.WitnessCert
import TritFormal.IrSemantics
import TritFormal.IrFold
import TritFormal.IrCse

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
└── TritFormal.BalancedString  字符解析 / 空串 / 非法字符 / i64 溢出
```
-/

