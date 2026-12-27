# trit-formal 模块图

从 `lean/TritFormal.lean` 的模块文档拆出的核心模块清单；
完整导入列表以该文件的显式 `import` 为准。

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
