# Aeneas 局部模型 / TritFormal HeapVec：显式精化接口与假设清单

日期：2026-12-24

## 1. 本轮新增内容与结论边界

- 在 [ExtractInvariants.lean](compiler-aeneas-proof/ExtractInvariants.lean) 中补齐 `TriVec` 构造与修改操作在 `TriFormal.HeapVec` 层的三项不变式保持证明：字数公式（`WellFormed`）、尾部清零（`TailZero`）和逐位互斥（`Disjoint`）：
  - 构造：`heapTryFromBinary`（`try_from_binary`）、`heapFromBools`（`from_bools`）、`heapFromTernary`（`from_ternary`）。
  - 修改：提升 `andAssign`/`orAssign` 分派层到 `WellFormed`/`TailZero`/`Disjoint`，并提供 `setAt`/`trySet`/`not`/`andAssign`/`orAssign` 的统一保持定理 `*_preserves_all`。
- 定义 `TriPlane.HeapVec.Disjoint`，证明它与 `Packed.WellFormed` + `TailZero` 的桥接关系，并补上 Aeneas 局部 `TriVec` 到 `HeapVec` 的映射 `localToHeapVec`、有效性接口 `PackedTriVecInterface` 以及 `interface_heap_invariants`（同时给出 `WellFormed ∧ TailZero ∧ Disjoint`）。
- 补上 `replace_unknowns` 的独立不变式定理 `replaceUnknownsHeap_*`（不依赖 `withNormUnknowns` 内部调用）。
- 补上 `from_binary` panic 包装的抽象结果模型与定理（`ConstructOutcome` / `heapFromBinary_*`），以及 `&mut self` 写回时序模型（`MutOutcome`、`HeapOp`、`SafeOp`、`mutTrySet`/`mutSet`/`mutNot`/`mutAndAssign`/`mutOrAssign`、`seqOp`/`runOps` 与保持定理）。
- **单操作机械化试点（`try_from_binary`）**：新增 [ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean) 与 [ExtractBulkProof.lean](compiler-aeneas-proof/ExtractBulkProof.lean)。在探测提取模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 中，把两个标准库外部公理 `alloc.vec.Vec.truncate`、`core.slice.Slice.last_mut` 替换为手写具体定义 `vecTruncate`、`sliceLastMut`（无剩余公理声明），并证明 `ExtractBulkProof.try_from_binary_refines`：对任意 `ones len`，存在结果 `out` 使 `extract_bulk_test.TriVec.try_from_binary ones len = ok out` 且 `convResult out = heapTryFromBinary (localWords ones.val) len.val`；另证 `try_from_binary_construct_wrapper` 与 `ConstructOutcome`/`heapFromBinary` 的返回/panic 包装一致。详见 4.6 节（[里程碑数据](compiler-bulk-refinement-milestone.json)）。该试点只覆盖 `try_from_binary` 一个操作；`try_from_binary` 是构造器（无 `&mut self`），因此 `MutOutcome`/`mut*` 写回封装对它不适用。
- **单操作机械化试点（`from_bools`）**：新增 [ExtractBulkFromBools.lean](compiler-aeneas-proof/ExtractBulkFromBools.lean)，在同一简化夹具生成模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 的已验证具体副本上证明 `ExtractBulkFromBools.from_bools_refines`：对任意 `bits : Slice Bool`，存在 `v` 使 `extract_bulk_test.TriVec.from_bools bits = ok v` 且 `convTriVec v = heapFromBools bits.val`。证明覆盖 `from_elem_global` 生成零字向量、`Slice.iter`/`enumerate` 迭代状态、`Vec.index_mut` 读改写回、位掩码 OR 写回及循环归纳（见 4.7 节与 [里程碑数据](compiler-bulk-from-bools-milestone.json)）。该路径没有使用探测模型中的两条外部公理；`from_bools` 是不可失败的构造器（无 `&mut self`，始终返回 `ok v`），因此没有错误/panic 分支，也不涉及 `MutOutcome`/`mut*` 写回封装。
- **单操作机械化试点（`from_ternary`）**：新增简化夹具 [compiler-bulk-ternary-aeneas-probe.rs](compiler-bulk-ternary-aeneas-probe.rs)（含 `Ternary { False, Unknown, True }` 与 `from_ternary` 逻辑）、原始提取 [compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean)（唯一外部公理 `core.option.Option.get_or_insert_with`）、具体副本 [ExtractBulkTernaryConcrete.lean](compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean)（以手写 `optionGetOrInsertWith` 替换该公理，无剩余 `axiom` 声明）与 [ExtractBulkFromTernary.lean](compiler-aeneas-proof/ExtractBulkFromTernary.lean)。证明 `ExtractBulkFromTernary.from_ternary_refines`：对任意 `values : Slice Ternary`，存在 `v : extract_bulk_ternary.TriVec` 使 `extract_bulk_ternary.TriVec.from_ternary values = ok v` 且 `convTernaryTriVec v = heapFromTernary (values.val.map convTernary)`；覆盖 `get_or_insert_with` 惰性分配未知平面、真/假/未知三种分支的位写回、前缀字模型和循环归纳（见 4.8 节与 [里程碑数据](compiler-bulk-from-ternary-milestone.json)）。`from_ternary` 是恒返回 `ok v` 的不可失败构造器，无 panic/错误分支，也无 `&mut self`，不涉及 `MutOutcome`/`mut*` 封装。
- **单操作机械化试点（`set`/`try_set`）**：新增含 `Ternary`、`try_set` 与 `set` 的简化夹具 [compiler-bulk-set-aeneas-probe.rs](compiler-bulk-set-aeneas-probe.rs) 及原始提取 [compiler-bulk-set-aeneas-probe.lean](compiler-bulk-set-aeneas-probe.lean)（3 条外部公理：`core.option.Option.get_or_insert_with`、`core.result.Result.unwrap_or_else`、`core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all`）。新增 [ExtractBulkSetConcrete.lean](compiler-aeneas-proof/ExtractBulkSetConcrete.lean)（SHA-256 `fd2e714b…`），以手写 `optionGetOrInsertWith`、`resultUnwrapOrElse`、`sliceIterAllModel` 替换这三条公理且无剩余 `axiom` 声明；在 [ExtractBulkSetHelpers.lean](compiler-aeneas-proof/ExtractBulkSetHelpers.lean) 与 [ExtractBulkFromSet.lean](compiler-aeneas-proof/ExtractBulkFromSet.lean) 中证明 `try_set_refines`：对满足 `SetLocalInv self` 的本地 `TriVec`，存在 `(r,self1)` 使 `try_set self i value = ok (r,self1)`，且 `r = .Ok ()` 时 `convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value)`、`HeapVec.trySet = some`、`mutTrySet = .ok`；`r = .Err e` 时 `convSetTriVec self1 = convSetTriVec self`、`convSetError e = indexOutOfRange`、`HeapVec.trySet = none`、`mutTrySet = .fail`。另证 `set_refines_lt`（成功写回、`mutSet = .ok`）与 `set_refines_ge`（提取结果为 `fail .panic`、`mutSet = .panicked ... indexOutOfRange`）。详见 4.9 节与 [里程碑数据](compiler-bulk-from-set-milestone.json)。
- **单操作机械化试点（`not`）**：新增含本地 `last_mask`/`mask_of` 与 `TriVec::not` 的简化夹具 [compiler-bulk-not-aeneas-probe.rs](compiler-bulk-not-aeneas-probe.rs) 及原始提取 [compiler-bulk-not-aeneas-probe.lean](compiler-bulk-not-aeneas-probe.lean)（2 条外部公理：`core.option.Option.as_ref`、`core.option.Option.map_or`）。原始提取在当前 Aeneas Lean prelude 上**不能通过类型检查**（[日志](compiler-bulk-not-raw-typecheck.log)）：生成的 `IteratorMut` trait impl 把返回三元组的 `IteratorIterMut.next` 装进只接受二元组的 prelude `Iterator.next`，循环体也从 `IteratorEnumerate.next` 解构三元组。具体副本 [ExtractBulkNotConcrete.lean](compiler-aeneas-proof/ExtractBulkNotConcrete.lean)（SHA-256 `4ff9bbac…`）移除不合法 impl 块，并用手写兼容适配器 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 替代循环和起始调用，同时以 `optionAsRef`/`optionMapOr` 替换 2 条 Option 公理，无剩余 `axiom` 声明。在 [ExtractBulkNotHelpers.lean](compiler-aeneas-proof/ExtractBulkNotHelpers.lean) 与 [ExtractBulkFromNot.lean](compiler-aeneas-proof/ExtractBulkFromNot.lean) 中证明 `ExtractBulkFromNot.not_refines`：对满足 `NotLocalInv self` 的本地 `TriVec`，存在 `self1` 使 `extract_bulk_not.TriVec.not self = ok self1`、`convNotTriVec self1 = (convNotTriVec self).not`，且既有纯函数封装 `mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)`。该试点的适配器是显式兼容模型，**不是**对原始 Aeneas 生成代码类型正确性或 Aeneas/Charon 语义的证明；详见 4.10 节与 [里程碑数据](compiler-bulk-from-not-milestone.json)。
- **单操作机械化试点（`and_assign`/`or_assign`）**：新增含本地 `Algebra`、`ShapeError`、`check_shape`、`replace_unknowns`、`last_mask`/`mask_of` 与 `TriVec::and_assign`/`or_assign` 的简化夹具 [compiler-bulk-assign-aeneas-probe.rs](compiler-bulk-assign-aeneas-probe.rs) 及原始提取 [compiler-bulk-assign-aeneas-probe.lean](compiler-bulk-assign-aeneas-probe.lean)（[提取日志](compiler-bulk-assign-aeneas-probe.log)）。夹具把 `bulk.rs` 中 `let (o, x) = match alg { ... }` 改写成等价的逐分支赋值以避开 Aeneas 的 `Could not match the contexts` 翻译失败（逐分支写回 `self.ones[w]`/push，语义不变；这一改写是夹具层面的，不是翻译语义证明）。原始模型声明 4 条外部公理：`Iterator.all.default`（生成函数未引用）、`Option.as_ref`、`Option.map_or`、slice `Iter::all`。具体副本 [ExtractBulkAssignConcrete.lean](compiler-aeneas-proof/ExtractBulkAssignConcrete.lean)（SHA-256 `5bb58b79…`）移除未使用的 `Iterator.all.default` 声明，并用 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 替换另外三条公理，无剩余 `axiom` 声明。在 [ExtractBulkAssignHelpers.lean](compiler-aeneas-proof/ExtractBulkAssignHelpers.lean)、[ExtractBulkAssignAnd.lean](compiler-aeneas-proof/ExtractBulkAssignAnd.lean)、[ExtractBulkAssignOr.lean](compiler-aeneas-proof/ExtractBulkAssignOr.lean) 与 [ExtractBulkFromAssign.lean](compiler-aeneas-proof/ExtractBulkFromAssign.lean) 中证明：对满足 `AssignLocalInv self`/`AssignLocalInv other` 的本地 `TriVec`，等长时 `and_assign_refines_eq`/`or_assign_refines_eq` 给出 `ok (Ok (), self1)`、`convAssignTriVec self1 = HeapVec.andAssign/orAssign ...` 及 `mutAndAssign`/`mutOrAssign = MutOutcome.ok`；不等长时 `and_assign_shape_error`/`or_assign_shape_error` 给出 `ok (Err e, self)`、`convAssignShapeError e = {left, right}` 及 `.fail` 写回。三条手写 std 模型及 Aeneas std 定义不证明与真实 Rust `core`/`alloc` 等价；详见 4.11 节与 [里程碑数据](compiler-bulk-from-assign-milestone.json)。
- **单操作机械化试点（`replace_unknowns`）**：新增独立简化夹具 [compiler-bulk-replace-aeneas-probe.rs](compiler-bulk-replace-aeneas-probe.rs)（把 `bulk.rs` 中私有辅助 `fn replace_unknowns(&mut self, planes: Vec<u64>)` 提升为 `pub` 以便单独提取）及原始提取 [compiler-bulk-replace-aeneas-probe.lean](compiler-bulk-replace-aeneas-probe.lean)（[提取日志](compiler-bulk-replace-aeneas-probe.log)）。原始模型只声明 1 条外部公理：slice `Iter::all`。具体副本 [ExtractBulkReplaceConcrete.lean](compiler-aeneas-proof/ExtractBulkReplaceConcrete.lean)（SHA-256 `c321f1f2…`）以手写 `sliceIterAllAux`/`sliceIterAllModel` 替换该公理，无剩余 `axiom` 声明；在 [ExtractBulkFromReplace.lean](compiler-aeneas-proof/ExtractBulkFromReplace.lean)（SHA-256 `f4239cc5…`）中证明 `ExtractBulkFromReplace.replace_unknowns_refines`：对任意本地 `TriVec` 与 `planes`，存在 `self1` 使 `extract_bulk_replace.TriVec.replace_unknowns self planes = ok self1`、`self1.len = self.len`、`self1.ones = self.ones`，且 `convReplaceTriVec self1 = replaceUnknownsHeap (convReplaceTriVec self) (localWords planes.val)`（对上 `ExtractInvariants` 已有的 `HeapVec.replaceUnknownsHeap` 全零归一模型）。手写模型及 Aeneas std 定义未证明与真实 Rust `core`/`alloc` 等价；详见 4.12 节与 [里程碑数据](compiler-bulk-from-replace-milestone.json)。
- **读取/查询类机械化试点**：新增简化夹具 [compiler-bulk-query-aeneas-probe.rs](compiler-bulk-query-aeneas-probe.rs)（合并 `try_get`/`get`/`try_word`/`is_binary`/`to_bools`/`try_from_binary`/`from_binary`，`TriVecError` Display 为占位字符串）、原始提取 [compiler-bulk-query-aeneas-probe.lean](compiler-bulk-query-aeneas-probe.lean)（8 条外部公理：未用 `Iterator.all.default`、`Option.is_none_or`/`as_ref`/`map_or`、`Result.unwrap_or_else`、slice `Iter::all`、`Slice.last_mut`、`Vec.truncate`）及具体副本 [ExtractBulkQueryConcrete.lean](compiler-aeneas-proof/ExtractBulkQueryConcrete.lean)（删未用声明并替换其余 7 条，无剩余公理）。五个证明模块 [ExtractBulkQueryHelpers.lean](compiler-aeneas-proof/ExtractBulkQueryHelpers.lean)、[ExtractBulkQueryRead.lean](compiler-aeneas-proof/ExtractBulkQueryRead.lean)、[ExtractBulkQueryWord.lean](compiler-aeneas-proof/ExtractBulkQueryWord.lean)、[ExtractBulkQueryBool.lean](compiler-aeneas-proof/ExtractBulkQueryBool.lean)、[ExtractBulkQueryBinary.lean](compiler-aeneas-proof/ExtractBulkQueryBinary.lean)（聚合 [ExtractBulkFromQuery.lean](compiler-aeneas-proof/ExtractBulkFromQuery.lean)）证明 `try_get_refines`/`get_lt`/`get_ge_panic`、`try_word_refines`、`is_binary_refines`/`to_bools_refines`、`try_from_binary_refines`/`from_binary_refines`；前提为 `ReadLocalInv`（`ones` 字数、`unknowns` 等长、有效位 `toPacked.WellFormed`），取字/二值/解包另需 `TailZero`；`get`/`from_binary` panic 为抽象 `fail .panic`/`.panicked`。详见 4.13 节、A13、[里程碑数据](compiler-bulk-from-query-milestone.json)。
- **共享辅助模块整理**：新增 [ExtractBulkShared.lean](compiler-aeneas-proof/ExtractBulkShared.lean)，集中旧试点重复的掩码/移位/除法、`Vec`/切片/`Range`、`wordBv?*`、`u64_decide_zero_iff_bv`、clone/`from_elem_ok` 及通用 `sliceIterAllAux_unit_zero_generic`；12 个旧试点模块改为导入/`open ExtractBulkShared` 并删除重复定义与重复归纳，具体名相关 Option/Result/闭包包装保留本地。旧试点与 query 试点均在独立检查目录重编译并通过公理审计；详见 4.14 节、A14。
- **计数/平凡读取试点**：新增简化夹具 [compiler-bulk-count-aeneas-probe.rs](compiler-bulk-count-aeneas-probe.rs)（`len`/`is_empty`/`words`/`count_unknowns`；将原 `planes.iter().map(count_ones).sum()` 链改写为等价索引循环）及原始提取 [compiler-bulk-count-aeneas-probe.lean](compiler-bulk-count-aeneas-probe.lean)（2 条外部公理：`core.num.U64.count_ones`、`Option.as_ref`；原始类型检查 exit 0）。具体副本 [ExtractBulkCountConcrete.lean](compiler-aeneas-proof/ExtractBulkCountConcrete.lean) 以 `popcount64`/`count_ones` 与 `optionAsRef` 替换两公理且无剩余 `axiom`；[ExtractBulkCountHelpers.lean](compiler-aeneas-proof/ExtractBulkCountHelpers.lean) 与 [ExtractBulkFromCount.lean](compiler-aeneas-proof/ExtractBulkFromCount.lean) 证明 `len_refines`、`is_empty_refines`、`words_refines`、`count_unknowns_refines`（带直接 `countUnknowns ≤ Usize.max` 界版本及从 `WellFormed` + `len.val + 63 ≤ Usize.max` 推导界的 `count_unknowns_refines_of_wellFormed`）、`count_unknowns_refines_packed` / `count_unknowns_refines_packed_of_wellFormed`。详见 4.15 节、A15、[里程碑数据](compiler-bulk-from-count-milestone.json)。
- **查询试点边界收紧**：`ExtractBulkQueryHelpers.read_inv_of_heap_invariants` 证明 `ReadLocalInv self` 可从 `(convQueryTriVec self).WellFormed`、`Disjoint`、`TailZero` 推导；`ExtractBulkQueryBinary.from_binary_refines` 的 panic 分支已精确到 `heapFromBinary ... = .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length)`（不再只给 `convQueryError e`）。详见 4.13 节、A13。
- **读取入口与平面访问器试点**：新增简化夹具 [compiler-bulk-readers-aeneas-probe.rs](compiler-bulk-readers-aeneas-probe.rs)（`ones`/`unknowns`/`try_word`/`word`，`TriVecError` Display 占位；`unknowns` 将 `as_deref` 改写为 `match` + `Vec::as_slice` 适配）及原始提取 [compiler-bulk-readers-aeneas-probe.lean](compiler-bulk-readers-aeneas-probe.lean)（4 条外部公理：`Option.as_ref`/`map_or`、`Result.unwrap_or_else`、`alloc.vec.Vec.as_slice`；原始类型检查 exit 0）。具体副本 [ExtractBulkReadersConcrete.lean](compiler-aeneas-proof/ExtractBulkReadersConcrete.lean)（SHA-256 `8a533978…`）以 `optionAsRef`/`optionMapOr`/`resultUnwrapOrElse` 与 `Vec.as_slice := ok (Vec.deref v)` 替换 4 条公理，无剩余 `axiom`；[ExtractBulkFromReaders.lean](compiler-aeneas-proof/ExtractBulkFromReaders.lean) 证明 `reader_ones_refines`、`reader_unknowns_refines`、`reader_try_word_refines`、`reader_word_lt` 与 `reader_word_ge_panic`。详见 4.16 节、A16、[里程碑数据](compiler-bulk-from-readers-milestone.json)。
- **查询前提包装与不变式组合**：新增 [ExtractBulkQueryCorollaries.lean](compiler-aeneas-proof/ExtractBulkQueryCorollaries.lean)，提供直接以 `InvHeap (convQueryTriVec self)`（`WellFormed + TailZero + Disjoint`）为前提的读取包装定理（`try_get_refines_of_invHeap`、`try_word_refines_of_invHeap`、`is_binary_refines_of_invHeap`、`to_bools_refines_of_invHeap` 等），并与既有 `*_preserves_all`/构造器不变式组合出 `invHeap_setAt`/`trySet`/`not`/`andAssign`/`orAssign`/`heapFromBinary`/`heapFromBools`/`heapFromTernary` 以及 `try_get_refines_after_setAt`/`_not`/`_andAssign`/`_orAssign`/`_heapFromBinary`、`try_word_refines_after_setAt` 等组合定理。详见 4.17 节、A17、[里程碑数据](compiler-bulk-from-query-corollaries-milestone.json)。
- **本地修改后读取组合**：在 query 夹具补上真实 `bulk.rs` 修改 `replace_unknowns`，新增 [ExtractBulkQueryReplace.lean](compiler-aeneas-proof/ExtractBulkQueryReplace.lean)（`replace_unknowns_refines`）与 [ExtractBulkQueryMutRead.lean](compiler-aeneas-proof/ExtractBulkQueryMutRead.lean)（`invHeap_after_replace_unknowns` 及同一 `self1` 上 `try_get`/`try_word`/`is_binary`/`to_bools` 的 after-replace 组合定理）；这些定理不再依赖外部 `hconv` 桥接等式，但需 `InvHeap` 与平面长度/尾零/互斥条件。详见 4.18 节、A18、[里程碑数据](compiler-bulk-query-mutread-milestone.json)。
- **研究级路线启动（局部探针）**：新增研究路线分解 [compiler-research-roadmap.md](compiler-research-roadmap.md) 与机器可读缺口矩阵 [compiler-research-gap-matrix.json](compiler-research-gap-matrix.json)。包依赖方向新增 [ExtractPackedPackageConcrete.lean](compiler-aeneas-proof/ExtractPackedPackageConcrete.lean)（SHA-256 `5b2c1746…`）与 [ExtractPackedPackageProof.lean](compiler-aeneas-proof/ExtractPackedPackageProof.lean)（SHA-256 `a7368474…`），把原始 `compiler-aeneas-package.lean` 的 5 条公理（`count_ones`、`Option.map_or`、`trit_core.bulk.TriVec`、`ones`、`unknowns`）替换为 `extract_local` 结构/访问器与具体模型，无剩余 `axiom`，并证明 `carry_word_correct`、`packed_eq`/`entry_eq`、`entry_correct`（审计仅标准三公理）。内存/借用方向新增 [ResearchVecMemoryProbe.lean](compiler-aeneas-proof/ResearchVecMemoryProbe.lean)（SHA-256 `e1039b94…`），证明平坦堆/容量/视图/push/truncate/grow 与三状态 `Perm` 的局部性质；该探针不是 Stacked Borrows/Tree Borrows，也未接上 Aeneas Vec 实现。Aeneas/Charon 翻译语义与完整编译链仍未证明，详见 4.19、A19、B4–B6。
- **仍然未证明**：Aeneas 的 Rust→Lean 翻译语义、`Vec` 堆分配/容量/借用/别名/指针来源（含 Stacked Borrows）、实际 panic unwind/abort 运行时、完整 rustc/LLVM/硬件编译链端到端精化；试点中的 `vecTruncate`/`sliceLastMut`/`optionAsRef`/`optionMapOr`/`optionIsNoneOr`/`resultUnwrapOrElse`/`optionGetOrInsertWith`/`sliceIterAllModel`/`enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack`/`popcount64`/`Option.as_deref`/`DerefVec` 修正 以及 Aeneas std 定义（`from_elem_global`、`Slice.iter`、`enumerate`、`Vec.index_mut` 等）均未证明与真实 Rust `core`/`alloc` 实现等价；其余 `TriVec` 操作（如 `packed`/`entry`、`last_mask`/`mask_of` 独立入口及其他未列操作）仍未机械化；`len`/`is_empty`/`words`/`count_unknowns`、`get`/`try_get`/`try_word`/`word`/`ones`/`unknowns`/`is_binary`/`to_bools`、`replace_unknowns` 已按独立夹具/试点机械化；`and_assign`/`or_assign` 试点中的 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 及 Aeneas std 定义（`Vec.with_capacity`/`push`/`index_mut`、`Range` 迭代器、`Try` 分支等）同样未证明与真实 Rust 实现等价；`not` 试点的 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 兼容适配器只修复 raw 提取在本 prelude 上的类型不兼容，不证明其与 Aeneas 原意或 Rust 标准库一致。本轮没有用公理、占位或 `sorry` 把这些层冒充成已证。

## 2. 层次与文件地图

| 层 | 位置 | 内容 |
|---|---|---|
| 实际 Rust 源码 | `trit-separation/crates/trit-core/src/bulk.rs` | `TriVec { len, ones, unknowns }`、`try_from_binary`/`from_binary`、`try_get`/`get`/`try_word`、`is_binary`/`to_bools`、`from_bools`、`from_ternary`、`set`/`try_set`、`not`、`and_assign`/`or_assign`、`replace_unknowns`、`last_mask`/`mask_of` |
| 实际 Rust `packed` | `trit-separation/crates/trit-mdd/examples/mod3_parity.rs` | `carry_word`、`packed`、planes/parity 实现 |
| TritFormal `HeapVec` 层 | `trit-separation/lean/TritFormal/TriPlaneHeap*.lean`、`TriPlaneSetAt.lean` 等 | `WordVec`、`HeapVec`、`WellFormed`、`TailZero`、`setAt`/`trySet`/`not`/assign 模型与已有证明 |
| 本轮不变式补证 | [compiler-aeneas-proof/ExtractInvariants.lean](compiler-aeneas-proof/ExtractInvariants.lean) | 构造器 `HeapVec` 模型、分派层 assign 不变式、`Disjoint`、`PackedTriVecInterface`、`localToHeapVec` |
| Aeneas 局部模型 | [compiler-aeneas-proof/ExtractLocalConcrete.lean](compiler-aeneas-proof/ExtractLocalConcrete.lean) | `extract_local.TriVec`、具体化后的 `count_ones`/`Option.map_or`/`Option.as_deref`、生成的 `packed_loop`/`packed` |
| `carry_word`/`packed` 证明 | [compiler-aeneas-proof/ExtractLocalProof.lean](compiler-aeneas-proof/ExtractLocalProof.lean)、[compiler-aeneas-proof/ExtractPackedProof.lean](compiler-aeneas-proof/ExtractPackedProof.lean) | `carry_word_correct`、`packed_correct` |
| `len`/尾填充位证明 | [compiler-aeneas-proof/ExtractLenProof.lean](compiler-aeneas-proof/ExtractLenProof.lean) | `packedFold_eq_logicalFold`、`packed_correct_logical`、`logicalFold` |
| 单操作机械化试点（`try_from_binary`） | [compiler-aeneas-proof/ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean)、[compiler-aeneas-proof/ExtractBulkProof.lean](compiler-aeneas-proof/ExtractBulkProof.lean) | 替换 `Vec.truncate`/`Slice.last_mut` 两个 std 公理为具体定义；证明 `try_from_binary` 提取结果与 `heapTryFromBinary`/`heapFromBinary` 一致 |
| 单操作机械化试点（`from_bools`） | [compiler-aeneas-proof/ExtractBulkFromBools.lean](compiler-aeneas-proof/ExtractBulkFromBools.lean) | 证明 `from_bools` 提取结果（循环/迭代/`Vec.index_mut` 写回）与 `heapFromBools` 一致，恒返回 `ok v` |
| 单操作机械化试点（`from_ternary`） | [compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean](compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean)、[compiler-aeneas-proof/ExtractBulkFromTernary.lean](compiler-aeneas-proof/ExtractBulkFromTernary.lean) | 用 `optionGetOrInsertWith` 替换 `Option.get_or_insert_with` 公理；证明 `from_ternary`（`ones`/`unknowns` 懒分配与写回）与 `heapFromTernary` 一致 |
| `from_ternary` 夹具/原始提取 | `compiler-bulk-ternary-aeneas-probe.rs`、[compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean)、[compiler-bulk-ternary-aeneas-probe.log](compiler-bulk-ternary-aeneas-probe.log) | 含 `Ternary` 与 `from_ternary` 的简化片段及原始 Aeneas 输出（唯一外部公理为 `Option.get_or_insert_with`） |
| 单操作机械化试点（`set`/`try_set`） | [compiler-aeneas-proof/ExtractBulkSetConcrete.lean](compiler-aeneas-proof/ExtractBulkSetConcrete.lean)、[compiler-aeneas-proof/ExtractBulkSetHelpers.lean](compiler-aeneas-proof/ExtractBulkSetHelpers.lean)、[compiler-aeneas-proof/ExtractBulkFromSet.lean](compiler-aeneas-proof/ExtractBulkFromSet.lean) | 替换 `Option.get_or_insert_with`/`Result.unwrap_or_else`/slice `Iter::all` 三条外部公理；证明 `try_set`/`set` 与 `setAt`/`trySet`/`mutTrySet`/`mutSet` 一致 |
| `set`/`try_set` 夹具/原始提取 | `compiler-bulk-set-aeneas-probe.rs`、[compiler-bulk-set-aeneas-probe.lean](compiler-bulk-set-aeneas-probe.lean)、[compiler-bulk-set-aeneas-probe.log](compiler-bulk-set-aeneas-probe.log) | 含 `try_set`/`set` 与 `Ternary` 的简化片段及原始 Aeneas 输出（3 条外部公理） |
| 单操作机械化试点（`not`） | [compiler-aeneas-proof/ExtractBulkNotConcrete.lean](compiler-aeneas-proof/ExtractBulkNotConcrete.lean)、[compiler-aeneas-proof/ExtractBulkNotHelpers.lean](compiler-aeneas-proof/ExtractBulkNotHelpers.lean)、[compiler-aeneas-proof/ExtractBulkFromNot.lean](compiler-aeneas-proof/ExtractBulkFromNot.lean) | 替换 `Option.as_ref`/`Option.map_or` 两条外部公理，并移除 raw 提取中类型不合法的 `IteratorMut` impl、以手写 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 适配 `iter_mut().enumerate()`；证明 `not`（含掩码与未知平面）与 `HeapVec.not`/`mutNot` 一致 |
| `not` 夹具/原始提取 | `compiler-bulk-not-aeneas-probe.rs`、[compiler-bulk-not-aeneas-probe.lean](compiler-bulk-not-aeneas-probe.lean)、[compiler-bulk-not-aeneas-probe.log](compiler-bulk-not-aeneas-probe.log) | 含 `last_mask`/`mask_of`/`TriVec::not` 的简化片段及原始 Aeneas 输出（2 条外部公理；原始模型在本 prelude 上类型检查失败，见 [日志](compiler-bulk-not-raw-typecheck.log)） |
| 单操作机械化试点（`and_assign`/`or_assign`） | [compiler-aeneas-proof/ExtractBulkAssignConcrete.lean](compiler-aeneas-proof/ExtractBulkAssignConcrete.lean)、[compiler-aeneas-proof/ExtractBulkAssignHelpers.lean](compiler-aeneas-proof/ExtractBulkAssignHelpers.lean)、[compiler-aeneas-proof/ExtractBulkAssignAnd.lean](compiler-aeneas-proof/ExtractBulkAssignAnd.lean)、[compiler-aeneas-proof/ExtractBulkAssignOr.lean](compiler-aeneas-proof/ExtractBulkAssignOr.lean)、[compiler-aeneas-proof/ExtractBulkFromAssign.lean](compiler-aeneas-proof/ExtractBulkFromAssign.lean) | 移除未使用的 `Iterator.all.default` 公理，以 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 替换其余三条公理；证明 `and_assign`/`or_assign` 的分支、循环、`replace_unknowns` 归一及形状错误与 `HeapVec.andAssign`/`orAssign`、`mutAndAssign`/`mutOrAssign` 一致 |
| `and_assign`/`or_assign` 夹具/原始提取 | `compiler-bulk-assign-aeneas-probe.rs`、[compiler-bulk-assign-aeneas-probe.lean](compiler-bulk-assign-aeneas-probe.lean)、[compiler-bulk-assign-aeneas-probe.log](compiler-bulk-assign-aeneas-probe.log) | 含 `Algebra`/`ShapeError`/`and_assign`/`or_assign` 的简化片段及原始 Aeneas 输出（4 条外部公理；夹具为可翻译性做了等价分支改写） |
| 单操作机械化试点（`replace_unknowns`） | [compiler-aeneas-proof/ExtractBulkReplaceConcrete.lean](compiler-aeneas-proof/ExtractBulkReplaceConcrete.lean)、[compiler-aeneas-proof/ExtractBulkFromReplace.lean](compiler-aeneas-proof/ExtractBulkFromReplace.lean) | 以 `sliceIterAllAux`/`sliceIterAllModel` 替换 slice `Iter::all` 公理；证明独立 `replace_unknowns` 与 `HeapVec.replaceUnknownsHeap` 归一一致 |
| `replace_unknowns` 夹具/原始提取 | `compiler-bulk-replace-aeneas-probe.rs`、[compiler-bulk-replace-aeneas-probe.lean](compiler-bulk-replace-aeneas-probe.lean)、[compiler-bulk-replace-aeneas-probe.log](compiler-bulk-replace-aeneas-probe.log) | 将私有 `replace_unknowns` 提升为 `pub` 的独立简化片段及原始 Aeneas 输出（1 条 slice `Iter::all` 公理） |
| 试点夹具/原始提取 | `compiler-bulk-aeneas-probe.rs`、[compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean)、[compiler-bulk-aeneas-probe.log](compiler-bulk-aeneas-probe.log) | 与 `bulk.rs` 逻辑对应的简化片段及其原始 Aeneas 输出（其中两个 std 操作仍为公理） |

## 3. 显式精化接口（Lean 定义）

来自 [ExtractInvariants.lean](compiler-aeneas-proof/ExtractInvariants.lean)：

```lean
def localWords (ws : List Std.U64) : WordVec :=
  ws.map (fun w => w.bv)

def localToHeapVec (x : extract_local.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords (alloc.vec.Vec.deref x.ones).val,
    unknowns :=
      match unknownsSlice x with
      | none => none
      | some bs => some (localWords bs.val) }

structure PackedTriVecInterface (x : extract_local.TriVec) : Prop where
  words : x.ones.val.length = (x.len.val + 63) / 64
  unknownLen : match unknownsSlice x with
    | none => True
    | some bs => bs.val.length = x.ones.val.length
  disjoint : ∀ i (hi : i < x.ones.val.length),
    (x.ones.val[i] &&& ExtractPackedProof.wordAt (unknownsSlice x) i) = 0#u64
  tailOnes : ∀ p, x.len.val ≤ p →
    p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
    sliceBit (alloc.vec.Vec.deref x.ones) p = false
  tailUnknowns : ∀ p, x.len.val ≤ p →
    p < (alloc.vec.Vec.deref x.ones).val.length * 64 →
    unknownBit (unknownsSlice x) p = false
```

接口携带的 5 个显式前提：

1. **字数公式**：`ones` 切片字数恰为 `(len + 63) / 64 = wordCount len`。
2. **未知平面长度**：`unknowns = some bs` 时 `bs` 与 `ones` 等长；`none` 视为全零平面。
3. **逐字位平面互斥**：每个 64 位字 `ones[i] &&& unknown[i] = 0#u64`。
4. **尾部清零（ones）**：`len ≤ p < words * 64` 时，`sliceBit` 读出的第 `p` 位为 `false`。
5. **尾部清零（unknowns）**：同一区间内 `unknownBit` 为 `false`。

### HeapVec 层的逐位互斥定义与桥接

```lean
namespace TriPlane.HeapVec
def Disjoint (h : HeapVec) : Prop :=
  ∀ i, (h.onesBit i && h.unknownBit i) = false

theorem toPacked_wellFormed_of_disjoint (h : HeapVec) (hd : h.Disjoint) :
    h.toPacked.WellFormed
theorem disjoint_of_toPacked_wellFormed (h : HeapVec)
    (hwf : h.toPacked.WellFormed) (ht : h.TailZero) : h.Disjoint
```

### 接口定理

- `ExtractInvariants.interface_packed_correct`：`PackedTriVecInterface x` 推出
  `∃ r : Usize, extract_local.packed x = ok r ∧ r.val = logicalFold (Vec.deref x.ones) (unknownsSlice x) x.len.val`。
- `ExtractInvariants.interface_heap_wellFormed`、`interface_heap_tailZero`、`interface_heap_disjoint`：分别推出 `(localToHeapVec x).WellFormed`、`.TailZero`、`.Disjoint`。
- `ExtractInvariants.interface_heap_invariants`：三者合取。
- `ExtractInvariants.sliceBit_eq_heapBitAt` / `unknownBit_eq_heapBitAt` / `heapBitAt_localWords` / `localToHeapVec_onesBit` / `localToHeapVec_unknownBit`：局部 `Std.U64` 位读出与 `HeapVec` 的 `Word64` 位读出一致。

## 4. TriVec 构造/修改操作的不变式保持证明

### 4.1 构造操作（HeapVec 层）

| Rust 操作 | 模型定义 | `WellFormed`（字数公式） | `TailZero` | `Disjoint`（逐位互斥） |
|---|---|---|---|---|
| `try_from_binary` | `heapTryFromBinary`（`truncateAndMask` 截断并对末字应用 `lastMask`；不足返回 `planeTooSmall`） | `heapTryFromBinary_wellFormed`（对 `.ok h`） | `heapTryFromBinary_tailZero`（对 `.ok h`） | `heapTryFromBinary_disjoint`（对 `.ok h`） |
| `from_bools` | `heapFromBools` | `heapFromBools_wellFormed` | `heapFromBools_tailZero` | `heapFromBools_disjoint` |
| `from_ternary` | `heapFromTernary`（`unknowns` 按 `values.any (== .Unknown)` 归一） | `heapFromTernary_wellFormed` | `heapFromTernary_tailZero` | `heapFromTernary_disjoint` |

统一合取定理：`heapTryFromBinary_invariants`、`heapFromBools_invariants`、`heapFromTernary_invariants`。

### 4.2 修改操作（HeapVec 层）

| Rust 操作 | HeapVec 模型 | `WellFormed` | `TailZero` | `Disjoint` | 三项合取保持定理 |
|---|---|---|---|---|---|
| `set` / `try_set` | `setAt` / `trySet` | 已有 `setAt_wellFormed`、`trySet_wellFormed` | 已有 `setAt_tailZero`、`trySet_tailZero` | 新增 `setAt_disjoint`、`trySet_disjoint` | `setAt_preserves_all`、`trySet_preserves_all` |
| `not` | `not` | 已有 `not_wellFormed` | 已有 `not_tailZero` | 新增 `not_disjoint` | `not_preserves_all` |
| `and_assign`（Kleene/Lukasiewicz/Bochvar + binary） | `andAssign` → `andAssignBinary`/`andAssignK`/`andAssignB` | 已有分支证明 + 新增分派层 `andAssign_wellFormed` | 已有分支证明 + 新增分派层 `andAssign_tailZero` | 新增分支 `andAssign*_disjoint` 与分派层 `andAssign_disjoint` | `andAssign_preserves_all` |
| `or_assign`（同上） | `orAssign` → `orAssignBinary`/`orAssignK`/`orAssignB` | 已有分支证明 + 新增分派层 `orAssign_wellFormed` | 已有分支证明 + 新增分派层 `orAssign_tailZero` | 新增分支 `orAssign*_disjoint` 与分派层 `orAssign_disjoint` | `orAssign_preserves_all` |

`setAt_disjoint`/`trySet_disjoint` 通过 `toPacked_setAt`、`Packed.wellFormed_set`、`setAt_tailZero` 及 `disjoint_of_toPacked_wellFormed` 证明；`not_disjoint` 使用 `not_toPacked` 与 `Packed.wellFormed_not`；assign 使用各 `*_toPacked` 桥与 `Packed.wellFormed_andAssignRawK/B`、`wellFormed_orAssignRawK/B`，再配合对应 `TailZero` 得到。`setAt_preserves_all` 需要 `i < len`；`trySet_preserves_all` 仅对成功返回的 `some p` 结论。

内部 `normalizeUnknowns` 仍作为 `setAt`/assign 的写回归一化建模；`replace_unknowns` 本身另有独立定理（见 4.3）。

### 4.3 `replace_unknowns` 独立不变式定理

```lean
def replaceUnknownsHeap (h : HeapVec) (planes : WordVec) : HeapVec :=
  { h with unknowns := replaceUnknowns (some planes) }
```

- `replaceUnknownsHeap_unknownBit`：替换后任意位未知读出等于 `heapBitAt planes i`。
- `replaceUnknownsHeap_wellFormed`：`h.WellFormed` 且 `planes.length = wordCount h.len` 时结果 `WellFormed`。
- `replaceUnknownsHeap_tailZero`：`h.TailZero` 且 `planes` 在 `len` 之后为 0 时结果 `TailZero`。
- `replaceUnknownsHeap_disjoint`：`∀ i, (h.onesBit i && heapBitAt planes i) = false` 时结果 `Disjoint`。
- `replaceUnknownsHeap_preserves_all`：上述三项合取。
- `replaceUnknownsHeap_idempotent`：重复替换同一 `planes` 幂等。

### 4.4 `from_binary` panic 包装（抽象结果模型）

```lean
inductive ConstructOutcome (α : Type) where
  | returned (v : α)
  | panicked (e : TriVecError)

def heapFromBinary (ones : WordVec) (len : Nat) : ConstructOutcome HeapVec :=
  match heapTryFromBinary ones len with
  | .ok h => .returned h
  | .error e => .panicked e
```

- `heapFromBinary_returned_iff`：返回 `.returned h` 当且仅当 `heapTryFromBinary ones len = .ok h`。
- `heapFromBinary_panicked_iff`：`.panicked e` 当且仅当 `ones.length < wordCount len` 且 `e = planeTooSmall len (wordCount len) ones.length`。
- `heapFromBinary_returned_of_le` / `heapFromBinary_panicked_of_lt`：两分支的精确结果（成功分支的值是 `truncateAndMask ones len`）。
- `heapFromBinary_invariants`：`.returned h` 推出 `h.WellFormed ∧ h.TailZero ∧ h.Disjoint`。
- 边界：`.panicked` 是抽象返回值，不建模 Rust unwind/abort 运行时或在 panic 前部分写入的细节。

### 4.5 `&mut self` 写回时序（纯函数状态转换模型）

```lean
inductive MutOutcome where
  | ok (h : HeapVec)
  | fail (h : HeapVec)
  | panicked (h : HeapVec) (err : TriVecError)
abbrev HeapOp := HeapVec → MutOutcome
def InvHeap (h : HeapVec) : Prop := h.WellFormed ∧ h.TailZero ∧ h.Disjoint
def SafeOp (op : HeapOp) : Prop :=
  ∀ h, InvHeap h → match op h with
    | .ok h' => InvHeap h' | .fail h' => InvHeap h' | .panicked h' _ => InvHeap h'
```

- 原子操作：`mutTrySet`（越界 `.fail h`）、`mutSet`（越界 `.panicked h (indexOutOfRange ...)`）、`mutNot`、`mutAndAssign`（形状不符 `.fail h`）、`mutOrAssign`。
- 写回/不写回等式：`mutTrySet_ok`/`mutTrySet_fail`、`mutSet_ok`/`mutSet_panicked`、`mutAndAssign_ok`/`mutAndAssign_fail`、`mutOrAssign_ok`/`mutOrAssign_fail`。成功才返回新 `HeapVec`；早期错误/panic 返回原状态 `h`。
- 顺序组合：`seqOp` 仅在第一步 `.ok h'` 后才执行第二步（`seqOp_ok`）；`.fail`/`.panicked` 立即终止并保留该步状态（`seqOp_fail`/`seqOp_panicked`）。`runOps` 对应批量顺序执行（`runOps_cons_ok`/`_fail`/`_panicked`）。
- 保持定理：`mutNot_safe`、`mutTrySet_safe`、`mutSet_safe`、`mutAndAssign_safe`、`mutOrAssign_safe`、`safeOp_seq`、`safeOp_runOps`、`runOps_preserves`（任何结果状态下 `InvHeap` 成立；失败/panic 前的已成功写回保留在状态中）。
- 边界：这是纯函数写回时序模型，不是 Rust 借用检查器/Stacked Borrows/Tree Borrows 的语义；不建模别名、生命周期、`Vec` 容量/重分配、panic 展开或并发数据竞争。

### 4.6 单操作机械化试点：`try_from_binary`

试点范围是单个操作 `TriVec::try_from_binary`，使用简化夹具 [compiler-bulk-aeneas-probe.rs](compiler-bulk-aeneas-probe.rs)（函数体逻辑取自 `bulk.rs`）及其 Aeneas 生成模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean)。原始生成模型中的两条外部公理在 [ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean) 中被替换为具体定义：

| 外部公理 | 具体模型 | 内容 | 对应证明 |
|---|---|---|---|
| `alloc.vec.Vec.truncate` | `extract_bulk_test.vecTruncate` | `ok (Vec.from (v.val.take n.val) _)`，截断后仍满足 slice 上界 | `ExtractBulkProof.truncate_ok` |
| `core.slice.Slice.last_mut` | `extract_bulk_test.sliceLastMut` | `[]` 返回 `ok (none, fun _ => s)`；`x :: xs` 返回 `some (getLast)` 与把末元素替换为 `y` 的 setter，并保持 `Slice` 上界 | `ExtractBulkProof.last_mut_nil`、`ExtractBulkProof.last_mut_cons` |

[ExtractBulkProof.lean](compiler-aeneas-proof/ExtractBulkProof.lean) 定义提取值到 `HeapVec`/`TriVecError` 的转换并证明主精化定理：

```lean
def convError : extract_bulk_test.TriVecError → TriVecError
def convTriVec (x : extract_bulk_test.TriVec) : HeapVec
def convResult :
  core.result.Result extract_bulk_test.TriVec extract_bulk_test.TriVecError →
    Except TriVecError HeapVec

theorem try_from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out : core.result.Result extract_bulk_test.TriVec extract_bulk_test.TriVecError,
      extract_bulk_test.TriVec.try_from_binary ones len = ok out ∧
      convResult out = heapTryFromBinary (localWords ones.val) len.val

theorem try_from_binary_construct_wrapper (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out, extract_bulk_test.TriVec.try_from_binary ones len = ok out ∧
      (match convResult out with
        | .ok h => heapFromBinary (localWords ones.val) len.val = .returned h
        | .error e => heapFromBinary (localWords ones.val) len.val = .panicked e)
```

支撑该主定理的引理包括：

- `last_mask_refines`：对任意 `len : Usize`，存在 `z : U64` 使 `extract_bulk_test.last_mask len = ok z` 且 `z.bv = TriPlane.lastMask len.val`（覆盖 `len % 64 = 0` 与 `(1 <<< r) - 1` 两支）。
- `div_ceil64_eq`：`core.num.Usize.div_ceil len 64#usize = ok need` 且 `need.val = wordCount len.val`。
- `truncateAndMask_eq_localWords_setLast`：在 `wordCount len ≤ ones.length`、`z.bv = lastMask len`、`ones.take (wordCount len) = x :: xs` 时，`truncateAndMask (localWords ones) len` 等于把 `x :: xs` 末字更新为 `getLast &&& z` 后的 `localWords` 列表（覆盖 `truncateAndMask` 的末字掩码与 `last_mut` 写回）。

**范围与明确非声明**：

- 只证明了 `try_from_binary` 这一个操作在“两个 std 公理已被上述具体模型替换”的提取模型中，与 `HeapVec` 构造器 `heapTryFromBinary`（以及抽象 panic 包装 `heapFromBinary`）一致；没有证明 `vecTruncate`/`sliceLastMut` 与真实 Rust `core`/`alloc` 实现等价，也没有证明 Aeneas/Charon 的翻译语义。
- `try_from_binary` 是关联构造器，不带 `&mut self` 接收者，因此 4.5 节的 `MutOutcome`/`mut*` 写回包装对它**不适用**；本试点改证构造结果/错误与 `ConstructOutcome` 包装一致。
- 没有覆盖 `set`/`try_set`、`not`、`and_assign`/`or_assign`、`replace_unknowns` 等其他操作（`from_bools` 见 4.7 节，`from_ternary` 见 4.8 节，`set`/`try_set` 见 4.9 节，`not` 见 4.10 节，`and_assign`/`or_assign` 见 4.11 节，`replace_unknowns` 见 4.12 节）；没有建模 `Vec` 堆分配/容量/重分配、借用/别名/Stacked Borrows 或实际 panic unwind/abort 运行时。
- 原始探测模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 仍保留两个外部公理；只有检查副本 [ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean) 把这两个公理替换为具体定义。试点夹具是 `bulk.rs` 对应逻辑的简化副本，不是整个 crate 的提取。

### 4.7 单操作机械化试点：`from_bools`

[ExtractBulkFromBools.lean](compiler-aeneas-proof/ExtractBulkFromBools.lean) 在同一简化夹具生成模型及其已验证具体副本（[ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean)）上证明 `TriVec::from_bools` 的提取实现与 `heapFromBools` 一致。`from_bools` 路径不调用原始探测模型中的两条外部公理（`Vec.truncate`、`Slice.last_mut`），而是使用 Aeneas 的具体 std 定义 `from_elem_global`、`CloneU64`、`Slice.iter`、`Iterator.enumerate`/`IteratorEnumerate.next`、`Vec.index_mut` 等。

```lean
theorem from_bools_refines (bits : Slice Bool) :
    ∃ v : extract_bulk_test.TriVec,
      extract_bulk_test.TriVec.from_bools bits = ok v ∧
      convTriVec v = heapFromBools bits.val
```

这里 `v` 是 `{ len := Slice.len bits, ones := ones1, unknowns := none }`；定理说明提取函数恒返回 `ok v`，且经 `convTriVec` 后恰好等于 `HeapVec` 模型 `heapFromBools bits.val`。`from_bools` 是不可失败的构造器，没有错误/panic 分支；它也没有 `&mut self` 接收者，因此 4.5 节的 `MutOutcome`/`mut*` 写回封装不适用。

证明分解与支撑定理：

- **前置具体行为**：`div64_eq`（`i / 64#usize = ok q` 且 `q.val = i.val / 64`）；`mapM_with_length_CloneU64` / `list_clone_CloneU64`（`CloneU64` 的列表克隆返回原列表）；`from_elem_ok`（`alloc.vec.from_elem_global CloneU64 0#u64 n` 返回 `ok v` 且 `v.val = List.replicate n.val 0#u64`）；`vec_index_mut_eq`（在界内时 `Vec.index_mut (SliceIndexUsizeSlice U64) v i = ok (v.val[i.val], back)` 且每个 `y` 满足 `(back y).val = v.val.set i.val y`）。
- **前缀字模型**：定义
  ```lean
  def boolPrefixWord (bits : List Bool) (idx w : Nat) : Word64 :=
    pack (fun j : Fin 64 =>
      if w * 64 + j.val < idx then bits.getD (w * 64 + j.val) false else false)
  def boolPrefixVec (bits : List Bool) (idx : Nat) : List Std.U64 :=
    List.ofFn (fun w : Fin (wordCount bits.length) =>
      UScalar.mk (boolPrefixWord bits idx w.val))
  ```
  `boolPrefixWord_getLsbD` 给出逐位读出；`boolPrefixWord_succ_of_ne` 给出非当前字的前缀不变；`boolPrefixWord_succ_or_bv` / `boolPrefixVec_set_step` 证明真值位写回（`ones[i/64] ||| (1 <<< (i%64))`）恰好得到 `boolPrefixVec bits (i+1)`；`boolPrefixVec_false_step` 证明假值位不改变向量；`boolPrefixVec_zero` 把初始零向量对上 `boolPrefixVec bits 0`；`boolPrefixWord_length` 与 `localWords_boolPrefix_length` 把处理完所有位后的向量对上 `heapFromBools bits` 的 `ones`；`shiftedOne_eq_twoPow` 把具体 `1#u64 <<< r` 掩码对上 `BitVec.twoPow 64 r.val`。
- **迭代器与循环体**：`IteratorSliceIter_next_some_bool` / `_none_bool`、`enumerate_next_some_bool` / `_none_bool`、`enumerate_zero_bool` 刻画 `Slice.iter` + `enumerate` 的具体状态推进；`from_bools_body_step_none`（位耗尽返回 `done`）、`from_bools_body_step_false`（假位直接推进迭代器并保持向量）、`from_bools_body_step_true`（真位完成取模、移位、除、`Vec.index_mut`、`|||` 写回并得到 `boolPrefixVec bits (i+1)`）；`from_bools_loop_correct_aux` 按剩余位数归纳 `from_bools_loop`，最终在 `i = bits.length` 得到 `ones1.val = boolPrefixVec bits bits.length`。

**范围与明确非声明**：

- 只证明了 `from_bools` 这一个操作在提取模型中的精化；`from_ternary`、`set`/`try_set`、`not`、`and_assign`/`or_assign`、`replace_unknowns` 等仍未机械化。
- `from_elem_global`、`Slice.iter`、`enumerate`、`Vec.index_mut` 等是 Aeneas 的具体 std 定义；本试点证明它们在 `from_bools` 路径上的具体行为，但没有证明这些 Aeneas 标准库模型与真实 Rust `core`/`alloc` 实现等价，也没有证明 Aeneas/Charon 翻译语义。
- 不建模 `Vec` 堆分配/容量/重分配、借用/别名/Stacked Borrows、指针来源或实际 panic unwind/abort 运行时；不覆盖真实 crate 级 `bulk.rs` 提取。原始探测模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 仍保留两条外部公理，本试点在具体检查副本上完成。

### 4.8 单操作机械化试点：`from_ternary`

`from_ternary` 的简化夹具为 [compiler-bulk-ternary-aeneas-probe.rs](compiler-bulk-ternary-aeneas-probe.rs)（含本地 `Ternary { False, Unknown, True }` 与取自 `bulk.rs` 的 `from_ternary` 逻辑）；Charon/Aeneas 原始提取为 [compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean)（[提取日志](compiler-bulk-ternary-aeneas-probe.log)）。原始模型产生一条外部公理：

| 外部公理 | 具体模型 | 内容 | 对应证明 |
|---|---|---|---|
| `core.option.Option.get_or_insert_with` | `extract_bulk_ternary.optionGetOrInsertWith` | `some x` 返回 `ok (x, fun x' => some x')` 且不调用闭包；`none` 调用 `FnOnce` 后返回 `ok (v, fun x' => some x')` | `closure_call_once_zeros`、`get_or_insert_with_none`/`_some`、`from_ternary_get_or_insert_none`/`_some` |

[ExtractBulkTernaryConcrete.lean](compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean) 用该具体定义替换唯一公理且无剩余 `axiom` 声明；[ExtractBulkFromTernary.lean](compiler-aeneas-proof/ExtractBulkFromTernary.lean) 在此基础上证明主精化定理：

```lean
def convTernary : extract_bulk_ternary.Ternary → Ternary
def convTernaryTriVec (x : extract_bulk_ternary.TriVec) : HeapVec

theorem from_ternary_refines (values : Slice extract_bulk_ternary.Ternary) :
    ∃ v : extract_bulk_ternary.TriVec,
      extract_bulk_ternary.TriVec.from_ternary values = ok v ∧
      convTernaryTriVec v = heapFromTernary (values.val.map convTernary)
```

证明覆盖：

- **前缀字模型复用**：定义 `onesBits values := values.map ternIsTrue`、`unknownBits values := values.map ternIsUnknown`，复用 4.7 节的 `boolPrefixWord`/`boolPrefixVec` 及 `boolPrefixVec_set_step`/`boolPrefixVec_false_step`/`boolPrefixVec_zero`；`onesBits_getD`/`unknownBits_getD`、`boolWord_onesBits_eq`/`boolWord_unknownBits_eq` 把布尔前缀字对上 `ternaryOnesWord`/`ternaryUnknownWord`；`localWords_ones_final`/`localWords_unknown_final` 对上 `heapFromTernary` 的 `ones` 与 `unknowns` 平面。
- **未知平面惰性分配**：定义 `hasUnknownPrefix values idx` 跟踪前缀中是否出现 `Ternary.Unknown`（`hasUnknownPrefix_zero`、`hasUnknownPrefix_succ`、`hasUnknownPrefix_length` 对上 `values.any (fun t => t == .Unknown)`）；`boolPrefixVec_eq_zero_of_any_false` 证明首次出现 `Unknown` 时 `unknowns = none` 所创建的零平面等于 `boolPrefixVec (unknownBits values) i`。
- **向量写回与循环**：`update_vec_cont` 统一处理 `i % 64`、`1 <<< r`、`i / 64`、`Vec.index_mut` 与 `|||` 写回；`ternIterState`、`IteratorSliceIter_next_some_tern`/`_none_tern`、`enumerate_next_some_tern`/`_none_tern`、`enumerate_zero_tern` 刻画迭代器；`TernaryLoopInv` 维护 `ones` 前缀与 `unknowns` 的 `none`/`some` 状态；`from_ternary_body_step_none`/`_false`/`_true`/`_unknown` 覆盖三种构造子和耗尽分支；`from_ternary_loop_correct_aux` 按剩余长度归纳，最终得到 `from_ternary_refines`。

**范围与明确非声明**：

- 只证明了 `from_ternary` 这一个操作的提取模型精化；`set`/`try_set`、`not`、`and_assign`/`or_assign`、`replace_unknowns` 等仍未机械化。
- `optionGetOrInsertWith` 是手写具体模型，未证明与真实 Rust `Option::get_or_insert_with` 实现等价；`from_elem_global`、`Slice.iter`、`enumerate`、`Vec.index_mut` 等仍只是 Aeneas 具体 std 定义，未证明与真实 Rust `core`/`alloc` 实现等价，也没有证明 Aeneas/Charon 翻译语义。
- `from_ternary` 是恒返回 `ok v` 的不可失败构造器，无错误/panic 分支，也无 `&mut self`，不涉及 panic 包装或 `MutOutcome`/`mut*` 写回封装；不建模 `Vec` 堆分配/容量/重分配、借用/别名/Stacked Borrows、指针来源或实际 panic unwind/abort 运行时。
- 原始探测模型 [compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean) 保留该外部公理；`from_ternary` 夹具与前述 `try_from_binary`/`from_bools` 夹具分开（因为原探测夹具未包含 `Ternary`），两者都是 `bulk.rs` 对应逻辑的简化副本，不是整个 crate 的提取。

### 4.9 单操作机械化试点：`set`/`try_set`

`set`/`try_set` 的简化夹具为 [compiler-bulk-set-aeneas-probe.rs](compiler-bulk-set-aeneas-probe.rs)（含本地 `Ternary`、`TriVecError` 的占位 `Display` 及取自 `bulk.rs` 的 `try_set`/`set` 逻辑；`set` 按实际代码调用 `self.try_set(i, value).unwrap_or_else(|e| panic!("{e}"))`）。Charon/Aeneas 原始模型 [compiler-bulk-set-aeneas-probe.lean](compiler-bulk-set-aeneas-probe.lean)（[提取日志](compiler-bulk-set-aeneas-probe.log)）产生三条外部公理，在 [ExtractBulkSetConcrete.lean](compiler-aeneas-proof/ExtractBulkSetConcrete.lean) 中全部替换为手写具体模型（无剩余 `axiom` 声明）：

| 外部公理 | 具体模型 | 内容 | 对应证明 |
|---|---|---|---|
| `core.option.Option.get_or_insert_with` | `extract_bulk_set.optionGetOrInsertWith` | `some x` 返回 `ok (x, fun x' => some x')`；`none` 调用 `FnOnce` 后返回 `ok (v, fun x' => some x')` | `try_set_closure2_zeros`、`try_set_get_or_insert_none`/`_some` |
| `core.result.Result.unwrap_or_else` | `extract_bulk_set.resultUnwrapOrElse` | `Ok v => ok v`；`Err e => inst.call_once f e` | `set_unwrap_ok`、`set_unwrap_err` |
| slice `Iter::all` | `extract_bulk_set.sliceIterAllModel` / `sliceIterAllAux` | 按顺序遍历剩余切片元素并在内部线程 `FnMut` 状态；首次谓词失败返回 `false`，全部通过返回 `true`（返回原迭代器占位） | `sliceIterAllAux_unit_zero`、`sliceIterAllModel_closure`/`_closure1` |

[ExtractBulkSetHelpers.lean](compiler-aeneas-proof/ExtractBulkSetHelpers.lean) 与 [ExtractBulkFromSet.lean](compiler-aeneas-proof/ExtractBulkFromSet.lean)（拆分为两个 <800 行模块）完成精化证明。显式前置条件：

```lean
def SetLocalInv (self : extract_bulk_set.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length
```

主定理：

```lean
theorem try_set_refines (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hinv : SetLocalInv self) :
    ∃ (r : core.result.Result Unit extract_bulk_set.TriVecError)
      (self1 : extract_bulk_set.TriVec),
      extract_bulk_set.TriVec.try_set self i value = ok (r, self1) ∧
      match r with
      | .Ok () =>
          i.val < self.len.val ∧
          convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value) ∧
          (convSetTriVec self).trySet i.val (convSetTernary value) = some (convSetTriVec self1) ∧
          mutTrySet i.val (convSetTernary value) (convSetTriVec self) = .ok (convSetTriVec self1)
      | .Err e =>
          self.len.val ≤ i.val ∧
          convSetTriVec self1 = convSetTriVec self ∧
          convSetError e = .indexOutOfRange i.val self.len.val ∧
          (convSetTriVec self).trySet i.val (convSetTernary value) = none ∧
          mutTrySet i.val (convSetTernary value) (convSetTriVec self) = .fail (convSetTriVec self)

theorem set_refines_lt (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hlt : i.val < self.len.val)
    (hinv : SetLocalInv self) :
    ∃ self1 : extract_bulk_set.TriVec,
      extract_bulk_set.TriVec.set self i value = ok self1 ∧
      convSetTriVec self1 = (convSetTriVec self).setAt i.val (convSetTernary value) ∧
      mutSet i.val (convSetTernary value) (convSetTriVec self) = .ok (convSetTriVec self1)

theorem set_refines_ge (self : extract_bulk_set.TriVec) (i : Usize)
    (value : extract_bulk_set.Ternary) (hge : self.len.val ≤ i.val) :
    extract_bulk_set.TriVec.set self i value = fail .panic ∧
    mutSet i.val (convSetTernary value) (convSetTriVec self) =
      .panicked (convSetTriVec self) (.indexOutOfRange i.val self.len.val)
```

证明分解：

- **`try_set` 三分支与规范化**：`try_set_lt` 对 `False`/`True`/`Unknown` 分别处理：`ones` 位通过 `Vec.index_mut` + `&&& ~~~mask` / `||| mask` 更新；`unknowns = some planes` 时清零位后用 `sliceIterAllModel_closure`/`_closure1` 得到全零判定 `b`，经 `conv_cleared_unknowns` 对上 `HeapVec.clearUnknowns`/`normalizeUnknowns`（全零折回 `none`）；`Unknown` 分支经 `try_set_get_or_insert_none`/`_some` 惰性分配/复用未知平面，并通过 `try_set_unknown_cont` 同时完成 `planes ||| mask` 与 `ones &&& ~~~mask` 写回，再用 `localWords_set_or_conv`/`localWords_set_and_conv` 对上 `setAt ... .Unknown`。
- **`set` 的 panic 包装**：`set` 先执行 `try_set`，再经 `resultUnwrapOrElse` 展开；界内走 `Ok ()` 分支返回写回后的 `self1`（`set_refines_lt`）；越界时 `try_set` 返回 `Err (IndexOutOfRange i len)` 与原 `self`，随后 `set.closure` 的 `call_once` 归约为 `fail .panic`（`set_closure_call_once_panic`），整体 `set` 为 `fail .panic`（`set_refines_ge`）。`mutSet` 同分支由 `mutSet_ok`/`mutSet_panicked` 对上。
- **`&mut self` / `mut*` 封装一致性**：`try_set_refines` 同时证明 `HeapVec.trySet`（`some`/`none`）与 `MutOutcome` 层的 `mutTrySet`（`.ok`/`.fail`）；`set_refines_lt`/`_ge` 证明与 `mutSet`（`.ok`/`.panicked ... indexOutOfRange`）一致。这仍是纯函数写回/短路模型（4.5），不是 Rust 借用检查或 Stacked Borrows 语义。
- **范围与明确非声明**：仅覆盖 `try_set`/`set`；三条手写 std 模型及 Aeneas 具体 std 定义均未证明与真实 Rust `core`/`alloc` 实现等价；`fail .panic` 是抽象失败，不建模真实 panic 格式化/unwind/abort；不建模 `Vec` 堆分配/容量/重分配、借用/别名/Stacked Borrows 或指针来源；原始探测模型保留三条外部公理，`set`/`try_set` 夹具与前述夹具分开（因 `Ternary`/`TriVecError` 定义与自动判别实例冲突，单独模块隔离），不是整个 crate 的提取。

### 4.10 单操作机械化试点：`not`

`not` 的简化夹具为 [compiler-bulk-not-aeneas-probe.rs](compiler-bulk-not-aeneas-probe.rs)（含本地 `last_mask`、`mask_of` 及取自 `bulk.rs` 的 `TriVec::not` 逻辑）。Charon/Aeneas 原始模型 [compiler-bulk-not-aeneas-probe.lean](compiler-bulk-not-aeneas-probe.lean)（[提取日志](compiler-bulk-not-aeneas-probe.log)）产生两条外部公理，且原始模型在当前 Aeneas Lean prelude 上**不能类型检查**（[失败日志](compiler-bulk-not-raw-typecheck.log)）：Aeneas 生成的 `IteratorMut` trait impl 把返回 `(Option T × IterMut T × back)` 三元组的 `IteratorIterMut.next` 装到 prelude 中返回 `(Option Item × Self)` 二元组的 `Iterator.next` 字段，循环体也从 `IteratorEnumerate.next` 解构三元组。

因此 [ExtractBulkNotConcrete.lean](compiler-aeneas-proof/ExtractBulkNotConcrete.lean) 做的是显式**具体化 + 兼容修复**副本（无剩余 `axiom` 声明）：

| 项目 | 具体模型/修复 | 内容 | 对应证明 |
|---|---|---|---|
| `core.option.Option.as_ref` 公理 | `extract_bulk_not.optionAsRef` | `Option` 值不可变，返回 `ok o` | `option_as_ref_eq` |
| `core.option.Option.map_or` 公理 | `extract_bulk_not.optionMapOr` | `none => ok d`；`some x => inst.call_once f x` | `option_map_or_none`/`_some` |
| 不合法的 `IteratorMut` impl | 删除生成 `impl_def`，新增 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` | `next` 直接返回 `(item, next_iter, write_back)`；推进 `i`/`count`；`write_back` 通过 `Slice.setAtNat idx payload` 写回 | `enumerateIterMutNext_some`/`_none`、`NotBackSpec_step`、`not_body_step_some`/`_none` |

[ExtractBulkNotHelpers.lean](compiler-aeneas-proof/ExtractBulkNotHelpers.lean) 与 [ExtractBulkFromNot.lean](compiler-aeneas-proof/ExtractBulkFromNot.lean)（拆分为两个 <800 行模块）完成精化证明。显式前置条件与主定理：

```lean
def NotLocalInv (self : extract_bulk_not.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length

theorem not_refines (self : extract_bulk_not.TriVec) (hinv : NotLocalInv self) :
    ∃ self1 : extract_bulk_not.TriVec,
      extract_bulk_not.TriVec.not self = ok self1 ∧
      convNotTriVec self1 = (convNotTriVec self).not ∧
      mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)
```

证明分解：

- **掩码与 Option/闭包归约**：`not_last_mask_refines` 对上 `TriPlane.lastMask`（`len % 64 = 0` 全 1 与位移减一分支）；`mask_of_refines` 在 `w.val + 1` 不溢出的前提下对上 `TriPlane.maskOf`；`option_as_ref_eq`/`option_map_or_none`/`_some` 和 `not_closure_index` 把 `unknowns.as_ref().map_or(0, |planes| planes[w])` 在 `none` 时归约为 `0`、`some planes` 时归约为 `planes[w]`。
- **兼容迭代器与写回前缀不变式**：`NotIterState` 绑定 `(slice, i, count)`；`enumerateIterMutNext_some`/`_none` 证明适配器合法推进；`NotBackSpec h idx back` 刻画写回函数只覆盖已处理前缀 `0..idx-1`（对 `j < idx` 产出 `notWord h j`，对 `j ≥ idx` 保持输入切片字），`NotBackSpec_id` 与 `NotBackSpec_step` 归纳保持该前缀不变式。
- **循环体与循环归纳**：`not_body_step_some` 对 `idx < ones.val.length` 归约 `enumerateIterMutNext`、`as_ref`/`map_or`、`|||`/`~~~`/`mask_of`，并利用 `hgetones`、`NotLocalInv` 和未知平面字引理证明新字满足 `ones1.bv = HeapVec.notWord (convNotTriVec self) idx`；`not_body_step_none` 处理耗尽分支；`not_loop_correct_aux` 按剩余字数 `len - idx` 归纳 `not_loop`，最终得到 `wordBv?` 全前缀等于 `notWord` 且长度不变。
- **顶层结果与 `mutNot` 一致性**：`notIterState_zero` 对上 `enumerateIterMutStart` 的初始状态，`not_loop_correct_aux` 给出最终迭代器 `r`；`localWords_not_eq` 把最终 `Vec` 的字列表对成 `List.ofFn (notWord ...)`，从而 `convNotTriVec self1 = (convNotTriVec self).not`（`len` 与 `unknowns` 保持不变）；最后按 `mutNot := fun h => .ok h.not` 得到 `mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)`。`not` 恒返回 `ok`，无错误/panic 分支。
- **范围与明确非声明**：仅覆盖 `not`；两条手写 Option 模型、手写 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 适配器以及 Aeneas 具体 std/`Slice.iter_mut`/`Vec.deref_mut` 定义均未证明与真实 Rust `core`/`alloc` 实现或 Aeneas/Charon 原语义等价；原始提取模型保留两条外部公理且在本 prelude 上类型检查失败；`&mut self` 一致性只针对既有纯函数 `MutOutcome`/`mutNot` 写回封装，不建模 Rust 借用/别名/Stacked Borrows、`Vec` 容量/重分配或真实指针来源；不覆盖 `and_assign`/`or_assign`、`replace_unknowns` 或完整 crate 提取。

### 4.11 单操作机械化试点：`and_assign` / `or_assign`

`and_assign`/`or_assign` 的简化夹具为 [compiler-bulk-assign-aeneas-probe.rs](compiler-bulk-assign-aeneas-probe.rs)（含本地 `Algebra`/`ShapeError`、`check_shape`、`replace_unknowns`、`last_mask`/`mask_of` 与取自 `bulk.rs` 的 `TriVec::and_assign`/`or_assign` 逻辑）。为了通过当前 Charon/Aeneas 翻译，夹具把 `bulk.rs` 中返回 `(o, x)` 的 `let (o, x) = match alg { ... }` 改写为语义等价的逐分支赋值（在 `Bochvar`/`Kleene | Lukasiewicz` 分支内直接写回 `self.ones[w]` 与 push 未知字）；原始翻译日志 [compiler-bulk-assign-aeneas-probe.log](compiler-bulk-assign-aeneas-probe.log) 显示成功生成 [compiler-bulk-assign-aeneas-probe.lean](compiler-bulk-assign-aeneas-probe.lean)。原始模型声明 4 条外部公理：`core.iter.traits.iterator.Iterator.all.default`（生成的 `and_assign`/`or_assign` 未引用）、`core.option.Option.as_ref`、`core.option.Option.map_or` 与 slice `Iter::all`。

具体副本 [ExtractBulkAssignConcrete.lean](compiler-aeneas-proof/ExtractBulkAssignConcrete.lean)（无剩余 `axiom` 声明）移除未使用的 `Iterator.all.default` 声明，并替换其余三条公理：

| 外部公理 | 具体模型 | 内容 | 对应证明 |
|---|---|---|---|
| `core.option.Option.as_ref` | `extract_bulk_assign.optionAsRef` | `Option` 不可变，返回 `ok o` | `assign_option_as_ref_eq` |
| `core.option.Option.map_or` | `extract_bulk_assign.optionMapOr` | `none => ok d`；`some x => inst.call_once f x` | `assign_option_map_or_none`/`_some`、`option_pair_cont` |
| slice `Iter::all` | `extract_bulk_assign.sliceIterAllAux` / `sliceIterAllModel` | 顺序遍历剩余切片并在内部线程 `FnMut` 状态，首次失败返回 `false`，否则 `true`（返回迭代器占位） | `sliceIterAllAux_unit_zero`、`replace_unknowns_model` |

共享辅助 [ExtractBulkAssignHelpers.lean](compiler-aeneas-proof/ExtractBulkAssignHelpers.lean)、按操作拆分的循环模块 [ExtractBulkAssignAnd.lean](compiler-aeneas-proof/ExtractBulkAssignAnd.lean)/[ExtractBulkAssignOr.lean](compiler-aeneas-proof/ExtractBulkAssignOr.lean) 与主接口 [ExtractBulkFromAssign.lean](compiler-aeneas-proof/ExtractBulkFromAssign.lean) 均 <800 行。显式前置条件与转换定义：

```lean
def AssignLocalInv (self : extract_bulk_assign.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    match self.unknowns with
    | none => True
    | some planes => planes.val.length = self.ones.val.length

-- convAssignTriVec 映射 len/ones/unknowns；convAssignAlgebra 映射 Kleene/Lukasiewicz/Bochvar；
-- convAssignShapeError 映射 {left, right} 的 usize 值。
```

主定理：

```lean
theorem and_assign_refines_eq (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val) :
    ∃ self1 : extract_bulk_assign.TriVec,
      extract_bulk_assign.TriVec.and_assign self other alg =
        ok (core.result.Result.Ok (), self1) ∧
      convAssignTriVec self1 =
        HeapVec.andAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) (by simpa [convAssignTriVec] using hlen) ∧
      mutAndAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) = MutOutcome.ok (convAssignTriVec self1)

theorem and_assign_shape_error (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hne : self.len.val ≠ other.len.val) :
    ∃ e : extract_bulk_assign.ShapeError,
      extract_bulk_assign.TriVec.and_assign self other alg =
        ok (core.result.Result.Err e, self) ∧
      convAssignShapeError e =
        ({ left := self.len.val, right := other.len.val } : TriPlane.ShapeError) ∧
      mutAndAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) = MutOutcome.fail (convAssignTriVec self)
```

`or_assign_refines_eq` 与 `or_assign_shape_error` 分别对上 `HeapVec.orAssign` 与 `mutOrAssign`，形状条件与错误分支相同。

证明分解：

- **形状检查与 Try 分支**：`check_shape_ok`/`check_shape_err` 把 `check_shape` 归约为 `ok (Ok ())` 或 `ok (Err {left,right})`；`branch_ok`/`branch_err` 与 `from_residual_err` 把 `Result::branch`/`from_residual` 归约为成功继续分支或 `ok (Err e, self)`（不涉及 panic）。
- **单字公式与循环体**：`assign_last_mask_refines`/`assign_mask_of_refines` 对上 `lastMask`/`maskOf`；`assign_option_as_ref_eq`、`assign_option_map_or_none`/`_some`、`option_pair_cont`/`optionIndexWord_bv` 归约 `unknowns` 的 `none`/`some` 分支并保留 `.bv` 到 `optionWordAt`；四个闭包索引引理（`and_assign_closure_index`/`and_assign_closure1_index`/`or_assign_closure_index`/`or_assign_closure1_index`）把 `map_or` 闭包归约为 `planes[w]`。`Vec.index`/`index_mut`/`push` 由 `vec_index_ok`、`vec_index_mut_eq`、`vec_push_ok`、`with_capacity_val` 归约，`finish_step_none`/`finish_step_some` 处理 `new_unknowns = none/some` 的写回；`and_body_step`/`or_body_step` 对 `Kleene`/`Lukasiewicz`/`Bochvar` 三分支逐一证明输出字 `.bv` 等于 `andOnesOut`/`andUnknownOut`（或 `orOnesOut`/`orUnknownOut`），并使用 `NuPushSpec` 描述未知平面前缀的 push。
- **循环归纳**：`AndOnesPrefix`/`AndUnknownPrefix`（以及 `Or*`）刻画已处理前缀；`*_prefix_zero`、`*_prefix_set_step`、`*_unknownPrefix_zero`、`*_unknownPrefix_push_step` 保持前缀；`and_loop_correct_none`/`and_loop_correct_some`（以及 `or` 对应定理）按剩余字数归纳 `*_loop`，分别覆盖初始 `new_unknowns = none` 与 `some (Vec.with_capacity n)`（空列表）两种路径，并给出最终 `wordBv?` 全前缀等于对应字函数。
- **`replace_unknowns` 归一与顶层对应**：`replace_unknowns_model`/`sliceIterAllAux_unit_zero` 把全零字列表折回 `none` 并保持 `HeapVec.replaceUnknowns`；`assign_both_binary_cont` 计算顶层 `both_binary = decide (self.unknowns = none ∧ other.unknowns = none)`。两未知平面均为 `none` 时用 `HeapVec.andAssign_binary`/`orAssign_binary` 与 `andOnesOut_binary`/`orOnesOut_binary` 对上纯二值字公式；否则按 `alg` 用 `HeapVec.andAssign_Kleene_of_not_both`/`Lukasiewicz`/`Bochvar`（或 `orAssign_*`）对上 K3/Ł3/B3 分支，并用 `localWords_eq_ofFn_of_wordBv?` 将 `localWords` 的 `.bv` 列表对成 `List.ofFn`；最后按 `mutAndAssign_ok`/`mutAndAssign_fail`/`mutOrAssign_ok`/`mutOrAssign_fail` 对上 `.ok`/`.fail` 写回。
- **范围与明确非声明**：仅覆盖 `and_assign`/`or_assign`（及其内部 `replace_unknowns` 归一）；夹具为绕过 Aeneas `Could not match the contexts` 做了等价分支改写；三条手写 std 模型及 Aeneas 具体 std 定义均未证明与真实 Rust `core`/`alloc` 实现等价；不建模 `Vec` 堆分配/容量/重分配（`with_capacity` 抽象为空向量）、Rust 借用/别名/Stacked Borrows、真实 panic unwind/abort 或完整编译链；`&mut self` 一致性只针对纯函数 `MutOutcome`/`mutAndAssign`/`mutOrAssign` 写回模型。

### 4.12 单操作机械化试点：`replace_unknowns`

`replace_unknowns` 的独立简化夹具为 [compiler-bulk-replace-aeneas-probe.rs](compiler-bulk-replace-aeneas-probe.rs)：`bulk.rs` 中原方法为私有辅助 `fn replace_unknowns(&mut self, planes: Vec<u64>)`，夹具将其提升为 `pub` 以便单独提取，方法体保持原逻辑（全零字列表折回 `none`，否则保留 `some planes`）。Charon/Aeneas 原始模型 [compiler-bulk-replace-aeneas-probe.lean](compiler-bulk-replace-aeneas-probe.lean)（[提取日志](compiler-bulk-replace-aeneas-probe.log)）只声明 1 条外部公理：

| 外部公理 | 具体模型 | 内容 | 对应证明 |
|---|---|---|---|
| slice `Iter::all` | `extract_bulk_replace.sliceIterAllAux` / `sliceIterAllModel` | 顺序遍历剩余切片并线程 `FnMut` 状态，首次谓词失败返回 `false`，全部通过返回 `true`（返回迭代器占位） | `sliceIterAllAux_unit_zero`、`replace_unknowns_closure_call_mut`、`replace_unknowns_model` |

具体副本 [ExtractBulkReplaceConcrete.lean](compiler-aeneas-proof/ExtractBulkReplaceConcrete.lean)（无剩余 `axiom` 声明）替换该公理；[ExtractBulkFromReplace.lean](compiler-aeneas-proof/ExtractBulkFromReplace.lean) 定义 `convReplaceTriVec` 并证明：

```lean
def convReplaceTriVec (x : extract_bulk_replace.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem replace_unknowns_refines (self : extract_bulk_replace.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_bulk_replace.TriVec,
      extract_bulk_replace.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧
      self1.ones = self.ones ∧
      convReplaceTriVec self1 =
        HeapVec.replaceUnknownsHeap (convReplaceTriVec self) (localWords planes.val)
```

证明分解：

- **闭包与列表全零判定**：`replace_unknowns_closure_call_mut` 把 `|&w| w == 0` 闭包的 `call_mut` 归约为 `ok (decide (x = 0#u64), ())`；`u64_decide_zero_iff_bv` 把 `decide (x = 0#u64)` 对上 `decide (x.bv = 0#64)`；`sliceIterAllAux_unit_zero` 证明手写 `sliceIterAllAux` 返回的布尔值等于 `(localWords l).all (fun w => decide (w = 0#64))`。
- **分支与归一**：`replace_unknowns_model` 将生成的 `Vec.deref`/`Slice.iter`/slice `Iter::all`/`if b` 归约为 `ok { self with unknowns := if b then none else some planes }`，并利用 `localWords` 的 `== 0`/`decide` 一致性和 `HeapVec.replaceUnknowns` 的定义把转换后的 `unknowns` 对上 `HeapVec.replaceUnknowns (some (localWords planes.val))`（即 `replaceUnknownsHeap`）；`replace_unknowns_refines` 同时给出 `len`/`ones` 不变与整体转换等式。
- **与既有模型定理的关系**：`ExtractInvariants` 中已有的 `replaceUnknownsHeap_*`（`unknownBit`、`wellFormed`、`tailZero`、`disjoint`、`preserves_all`、`idempotent`）可直接作用于该转换结果；本试点只新增“提取函数 ↔ `replaceUnknownsHeap`”的精化步骤，不重复证明这些不变式。`replace_unknowns` 无错误/panic 分支，也无形状前置条件。
- **范围与明确非声明**：夹具仅把私有方法改为 `pub` 并保留原方法体；手写 `sliceIterAllAux`/`sliceIterAllModel` 以及 Aeneas 具体的 `Vec.deref`/`Slice.iter` 等定义均未证明与真实 Rust `core`/`alloc` 实现等价；`replaceUnknownsHeap` 是既有纯函数状态更新模型，不单独增加 `MutOutcome` 原子操作封装，也不建模 Rust 借用/别名/Stacked Borrows、`Vec` 容量/重分配或完整编译链；不覆盖其他 `TriVec` 操作或完整 crate 提取。

### 4.13 单操作/操作组机械化试点：读取与查询（`try_get`/`get`、`try_word`、`is_binary`/`to_bools`、`try_from_binary`/`from_binary`）

读取/查询试点的简化夹具为 [compiler-bulk-query-aeneas-probe.rs](compiler-bulk-query-aeneas-probe.rs)（把 `bulk.rs` 的 `try_get`/`get`/`try_word`/`is_binary`/`to_bools`/`try_from_binary`/`from_binary` 逻辑合并到独立 `extract_bulk_query` crate，`TriVecError` 的 `Display` 使用占位字符串）。Charon/Aeneas 原始模型 [compiler-bulk-query-aeneas-probe.lean](compiler-bulk-query-aeneas-probe.lean)（[提取日志](compiler-bulk-query-aeneas-probe.log)）声明 8 条外部公理：`Iterator.all.default`（未使用）、`Option.is_none_or`、`Option.as_ref`、`Option.map_or`、`Result.unwrap_or_else`、slice `Iter::all`、`Slice.last_mut`、`Vec.truncate`；原始模型类型检查 exit 0（[日志](compiler-bulk-query-raw-typecheck.log)）。具体副本 [ExtractBulkQueryConcrete.lean](compiler-aeneas-proof/ExtractBulkQueryConcrete.lean)（SHA-256 `40b994f9…`）删除未使用的 `Iterator.all.default` 声明，并以手写 `optionAsRef`/`optionMapOr`/`optionIsNoneOr`/`resultUnwrapOrElse`/`sliceIterAllAux`/`sliceIterAllModel`/`vecTruncate`/`sliceLastMut` 替换其余 7 条，无剩余 `axiom` 声明；证明拆分为 [ExtractBulkQueryHelpers.lean](compiler-aeneas-proof/ExtractBulkQueryHelpers.lean)、[ExtractBulkQueryRead.lean](compiler-aeneas-proof/ExtractBulkQueryRead.lean)、[ExtractBulkQueryWord.lean](compiler-aeneas-proof/ExtractBulkQueryWord.lean)、[ExtractBulkQueryBool.lean](compiler-aeneas-proof/ExtractBulkQueryBool.lean)、[ExtractBulkQueryBinary.lean](compiler-aeneas-proof/ExtractBulkQueryBinary.lean)（聚合入口 [ExtractBulkFromQuery.lean](compiler-aeneas-proof/ExtractBulkFromQuery.lean)，全部 <800 行；均无 `sorry`/`admit`）。

读取前提与转换：

```lean
def convQueryTriVec (x : extract_bulk_query.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns := match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def ReadLocalInv (self : extract_bulk_query.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    (match self.unknowns with
      | none => True
      | some planes => planes.val.length = self.ones.val.length) ∧
    (convQueryTriVec self).toPacked.WellFormed
```

其中 `toPacked.WellFormed` 要求有效位上的 `ones`/`unknowns` 不同时为 1（否则 Rust 的 `(1,1) => False` 与 `HeapVec.get` 的未知优先口径不一致）；`try_get`/`get`/`try_word`/`is_binary`/`to_bools` 的精化还按需以 `(convQueryTriVec self).TailZero` 处理末字 padding（Rust 逐物理字扫描/取字，`toPacked` 在 `len` 外掩为 `false`）。

主定理：

```lean
theorem try_get_refines (self : extract_bulk_query.TriVec) (i : Usize)
    (hinv : ReadLocalInv self) :
    ∃ out : core.result.Result extract_bulk_query.Ternary extract_bulk_query.TriVecError,
      extract_bulk_query.TriVec.try_get self i = ok out ∧
      convQueryResult out = tryGet (convQueryTriVec self).toPacked i.val

theorem get_lt (self) (i) (hinv : ReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t, extract_bulk_query.TriVec.get self i = ok t ∧
      convQueryTernary t = (convQueryTriVec self).get i.val

theorem get_ge_panic (self) (i) (hge : self.len.val ≤ i.val) :
    extract_bulk_query.TriVec.get self i = fail .panic

theorem try_word_refines (self) (word : Usize) (hinv : ReadLocalInv self)
    (htail : (convQueryTriVec self).TailZero) :
    ∃ out, extract_bulk_query.TriVec.try_word self word = ok out ∧
      convQueryWordResult out = tryWord (convQueryTriVec self).toPacked word.val

theorem is_binary_refines (self) (hinv : ReadLocalInv self)
    (htail : (convQueryTriVec self).TailZero) :
    ∃ b, extract_bulk_query.TriVec.is_binary self = ok b ∧
      b = Packed.isBinaryB (convQueryTriVec self).toPacked

theorem to_bools_refines (self) (hinv : ReadLocalInv self)
    (htail : (convQueryTriVec self).TailZero) :
    ∃ out, extract_bulk_query.TriVec.to_bools self = ok out ∧
      (match out with
        | none => Packed.toBools (convQueryTriVec self).toPacked = none
        | some v => Packed.toBools (convQueryTriVec self).toPacked = some v.val)

theorem try_from_binary_refines (ones : alloc.vec.Vec Std.U64) (len : Usize) :
    ∃ out, extract_bulk_query.TriVec.try_from_binary ones len = ok out ∧
      convQueryBinaryResult out = heapTryFromBinary (localWords ones.val) len.val

theorem from_binary_refines (ones) (len) :
    (∃ v, extract_bulk_query.TriVec.from_binary ones len = ok v ∧
      heapFromBinary (localWords ones.val) len.val = .returned (convQueryTriVec v)) ∨
    (extract_bulk_query.TriVec.from_binary ones len = fail .panic ∧
      heapFromBinary (localWords ones.val) len.val =
        .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length))
```

证明分解（`read_inv_of_heap_invariants` 还证明 `ReadLocalInv self` 可由 `(convQueryTriVec self).WellFormed`、`Disjoint`、`TailZero` 推导）：

- **读取位与错误分支**：`queryBitWord` 把 `(word >> (i % 64)) & 1` 对上 `word.bv.getLsbD (i % 64)` 的 `1#u64`/`0#u64` 选择；`query_onesBit_eq`/`query_unknownBit_none`/`query_unknownBit_some` 把局部字平面读出对上 `HeapVec.onesBit`/`unknownBit`；`try_get_ge_err` 覆盖 `IndexOutOfRange`，`try_get_lt`/`try_get_refines` 在 `ReadLocalInv` 下证明成功分支对上 `tryGet`；`get_lt` 通过 `query_unwrap_or_else_ok` 去掉 `Result::unwrap_or_else` 包装，`get_ge_panic` 通过 `query_unwrap_or_else_err` 与 `get_closure_call_once_panic` 证明越界 panic 为抽象 `fail .panic`。
- **取字与 64 lane 对齐**：`try_word_ge_err` 覆盖 `WordOutOfRange`；`try_word_lt` 用 `query_ones_lane_eq`/`query_unknown_*_lane_eq` 及 `TailZero` 证明返回 `TriBit` 的两个物理字与 `wordAt (toPacked) ...` 的逐 lane 视图相等（含末字 padding 对齐）。
- **二值判定与解包循环**：`query_isBinaryB_eq_all` 在 `TailZero` 下证明 `is_binary` 对 `unknowns` 物理字的全零扫描等价于 `Packed.isBinaryB (toPacked)`；`to_bools_loop_correct` 按剩余区间长度归纳 `Range` 循环，结合 `bool_vec_push_ok`/`query_boolList_length` 证明输出向量 `.val` 等于 `Packed.boolList`，从而 `to_bools_refines` 按 `isBinaryB` 分支对上 `Packed.toBools` 的 `some`/`none`。
- **构造与 panic 包装**：`last_mask_refines`/`truncate_ok`/`last_mut_nil`/`last_mut_cons`/`truncateAndMask_eq_localWords_setLast` 复用既有构造模型思路并适配 `convQueryTriVec`；`try_from_binary_refines` 对上 `heapTryFromBinary`；`from_binary_closure_call_once_panic` 把错误分支的 `Display`/`panic!` 闭包归约为抽象 `fail .panic`，`from_binary_refines` 给出 `.returned`/`.panicked` 二分。
- **范围与明确非声明**：夹具只覆盖上述读取/查询方法，`Display` 是占位字符串；手写 Option/Result/slice-Iter/`vecTruncate`/`sliceLastMut` 模型及 Aeneas std 定义均未证明与真实 Rust `core`/`alloc` 实现等价；`get`/`from_binary` 的 panic 以 `fail .panic`/`.panicked` 抽象，不建模格式化的真实文本、unwind/abort 或运行时；不建模 `Vec` 分配/容量/重分配、Rust 借用/别名或完整编译链。由于 query 具体模型也定义 `TriVecError` discriminant，query 证明模块在单独 Lean 进程中编译，不与旧 concrete 模块同进程导入。

### 4.14 共享辅助模块整理（`ExtractBulkShared.lean`）

新增 [ExtractBulkShared.lean](compiler-aeneas-proof/ExtractBulkShared.lean)（只导入 `ExtractInvariants`，不定义具体 `TriVecError`，因而可与任意具体副本共同导入），集中各试点重复的通用引理：

- **掩码/标量/除法**：`rem64_eq`、`shiftedOne`、`shift_one_eq`、`shiftedOne_val`、`shiftedOne_eq_twoPow`、`shiftedOne_bv_withBit`、`sub_one_eq_ok`、`div64_eq`、`div_ceil64_eq`、`u64_decide_zero_iff_bv`。
- **向量/切片/范围**：`vec_index_mut_eq`、`vec_index_ok`、`with_capacity_val`、`vec_push_ok`、`localWords_append`、`word_bv_eq_heapWordAt`、`localWords_replicate_zero`、`vec_val_mk`、`mapM_with_length_CloneU64`、`list_clone_CloneU64`、`from_elem_ok`、`range_lt_eq`、`range_lt_false`、`range_next_none`、`range_next_some`。
- **字视图辅助**：`wordBv?` 及其 `none`/`eq_some`/`set`/`append` 引理、`localWords_eq_ofFn_of_wordBv?`。
- **通用 slice `Iter::all` 全零归纳**：`sliceIterAllAux_unit_zero_generic` 以递归函数及其 `nil`/`cons` 方程为参数，统一证明 `sliceIterAllAux` 与 `(localWords l).all (w => decide (w = 0#64))` 一致；各试点只保留一行实例化包装（`extract_bulk_set`/`extract_bulk_assign`/`extract_bulk_replace`/`extract_bulk_query`）。

旧试点 [ExtractBulkProof.lean](compiler-aeneas-proof/ExtractBulkProof.lean)、[ExtractBulkFromBools.lean](compiler-aeneas-proof/ExtractBulkFromBools.lean)、[ExtractBulkFromTernary.lean](compiler-aeneas-proof/ExtractBulkFromTernary.lean)、[ExtractBulkNotHelpers.lean](compiler-aeneas-proof/ExtractBulkNotHelpers.lean)、[ExtractBulkFromNot.lean](compiler-aeneas-proof/ExtractBulkFromNot.lean)、[ExtractBulkFromReplace.lean](compiler-aeneas-proof/ExtractBulkFromReplace.lean)、[ExtractBulkSetHelpers.lean](compiler-aeneas-proof/ExtractBulkSetHelpers.lean)、[ExtractBulkFromSet.lean](compiler-aeneas-proof/ExtractBulkFromSet.lean)、[ExtractBulkAssignHelpers.lean](compiler-aeneas-proof/ExtractBulkAssignHelpers.lean)、[ExtractBulkAssignAnd.lean](compiler-aeneas-proof/ExtractBulkAssignAnd.lean)、[ExtractBulkAssignOr.lean](compiler-aeneas-proof/ExtractBulkAssignOr.lean)、[ExtractBulkFromAssign.lean](compiler-aeneas-proof/ExtractBulkFromAssign.lean) 已改为导入/`open ExtractBulkShared` 并删除重复定义与重复归纳证明；各试点的具体名相关 Option/Result/闭包包装因具体函数名不同仍留在各自模块。整理后对全部旧试点与 query 试点在独立检查目录重新编译并重跑公理审计，日志与归档 SHA-256 已同步更新（机器摘要见 [compiler-bulk-shared-cleanup-milestone.json](compiler-bulk-shared-cleanup-milestone.json)）。

### 4.15 计数与平凡读取试点：`count_unknowns` / `len` / `is_empty` / `words`

简化夹具 [compiler-bulk-count-aeneas-probe.rs](compiler-bulk-count-aeneas-probe.rs) 把 `bulk.rs` 的 `len`/`is_empty`/`words`/`count_unknowns` 放进独立 `extract_bulk_count` crate。`count_unknowns` 原实现使用 `planes.iter().map(|w| w.count_ones() as usize).sum()`；为避免 Aeneas 生成不支持的 `Iterator::map`/`Map::next`/`Sum<usize>` 公理链，夹具把该链改写为等价的按索引 `while` 循环（逐字取 `planes[i].count_ones() as usize` 累加），这是夹具适配，不是翻译语义证明。原始提取 [compiler-bulk-count-aeneas-probe.lean](compiler-bulk-count-aeneas-probe.lean)（[提取日志](compiler-bulk-count-aeneas-probe.log)）只声明 2 条外部公理：`core.num.U64.count_ones`、`core.option.Option.as_ref`；原始模型类型检查 exit 0（[日志](compiler-bulk-count-raw-typecheck.log)）。具体副本 [ExtractBulkCountConcrete.lean](compiler-aeneas-proof/ExtractBulkCountConcrete.lean)（SHA-256 `1ab8bcc3…`，无剩余 `axiom` 声明）以 `popcount64`/`U32.ofNatCore` 定义 `count_ones`、以 `optionAsRef` 定义 `Option.as_ref`。证明拆分为 [ExtractBulkCountHelpers.lean](compiler-aeneas-proof/ExtractBulkCountHelpers.lean) 与 [ExtractBulkFromCount.lean](compiler-aeneas-proof/ExtractBulkFromCount.lean)（均无 `sorry`/`admit`，共享辅助来自 [ExtractBulkShared.lean](compiler-aeneas-proof/ExtractBulkShared.lean)）。

```lean
def convCountTriVec (x : extract_bulk_count.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns := match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

theorem len_refines (self : extract_bulk_count.TriVec) :
    ∃ r : Usize, extract_bulk_count.TriVec.impl.len self = ok r ∧
      r.val = (convCountTriVec self).len

theorem is_empty_refines (self : extract_bulk_count.TriVec) :
    ∃ b : Bool, extract_bulk_count.TriVec.is_empty self = ok b ∧
      b = decide ((convCountTriVec self).len = 0)

theorem words_refines (self : extract_bulk_count.TriVec) :
    ∃ r : Usize, extract_bulk_count.TriVec.words self = ok r ∧
      r.val = (convCountTriVec self).words

theorem count_unknowns_refines (self : extract_bulk_count.TriVec)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize, extract_bulk_count.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).countUnknowns

theorem count_unknowns_refines_packed (self : extract_bulk_count.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (htail : (convCountTriVec self).TailZero)
    (hbound : (convCountTriVec self).countUnknowns ≤ Usize.max) :
    ∃ r : Usize, extract_bulk_count.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).toPacked.countUnknowns

theorem count_unknowns_refines_of_wellFormed (self : extract_bulk_count.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (hlen : self.len.val + 63 ≤ Usize.max) :
    ∃ r : Usize, extract_bulk_count.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).countUnknowns

theorem count_unknowns_refines_packed_of_wellFormed (self : extract_bulk_count.TriVec)
    (hwf : (convCountTriVec self).WellFormed)
    (htail : (convCountTriVec self).TailZero)
    (hlen : self.len.val + 63 ≤ Usize.max) :
    ∃ r : Usize, extract_bulk_count.TriVec.count_unknowns self = ok r ∧
      r.val = (convCountTriVec self).toPacked.countUnknowns
```

证明分解：

- **位计数与类型转换**：`count_ones_ok` 把具体 `count_ones x` 的结果 `c : U32` 对上 `WordBits.countOnes x.bv`；`cast_usize_val`/`Usize_numBits_large` 证明 `UScalar.cast .Usize c` 的值等于 `c.val`。
- **循环与后缀和**：`suffixSum` 定义从下标 `i` 开始的 `WordBits.countOnes` 和，`suffixSum_step`/`suffixSum_localWords_step` 给出递推；`count_unknowns_loop_correct` 按剩余字数归纳循环，使用 `UScalar.add_eq_ok` 与溢出界证明每步 `total + count` 不溢出且最终 `r.val = total.val + suffixSum ...`。`sumCountOnes_eq_map_sum`/`sumCountOnes_localWords_eq_suffix_zero` 把循环结果对上 `HeapVec.countUnknowns`。`countUnknowns_le_of_wellFormed` 进一步用 `sumCountOnes_le`（每字 ≤64）与 `wordCount_mul_le_add`（`wordCount len * 64 ≤ len + 63`）从 `WellFormed` 和 `len.val + 63 ≤ Usize.max` 推导出 `countUnknowns ≤ Usize.max`，对应 `*_of_wellFormed` 版本。
- **分支与 Packed 桥接**：`count_unknowns_refines` 处理 `Option.as_ref` 的 `none`/`some` 分支（无错误/panic 分支）；`count_unknowns_refines_packed` 在 `WellFormed`/`TailZero` 下调用既有 `HeapVec.countUnknowns_toPacked` 对上 `Packed.countUnknowns`。
- **范围与明确非声明**：`popcount64` 是位级可计算模型，不证明与真实硬件 `u64::count_ones` intrinsic 等价；`Option.as_ref`、`Vec` 索引/长度、索引循环及夹具适配均未证明与真实 Rust `core`/`alloc` 实现等价；`usize` 累加溢出界保留为直接界版本 `countUnknowns ≤ Usize.max`，并可在 `WellFormed` + `len.val + 63 ≤ Usize.max` 下由 `count_unknowns_refines_of_wellFormed`/`count_unknowns_refines_packed_of_wellFormed` 自动推导；这些读取方法无 `&mut self`/panic 分支；不建模 `Vec` 分配/容量/重分配、Rust 借用/别名或完整编译链；不覆盖 `packed`/`entry` 等其他方法或完整 crate 提取。

### 4.16 读取入口与平面访问器试点：`word` / `ones` / `unknowns`

简化夹具 [compiler-bulk-readers-aeneas-probe.rs](compiler-bulk-readers-aeneas-probe.rs) 覆盖 `bulk.rs` 的直接 `word`（panic 包装）、`try_word` 以及 `ones`/`unknowns` 只读访问器，`TriVecError::Display` 为占位字符串。夹具把原 `self.unknowns.as_deref()` 改写为 `match &self.unknowns { Some(planes) => Some(planes.as_slice()), None => None }`，以避开 Aeneas 生成 `core.ops.deref.DerefVec Std.U64` 缺少显式 `@` 隐式参数导致的 prelude 类型不匹配；这一改写只改善可提取性，不是翻译语义证明。原始提取 [compiler-bulk-readers-aeneas-probe.lean](compiler-bulk-readers-aeneas-probe.lean)（[提取日志](compiler-bulk-readers-aeneas-probe.log)）类型检查 exit 0，声明 4 条外部公理：`Option.as_ref`、`Option.map_or`、`Result.unwrap_or_else`、`alloc.vec.Vec.as_slice`。具体副本 [ExtractBulkReadersConcrete.lean](compiler-aeneas-proof/ExtractBulkReadersConcrete.lean)（SHA-256 `8a533978…`）以 `optionAsRef`/`optionMapOr`/`resultUnwrapOrElse` 和 `Vec.as_slice := ok (Vec.deref v)` 替换这 4 条公理，无剩余 `axiom`；[ExtractBulkFromReaders.lean](compiler-aeneas-proof/ExtractBulkFromReaders.lean)（无 `sorry`/`admit`）定义 `convReaderTriVec`、`convReaderWordSlice`、`convReaderWordResult`、`convReaderError`、`ReaderLocalInv` 并证明：

```lean
theorem reader_ones_refines (self : extract_bulk_readers.TriVec) :
    ∃ s : Slice Std.U64,
      extract_bulk_readers.TriVec.impl.ones self = ok s ∧
      (convReaderTriVec self).ones = localWords s.val

theorem reader_unknowns_refines (self : extract_bulk_readers.TriVec) :
    ∃ o : Option (Slice Std.U64),
      extract_bulk_readers.TriVec.impl.unknowns self = ok o ∧
      (convReaderTriVec self).unknowns =
        (match o with
          | none => none
          | some s => some (localWords s.val))

theorem reader_try_word_refines (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (htail : (convReaderTriVec self).TailZero) :
    ∃ out, extract_bulk_readers.TriVec.try_word self word = ok out ∧
      convReaderWordResult out = tryWord (convReaderTriVec self).toPacked word.val

theorem reader_word_lt (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (htail : (convReaderTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : extract_bulk_readers.TriBit,
      extract_bulk_readers.TriVec.word self word = ok b ∧
      convReaderWordSlice b = TriPlane.wordAt (convReaderTriVec self).toPacked word.val ...

theorem reader_word_ge_panic (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (hge : wordCount self.len.val ≤ word.val) :
    extract_bulk_readers.TriVec.word self word = fail .panic
```

证明分解：

- **只读访问器**：`reader_ones_refines` 归约 `Vec.deref` 并保留 `localWords` 视图；`reader_unknowns_refines` 归约夹具的 `match` + `Vec.as_slice` 对 `none`/`some` 分支给出 `Option (Slice U64)` 与 `convReaderTriVec.unknowns` 的对应。
- **取字与 panic 包装**：`reader_try_word_refines` 复用 `ReaderLocalInv` + `TailZero` 的逐 lane 对齐与 `WordOutOfRange` 错误分支；`reader_word_lt` 通过 `reader_unwrap_or_else_ok` 去掉 `Result::unwrap_or_else`，`reader_word_ge_panic` 通过 `reader_unwrap_or_else_err` 与 `reader_word_closure_call_once_panic` 证明越界为抽象 `fail .panic`。
- **范围与明确非声明**：夹具把 `as_deref` 改写为 `match` + `Vec::as_slice`；`Option`/`Vec.as_slice`/`Vec.deref` 模型、占位 Display 与 Aeneas std 定义均未证明与真实 Rust `core`/`alloc` 实现等价；`word` panic 不建模真实格式化/unwind/abort；不建模 Vec 分配/借用/别名或完整编译链；不与旧 concrete 模块同进程导入（Readers concrete 也定义 `TriVecError` discriminant）。

### 4.17 查询前提包装与不变式组合定理

[ExtractBulkQueryCorollaries.lean](compiler-aeneas-proof/ExtractBulkQueryCorollaries.lean)（SHA-256 `9be40e8b…`，无 `sorry`/`admit`）在 [ExtractBulkFromQuery.lean](compiler-aeneas-proof/ExtractBulkFromQuery.lean) 之上提供：

- **由 `InvHeap` 推导读取前提**：`read_local_inv_of_invHeap`/`read_inv_tail_of_invHeap` 从 `InvHeap (convQueryTriVec self)`（即 `WellFormed ∧ TailZero ∧ Disjoint`）调用 `read_inv_of_heap_invariants` 得到 `ReadLocalInv self` 与 `TailZero`；`try_get_refines_of_invHeap`、`get_lt_of_invHeap`、`try_word_refines_of_invHeap`、`is_binary_refines_of_invHeap`、`to_bools_refines_of_invHeap` 直接以 `InvHeap` 为前提。
- **经转换桥接**：`try_get_refines_of_conv_invHeap`、`try_word_refines_of_conv_invHeap`、`is_binary_refines_of_conv_invHeap`、`to_bools_refines_of_conv_invHeap` 接受纯 `HeapVec` 的 `InvHeap h` 以及桥接等式 `convQueryTriVec self = h`，把读取精化搬到给定堆布局上。
- **构造/修改后读取组合**：`invHeap_setAt`/`invHeap_trySet`/`invHeap_not`/`invHeap_andAssign`/`invHeap_orAssign`/`invHeap_heapFromBinary`/`invHeap_heapFromBools`/`invHeap_heapFromTernary` 复用已有 `HeapVec.*_preserves_all` 与构造器不变式；在此之上给出 `try_get_refines_after_setAt`、`try_word_refines_after_setAt`、`try_get_refines_after_not`、`try_get_refines_after_andAssign`、`try_get_refines_after_orAssign`、`try_get_refines_after_heapFromBinary` 等“修改/构造后直接调用读取操作”的组合定理。
- **边界**：`hconv : convQueryTriVec self = 修改后的堆` 是显式桥接前提，因为只读 query 夹具不包含从纯 `HeapVec` 修改操作生成新 `extract_bulk_query.TriVec` 的本地函数；组合定理证明的是“修改后的堆仍满足 `InvHeap`，因此任何与该堆对应的本地 `self` 可立即使用读取精化”，不建模 Rust 借用/别名，也不改变 A13/A15 的模型等价性边界。

### 4.18 本地修改后读取组合：query 夹具的 `replace_unknowns` 与同 `self1` 读取

在 query 夹具补上真实 `bulk.rs` 修改方法 `replace_unknowns`（将全零 `planes` 折回 `unknowns = None`，否则写入 `Some(planes)`），原始模型 [compiler-bulk-query-aeneas-probe.lean](compiler-bulk-query-aeneas-probe.lean) 仍以 8 条外部公理提取成功且原始类型检查 exit 0；[ExtractBulkQueryConcrete.lean](compiler-aeneas-proof/ExtractBulkQueryConcrete.lean)（SHA-256 `40b994f9…`）复用既有 `sliceIterAllAux`/`sliceIterAllModel` 替换 slice `Iter::all`，无剩余 `axiom`。新增 [ExtractBulkQueryReplace.lean](compiler-aeneas-proof/ExtractBulkQueryReplace.lean) 证明：

```lean
theorem replace_unknowns_refines (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64) :
    ∃ self1 : extract_bulk_query.TriVec,
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      self1.len = self.len ∧ self1.ones = self.ones ∧
      convQueryTriVec self1 =
        HeapVec.replaceUnknownsHeap (convQueryTriVec self) (localWords planes.val)
```

新增 [ExtractBulkQueryMutRead.lean](compiler-aeneas-proof/ExtractBulkQueryMutRead.lean)（SHA-256 `a1fbcec1…`）进一步证明同 `self1` 的“修改后直接读取”组合：

```lean
theorem invHeap_after_replace_unknowns (self : extract_bulk_query.TriVec)
    (planes : alloc.vec.Vec Std.U64)
    (hinv : InvHeap (convQueryTriVec self))
    (hlen : planes.val.length = wordCount self.len.val)
    (htailPlanes : ∀ i, self.len.val ≤ i →
      heapBitAt (localWords planes.val) i = false)
    (hdisjPlanes : ∀ i, ((convQueryTriVec self).onesBit i &&
      heapBitAt (localWords planes.val) i) = false) :
    ∃ self1, extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1)

theorem try_get_refines_after_replace_unknowns (self) (planes) (i) ... :
    ∃ self1 out,
      extract_bulk_query.TriVec.replace_unknowns self planes = ok self1 ∧
      InvHeap (convQueryTriVec self1) ∧
      extract_bulk_query.TriVec.try_get self1 i = ok out ∧
      convQueryResult out = tryGet (convQueryTriVec self1).toPacked i.val

-- 同理提供 try_word_refines_after_replace_unknowns、
-- is_binary_refines_after_replace_unknowns、to_bools_refines_after_replace_unknowns
```

- **关键变化**：`invHeap_after_replace_unknowns` 调用既有 `HeapVec.replaceUnknownsHeap_preserves_all` 并结合 `replace_unknowns_refines` 的 `convQueryTriVec self1` 等式，所以读取定理直接作用于返回的本地 `self1`，不再需要外部 `hconv` 桥接等式；`try_get`/`try_word`/`is_binary`/`to_bools` 通过 [ExtractBulkQueryCorollaries.lean](compiler-aeneas-proof/ExtractBulkQueryCorollaries.lean) 的 `*_of_invHeap` 包装复用已有精化。
- **前提与选择说明**：修改保持 `InvHeap` 需要平面长度 = `wordCount self.len.val`、平面尾零、以及与当前 `ones` 的逐位互斥（与 `HeapVec.replaceUnknownsHeap_preserves_all` 一致）。选择 `replace_unknowns` 作为本地修改示例，是因为它已是 `bulk.rs` 真实写操作且在 query concrete 中复用同一 slice `Iter::all` 模型；`try_set`/`not` 已有独立 extracted 试点，但其具体类型和 `TriVecError` discriminant 与 query concrete 冲突，未合并进同一进程。
- **边界**：这些组合定理仍只针对 `replace_unknowns` 这一本地修改，不外推 `try_set`/`not`；不建模 `Vec` 分配/借用/别名或完整编译链，也不改变 4.13/4.15/4.16 的翻译语义与手写模型边界。

### 4.19 研究级路线分解与局部探针

研究级路线的完整分解、验收标准与机器可读缺口矩阵见 [compiler-research-roadmap.md](compiler-research-roadmap.md) 与 [compiler-research-gap-matrix.json](compiler-research-gap-matrix.json)。当前包含以下有界局部探针，**没有**宣称完成翻译语义、Vec 内存/借用或完整编译链：

- **包依赖公理消除探针**：原始 [compiler-aeneas-package.lean](compiler-aeneas-package.lean) 声明 5 条外部公理；[ExtractPackedPackageConcrete.lean](compiler-aeneas-proof/ExtractPackedPackageConcrete.lean)（SHA-256 `5b2c1746…`）将 `count_ones`/`Option.map_or` 替换为 `extract_local` 具体定义，将 `trit_core.bulk.TriVec` 及其 `ones`/`unknowns` 替换为 `extract_local.TriVec` 与对应访问器，无剩余 `axiom`；[ExtractPackedPackageProof.lean](compiler-aeneas-proof/ExtractPackedPackageProof.lean)（SHA-256 `a7368474…`）证明 `carry_word_correct`、`packed_eq`/`entry_eq` 与 `entry_correct`（包 `entry` 输出值等于既有 `packedFold`），日志与审计均 exit 0、仅标准三公理。**边界**：`extract_local.TriVec` 只是真实 `trit_core::bulk::TriVec` 的结构代理，未证明真实依赖实现等价，也未证明包夹具的 Aeneas 翻译语义。
- **Vec 内存/借用局部模型探针**：[ResearchVecMemoryProbe.lean](compiler-aeneas-proof/ResearchVecMemoryProbe.lean)（SHA-256 `e1039b94…`）定义 `Heap = Nat → Option (List Word)`、`Vec {addr,len,cap}`、`Wf`/`view`，证明 `view_length`、`index_view`、`writeCell_wf`、`push_within_cap`（容量内 push 保持 `Wf` 且 view 追加）、`truncate_wf`/`truncate_view`（前缀）、`grow_push`（重新分配地址保持前缀追加）以及三状态 `Perm` 互斥/共享规则。**边界**：未建立 Aeneas `Vec`/`Slice`/`index_mut` 与该堆模型的表示关系；`Perm` 不是 Rust 借用检查器/Stacked Borrows/Tree Borrows；不建模 allocator、容量增长、provenance 或未定义行为。
- **Aeneas Vec 表示关系局部探针**：[ResearchVecRelationProbe.lean](compiler-aeneas-proof/ResearchVecRelationProbe.lean)（SHA-256 `19d87bff…`）在平坦堆探针之上定义 `Repr h v av`（与 `alloc.vec.Vec Std.U64` 经 `bv` 映射的视图关系），证明 `repr_deref`、`repr_index`、`repr_push_within_cap`（容量内 `Vec.push` + 堆 `writeCell`）、`repr_growth_alloc`（重新分配地址）、`repr_slice`、`repr_index_mut`（`Vec.index_mut` 读值与写回 continuation 保持 `Repr`）、`repr_truncate`（concrete `extract_bulk_query.alloc.vec.Vec.truncate`/`List.take` 模型保持 `Repr` 于 `len := min n.val v.len`）、`repr_deref_mut`（`Vec.deref_mut` 视图与写回 continuation 重建 `Repr`）与 `repr_last_mut`（concrete `extract_bulk_query.core.slice.Slice.last_mut`/`List.getLast`/`set` 模型读末元素并在 `writeCell` 后保持 `SliceRepr`）；未覆盖 mutable Slice 借用栈、Stacked Borrows/Tree Borrows 或 Rust 借用/别名语义，且 `repr_truncate`/`repr_last_mut` 只对应 concrete 夹具模型而非真实 `alloc`/`core` 实现（日志/审计见 [typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log)）。源码结构对齐见 [compiler-research-dependency-alignment.json](compiler-research-dependency-alignment.json)（仅文本一致性，不是形式化精化）。

- **借用栈/provenance/allocator 局部探针（十六续）**：[ResearchBorrowProvenanceProbe.lean](compiler-aeneas-proof/ResearchBorrowProvenanceProbe.lean)（SHA-256 `8cfb1f89…`）在平坦堆上加入 `Block{allocId,cells}`、`Ptr{addr,allocId,tag}`、按地址的 LIFO `BorrowStack` 与 `alloc/dealloc/pushBorrow/popBorrow/read/write`；证明 30 条定理（分配新鲜地址/`allocId`、释放保持 `Wf`、错误 provenance 或非独占/错 tag 写拒绝、push 后旧 tag 拒绝读写、push/pop 恢复、写后读返回写入值）。日志/审计 exit 0，仅基础公理（[typecheck](compiler-research-borrow-provenance-typecheck.log)、[axioms](compiler-research-borrow-provenance-axioms.log)）。**边界**：简化 LIFO 顶层权限栈 + 确定性 allocator/provenance 模型，不是完整 Stacked Borrows/Tree Borrows（无 retag/保护/两阶段借用/内部可变性/树形 reactivation/raw pointer provenance），不建模真实 allocator 布局/ABI。
- **真实 `trit-core` 依赖提取与桥接（十六续）**：对真实 crate 选择性提取生成 [compiler-aeneas-package-real-raw.lean](compiler-aeneas-package-real-raw.lean)（SHA-256 `d7570c09…`），含真实 `trit_core.bulk.TriVec` 结构体与 `ones`/`unknowns` 函数体、仅余 3 条 std 公理（原始输出存在 `DerefVec` 缺少显式 `@` 的 Aeneas 问题）；[ExtractPackedRealConcrete.lean](compiler-aeneas-proof/ExtractPackedRealConcrete.lean)（SHA-256 `4c1d96f3…`）修正 `@core.ops.deref.DerefVec Std.U64` 并把三条 std 公理替换为 `extract_local` 具体模型，无剩余 `axiom`；[ExtractPackedRealProof.lean](compiler-aeneas-proof/ExtractPackedRealProof.lean)（SHA-256 `06963cc3…`）证明 `toLocal`、`TriVec_ones_eq`/`TriVec_unknowns_eq`、`packed_eq`/`entry_eq`、`unknowns_slice_eq`/`ones_slice_eq` 与 `entry_correct`（真实提取 `entry` 输出等于 `packedFold`，复用 `ExtractPackedProof.packed_correct`）。全新复验 exit 0、审计仅标准三公理（[charon](compiler-package-real-charon.log)、[aeneas](compiler-package-real-aeneas.log)、[concrete](compiler-package-real-concrete-typecheck.log)、[proof](compiler-package-real-proof-typecheck.log)、[axioms](compiler-package-real-axioms.log)）。**边界**：不证明 Charon/Aeneas 翻译语义、三条 std 具体模型与真实 `core`/`alloc` 等价、整个 `trit-core` crate 或其他 `bulk.rs` 操作、ABI/布局/allocator/借用/机器码语义；详见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json)。

- **Stacked Borrows 风格栈探针（十七续）**：[ResearchStackedBorrowsProbe.lean](compiler-aeneas-proof/ResearchStackedBorrowsProbe.lean)（SHA-256 `aa39e68d…`）加入 `SBPerm`（`unique`/`sharedRW`/`sharedRO`/`disabled`）、带 `guarded` 的 `SBItem`、按 tag 查找的 `accessRead`/`accessWrite`、写穿较低 tag 时将上层项置为 `disabled`、`retag` 压栈与 `pop`；18 条定理通过（权限读写规则、写禁用上层、写后上层读拒绝、`retag_unique`/`sharedRO`、guarded pop 拒绝、`retag_pop_restores`、读写长度保持）。日志/审计 exit 0（[typecheck](compiler-research-stacked-borrows-typecheck.log)、[axioms](compiler-research-stacked-borrows-axioms.log)）。**边界**：是局部简化 Stacked Borrows 风格模型，不是完整 Stacked Borrows 或 Tree Borrows（无两阶段借用、`UnsafeCell`/内部可变性、raw pointer/树形 reactivation、真实 allocation/deallocation 或机器执行）。
- **真实 `len`/`is_empty`/`words` 提取与桥接（十七续）**：真实 `bulk.rs` 读取夹具 [compiler-extract-package-real-ops.rs](compiler-extract-package-real-ops.rs) 经选择性提取得到 [compiler-aeneas-package-real-ops-raw.lean](compiler-aeneas-package-real-ops-raw.lean)（SHA-256 `f4e5e0f4…`，0 条外部公理，包含真实 `TriVec::len`/`is_empty`/`words` 函数体）；[ExtractPackedRealOpsProof.lean](compiler-aeneas-proof/ExtractPackedRealOpsProof.lean)（SHA-256 `f5b1c04f…`）证明 `real_len_eq_local`、`real_len_val`、`real_is_empty_eq`、`real_words_val`（`words` 结果值等于 `ones.val.length`）。日志/审计 exit 0（[charon](compiler-package-real-ops-charon.log)、[aeneas](compiler-package-real-ops-aeneas.log)、[raw](compiler-package-real-ops-raw-typecheck.log)、[proof](compiler-package-real-ops-proof-typecheck.log)、[axioms](compiler-package-real-ops-axioms.log)）。**边界**：只覆盖这三个简单真实操作；`words` 依赖 Aeneas `alloc.vec.Vec.len` 模型；其他真实 `bulk.rs` 操作、std 实现等价、翻译语义与机器语义仍开放。
- **真实 `try_get` 提取与精化（十八续）**：真实 `bulk.rs` 夹具 [compiler-extract-package-real-tryget.rs](compiler-extract-package-real-tryget.rs) 经选择性提取生成 [compiler-aeneas-package-real-tryget-raw.lean](compiler-aeneas-package-real-tryget-raw.lean)（SHA-256 `d412a66b…`，含真实 `TriVecError`/`TriVec`/`Ternary` 与 `try_get` 函数体，仅 2 条 std 公理）；[ExtractPackedRealTryGetConcrete.lean](compiler-aeneas-proof/ExtractPackedRealTryGetConcrete.lean)（SHA-256 `248763c7…`）替换两条 std 公理并移除与 query concrete 冲突的判别元数据属性；[ExtractPackedRealTryGetProof.lean](compiler-aeneas-proof/ExtractPackedRealTryGetProof.lean)（SHA-256 `bb801730…`）证明 `real_try_get_query_eq` 与 `real_try_get_refines`（在 `RealReadLocalInv` 下真实提取 `try_get` 输出映射到 `tryGet (convRealTriVec x).toPacked i.val`，复用 `ExtractBulkFromQuery.try_get_refines`）。raw/concrete/proof/audit 全部 EXIT=0，审计仅标准三公理（[charon](compiler-package-real-tryget-charon.log)、[aeneas](compiler-package-real-tryget-aeneas.log)、[raw](compiler-package-real-tryget-raw-typecheck.log)、[concrete](compiler-package-real-tryget-concrete-typecheck.log)、[proof](compiler-package-real-tryget-proof-typecheck.log)、[axioms](compiler-package-real-tryget-axioms.log)）。**边界**：仅 `try_get`；`get` 与其他真实操作、翻译语义、std 实现等价与机器语义仍开放。
- **真实 `bulk.rs` 更多操作提取与精化（十九续）**：各组独立进程验证（明细与哈希见 `compiler-research-real-dependency-bridge.json` 的 `remaining_operations_round20`）：(1) 真实 `try_from_binary` 由 [ExtractPackedRealTryBinaryProof.lean](compiler-aeneas-proof/ExtractPackedRealTryBinaryProof.lean) 证明 `real_try_from_binary_refines`（对上 `heapTryFromBinary`，仅标准三公理）；concrete 把 `last_mut`/`truncate` 别名到 query concrete。(2) 真实 `from_binary` 由 [ExtractPackedRealFromBinaryProof.lean](compiler-aeneas-proof/ExtractPackedRealFromBinaryProof.lean) 证明 `real_from_binary_refines`（`.returned`/`.panicked` 二分），concrete 保留外部函数常量 `extract_packed.Shared0T.Insts.CoreFmtDisplay.fmt`（1 条 axiom），该主定理与 panic 闭包的审计**显式包含此常量**；其中的 `real_try_from_binary_refines` 仅标准三公理。(3) 真实 `get`/`try_get` 同夹具提取后由 [ExtractPackedRealGetProof.lean](compiler-aeneas-proof/ExtractPackedRealGetProof.lean) 证明 `real_get_lt` 与 `real_get_ge_panic`（两者审计同样显式包含 `Display.fmt` 常量），`real_try_get_refines` 仅标准三公理。(4) 私有 `replace_unknowns` 从含 `sorry` 的 assign 部分输出中**仅抽取成功翻译的声明**构成 [ExtractPackedRealReplaceConcrete.lean](compiler-aeneas-proof/ExtractPackedRealReplaceConcrete.lean)（0 axiom/sorry）并由 [ExtractPackedRealReplaceProof.lean](compiler-aeneas-proof/ExtractPackedRealReplaceProof.lean) 证明 `real_replace_unknowns_refines` 对上 `HeapVec.replaceUnknownsHeap`（仅标准三公理）。(5) 真实 `try_set` 原始 EXIT=0（2 条公理）且 concrete 0 axiom/sorry，但目前仅证明越界 `real_try_set_ge_err`。(6) `and_assign`/`or_assign` 的 Aeneas 部分文件含 2 处显式 `sorry` 体（Lean `EXIT=0` 但有 2 条 `uses sorry` 警告），仅作证据，不导入证明；真实 `not` 原始因 `IterMut` 签名/实例不匹配 `EXIT=1`（日志见 [not typecheck](compiler-package-real-not-raw-typecheck.log)、[assign partial typecheck](compiler-package-real-assign-partial-typecheck.log)）。
- **五项选定任务的闭环与 `Display` 依赖清零（二十续，取代十九续中 `try_set` 仅越界及 `from_binary`/`get` 含 `Display.fmt` 的旧状态）**：全部主定理审计**仅 `propext`/`Classical.choice`/`Quot.sound`**，各组在独立 Lean 进程中验证（机器明细见 `compiler-research-real-dependency-bridge.json` 的 `round21_real_operations`）。(1) 源 `bulk.rs` 未改的本地提取 `try_set`/`set`：在 [ExtractAdaptedRealSetConcrete.lean](compiler-aeneas-proof/ExtractAdaptedRealSetConcrete.lean) 做模式语法消歧、5 条公理具体替换（含 `&T` Display 委托）后 0 axiom/sorry，[ExtractAdaptedRealFromSet.lean](compiler-aeneas-proof/ExtractAdaptedRealFromSet.lean) 证明 `try_set_refines`、`set_refines_lt`、`set_refines_ge`（审计 [log](compiler-adapted-real-set-axioms.log)）。(2) 源未改的本地提取 `not`：在 Lean concrete 中移除冲突 `IterMut` impl、移植 `enumerateIterMut*` 适配器并替换 2 条 Option 公理后，[ExtractAdaptedRealFromNot.lean](compiler-aeneas-proof/ExtractAdaptedRealFromNot.lean) 的 `not_refines` 同时证明 `HeapVec.not` 与 `mutNot`（审计 [log](compiler-adapted-real-not-axioms.log)；适配器语义等价未证）。(3) `and_assign`/`or_assign`：试 Charon 选项与补入 `ControlFlow`/`Range`/`Ordering` 透明类型后仍卡在 `let (o,x)=match alg` context 合并；按约定在 scratch `trit-core` 副本只改写这两块（diff 见 `compiler-real-assign-minimal-rewrite.diff`，其余 `src/` 逐字节不变），本地提取 0 `sorry` 并由 [ExtractAdaptedRealFromAssign.lean](compiler-aeneas-proof/ExtractAdaptedRealFromAssign.lean) 证明 4 个精化定理（审计 [log](compiler-adapted-real-assign-axioms.log)；源码改写边界明确保留）。(4) 查明 `Display.fmt` 在 `from_binary`/`get` 审计中的来源是 `collectAxioms` 展开**定理陈述**里的 `call_once` 定义所致；将 `&T` Display 公理替换为忠实委托 `DisplayInst.fmt x f`（同 Aeneas `DebugShared.fmt` 模式）后，两个 concrete 均 0 axiom/sorry，所有 `from_binary`/`get` 已审计主定理现均仅标准三公理（[from_binary](compiler-package-real-frombinary-axioms.log)、[get](compiler-package-real-get-axioms.log)）。(5) 额外完成源未改的真实 `from_bools`（原始提取即 0 公理，`from_bools_refines` 对上 `heapFromBools`）与 `from_ternary`（替换 1 条公理，`from_ternary_refines` 对上 `heapFromTernary`），审计均仅标准三公理。
- **翻译语义与完整编译链**：仍为开放状态；没有证明 Charon/Aeneas 规则可靠性，也没有 rustc/LLVM/机器码语义保持；现有仅 `carry_word` 叶产物证书（[compiler-artifact-acceptance.json](compiler-artifact-acceptance.json)），不能外推。

### 4.20 二十一续：剩余 5 个 `bulk.rs` 方法真实提取精化与全方法模型覆盖

本节机器明细与全部 SHA-256 见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json) 的 `round22_real_operations`。所有本轮证明与 concrete 文件均为 0 `axiom` 声明、0 `sorry`/`admit`，在独立目录/独立 `lean.exe` 进程中编译（编译前删除目标 `.olean`），审计日志 `EXIT=0` 且全部审计定理仅依赖 `propext`/`Classical.choice`/`Quot.sound`（或子集）。

1. **未改源本地提取组 QBW（`is_binary`/`to_bools`/`try_word`/`word`/`try_get`/`get`）**：本地 `src/` 20 个文件与真实 `src/` 逐字节一致；原始模型 [compiler-aeneas-local-real-qbw-raw.lean](compiler-aeneas-local-real-qbw-raw.lean)（8 条外部公理）类型检查 EXIT=0（[raw 日志](compiler-local-real-qbw-raw-typecheck.log)）。[ExtractAdaptedRealQbwConcrete.lean](compiler-aeneas-proof/ExtractAdaptedRealQbwConcrete.lean) 以 pilot Option/Result/slice-`Iter.all` 模型替换 5 条 std 公理，删去未使用的 `Iterator.all.default`，将 `&T` Display 换为 `DisplayInst.fmt x f` 委托、`as_display` 换为 `ok self`（0 axiom/sorry）。证明在统一命名空间 `ExtractAdaptedRealQuery` 下由 pilot query 证明链映射得到（`TriVec`→`trit_core.bulk.TriVec`、`Ternary`→`trit_core.value.Ternary`、`TriVecError`→`trit_core.bulk.TriVecError`、`TriBit`→`trit_core.bits.TriBit`），并新写 `word_lt`/`word_ge_panic`：
   - `is_binary_refines`（[ExtractAdaptedRealQbwBool.lean](compiler-aeneas-proof/ExtractAdaptedRealQbwBool.lean) 第 159 行）：`ReadLocalInv` + `TailZero` 下 `is_binary self = ok b ∧ b = Packed.isBinaryB (convQueryTriVec self).toPacked`。
   - `to_bools_refines`（同文件第 343 行）：同前提下输出 `none`/`some v.val` 与 `Packed.toBools (convQueryTriVec self).toPacked` 对应。
   - `try_word_refines`（[ExtractAdaptedRealQbwWord.lean](compiler-aeneas-proof/ExtractAdaptedRealQbwWord.lean) 第 192 行）及 `try_word_lt`/`try_word_ge_err`：同前提下 `convQueryWordResult out = tryWord (convQueryTriVec self).toPacked word.val`。真实 `bits.BitPlane` 为 `@[reducible] def ... := Std.U64`，`bits.TriBit` 字段无需额外拆包。
   - `word_lt`/`word_ge_panic`（[ExtractAdaptedRealQbwWordMethod.lean](compiler-aeneas-proof/ExtractAdaptedRealQbwWordMethod.lean) 第 11 / 26 行）：`hword` 下返回 `b` 使 `convQueryWordSlice b = TriPlane.wordAt ... word.val`；`hge` 下 `fail .panic`。
   - 同组另证本地未改源的 `try_get_refines`（对 `tryGet`）、`get_lt`/`get_ge_panic`（对 `HeapVec.get`/`fail .panic`）。全部审计见 [compiler-adapted-real-qbw-axioms.log](compiler-adapted-real-qbw-axioms.log)。
2. **最小改写副本组 COUNT（`count_unknowns` 及 `len`/`is_empty`/`words`）**：仅将 `count_unknowns` 的 `iter().map(count_ones).sum()` 改为 `if let Some` + `while` 索引循环（完整 diff [compiler-real-count-minimal-rewrite.diff](compiler-real-count-minimal-rewrite.diff)，`src/` 其余逐字节与真实相同）。原始模型 [compiler-aeneas-local-adapted-count-raw.lean](compiler-aeneas-local-adapted-count-raw.lean)（2 条公理）原始类型检查 EXIT=0。[ExtractAdaptedRealCountConcrete.lean](compiler-aeneas-proof/ExtractAdaptedRealCountConcrete.lean) 用 `popcount64`/`count_ones` 与 `optionAsRef` 具体模型替换（0 axiom/sorry）。[ExtractAdaptedRealCountProof.lean](compiler-aeneas-proof/ExtractAdaptedRealCountProof.lean) 证明 `count_unknowns_refines`/`_packed`/`_of_wellFormed`/`_packed_of_wellFormed`（在 `hbound` 或 `WellFormed` + `len.val + 63 ≤ Usize.max`（packed 另需 `TailZero`）下对上 `HeapVec.countUnknowns`/`Packed.countUnknowns`）以及 `len_refines`/`is_empty_refines`/`words_refines`（审计 [compiler-adapted-real-count-axioms.log](compiler-adapted-real-count-axioms.log)）。
3. **范围限定的源码改写等价纯模型证明**：
   - [CountRewriteEquiv.lean](compiler-aeneas-proof/CountRewriteEquiv.lean)：`idxLoopSum` 与 `(map popcount64).sum` 的纯 `List` 等式，及 `count_unknowns_refines_map_sum`（第 45 行）把本轮真实类型 `count_unknowns` 模型返回值直接联系到 `map(popcount64).sum()`（审计 [log](compiler-adapted-real-count-rewrite-equiv-axioms.log)，仅标准公理）。
   - [AssignBlockRewriteEquiv.lean](compiler-aeneas-proof/AssignBlockRewriteEquiv.lean)：在 `trit_core.algebra.Algebra` 与 diff 精确 `U64` 位运算上，证明 `and_assign`/`or_assign` 的 `let (o,x)=match alg` 原块纯模型与逐分支改写纯块模型状态相等（`and_block_rewrite_equiv`/`or_block_rewrite_equiv`，审计 [log](compiler-adapted-real-assign-block-equiv-axioms.log) 仅 `[propext, Quot.sound]`）。
   - **范围声明**：上述改写等价定理是关于显式定义的纯 Lean 列表/表达式模型的定理，未形式化 Rust/MIR 或迭代器 `Sum`/`IterMut` 借用语义，不构成真实 Rust 源码语义等价证明。
4. **`bulk.rs` 全方法覆盖口径与更正**：真实 `bulk.rs` 有 **21 个公开 `pub fn` 方法**（更正本轮开始时对话中“20 个公开方法”的口误）与 1 个私有 `replace_unknowns`。至此 21 个公开方法**全部**有真实 crate 提取模型精化定理且主定理审计仅标准三公理：**18 个公开方法源未改**（其中 `not` 的 Lean 模型使用 `enumerateIterMut*` 兼容适配器；`from_binary`/`try_from_binary`/`len`/`is_empty`/`words`/`get`/`try_get`/`ones`/`unknowns` 有真实选择性包提取证明，`from_bools`/`from_ternary`/`try_set`/`set`/`is_binary`/`to_bools`/`try_word`/`word` 有本地 `trit_core` 模型证明），**3 个公开方法**（`and_assign`/`or_assign`/`count_unknowns`）**在最小源码改写副本上**证明；私有 `replace_unknowns` 源函数体未改。逐方法模型函数名、定理全名、审计日志与前提见 bridge JSON `round22_real_operations.bulk_rs_full_method_coverage.functions`（每条均已用脚本核对定理名出现在对应 `EXIT=0` 审计日志中且公理集合 ⊆ 标准三公理）。

### 4.21 二十二续：std/fmt 模型规格、`IterMut` loan 模型、借用树/分配器/ABI 推进与真实编译器证据

机器明细与哈希见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json) 的 `round23_std_borrow_allocator_research`；路线图完整描述见 [compiler-research-roadmap.md](compiler-research-roadmap.md) 4.5 节。三个 Lean 证明模块均在独立目录/独立 `lean.exe` 进程（D 盘 `lean-fixed`）先删旧 `.olean` 编译，`EXIT=0` 且 0 警告，0 `axiom` 声明、0 `sorry`/`admit`；`#print axioms` 全部审计项仅含 `propext`/`Classical.choice`/`Quot.sound` 子集（其中 `layout_S1`/`S2`/`S3` 为 0 公理）。

- **`StdRichFmtProofs.lean`**（`StdRichFmtProof` 命名空间）：被证模型逐字取自现有 concrete；证明闭包惰性不求值（含 panic 闭包不调用）、`is_none_or = map_or(true, f)`、任意游标任意纯谓词 `sliceIterAllModel = drop it.i` 上的 `List.all`、`vecTruncate` 与 `sliceLastMut` 读写回/索引契约、`popcount64 = BitVec.cpop.toNat`（纯归纳，避开 `bv_decide` 的 `_native.bv_decide.ax`）。富 `ByteArray` 格式化模型让 `write_str`/`new_display` 真正执行并解码精确 Aeneas 模板字节码，证明三组中文 `Display` 字节与 `rich_panic_model_spec`（`fail .panic` 控制流保持且精确消息恢复）。审计 [compiler-research-std-richfmt-axioms.log](compiler-research-std-richfmt-axioms.log)（38 项，EXIT=0）。
- **`IterMutAdapterModelProofs.lean`**（`IterMutModelProof` 命名空间）：逐字 `enumerateIterMut*` 适配器证明 `back` 写捕获 `idx`、忽略返回索引 tag、不同索引写回交换；单 loan lending/`for` 体作用域状态机 `LoanState` 的 `WfLoan` 保持、活 loan/错 token 拒绝、槽位隔离与持久化、完整 loan 周期及与适配器单周期对应（`enumerateIterMut_matches_loan_cycle`）。审计 [compiler-research-itermut-model-axioms.log](compiler-research-itermut-model-axioms.log)（26 项，EXIT=0）。**重要实测纠正**：rustc 证实 std `slice::IterMut` 可同时持有多个不相交 `&mut` 元素（`bcA` `EXIT=0`），故单 loan 模型不外推到 std `IterMut` 全部能力；std `IterMut` 内部 raw pointer 不相交不变式与适配器真实 Rust 语义等价仍开放。
- **`BorrowTreeAllocLayoutProofs.lean`**（`BorrowAllocProof` 命名空间）：父指针借用树的 `BTreeWf` 保持与权限/祖先/off-path 更新定理及 6 组 `decide` 场景（分支共存、父重激活、两阶段、`UnsafeCell`）；带 `allocId` provenance 的抽象分配器 `WfM` 保持、`dealloc` 后释放拒绝、`ptrWrite`/`ptrRead` 精确读回、同地址复用下旧 provenance 拒绝新 provenance 可用且数值地址重叠（`address_reuse_provenance_separation`）；`repr(C)` 布局对齐/不重叠/界内/总长模对齐定理 `cStructLayout_spec` 及 0 公理闭实例。审计 [compiler-research-borrow-alloc-layout-axioms.log](compiler-research-borrow-alloc-layout-axioms.log)（36 项，EXIT=0）。
- **原生 `rustc` 差分与文本证据**：未改 `src/`（逐字节等于真实）编译的真实 `trit-core-orig` 与两个最小改写副本、模型移植对照共 **19,300,000** 条确定性差分用例 **0 失配**（[完整日志](compiler-research-native-diff-harness.log) `BUILD_EXIT=0`/`RUN_EXIT=0`/`HARNESS_ALL_PASS`），其中真实 `catch_unwind` `String` panic 载荷与真实 `format!` 及富模型三方逐字节相等 30 万次；三组借用检查实测（A `EXIT=0`、B `EXIT=1` `E0503`/`E0506`、C `EXIT=1` `E0499`，[日志](compiler-research-itermut-borrowck-tests.log)）；LLVM IR `llvm.ctpop.i64`/`select` 等文本观察与真实 `not` 完整 MIR 摘录；`repr(C)` 布局 Lean 定理/`#eval`/rustc 三方一致（[abi-crosscheck.log](compiler-research-abi-crosscheck.log) `ABI_CROSSCHECK_OK`）。
- **共同边界**：差分测试是大样本经验证据而非 `∀` 证明；LLVM IR/MIR 是文本观察而非翻译可靠性或 LLVM 语义等价证明；借用树/分配器是明确给定的局部形式模型而非官方 Miri SB/TB 规范或真实 `GlobalAlloc`/完整 ABI。三项研究目标（std 与真实 `core`/`alloc` 等价、Rust 语义改写与 `IterMut` 适配器等价、完整 SB/TB+allocator/provenance/ABI）在端到端意义上**仍保持开放**。

### 4.22 二十三续：形式片段语义内的 fmt 替换、MIR/LLVM 片段等价、raw-pointer 多 loan 与容量重分配证明

机器明细与哈希见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json) 的 `round24_formal_semantics_equiv_and_rawiter_capvec`；路线图完整描述见 `compiler-research-roadmap.md` 4.6 节。5 个证明模块与 5 个审计文件均在独立目录、独立 `lean.exe` 进程（D 盘 `lean-fixed`）中先删旧 `.olean` 再编译/审计，全部 `EXIT=0`、0 警告；去注释代码扫描 0 个 `axiom` 声明、0 个 `sorry`/`admit`；**共 131 个 `#print axioms` 审计项**（解析时同时统计 `depends on axioms` 与 `does not depend on any axioms`）公理集合全部 ⊆ `{propext, Classical.choice, Quot.sound}`（其中 25 个纯定义/CFG 项为 0 公理：A 0、B 4、C1 10、C2 6、C3 5）。 所有形式等价定理都是在本文明确给出的形式语义片段/解释器之内证明的，**不声称已证明与官方 rustc MIR 语义、官方 LLVM LangRef/Alive2 语义、真实 `core`/`alloc` 编译机器码或官方 Miri SB/TB 等价**。

- **`VerbatimCoreFmtSubstProof.lean`**（`VerbatimSubst`，660 行，审计 32 项标准公理子集，[axioms](compiler-research-verbatim-fmt-subst-axioms.log)、[typecheck](compiler-research-verbatim-fmt-subst-typecheck.log)）：在 `VerbatimSubst.core.fmt` 提供非 opaque `Formatter`（`ByteArray buf`）与真执行的 `write_str`/`write_fmt`/`new_display`/`Arguments.new`/`DisplayUsize.fmt`，将 18 段逐字 Aeneas `def` 函数体（标识符映射、[18 段溯源映射 JSON](compiler-research-verbatim-fmt-subst-rename-map.json) 可回放、0 `axiom` 声明）在该命名空间 elaboration 解析到具体 fmt。证明 `verbatim_fmt_fresh_buf`（第 451 行）、`v_panic_format_sequence_exact`（第 499 行，精确格式化字节而闭包仍 `fail .panic`）、与 `trit_core` concrete 的逐点桥（`v_word_eq` 等）及精化迁移（`v_word_lt`/`v_word_ge_panic` 等）。**未替换 prelude 包，未证真实 `core::fmt`/panic 运行时等价。**
- **`MirFragmentRewriteEquiv.lean`**（`MirFrag`，480 行，审计 17 项：13 定理标准公理、4 CFG 定义 0 公理，[axioms](compiler-research-mir-fragment-equiv-axioms.log)、[typecheck](compiler-research-mir-fragment-equiv-typecheck.log)）：无 fuel 语法树解释器 `MCode`/`MirState` 上证 `assign_loop_obs_equiv`（第 375 行，`loopW+n ≤ selfOnes.length` 下 `n` 步 `(selfOnes, newUnk)` 等价）与 `count_loop_obs_equiv`（第 461 行，任意 `n` 与初态 `(countAcc, loopW, selfOnes, newUnk)` 等价）。公式对应 `bulk.rs` 循环体位运算，但**程序为手工标量化循环体抽象，非解析真实 rustc MIR**；未建模 `zip`/`map`/`sum` 迭代器闭包状态机、动态循环条件分支或循环后 `replace_unknowns`。
- **`RawIterMutMultiLoanProofs.lean`**（`RawIterModel`，666 行，审计 37 项标准公理子集（10 项 0 公理），[axioms](compiler-research-rawiter-multiloan-axioms.log)、[typecheck](compiler-research-rawiter-multiloan-typecheck.log)）：raw-pointer 游标推进不结束旧 loan；`rawIterCollect_fresh` 地址 `Nodup`；`raw_iter_multi_loan_disjoint_writeback`（第 372 行）证多句柄并存写回全成功、各自读回、其他地址与 `endAddr` 之后地址不变。与第 23 轮逐字 `enumerateIterMut*` 在**顺序先写后 `next`** 纪律下任意 `n` 步结果精确相等（`raw_loop_eq_aeneas_enumerate_iterMut` 第 642 行、`raw_not_loop_eq_aeneas_not_iterMut` 第 654 行）。**边界**：任意交错多 loan 写时序与 Aeneas 延迟 `back` 闭包模型的等价未证；`allocId`/`live`/`Option` 失败抽象不等同官方 SB/TB 或真实 raw pointer UB 语义。
- **`VecReallocAllocProofs.lean`**（`VecReallocModel`，451 行，审计 19 项标准公理子集（6 项 0 公理），[axioms](compiler-research-vec-realloc-axioms.log)、[typecheck](compiler-research-vec-realloc-typecheck.log)）：直接复用已证 `BorrowAllocProof` 分配器，`vecPush_in_place_spec`（原地 `len < cap` 不改 `allocId`/`base`/`cap` 与其他分配块 `ptrRead`）、`vecPush_realloc_spec`（满容量扩容分配新块拷贝后 `dealloc` 旧块，旧指针读写一律 `none`）、`vecPushList_spec`（任意序列 `len` 与 `elems.flatten` 正确）、`vecTruncate_spec`（保持 `cap`/指针/堆不变）与 `truncate_then_push_in_place`。**边界**：仅建模 alloc-copy-dealloc 扩容（非真实 `realloc` 原地扩块分支），未建模容量溢出/OOM/ZST/`u64` 字节编解码与真实 `GlobalAlloc`。
- **`LlvmFragmentSemanticsProofs.lean`**（`LlvmFrag`，903 行，审计 26 项标准公理子集（5 项 0 公理），[axioms](compiler-research-llvm-frag-axioms.log)、[typecheck](compiler-research-llvm-frag-typecheck.log)）：小型 LLVM 片段解释器（`ctpop`/`trunc`/`select`/`icmp`/`xor`/`mul`/`add`/`shl`/GEP/`load`/`store`/PHI/`br`/LCSSA PHI）上证 5 个探针 AST 对全部输入在 `range` 元数据与内存不交前提下等于 `StdRichFmtProof` 模型（`count_ones`=`popcount64`、`map_or`、`is_none_or`、`unwrap_or_else` 的无分支 `add` 公式、`slice_all` 循环等于 `sliceIterAllModel`）。并核实 default 与 `+popcnt` 函数 `.ll` 逐字节相同（`d8418102…30cf`）。**边界**：仅 `LlvmFrag` 片段语义，非官方 LLVM/Alive2 或机器码语义；无 `poison`/`undef`；`asm` 屏障/lifetime 建模为 `.nopInst`；内存为精确地址关联表。
- **原生 corroboration（经验证据）**：[原生测试源码](compiler-research-r24-native-corroboration.rs) / [原生运行日志](compiler-research-r24-native-corroboration.log)（`rustc 1.102.0-nightly` `-O`，`BUILD_EXIT=0`、`RUN_EXIT=0`、0 编译警告、`R24_NATIVE_ALL_PASS`），多 `&mut` 并存写回/多句柄 raw 指针/truncate+push/连续 push 与 5 个 std 函数对照全部 PASS；明细见 [compiler-research-r24-verification-summary.json](compiler-research-r24-verification-summary.json)。经验测试不替代形式等价证明。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5440 条 = 全部 5416 条历史路径 + 24 个二十三续新增文件，exit 0、5440 行 `: OK`、0 FAILED）。

### 4.23 二十四续（Option B）：`count_unknowns` 真实 MIR 形状上的迭代器/闭包与 `while` 改写形式等价（`CountMir.evalBlocks` 语义内）

机器明细、AST 与真实 `.mir` 逐块对应表及哈希见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json) 的 `round25_optionB_mir_iterator_closure_equiv`；路线图完整描述见 `compiler-research-roadmap.md` 4.7 节。新模块 1485 行，在独立目录、独立 `lean.exe` 进程中先删旧 `.olean` 重编译，`EXIT=0`、0 警告、0 `sorryAx`；去注释代码 0 `axiom` 声明、0 `sorry`/`admit`；[AuditCountIteratorMir.lean](compiler-aeneas-proof/AuditCountIteratorMir.lean)（审计脚本）审计 **26 个 `#print axioms` 项**（跨行解析并同时统计 `depends on axioms` 与 `does not depend on any axioms`）全部 ⊆ `{propext, Classical.choice, Quot.sound}`，其中 5 个项为 0 公理。 **等价仅在本文预算化 MIR 片段解释器 `CountMir.evalBlocks` 语义内成立，非官方 rustc/Miri 语义或 Charon/Aeneas 翻译可靠性证明。**

- **[CountIteratorMirEquiv.lean](compiler-aeneas-proof/CountIteratorMirEquiv.lean)**（`CountMir` 命名空间，1485 行；[typecheck](compiler-research-count-mir-iter-typecheck.log) / [axioms](compiler-research-count-mir-iter-axioms.log)，26 项审计全为标准三公理子集、5 项 0 公理）：
  - 统一 `MFunc` AST 解释器执行**未改真实 MIR 形状的 3 个函数体**（主函数 `bb0..bb5` + 两个局部闭包）+ 按真实 `rust-src` 体建模的 std `MFunc` AST（`Option::map_or`、`slice::Iter::fold` do-while、`map_fold` 闭包、`usize` `Sum` 闭包、`ctpop` 内建），以及改写 `while` 真实 MIR 的 10 块 `bb0..bb9`（`assume` 长度上界、`assert` 越界检查、裸切片索引、`ctpop` 调用、`IntToInt` 与回绕 `Add`）。外部 std 源码出处与 SHA-256 见 [core std 源码片段与哈希](compiler-research-r25-core-std-excerpts.txt)。
  - 程序对应性经脚本逐块核验：基本块标签集合与真实 `.mir` 全同，非 `Storage` 语句数除声明的裸指针临时折叠（未改 `closure#0` `bb0` 12 个 `NonNull`/`Transmute` 临时折叠进 `iterFromVec`；改写 `bb2` `_19`/`_17` 2 个临时折叠进 `rawSliceOfVec`）外全部一一对应，每块 1 个终结符（[compiler-research-r25-verification-summary.json](compiler-research-r25-verification-summary.json)）。改写 `.mir` 由 `count-real-ws` 新跑 `cargo rustc --release --offline -- --emit=mir` 导出（[MIR cargo 日志](compiler-research-count-rewrite-mir-cargo.log) `CARGO_MIR_EXIT=0`），源目录经程序逐字节断言只差 `count_unknowns` 一个函数体（[最小改写 diff](compiler-real-count-minimal-rewrite.diff)）。
  - 主定理 `count_unknowns_mir_rewrite_equiv`（[第 1410 行](compiler-aeneas-proof/CountIteratorMirEquiv.lean#L1410)）：所有满足 `len ≤ 2^60-1` 的输入下两解释器结果相等且都等于 `unknownsSum uo`；`count_unknowns_mir_toNat_spec`（第 1473 行）在非回绕 `sum < 2^64` 下把返回值 `.toNat` 连到精确 `Nat` popcount 和。预算单调性 `evalBlocks_mono` 已证，支持小预算 `rfl` 规格组合提升。
- **边界**：非 `.mir` 解析器（手工转录 + 语句/标签计数核验）；std 泛型以 `rust-src` 体写成 AST 模型而非完整 std MIR 抽取；指针 `NonNull`/`Transmute` 抽象为切片窗口；panic/`unreachable` 为终止错误码（已证路径均 `.val` 不触发），无 unwinding；`usize` 加法为 release 回绕 `BitVec` 语义（`Nat` 精确和另需 `hsum` 界）。**Option B 仍未完成**：`and_assign`/`or_assign` 的 `zip` 闭包与 `replace_unknowns` 路径的真实 MIR 等价、未改源 `count_unknowns` 直接经 Charon/Aeneas 到 Lean 未改源精化（第 21/22 轮精化仍在最小改写副本）、官方 Rust/MIR 语义与翻译器可靠性。
- **顺手小清理（按用户确认执行）**：修复了 [VERIFICATION.md](VERIFICATION.md) 中 13 处历史相对链接多写的 `trit-parity-results/` 前缀（13 个链接实例、12 个不同 Markdown 链接串，目标文件全部存在且在 `SHA256SUMS` 内，历史正文未改），修复后全文件相对链接断链数为 **0**；`SHA256SUMS` 已同步重算并全量校验。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5449 条 = 二十三续清单 5440 条 + 二十四续新增 9 条，exit 0、5449 行 `: OK`、0 FAILED）。

### 4.24 二十五续：形式 `.mir` 解析证明与 `MirFull` 显式指针/四态 unwinding 解释器上的 `count_unknowns` 等价

本轮针对用户选中的 `CountMir.evalBlocks` 六条范围边界段落做推进，新增 **9 个 Lean 模块 + 1 个审计 `.lean`**（共 10 个新 Lean 文件）及 15 个新证据/溯源/外部测试文件（共新增 25 个文件；不覆盖任何既有已入清单文件）。所有 Lean 模块均在全新 staging 目录按拓扑序先删 `.olean`、在 Windows Job Object **6 GiB 提交内存硬上限**下单进程串行编译后，字节原样拷入交付目录：[typecheck 日志](compiler-research-r26-mir-full-typecheck.log) 显示 9 个模块全部 `EXIT=0`、**0 警告**、0 `sorryAx`，每个模块 `.olean` 均非空实体（>0.49 MB）；全部交付 `.lean` 去注释/块注释后 `sorry`/`admit`/`axiom`/`native_decide`/`bv_decide` token 数均为 **0**。

**Lean 模块与主定理**（链接 `#L` 行号已逐条核验指向对应定理/定义行）：

| 模块 / 审计文件 | 行数与卫生 | 内容与本轮角色 | 主定理 / 定义锚点 |
|---|---|---|---|
| [MirFullSemantics.lean](compiler-aeneas-proof/MirFullSemantics.lean) | 517 行；0 axiom/sorry/admit | 纯 `Nat`/`Bool`/`List`/枚举 AST（全部 `DecidableEq`）、`MVal`（指针 `ptr PRef`、胖指针 `fat dataAddr lenW`、结构 `prod`、选项 `opt`）、四态 `Outcome`（[Outcome](compiler-aeneas-proof/MirFullSemantics.lean#L113)）、`evalBlocks`（[evalBlocks](compiler-aeneas-proof/MirFullSemantics.lean#L372)）与 `initMem`/`sliceMem` 显式字节地址内存 | `Outcome` / `evalBlocks` / `initMem`（上述链接） |
| [MirTokenParser.lean](compiler-aeneas-proof/MirTokenParser.lean) | 456 行；无 `Char`/`String` 残留 | token 级严格递归下降文法：place/rvalue/二元运算/转换/`Option` 变体/`switchInt`/`assert`（含诊断负载括号配平跳过）/`call`/`drop`/`assume`/`resume`；任何未识别 token 或尾随未消耗 token 返回 `none` | `parseBodyLine` / `parseRVal` / `parsePlaceGen` |
| [MirAsciiParser.lean](compiler-aeneas-proof/MirAsciiParser.lean) | 297 行 | ASCII `List Nat` 码词法器与 `scopeDepth` 行状态机；`parseMirLinesC`（[parseMirLinesC](compiler-aeneas-proof/MirAsciiParser.lean#L252)）直接以逐行 ASCII 码列表为输入；`parseLinesC_append` 与组合引理（[parseLinesC_append_eq](compiler-aeneas-proof/MirAsciiParser.lean#L291)） | [parseMirLinesC](compiler-aeneas-proof/MirAsciiParser.lean#L252)、[parseLinesC_append_eq](compiler-aeneas-proof/MirAsciiParser.lean#L291) |
| [MirAsciiChunksU.lean](compiler-aeneas-proof/MirAsciiChunksU.lean) / [MirAsciiChunksR.lean](compiler-aeneas-proof/MirAsciiChunksR.lean) | 各为纯 `Nat` 列表 + `by decide` 块定理 | 28 + 14 = **42 个分块内核 `by decide` 定理**（每个独立检查，总定理按常量引用链组合、不重复归约整串解析）；两主解析定理公理均仅 `propext` | [parse_mir_lines_u_ok](compiler-aeneas-proof/MirAsciiChunksU.lean#L545)、[parse_mir_lines_r_ok](compiler-aeneas-proof/MirAsciiChunksR.lean#L284) |
| [MirFullEquiv.lean](compiler-aeneas-proof/MirFullEquiv.lean) | 450 行 | `evalBlocks_succ`、非预算耗尽结果预算单调性（[evalBlocks_mono](compiler-aeneas-proof/MirFullEquiv.lean#L190)，覆盖 `.ok`/`.panicked`/`.ub`）、各 `blk_*` 块组合子与 `blk_assert_false_continue`；`pc64_toNat` 与无条件模定理（[foldPopSum_toNat_mod](compiler-aeneas-proof/MirFullEquiv.lean#L82)） | [evalBlocks_mono](compiler-aeneas-proof/MirFullEquiv.lean#L190)、[foldPopSum_toNat_mod](compiler-aeneas-proof/MirFullEquiv.lean#L82) |
| [MirFullRewriteSpec.lean](compiler-aeneas-proof/MirFullRewriteSpec.lean) / [MirFullUnmodSpec.lean](compiler-aeneas-proof/MirFullUnmodSpec.lean) | 干净 staging 编译 `EXIT=0` | 在 `initMem` 显式内存上对 `FR`（改写内联 10 块）与 `FU`（未改内联 14 块）做循环归纳与函数规格（[spec_fr](compiler-aeneas-proof/MirFullRewriteSpec.lean#L173)、[spec_fu](compiler-aeneas-proof/MirFullUnmodSpec.lean#L215)） | [spec_fr](compiler-aeneas-proof/MirFullRewriteSpec.lean#L173)、[spec_fu](compiler-aeneas-proof/MirFullUnmodSpec.lean#L215) |
| [MirFullResults.lean](compiler-aeneas-proof/MirFullResults.lean) + [AuditMirFullResults.lean](compiler-aeneas-proof/AuditMirFullResults.lean) | 278 行（审计 34 项） | 直接作用在 `parseMirLinesC` 解析输出上的 headline 等价、精确 `Nat` 和、无条件模定理、真实 `bb12` 溢出 panic vs `bb9` 回绕、跨函数 unwind/cleanup/drop 与四态分离闭项定理 | [parsed_count_unknowns_equiv](compiler-aeneas-proof/MirFullResults.lean#L38)、[parsed_count_unknowns_nat_exact](compiler-aeneas-proof/MirFullResults.lean#L53)、[parsed_rewrite_nat_mod_unconditional](compiler-aeneas-proof/MirFullResults.lean#L75)、[test_unwind_cross_fn_cleanup_drop_trace](compiler-aeneas-proof/MirFullResults.lean#L229) |

**干净编译与 `#print axioms` 审计实测**：[AuditMirFullResults.lean](compiler-aeneas-proof/AuditMirFullResults.lean) 在 staging 干净构建产物上审计 **34 个 `#print axioms` 项**（多行日志同时解析 `depends on axioms` 与 `does not depend on any axioms` 两种格式，脚本断言解析条数 `34 == 预期 34`，全部常量存在、无 `Unknown constant`）。结果 **34/34 公理集合 ⊆ `{propext, Classical.choice, Quot.sound}`**，`sorryAx = 0`、`_native` 公理 = 0、非标准公理 = 0；其中 **0 项为 0 公理**（全部至少依赖标准公理 `propext`，如实报告，不虚报 0 公理项数）：按公理集合细分及原始 `#print axioms` 输出见 [公理审计日志](compiler-research-r26-mir-full-axioms.log)。两条主解析定理 `parse_mir_lines_u_ok`/`parse_mir_lines_r_ok` 的 `#print axioms` 传递覆盖其引用的全部 42 个分块 `by decide` 证明，公理均仅 `[propext]`。全部编译日志（每块含 `JOB_ASSIGNED=1`、峰值内存 `PEAK_PROC_MB`、耗时与 `EXIT=` 行）见 [typecheck 日志](compiler-research-r26-mir-full-typecheck.log)。

**六条选中边界的逐项推进与仍保留的诚实边界**：

1. **手工转录 AST → 形式 `.mir` 解析器 + 内核 `by decide` 解析证明（核心突破）**：真实 `.mir` 文本取自 `cargo rustc --release --offline` 开启 **rustc 自身 MIR 内联器**（`-Z inline-mir=yes -Z inline-mir-threshold=1000 -Z inline-mir-hint-threshold=1000`）在两个真实 crate（未改 `native-diff-ws` 的 `trit-core-orig`、改写 `count-real-ws` 的 `trit-core`）中发射的 `TriVec::count_unknowns`（全 `.mir` 中函数行范围分别为 53974–54302 共 329 行 LF、53974–54139 共 166 行 LF，CR 字节数为 0；[未改内联函数 .mir](compiler-research-r26-unmod-inlined-count-unknowns.mir)、[改写内联函数 .mir](compiler-research-r26-rewrite-inlined-count-unknowns.mir)、[MIR 导出溯源日志](compiler-research-r26-mir-export-provenance.log)）。[parse_mir_lines_u_ok](compiler-aeneas-proof/MirAsciiChunksU.lean#L545)（`parseMirLinesC 1000 ALL_LINES_U = some FU`）与 [parse_mir_lines_r_ok](compiler-aeneas-proof/MirAsciiChunksR.lean#L284)（`parseMirLinesC 2000 ALL_LINES_R = some FR`）由 Lean 内核 `by decide` 分块证明（公理仅 `propext`），并通过 `parseLinesC_append_eq` 按定理常量引用组装。脚本直接解析交付 `.lean` 中 `C_U_*`/`C_R_*` ASCII 码列表重构字节流，SHA-256 与纯 LF `.mir` 切片**逐字节相等**（U `ee9f66de…9595d`、R `e76d5ee7…eaa4014`；[解析溯源核验日志](compiler-research-r26-parser-provenance.log)、[解析溯源 JSON](compiler-research-r26-parser-provenance.json)）。**0 非 `Storage` 语句折叠**：`FU` 35 个非 `Storage` 语句 + 14 个终结符、14 个块标签 `0..13` 与原文完全一致；`FR` 23 个语句 + 10 个终结符、10 个块标签 `0..9` 完全一致。仅跳过 `scope`（配平 `scopeDepth`）、`let`、`debug`、`StorageLive`/`StorageDead` 标记与花括号；未识别行或非完整 token 消耗一律使 `parse` 返回 `none`（此时 `by decide` 会失败，不可能静默放过）。*诚实剩余边界*：Lean 定理输入表示是 `List (List Nat)` ASCII 行而非 `String`，`String` 文本到 ASCII 行的转换对应由脚本+SHA-256 核验而非内核定理（工程原因：早期对单块 13 KB `String` 直接 `by decide` 触发内核 `String.toList`/`Char` 归约 `std::bad_alloc`（`EXIT=3221226505`），随后改为 `List Nat` 分块架构并为全部 Lean 编译加 Job Object 硬内存上限；修复后峰值提交内存稳定在约 3.5–3.88 GB，编译秒级完成）；解析器文法覆盖这两函数用到的 MIR 语法子集，其他未支持 MIR 语法会显式拒绝（返回 `none`）而非已证支持。
2. **外部 std 手工 `rust-src` AST → rustc 自身内联的真实 MIR**：std `Option::map_or`、闭包、`Iter`/`map_fold`/累加逻辑全部由 **rustc 自己的 MIR 内联器**内联进局部 `count_unknowns` 函数体，不再手写 std AST。内联后剩余 `Call` 目标**只有** MIR 原语内建 `ctpop::<u64>`（两者）与 `ptr_offset_from_unsigned::<u64>`（未改版）；内建在 rustc 中没有 MIR 体，解释器按内建原语转移建模（`ctpop` 用 `BitVec.cpop` 得 `u32` 再转 `u64`，`ptr_offset_from_unsigned(end,start)` 计算 `(endByte - startByte)/8` 并在 `start > end` 前置条件违反时报 `.ub`）。*诚实剩余边界*：未形式证明 rustc MIR 内联器本身的正确性，等价定理是在内联后真实 `.mir` 的解析 AST 上于 `MirFull.evalBlocks` 语义内证明的。
3. **裸指针切片窗口抽象 → 显式字节地址指针与内存模型（0 非 Storage 语句折叠）**：`mem : List (Nat × MVal)` 按字节基地址存结构体/字（切片第 `j` 字在 `D + 8*j`，`TriVec` 在 `T`）；细指针携带 `PRef`（字节基地址 + 纯 `field`/`variant` 内部投影路径），胖切片指针携带数据字节地址与长度；支持 `deref`/`field`/`as Some` 变体投影/切片下标寻址、`&` 取地址、`Transmute`（指针恒等）、`PtrToPtr`（胖取数据地址）、`IntToInt`（`u32→usize` 零扩展经 `toNat`/`ofNat`）、`Offset`（按 `u64` 步长 8 字节加地址）和指针相等比较——内联 AST 中所有指针/字段临时语句全部 1 对 1 执行，无切片窗口折叠。闭项 `by rfl` 定理证明：当 `mem` 中切片只分配 2 个字而 `Vec.len` 声称 5 时，真实 `FU` 与 `FR` 都在读第 3 个未分配地址时返回 `.ub 900003`（[real_FR_unallocated_read_is_ub](compiler-aeneas-proof/MirFullResults.lean#L272)、[real_FU_unallocated_read_is_ub](compiler-aeneas-proof/MirFullResults.lean#L275)）；真实 `FR` 在 `len` 字段为 `2^60` 时违反 `assume(len ≤ 2^60-1)` 返回 `.ub 900002`（[real_FR_assume_violation_is_ub](compiler-aeneas-proof/MirFullResults.lean#L263)）。*诚实剩余边界*：内存是只读 `MVal` 槽关联表（`count_unknowns` 只写局部变量），不含内存写、分配器、指针 provenance/tag 或 Stacked/Tree Borrows 别名模型；指针字节地址用 `Nat` 线性加法（不做 2^64 地址回绕）。
4. **panic/UB 同错误码、无 unwinding/drop → 四态 `Outcome` + 可执行 unwind/cleanup/drop 轨迹语义**：`Outcome` 严格分为 `.ok v`、`.panicked code cblocks drops`（带 panic 码、cleanup 块轨迹、drop 记录轨迹）、`.ub code`、`.outOfBudget` 四个构造子。`assert` 失败是 panic（码 `PC_ASSERT_BASE + 块号`）并按其 `unwind` 目标转移（`uContinue` 向调用者传播 `.panicked`；`uUnreachable` 将 panic 转成 `.ub`；`uBlock lbl` 跳到清理块并把 `lbl` 记入 `cblocks`，经 `.resume` 带着原 panic 码退出）；`assume` 失败与 `unreachable` 产生 `.ub`；预算耗尽一律 `.outOfBudget`（绝不与 UB/panic 混淆）。闭项 `by rfl` 定理证明跨函数两层 unwinding 先执行被调方清理块 10、再进入调用方清理块 20 并执行 `dropS`/`dropT`，最终返回 `.panicked 7000 [10, 20] [50, 30, 31]`（[test_unwind_cross_fn_cleanup_drop_trace](compiler-aeneas-proof/MirFullResults.lean#L229)），并证明清理死循环耗尽预算返回 `.outOfBudget`（[test_outOfBudget_distinct_everywhere](compiler-aeneas-proof/MirFullResults.lean#L246)）。*诚实剩余边界*：这是本文解释器片段内的 unwinding/drop 控制流模型而非 Rust panic runtime/`catch_unwind` 链接；`drop` 只记录槽位轨迹并把 `dropS` 槽位置 `undef`，**不执行用户 `Drop::drop` 函数体**（`count_unknowns` 已证路径不进入任何清理块，drop 轨迹语义在专门测试 AST 上证明）；`assert` 诊断消息字符串 token 在括号内按配对结构跳过、不存入 AST（失败码由块标签决定）。
5. **算术与 `Nat` 精确和：`sum < 2^64` 前提去除 + 重要真实 MIR 发现修正 Round 25 模型**：一方面，改写 `FR`（release `while`）的块确实用回绕 `Add`，本轮证明**无条件模定理** [parsed_rewrite_nat_mod_unconditional](compiler-aeneas-proof/MirFullResults.lean#L75)：其 `.ok` 结果 `.toNat = natPopList xs % 2^64` **不再需要 `sum < 2^64` 前提**（只需真实 MIR 中 `assume` 的切片长度上界 `len ≤ 2^60-1` 与预算下界），底层通用引理是 [foldPopSum_toNat_mod](compiler-aeneas-proof/MirFullEquiv.lean#L82)。另一方面，真实内联 `.mir` 揭示了一个 Round 25 简化 std 模型掩盖的事实：**未改 `map().sum()` 中的 `<usize as Sum>::sum` 闭包在真实 MIR 中使用 `AddWithOverflow` + `assert(!overflow)`（带 `unwind continue`）**，即 `#[rustc_inherit_overflow_checks]` 使 `Sum` 即便在 release 也检查溢出；而改写 `while` 用普通回绕 `Add`。因此数学和溢出（`≥ 2^64`）时**两实现本就不等价**：未改版 panic、改写版回绕——本轮在真实块上分别证明 [unmod_bb12_overflow_panics](compiler-aeneas-proof/MirFullResults.lean#L100)（`FU` `bb12` 对任意满足溢出不等式的累加器/字返回 `.panicked (7000+12) = .panicked 7012`，对一切 `fuel ≥ 1`）与 [rewrite_bb9_wrap_step](compiler-aeneas-proof/MirFullResults.lean#L144)（`FR` `bb9` 回绕 `Add` 并跳回 `bb1`）。在**非溢出** `natPopOpt uo < 2^64` 与 `len ≤ 2^60-1` 下，证明解析后两实现完全相等并都等于精确 `Nat` popcount 和（[parsed_count_unknowns_equiv](compiler-aeneas-proof/MirFullResults.lean#L38)、[parsed_count_unknowns_nat_exact](compiler-aeneas-proof/MirFullResults.lean#L53)）。同时注意 `len ≤ 2^60-1` 数学上并不蕴含 `sum < 2^64`（`64×(2^60-1) = 2^66-64 > 2^64`；物理内存限制使超大切片实际无法存在，但形式定理显式区分非回绕与模结论）。
6. **解释器片段语义与官方 rustc/Miri 对拍边界**：等价与规格定理仍是在本文形式片段解释器 `MirFull.evalBlocks` 语义内成立，**未与官方 Miri（Stacked/Tree Borrows）做等价对拍**。已用脚本+日志证明本机离线 nightly 工具链（`rustc 1.102.0-nightly (739adecd4 2026-11-24)`）**未安装 `miri` 组件**（`rustup component list --installed` `EXIT=0` 列出 6 个组件无 `miri`，工具链 `bin` 目录无 `miri`/`cargo-miri` 二进制；[Miri 安装状态日志](compiler-research-r26-miri-availability.log)），未联网安装。作为**明确标注为非官方 Miri 的编译器级交叉实证**（均实测 `EXIT=0`）：
   - **rustc UB 前置条件检查 + 溢出检查原生运行**（`RUSTFLAGS="-Z ub-checks=yes -C overflow-checks=yes"`，release）：既有 harness（[UB-check 原 harness 日志](compiler-research-r26-ubchecks-native-harness.log)）构建 `CARGO_EXIT=0`、运行 `RUN_EXIT=0`，`HARNESS_ALL_PASS`（含 `SECTION_C_count_unknowns PASS cases=2000000`，日志仅有源码既有的 `cfg(kani)` lint 警告）；另写独立跨 crate harness（[跨 crate harness 源码](compiler-research-r26-ubcheck-harness.rs)）直接以 path 依赖链接未改 `trit-core-orig` 与 `count-real-ws` 的 `trit-core`，2,000,000 组随机/边界输入对拍 `count_unknowns`、切片 popcount 和与逐元素逻辑计数（`R26_UBCHECK_CROSS_CRATE_COUNT_PASS cases=2000000 unknowns_some=1781180 unknowns_none=218820`，`CARGO_EXIT=0`、`RUN_EXIT=0`，[UB-check 跨 crate 日志](compiler-research-r26-ubchecks-count-real-ws.log)）。
   - **rustc 内置编译期 MIR 解释器 CTFE**（[CTFE 测试源码](compiler-research-r26-ctfe-parity.rs)、[CTFE 编译/运行日志](compiler-research-r26-ctfe-rustc.log)）：以 `rustc -C opt-level=0 -C overflow-checks=yes` 编译含 540 个 `const` 块共 **1620 条编译期断言**的测试文件，由 CTFE 解释执行受检 `+` 累加 popcount、双路展开累加与独立逐位 `(w >> b) & 1` 计数三种实现并全部与 Python 独立计算的精确整数结果比对通过（`CTFE_RUSTC_EXIT=0`、`CTFE_BINARY_RUN_EXIT=0`）。CTFE 是编译期常量求值解释器（含溢出 panic 检查），**不是完整 Miri**，不检查 Stacked/Tree Borrows 借用别名规则。

**其余 Option B 未做项保持不变（如实列出）**：`and_assign`/`or_assign` 的 `zip`/`map` 闭包与 `replace_unknowns` 路径同等 MIR 等价证明、未改源码 `count_unknowns` 直接经 Charon/Aeneas 提取推回到未改源 Lean `count_unknowns` 精化（既有第 21/22 轮 `count_unknowns` 精化仍在最小改写副本或经 List 桥接）、Charon/Aeneas 翻译器可靠性证明仍未完成。明细见 [bridge JSON](compiler-research-real-dependency-bridge.json) 的 `round26_formal_mir_parse_ptr_unwind`、[gap-matrix JSON](compiler-research-gap-matrix.json) 与 [R26 汇总 JSON](compiler-research-r26-verification-summary.json)。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5474 条 = 二十四续清单 5449 条 + 二十五续新增 25 条，exit 0、5474 行 `: OK`、0 FAILED）。

### 4.25 二十六续：官方 Miri 实证交叉核验与 `parseMirStringLines` 逐行 `String` 内核桥

本轮执行用户选定的 **Option A**（用户明确授权联网安装与当前工具链匹配的官方 `miri` 组件并跑官方 Miri 对拍，同时用逐行小 `String` 在内存硬上限下做内核 `by decide` 闭合 R26 的 ASCII `List Nat` 输入表示边界）。新增 **9 个 `.lean`**（8 个代码模块 + 1 个审计脚本）和 **20 个非 Lean 证据/溯源/脚本文件**，共 **29 个新文件**（不覆盖任何既有已入清单文件）。

### 1. 官方 Miri 安装与 Stacked Borrows / Tree Borrows 实证（实证，非形式等价定理）

- **安装与 sysroot（用户明确授权联网）**：在锁定到 scratch 的 `RUSTUP_HOME`/`CARGO_HOME` 中执行 `rustup component add miri --toolchain nightly-2026-11-25-x86_64-unknown-linux-gnu`，`MIRI_COMPONENT_ADD_EXIT=0`；已装组件从 6 个变为 7 个（新增 `miri-x86_64-unknown-linux-gnu`），`cargo miri --version` 输出 **`miri 0.1.0 (739adecd44 2026-11-24)`**（对应 `rustc 1.102.0-nightly (739adecd4 2026-11-24)`），详见 [Miri 组件安装日志](compiler-research-r27-miri-install.log)。首次 `cargo miri setup --offline` 因本地 cargo 离线缓存缺 `wasip1` 等 std sysroot 依赖而失败（`EXIT=1`，未隐瞒）；按用户对官方 Miri 联网安装/运行的授权改为在线 `cargo miri setup`（`MIRI_SYSROOT` 显式指向 scratch 目录 `/tmp/trit-parity-tools-20261222/miri-sysroot-r27`，不污染全局 cache），**`CARGO_MIRI_SETUP_ONLINE_EXIT=0`**（46.69s 完成 sysroot 构建，见 [Miri sysroot 在线构建日志](compiler-research-r27-miri-setup-online.log)）。
- **运行环境口径**：所有 Miri 测试通过官方 `cargo miri run` 执行（非直接调 `cargo-miri`，后者曾提示必须由 `cargo miri` 调用并设置 `RUSTC`），`--release --offline`、默认 Miri 隔离开启（未用 `-Zmiri-disable-isolation`），`MIRI_SYSROOT` 指向上述 scratch sysroot。Miri 官方日志注明 `opt-level` 被 Miri 忽略，但 profile 的 `overflow-checks`/`debug-assertions` 设置仍生效——`--release` 下普通 `+` 溢出检查关闭（改写 `while` 回绕），而 `Sum` 的溢出检查由 `#[rustc_inherit_overflow_checks]` 继承。
- **Miri 测试源码**：[Miri 正面差分 harness 源码](compiler-research-r27-miri-harness-pos.rs)（正面差分，path 依赖直接链接未改 `trit-core-orig` 与 `count-real-ws` 的 `trit-core`）、[Miri 越界负对照源码](compiler-research-r27-miri-harness-oob-neg.rs)（故意越界负对照）、[Miri 溢出算术对照源码](compiler-research-r27-miri-harness-ovf.rs)（溢出算术对照）。

| 官方 Miri 运行 | 借用模型与 `MIRIFLAGS` | 预期性质 | 实测结果与日志 |
|---|---|---|---|
| `count_unknowns` 正面对拍（[官方 Miri SB 差分日志](compiler-research-r27-miri-sb-differential.log)） | Stacked Borrows（默认 `MIRIFLAGS=""`） | 预期无 UB、`EXIT=0` | **`MIRI_SB_POS_EXIT=0`**，`MIRI_POS_DIFF_PASS cases=2000 unknowns_some=1409 unknowns_none=591`（未改迭代器链 == 改写 `while` == 切片 popcount 和 == 逐元素逻辑计数；`None`/`Some` 两种 `unknowns` 分支都覆盖，隔离开启无 UB） |
| `count_unknowns` 正面对拍（[官方 Miri TB 差分日志](compiler-research-r27-miri-tb-differential.log)） | Tree Borrows（`MIRIFLAGS=-Zmiri-tree-borrows`） | 预期无 UB、`EXIT=0` | **`MIRI_TB_POS_EXIT=0`**，同样 `MIRI_POS_DIFF_PASS cases=2000 unknowns_some=1409 unknowns_none=591` |
| 故意越界负对照（[SB 越界 UB 捕获日志](compiler-research-r27-miri-sb-oob-ub-caught.log)） | Stacked Borrows（默认） | **预期 Miri 抓 UB、非零退出** | **`MIRI_SB_OOB_RAW_EXIT=1`**（原始退出码 1）；官方 Miri 报 `error: Undefined Behavior: memory access failed: attempting to access 8 bytes, but got alloc308+0x18 which is at or beyond the end of the allocation of size 24 bytes`，精确定位 `miri_oob_neg.rs:6:24`（`p.add(3).read()`）并指出分配点第 2 行；越界后的 `UNREACHABLE_IF_UB_NOT_CAUGHT` **未打印执行**（脚本断言确认） |
| 故意越界负对照（[TB 越界 UB 捕获日志](compiler-research-r27-miri-tb-oob-ub-caught.log)） | Tree Borrows（`-Zmiri-tree-borrows`） | **预期 Miri 抓 UB、非零退出** | **`MIRI_TB_OOB_RAW_EXIT=1`**（退出码 1），同样精确 `Undefined Behavior` 越界诊断且越界后语句未执行 |
| 溢出算术对照（[SB 溢出算术对照日志](compiler-research-r27-miri-sb-overflow-arith.log)） | Stacked Borrows（默认） | 同一 `AddWithOverflow` 溢出标志为真、release `+` 回绕 | **`MIRI_OVF_SB_EXIT=0`**：`MIRI_OVERFLOW_ARITH_PASS acc=18446744073709551606 inc=64 add_with_overflow=(54, true) release_plus_wrap=54 (non_overflow: (74, false))` |
| 溢出算术对照（[TB 溢出算术对照日志](compiler-research-r27-miri-tb-overflow-arith.log)） | Tree Borrows（`-Zmiri-tree-borrows`） | 同上 | **`MIRI_OVF_TB_EXIT=0`**：同样 `MIRI_OVERFLOW_ARITH_PASS` 行 |

**Miri 实证边界（如实声明）**：① 这些是**官方 Miri 下的运行时实证测试**，不是 Lean 形式定理、也不证明所有输入上与官方 Miri 语义等价；每个借用模型跑 2,000 组确定性边界/随机用例（原生 `-Z ub-checks=yes` 已覆盖 200 万例）。② 故意越界负对照是在独立 3 元素 `Vec` 上故意触发 UB（用来证明 Miri 确实在解释执行并抓 UB），**不是**在 `count_unknowns` 里触发了 UB——`count_unknowns` 在 SB 和 TB 下均为无 UB 的 `.val` 正常结束。③ `count_unknowns` 在物理内存上无法让 popcount 总和达到 `2^64` 溢出（需 `≥ 2^58` 个 `u64` 字、约 2 EiB 切片数据），故 Miri 溢出测试在 [Miri 溢出算术对照源码](compiler-research-r27-miri-harness-ovf.rs) 中直接测试与真实 MIR 一致的算术原语（`core::intrinsics::add_with_overflow` 对 `release +`）验证 `Sum` 溢出标志与 release 回绕差异；真实 `FU` `bb12` 与 `FR` `bb9` 块的溢出分歧已由 R26 形式定理 `unmod_bb12_overflow_panics` / `rewrite_bb9_wrap_step` 证明。

### 2. 逐行 `String` 内核 `by decide` 解析桥：闭合 R26 的 ASCII `List Nat` 输入表示边界

- **小样本测速与内存硬上限实证（按方案要求先测速）**：先用 Windows Job Object 硬内存上限隔离测试，确认纯 `String.toList`（内部经 `String.Internal.toArray` UTF-8 解码）在单块 13 KB `String` 上即使不含解析器也会在 63 秒内达到 6 GiB 上限并受控 `out of memory`（Job 挂载成功，整机内存不受波及）；而**逐行小 `String`** 配足 `maxRecDepth` 后完全可行——最长 374、326 字符在内的 7 行长行样本单文件 7 条 `by decide` 定理实测 `EXIT=0`、峰值仅 2721 MB（3.5 GiB 批次模块实测峰值 818–2860 MB）。
- **Lean 架构（全部内核证明，不重复归约 `String`）**：
  - [MirStrCore.lean](compiler-aeneas-proof/MirStrCore.lean) 定义 [lineCodesOfStr](compiler-aeneas-proof/MirStrCore.lean#L10)：`lineCodesOfStr s := s.toList.map Char.toNat`（`String` → 字符码 `List Nat`）。
  - 6 个只 `import MirStrCore` 的均衡分批模块（如 [MirStrBatchU1.lean](compiler-aeneas-proof/MirStrBatchU1.lean) … [MirStrBatchU4.lean](compiler-aeneas-proof/MirStrBatchU4.lean)，以及 [MirStrBatchR2.lean](compiler-aeneas-proof/MirStrBatchR2.lean)）按估算代价把原 chunk 分配均衡到 4 个 U 模块 + 2 个 R 模块，保持原 chunk 边界（`C_U_0..27`、`C_R_0..13`）不变。每个物理行（含末尾空行字符串）有**独立定理** `lineCodesOfStr "<该行 String 字面量>" = [Nat 码表]` 用内核 **`by decide`** 证明——共 **497 个逐行 `String` `by decide` 定理**（U 330、R 167）。每个 chunk 的 `STRS_*.map lineCodesOfStr = EXPECT_CODES_*` 只用 `simp only [List.map_cons, List.map_nil, 本chunk各逐行定理常量]` 按定理名重写组合，不在 chunk 定理里重新归约 `String`。
  - [MirStringBridge.lean](compiler-aeneas-proof/MirStringBridge.lean) 定义 `String` 行列表解析入口 [parseMirStringLines](compiler-aeneas-proof/MirStringBridge.lean#L22)：`parseMirStringLines fid lines := parseMirLinesC fid (lines.map lineCodesOfStr)`，并证明对**任意** `fid` 和 `List String` 成立的泛型桥定理 [parseMirStringLines_eq_parseMirLinesC](compiler-aeneas-proof/MirStringBridge.lean#L25)（`rfl`）。再内核证明 `ALL_STR_U/R.map lineCodesOfStr = ALL_LINES_U/R`，从而得到 [parse_mir_string_lines_u_ok](compiler-aeneas-proof/MirStringBridge.lean#L39)（`parseMirStringLines 1000 ALL_STR_U = some FU`）与 [parse_mir_string_lines_r_ok](compiler-aeneas-proof/MirStringBridge.lean#L42)（`parseMirStringLines 2000 ALL_STR_R = some FR`）。因此 `String` 文本行到解析器输出的转换链**整条在 Lean 内核里证明**（`String.toList`/`Char.toNat` 也由内核逐行 `by decide` 证明，不再依赖外部 `List Nat` 码表输入）。

**干净从源码整链重编译与公理审计实测**：

| 核验项 | 实测命令口径与结果 | 证据日志 |
|---|---|---|
| 干净整链重编译 | 全新空 staging 目录 `out/` 从 **0 个 `.olean`** 开始，只放入 19 个交付 `.lean`（R26 的 9 个代码模块字节与清单一致 + R26 审计脚本 + 本轮 9 个新 `.lean`）；每次编译 `extra_paths=None`（**不借用任何预编的 `Mir*` `.olean`**）、独立进程、先删目标 `.olean`、Job Object **6 GiB 提交内存硬上限**。结果：**17 个代码模块全部 `EXIT=0`、0 警告**（`.olean` 均非空实体），**2 个审计脚本全部 `EXIT=0`**；`PEAK_PROC_MB` 范围 **444–3934 MB**（全部远低于 6144 MB 硬上限） | [干净整链重编译日志](compiler-research-r27-string-bridge-typecheck.log) |
| `#print axioms` 审计（583 项） | 干净重编译目录内审计：`AuditMirFullResults` 34 项 + [AuditStringBridge.lean](compiler-aeneas-proof/AuditStringBridge.lean) **549 项**（10 个桥接核心/headline 定理 + 42 个 chunk map 引理 + **全部 497 个逐行 `String` 定理逐一列出审计**，非仅抽样）= **583 项**，脚本断言预期数与实际解析报告数完全相等（34、549、总 583），无 `Unknown constant`。**R27 的 549 项全部精确为 `[Classical.choice, Quot.sound, propext]`**，全部 583 项 ⊆ 标准三公理；**0 `sorryAx`、0 `_native` 公理、0 非标准公理、0 项 0 公理**（均含标准公理，不虚报 0 公理项数） | [583 项公理审计日志](compiler-research-r27-string-bridge-axioms.log) |
| 交付源码 `String` 字面量与 `.mir` 逐字符核验 | Python 直接从**最终交付**的 6 个 `MirStrBatch*.lean` 源码中提取 497 个定理 LHS 的 `String` 字面量：① 每个 `String` 字面量字符 `ord` 列表 == 该定理 RHS `List Nat` 字面量（497/497）；② 按 chunk/位置排序后的 `String` 列表 == 交付的纯 LF `.mir` 切片按行拆分列表（含末尾空行）**逐字符相等**（U 330 项、R 167 项，0 行/字符差异） | [交付源码 String 字面量核验日志](compiler-research-r27-string-source-verify.log) |

**直接作用在逐行 `String` 解析结果上的形式定理**（均在 `MirFull` 命名空间，链接指向交付文件精确行）：
- 解析等式：[parse_mir_string_lines_u_ok](compiler-aeneas-proof/MirStringBridge.lean#L39)、[parse_mir_string_lines_r_ok](compiler-aeneas-proof/MirStringBridge.lean#L42)（及任意输入泛型等式 [parseMirStringLines_eq_parseMirLinesC](compiler-aeneas-proof/MirStringBridge.lean#L25)）。
- [string_mir_count_unknowns_equiv](compiler-aeneas-proof/MirStringBridge.lean#L56)：`runParsed` 作用于 `parseMirStringLines` 解析出的 `String` 行 AST 上，未改 `FU` 与改写 `FR` 结果相等且在 `len ≤ 2^60-1` 与非溢出 `natPopOpt < 2^64` 下都等于 `.ok (.u (uSumW uo))`。
- [string_mir_nat_exact](compiler-aeneas-proof/MirStringBridge.lean#L67)：上述非溢出条件下两个 `String` 解析运行的 `outToNat` 都等于精确 `Nat` popcount 和 `some (natPopOpt uo)`。
- [string_mir_rewrite_nat_mod](compiler-aeneas-proof/MirStringBridge.lean#L78)：改写 `FR` 的 `String` 解析运行 `outToNat = some (natPopList xs % 2^64)` **无条件模定理（无需 `sum < 2^64`）**。

**仍保留的诚实边界**：
- `parseMirStringLines` 接收的是 **`List String`（逐行 `String` 文本列表）**；单个整段 `String` 文本切分成 `List String` 这一步没有作为已证内核 `String` 切分函数放进定理前提里（行切分以显式 `List String` 字面量给出，并由脚本逐字符核验与 `.mir` 行完全一致）。普通 `.lean` 文件字符串字面量与磁盘 `.mir` 文件的对应关系与其他源码溯源一样由文件级比对核验。
- 官方 Miri 对拍是**运行时实证**（SB/TB 各 2000 例，不是形式等价定理，也不是穷举所有输入）；Miri 溢出对照测试的是溢出算术原语而非物理上无法存在的 `2^58` 字切片。形式等价定理仍是在本文 `MirFull.evalBlocks` 片段解释器语义内成立，不证明 Charon/Aeneas 翻译可靠性或 rustc 内联器正确性。
- 其余 Option B 开放项不变：`and_assign`/`or_assign` 等需**可写内存**模型的方法 MIR 等价、未改源码直接经 Charon/Aeneas 推回未改源 Lean 精化仍未做。详见 [bridge JSON](compiler-research-real-dependency-bridge.json) 的 `round27_official_miri_and_string_bridge`、[gap-matrix JSON](compiler-research-gap-matrix.json) 与 [R27 汇总 JSON](compiler-research-r27-verification-summary.json)。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5503 条 = 二十五续清单 5474 条 + 二十六续新增 29 条，exit 0、5503 行 `: OK`、0 FAILED）。

### 4.26 二十七续：单整段 `String` 切行解析内核证明与可写 `mem` 存储模型 MIR 等价（`TriVec::not`）

本轮处理用户从 R27 边界列表中选定的两段原文：
1. `parseMirStringLines 接收 List String（逐行 String 列表），单个整段 String 文本切分成行的函数未在内核定理中证明（行切分以显式 List String 字面量给出并由脚本逐字符核验）。`
2. `形式等价仍是在 MirFull.evalBlocks 片段语义内，不证明 Charon/Aeneas 翻译器可靠性或 rustc 内联器正确性；and_assign/or_assign 所需的可写 mem 模型及其 MIR 等价、未改源码 Charon/Aeneas 直接推回仍未做。`

新增 **15 个 `.lean`**（14 个代码模块 + 1 个公理审计脚本）和 **8 个非 Lean 证据/溯源/日志文件**，共 **23 个新文件**（不覆盖任何此前已入 manifest 的 5503 个文件）。

### 1. 单整段 `String` 内部切行并在内核证明解析：闭合第 1 段边界

- **整段 `String` 解析入口（内部自行切行）**：[MirWholeStringBridge.lean](compiler-aeneas-proof/MirWholeStringBridge.lean) 定义 `splitCodesNL`（纯 `Nat` 码表按换行码 `10` 切分，末尾换行后产生尾空行 `[]`，与 Rust `split('\n')` 行为一致）与 [parseMirWholeString](compiler-aeneas-proof/MirWholeStringBridge.lean#L39)：`parseMirWholeString fid raw := parseMirLinesC fid (splitCodesNL (lineCodesOfStr raw))`。定理接收**一个 `raw : String` 参数**，行切分在函数内部由内核归约的 `splitCodesNL` 完成，不再由外部传入切好行的 `List String`。
- **不靠大 `String` 归约的通用符号引理（避免 R26 内核 `String.toList` OOM）**：
  - [splitCodesNL_flattenWithNl](compiler-aeneas-proof/MirWholeStringBridge.lean#L65)（`splitCodesNL_flattenWithNl`）：对**任意**不含换行码 `10` 的码表行列表 `lss` 用归纳法证明 `splitCodesNL (flattenWithNl lss) = lss ++ [[]]`——是对任意行列表的普适符号定理，不是对单一字面量的暴力 `decide`。
  - [parseMirWholeString_join_generic](compiler-aeneas-proof/MirWholeStringBridge.lean#L97)（`parseMirWholeString_join_generic`）：对**任意**满足无换行码条件的 `List String`，`parseMirWholeString fid (joinLinesWithNl ls) = parseMirLinesC fid ((ls.map lineCodesOfStr) ++ [[]])`。证明只用 `String.toList_append` 与 `List.map_append` 做符号重写，**从不**在拼接后的大 `String` 上归约 `String.toList`（因而不会触发 R26 的 6 GiB 内存爆掉）。
  - `RAW_WHOLE_U := joinLinesWithNl PHYS_U`（329 个物理行 `String` 字面量）、`RAW_WHOLE_R := joinLinesWithNl PHYS_R`（166 个字面量）：每一行的 `lineCodesOfStr "<行文本>" = [码表]` 已由 R27 的 **497 个逐行内核 `by decide` 定理**证明（本轮干净重建亦包含并复核了对应依赖模块），经 42 个 `chunk_str_map` 组合为 `phys_u_map_append_eq`/`phys_r_map_append_eq`，最终内核证明 [parse_mir_whole_u_ok](compiler-aeneas-proof/MirWholeStringBridge.lean#L633)（`parseMirWholeString 1000 RAW_WHOLE_U = some FU`）与 [parse_mir_whole_r_ok](compiler-aeneas-proof/MirWholeStringBridge.lean#L645)（`parseMirWholeString 2000 RAW_WHOLE_R = some FR`）。
- **直接作用在单整段 `String` 解析结果上的形式定理**：[whole_string_mir_count_unknowns_equiv](compiler-aeneas-proof/MirWholeStringBridge.lean#L668)（未改与改写 `count_unknowns` 在各自单整段 `String` 解析结果上运行结果一致且等于 `.ok (uSumW uo)`）、[whole_string_mir_nat_exact](compiler-aeneas-proof/MirWholeStringBridge.lean#L679)（精确 `Nat` popcount 和）、[whole_string_mir_rewrite_nat_mod](compiler-aeneas-proof/MirWholeStringBridge.lean#L690)（改写运行无条件 `mod 2^64` 定理）。
- **脚本逐字节核验（诚实区分内核定理与文件溯源）**：Python 从交付 [MirWholeStringBridge.lean](compiler-aeneas-proof/MirWholeStringBridge.lean) 解码 `PHYS_U`/`PHYS_R` 全部 `String` 字面量并做转义往返校验，确认 `"\n".join(...) + "\n"` 与 R26 已入清单的两个纯 LF `.mir` 切片**逐字节相等且 sha256 与 `SHA256SUMS` 中 `ee9f66...`/`e76d5e...` 完全一致**（见 [交付源码与切片逐字节核验日志](compiler-research-r28-source-and-slice-verify.log)）。逐行 `String.toList` 转码和 `splitCodesNL` 内部切行都在 Lean 内核定理内；磁盘 `.mir` 文件与 `.lean` 字符串字面量的文件级对应仍由脚本哈希/字节核验（未夸大为编译器级证明）。

### 2. 可写 `mem` 存储模型与真实 `TriVec::not` MIR 后条件/内存帧定理（第 2 段的部分闭合）

- **可写内存模型（[MirStoreSemantics.lean](compiler-aeneas-proof/MirStoreSemantics.lean)，`MirStore` 命名空间）**：字节地址关联表 `mem : List (Nat × MVal)`，`setLocal` 前插、`lookupL` 从头查找（前插即持久化更新），已证 `lookupL_set_self` 与 `lookupL_set_ne`。指针 `PRef {baseAddr, path}`（`deref`/`field`/`variant`/`indexLocal`）支持 `.fat` 切片胖指针；`goPlace`/`addrOfPlace` 解析读/取地址，`goWTarget`/`resolveWriteTarget`/[applyStore](compiler-aeneas-proof/MirStoreSemantics.lean#L326) 支持三类写：局部槽位覆盖（`steps = []` 不读旧值、不动 `mem`）、局部结构字段路径更新（`updateMValPath`）、**经指针向 `mem` 的内存写入**（要求目标地址在原 `mem` 中有值 `lookupL mem addr = some bv`，随后前插新值，其他地址查找值不变）。`evalStmts`/`evalBlocks`/`evalFn` 全程穿线 `(locs, mem, uw)`，四态 `Outcome` 中 `.ok v mem` 携带最终 `mem`。
- **本片段明确不含 `Call`（诚实划定模型边界）**：`MirStore.Tm` 仅 7 个构造子（`ret | goto | switchInt | unreachable | resume | assertTerm | dropT`），[MirStoreParser.lean](compiler-aeneas-proof/MirStoreParser.lean) 解析器**没有 `Call` 解析分支**；内核 `by decide` 负定理 [store_parser_rejects_call_line](compiler-aeneas-proof/MirStoreNotChunks.lean#L786)（`store_parser_rejects_call_line`）证明真实 `count_unknowns` 的一行 `call` 文本经 `parseBodyLine` 返回 `none`。
- **真实 `TriVec::not` 内联 MIR 溯源与内核解析**：源方法为未改 `trit-core-orig` 的 `crates/trit-orig/src/bulk.rs:317-323` `pub fn not(&mut self)`（核心语句第 321 行 `*ones = !(*ones | x) & mask_of(w, self.len, mask);`；`last_mask` 427–432、`mask_of` 434–437 行与模型 `maskInitW`/`maskFor` 公式逐项对应）。以 `nightly-2026-11-25`（实测 `rustc 1.102.0-nightly (739adecd4 2026-11-24)`）、`--release --offline`、`-Z inline-mir=yes -Z inline-mir-threshold=1000 -Z inline-mir-hint-threshold=1000 --emit=mir` 导出（导出脚本 [not MIR 导出脚本](compiler-research-r28-export-not-script.sh)、cargo 日志 [not MIR cargo rustc 导出日志](compiler-research-r28-export-not-cargo.log) 实测 `NOT_CARGO_EXIT=0`，`rustc --version` 实测输出见 [not MIR 切片溯源 JSON](compiler-research-r28-not-mir-provenance.json)）。完整纯 LF dump sha256 `84e89821...` 的第 **55275..55747 行**精确切出 473 行切片 [TriVec::not 纯 LF .mir 切片](compiler-research-r28-triVec-not-inlined.mir)（17705 B，0 CR、纯 ASCII，sha256 `d1c65f5ec1...`，脚本验证在完整 dump 中唯一连续匹配）。
  - AST（[MirStoreNotAst.lean](compiler-aeneas-proof/MirStoreNotAst.lean) `NOT_FN`）：19 个基本块（标签 `0..18` 连续）、参数 `[1]`、入口 `0`、**65 个 `assignP` 语句、0 个 `assume`、19 个终结符**（10 `goto`、5 `switchInt`、2 `assertTerm`、1 `ret`、1 `unreachable`、**0 `Call`**）；按与 R26 相同的策略跳过 `StorageLive`（52 行）、`StorageDead`（62 行）、`let`/`debug` 声明与 `scope`/`{`/`}` 脚手架（52/62 计数已如实写入溯源 JSON）。
  - 内核解析证明：[MirStoreNotChunks.lean](compiler-aeneas-proof/MirStoreNotChunks.lean) 用 **40 个分块内核 `by decide` 定理**（39 块 × 12 行 + 末块 6 个 `split` 元素）经 `parseLinesS_append_eq` 纯符号链接证明 [parse_mir_store_not_lines_ok](compiler-aeneas-proof/MirStoreNotChunks.lean#L776)（`parseMirStoreLines 5000 ALL_LINES_NOT = some NOT_FN`）。此外在 [MirStoreStrBatch1.lean](compiler-aeneas-proof/MirStoreStrBatch1.lean)…[MirStoreStrBatch4.lean](compiler-aeneas-proof/MirStoreStrBatch4.lean) 与 [MirStoreStringBridge.lean](compiler-aeneas-proof/MirStoreStringBridge.lean) 中以 **473 个逐行 `lineCodesOfStr` `by decide` 定理 + 40 个 chunk map 引理**证明 `List String` 入口 [parse_mir_store_not_string_ok](compiler-aeneas-proof/MirStoreStringBridge.lean#L57) 与**单整段 `String` 入口** [parse_mir_store_not_whole_string_ok](compiler-aeneas-proof/MirStoreStringBridge.lean#L64)（[parseMirStoreWholeString](compiler-aeneas-proof/MirStoreStringBridge.lean#L24) 对任意无换行行列表也有普适符号引理 `parseMirStoreWholeString_join_generic`）。
- **内存不变量与循环证明**：[MirStoreBase.lean](compiler-aeneas-proof/MirStoreBase.lean) 证明 `evalBlocks_mono_m`（对 `mem`/`locs` 等一并泛化的燃料单调性）和点态内存不变量 [NotMemInv](compiler-aeneas-proof/MirStoreBase.lean#L325)（`NotMemInv i`：`hTri` 头不变；`hDone` 前 `i` 个 `ones` 字已是最终值；`hRest` 其余 `ones` 字仍是初值；`hFrame` **所有不在 `ones` 字地址集合中的地址 `a` 其 `lookupL mem a` 与初始内存完全相等**）及其写入更新引理 [notMemInv_store](compiler-aeneas-proof/MirStoreBase.lean#L346)。[MirStoreBlocks.lean](compiler-aeneas-proof/MirStoreBlocks.lean) 给出 22 个块级 `evalStmts` 步骤引理（零 `sorry`），[MirStoreLoop.lean](compiler-aeneas-proof/MirStoreLoop.lean) 证明循环归纳 [not_loop](compiler-aeneas-proof/MirStoreLoop.lean#L101) 与主定理 [not_fn_mem_post](compiler-aeneas-proof/MirStoreLoop.lean#L768)，[MirStoreNotResults.lean](compiler-aeneas-proof/MirStoreNotResults.lean) 给出全部端到端推论。

**主定理精确结论与前提（如实声明全部假设）**：

| 定理（链接指向交付文件行号） | 结论要点 | 主要前提 |
|---|---|---|
| [not_fn_mem_post](compiler-aeneas-proof/MirStoreLoop.lean#L768)（`MirStore.not_fn_mem_post`） | `evalFn fuel NOT_FN (initMemNot ...) [.ptr ⟨T, []⟩] = .ok (.prod []) memFin`（某最终内存 `memFin`）；对任意 `j < ones.length` 且 `ones[j] = some w`，`lookupL memFin (Dones + 8*j) = some (.u (notWord ...))`（`notWord` 即 `BitOr`→`Not`→`BitAnd` 掩码的精确组合）；且**任意**满足 `∀ k < ones.length, a ≠ Dones + 8*k` 的地址 `a` 都有 `lookupL memFin a = lookupL 初始mem a` | 地址不交：`T < Dones` 且 `Dones + 8*ones.length ≤ DU`；`bitLen < 2^64`、`ones.length < 2^64`；若 `uopt = some uxs` 则 `uxs.length < 2^64` 且 `ones.length ≤ uxs.length`（`TriVec` 自然不变式 `unknowns.len = ones.len` 蕴含后者；`unknowns` 更短的真实行为见下方 panic 定理）；显式线性燃料界 `200*(ones.length+1)+5000 ≤ fuel` |
| [not_fn_header_and_unknowns_preserved](compiler-aeneas-proof/MirStoreNotResults.lean#L20)（`not_fn_header_and_unknowns_preserved`） | 显式写出 `lookupL memFin T = some (triValS ...)`（`TriVec` 结构头不变）与所有 `j < uxs.length` 的 `unknowns` 字保持原值 `some (.u w)` | 同上 |
| [not_fn_panics_when_unknowns_empty](compiler-aeneas-proof/MirStoreNotResults.lean#L51)（`not_fn_panics_when_unknowns_empty`） | 当 `unknowns = Some []`（长度为 0）而 `ones ≠ []` 时，执行在第 0 次迭代 `bb10` 的真实 `Lt`/`assert` 越界检查处失败，返回 `.panicked (PC_ASSERT_BASE + 10) ...`——证明模型没有偷偷跳过越界检查 | 地址不交、长度界、`ones ≠ []`、`5000 ≤ fuel` |
| [parsed_not_whole_string_mem_post](compiler-aeneas-proof/MirStoreNotResults.lean#L232)（`parsed_not_whole_string_mem_post`） | **端到端定理**：从单个整段 `String`（`RAW_WHOLE_NOT_STR`）经内核证明的 `parseMirStoreWholeString`（内部 `splitCodesNL` 切行）解析到 `NOT_FN` 后，`runParsedS` 运行给出与 [not_fn_mem_post](compiler-aeneas-proof/MirStoreLoop.lean#L768) 完全相同的 `.ok` 返回值、`ones` 逐字值与非目标地址全帧保持 | 同 [not_fn_mem_post](compiler-aeneas-proof/MirStoreLoop.lean#L768) |

另有从 ASCII 码表列表（`parsed_not_lines_mem_post`）和 `List String`（`parsed_not_string_lines_mem_post`）出发的端到端定理，以及整段 `String` 的头/`unknowns` 保持（[parsed_not_whole_string_header_unk_preserved](compiler-aeneas-proof/MirStoreNotResults.lean#L249)）与越界 panic（[parsed_not_whole_string_oob_panics](compiler-aeneas-proof/MirStoreNotResults.lean#L265)）定理。

**干净从源码整链重编译、公理审计与源码核验实测**：

| 核验项 | 实测口径与结果 | 证据日志 |
|---|---|---|
| 干净从源码整链重编译（32 模块） | 全新空目录与空 `out/`，只放 **31 个 `.lean` 源码**（17 个 R26/R27 依赖模块直接从交付目录取并逐一核对 `SHA256SUMS.before-round28` 清单 sha256 + 14 个新代码模块），按拓扑序顺序编译（一次仅一个 `lean.exe`，每次 `extra_paths=None`、先删目标 `.olean`、Windows Job Object **6 GiB 进程/作业双硬内存上限**）。结果：**31 个模块全部 `EXIT=0`、0 警告**（另有第 32 个审计脚本亦 `EXIT=0`、0 警告，共 **32 个 `EXIT=0` 行**）；单模块 `WALL_SEC` 范围 0.59–23.40s（合计约 292.9s），`PEAK_PROC_MB` 范围 **442–4017 MB**（全部远低于 6144 MB 硬上限） | [32 模块干净从源码重编译日志](compiler-research-r28-clean-typecheck.log) |
| `#print axioms` 审计（627 项逐一列出） | 在干净重编译目录内编译 [AuditMirStoreR28.lean](compiler-aeneas-proof/AuditMirStoreR28.lean)（仅含 `#print axioms` 指令，0 新定义常量）。共 **627 条指令、解析得 627 条报告**（脚本断言数相等，无 `Unknown constant`）：12 个 `MirFull` 整段 `String` 项 + 15 个 `MirStore` 语义/帧引理 + 12 个解析/桥定理 + **40 个分块 `by decide` 解析定理** + **40 个字符串映射引理** + **全部 473 个逐行 `String` `by decide` 定理** + **22 个块步骤引理** + 13 个循环/主定理/端到端项。全部 ⊆ 标准三公理 `{propext, Classical.choice, Quot.sound}`（具体子集分布见日志），**0 `sorryAx`、0 `_native` 公理、0 非标准公理** | [627 项公理审计日志](compiler-research-r28-axioms.log) |
| 交付后源码与切片逐字节核验 | 交付后 Python 直接读最终交付文件：15 个 `.lean` 与干净重编译文件逐字节相等、纯 LF、去注释后 0 禁用词（`sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial`/`sorryAx`）；`PHYS_U`/`PHYS_R` 拼接字节 == R26 清单 `.mir`；473 个 `STRS` 拼接 == `not` 切片字节且 473 个定理 LHS `ord` 列表 == RHS 码表；`C_NOT` 拼接 == 切片 `.split('\n')` 全部 474 个码表；19 个 `Blk` 序列化与 Python AST 一致 | [交付源码与切片逐字节核验日志](compiler-research-r28-source-and-slice-verify.log) |

### 3. 仍保留的诚实开放边界（未闭合部分绝不冒充完成）

- **第 2 段只部分闭合**：本轮闭合的是**可写 `mem` 存储模型**本身及其在**一个真实原地写方法 `TriVec::not`**（0 `Call`、0 堆分配、通过 `IterMut` 指针向已有 `ones` 切片写 `(*_9) = ...`）上的真实内联 MIR 后条件与内存帧等价（在 `MirStore.evalBlocks` 片段语义内）。**`and_assign`/`or_assign` 所需的完整 `Vec` 堆分配器模型（`Vec::with_capacity`/`push`/`replace_unknowns` 等带 `Call` 分配/扩容与释放 Drop 胶水的语义）及它们的 MIR 等价仍未做**，需要用户确认分配器模型口径后另行推进；本轮也没有伪造任何分配器公理或 mock 模型。
- **翻译器与内联器可靠性仍未证**：`count_unknowns` 形式等价仍在 `MirFull.evalBlocks` 片段语义内，`TriVec::not` 仍在 `MirStore.evalBlocks` 片段语义内；均**不证明 Charon/Aeneas 翻译器可靠性或 rustc MIR 内联器正确性**，也不是与官方 Miri/rustc 语义的全形式等价证明。**未改源码直接经 Charon/Aeneas 推回（提取未改源到 Aeneas Lean 并证精化）仍未做**。
- 存储片段解析器**不支持 `Call`**（已用内核定理证明 `Call` 行被拒绝）；解析定理只针对本片段文法与这 3 个具体函数的 `.mir` 输入，不声称对任意 Rust/MIR 语法的解析器完备性/可靠性定理。文件级 `.mir` 字节 ↔ `.lean` 字符串字面量对应由脚本 sha256/字节核验，逐行 `String` 转换与内部切行在 Lean 内核证明。
- 详情见 [bridge JSON](compiler-research-real-dependency-bridge.json) 的 `round28_whole_string_and_writable_mem_not`、[gap-matrix JSON](compiler-research-gap-matrix.json) 与 [R28 汇总 JSON](compiler-research-r28-verification-summary.json)；15 个 `.lean` 均在 [MirStoreBase.lean](compiler-aeneas-proof/MirStoreBase.lean)/上述各模块链接中可直接查看。[AuditMirStoreR28.lean](compiler-aeneas-proof/AuditMirStoreR28.lean)、[MirStoreLoop.lean](compiler-aeneas-proof/MirStoreLoop.lean)、[MirStoreNotResults.lean](compiler-aeneas-proof/MirStoreNotResults.lean) 等均在 `SHA256SUMS` 内。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5526 条 = 二十六续清单 5503 条 + 二十七续新增 23 条，exit 0、5526 行 `: OK`、0 FAILED）。

### 4.27 二十八续：`MirAlloc` 显式堆分配/Drop 模型 MIR 等价、有限语料内核验证与未改源码 Aeneas `WP.spec` 规格

本轮处理用户通过 `<选中文本>` 从 R28 边界列表中选定的两段原文：

1. `and_assign/or_assign 的完整 Vec 堆分配器模型（with_capacity/push/replace_unknowns 等带 Call 分配/扩容与 Drop 胶水）及其 MIR 等价仍未做；本轮可写 mem 闭合的是 0 Call、0 堆分配的 TriVec::not。未伪造任何分配器模型或公理。`
2. `等价仍在各自片段语义内（MirFull.evalBlocks / MirStore.evalBlocks），不证明 Charon/Aeneas 翻译器可靠性或 rustc 内联器正确性；未改源码直接经 Charon/Aeneas 推回仍未做。`

新增 **82 个 `.lean`**（70 个 Track 1 `MirAlloc` 系列模块 + 8 个 Track 2 未改源码 Aeneas 生成/外部模型/规格模块 + 4 个独立公理审计脚本）和 **39 个非 Lean 证据/溯源/日志/脚本文件**，共 **121 个新文件**（82 个 `.lean` 与 37 个非 Lean 文件由干净重建/暂存区复制，另有核验日志与汇总 JSON 各 1 个在核验与汇总步骤生成）。既有清单 5526 个文件中仅 **6 个**更新（本 4 份文档 + bridge JSON + gap-matrix JSON），其余 **5520 个旧文件（含此前所有已交付 `.lean` 源码与 `MirStrCore.lean`）字节不变**（清单脚本机器断言核验）。下面所有形式定理均给出 Lean 源码行号链接，并明确区分**普适符号 `∀` 定理**与**显式有限语料上的内核 `by decide` 定理**以及**外部动态实证**。

### 1. 第 1 段边界推进：显式 `Vec` 堆分配器、Drop 胶水与跨函数 MIR `Call` 上的真实 `and_assign`/`or_assign` MIR 模型与等价

- **真实未改源码 MIR 溯源（[MIR 切片溯源 JSON](compiler-research-r29-mir-provenance.json)、[MIR 新鲜 cargo 导出日志](compiler-research-r29-export-mir-cargo.log)）**：源文件 `bulk.rs` sha256 `0077cda3ff5ef6089475d0c5b72bffc3aa0eb7b417df8ee45a39b73f09bb4b73`（与交付清单 `trit-separation/crates/trit-core/src/bulk.rs` 完全一致，未改一行源码；`and_assign` 在 326–364 行、`or_assign` 在 367–405 行、`replace_unknowns` 在 407–413 行、`check_shape` 在 415–424 行、`ShapeError` 结构体定义在 26–31 行）。用 `nightly-2026-11-25`（实测 `rustc 1.102.0-nightly (739adecd4 2026-11-24)`）、`--release --offline`、`-Z inline-mir=yes -Z inline-mir-threshold=1000 -Z inline-mir-hint-threshold=1000 --emit=mir` 在全新 `CARGO_TARGET_DIR=/tmp/r29-mir-exact-repro` 下导出完整 dump（7,038,870 B，纯 LF，sha256 `6a292f8bb249117fee5c96ecb1eb745f92b868fc11972292e0edd52350df3c2e`）。新鲜 dump 与此前 dump 的完整文件哈希只因目标路径元数据不同而不同，但下列三段 1-based 闭区间切片**逐字节相等**（SHA-256 与字节双重核验）：

| 函数切片（链接到交付 `.mir`） | 新鲜完整 dump 行区间（1-based 闭区间） | 物理行数 / 字节数 / sha256 前缀 | AST 块数与语句/终结符规模（Python 解析器实测） |
|---|---|---|---|
| [and_assign 纯 LF MIR 切片](compiler-research-r29-and-inlined.mir) | 55814..57359 | 1546 行 / 78705 B / `8d902caffa1b553745bcf63be5baa965d06b980538903e12c533a5b5a18f5e61` | 66 块（标签 0..65），179 语句（175 `assignP` + 4 `assume`）；6 `callA`、2 `dropT`、5 `assertTerm`、19 `switchInt`、31 `goto`、1 `ret`、1 `unreachable`、1 `resume` |
| [or_assign 纯 LF MIR 切片](compiler-research-r29-or-inlined.mir) | 57499..59044 | 1546 行 / 78701 B / `ee951786ad471d89648cfba531b8609da9b484dfff7beefad19ce10676797b36` | 66 块（标签 0..65），179 语句（175 `assignP` + 4 `assume`）；6 `callA`、2 `dropT`、5 `assertTerm`、19 `switchInt`、31 `goto`、1 `ret`、1 `unreachable`、1 `resume` |
| [replace_unknowns 纯 LF MIR 切片](compiler-research-r29-replace-unknowns-inlined.mir) | 59184..59457 | 274 行 / 9615 B / `e58ffcd3816d805f324e8d478f4328922a098eaeb908920ec0b5de1bad538e19` | 15 块（标签 0..14），37 `assignP`、**0 `callA`**、4 `dropT`、5 `goto`、4 `switchInt`、1 `ret`、1 `resume` |

- **解析器片段与内核解析证明**：`MirAlloc` 解析器（[MirAllocParser.lean](compiler-aeneas-proof/MirAllocParser.lean)）支持赋值/`assume`/`dropS` 语句与 `ret`/`goto`/`switchInt`/`unreachable`/`resume`/`assertTerm`/`dropT`/`callA` 终结符；按 R26–R28 既定显式策略跳过 `StorageLive`/`StorageDead`/`let`/`debug`/`scope`/`{`/`}` 脚手架行（计数已记录于溯源 JSON），**不把跳过脚手架冒充成解析全部 MIR 注释/声明**。Python 解析器 AST 与 Lean 内核解析器输出做了规范 S 表达式逐字节比对（`and`/`or`/`repl` 长度分别为 12372/12371/2436 字符，`LEAN_PARSER_VS_PYTHON_PARSER_CANONICAL_AST_EXACT_MATCH: 1`；交付核验脚本进一步断言交付 [MirAllocAst.lean](compiler-aeneas-proof/MirAllocAst.lean) 中 `AND_FN`/`OR_FN`/`REPL_FN` 的 `ser_fn` 序列化与 Python AST 序列化**逐字节相等**）。内核解析链：
  - **281 个分块 `by decide` 定理**（`and` 129 块、`or` 129 块、`repl` 23 块，每块 12 行码表、末块含尾空行码表 `[]`）经 [parseLinesA_append_eq](compiler-aeneas-proof/MirAllocParser.lean#L989)（`parseLinesA_append_eq`）纯符号链接证明 [parse_mir_alloc_and_lines_ok](compiler-aeneas-proof/MirAllocChunksAll.lean#L24)、[parse_mir_alloc_or_lines_ok](compiler-aeneas-proof/MirAllocChunksAll.lean#L38)、[parse_mir_alloc_repl_lines_ok](compiler-aeneas-proof/MirAllocChunksAll.lean#L52)（`parse_mir_alloc_*_lines_ok`）。
  - **3366 个逐行 `lineCodesOfStr` `by decide` 定理**（1546 + 1546 + 274，分布在不依赖 `Aeneas` 的 29 个轻量 `MirAllocStr*` 模块）组合证明整段 `String` 内部切行入口解析成功；`parseMirAllocWholeString`（[parseMirAllocWholeString](compiler-aeneas-proof/MirAllocParser.lean#L1017)，对任意输入 `raw : String` 内部用 `lineCodesOfStr` + `splitCodesNL` 切行再解析）与普适符号引理 [parseMirAllocWholeString_join_generic](compiler-aeneas-proof/MirAllocParser.lean#L1067)（`parseMirAllocWholeString_join_generic`）证明 [parse_mir_alloc_and_whole_string_ok](compiler-aeneas-proof/MirAllocStringBridgeAnd.lean#L200)（`and`）、[parse_mir_alloc_or_whole_string_ok](compiler-aeneas-proof/MirAllocStringBridgeOr.lean#L200)（`or`）、[parse_mir_alloc_repl_whole_string_ok](compiler-aeneas-proof/MirAllocStringBridgeRepl.lean#L84)（`repl`）：`parseMirAllocWholeString FID_* RAW_WHOLE_*_STR = some *_FN`（`RAW_WHOLE_*_STR` 分别定义在 [MirAllocStringBridgeAnd.lean](compiler-aeneas-proof/MirAllocStringBridgeAnd.lean)、[MirAllocStringBridgeOr.lean](compiler-aeneas-proof/MirAllocStringBridgeOr.lean)、[MirAllocStringBridgeRepl.lean](compiler-aeneas-proof/MirAllocStringBridgeRepl.lean)）。全程用 `congrArg`/`Eq.trans` 做常量替换，**不用 `rw`/`unfold` 自动 `rfl` 对大 `String` 重新归约整段解析器**（这是此前定位并绕开的 `isDefEq` OOM 陷阱）。
  - 内核负向定理 [alloc_parser_rejects_unknown_stmt](compiler-aeneas-proof/MirAllocChunksAll.lean#L61)（`alloc_parser_rejects_unknown_stmt`）证明未知语句/终结符关键字行被 `parseBodyLine` 返回 `none`。
- **AST 中真实的 `Call` 与 Drop 终结符（精确统计自 AST 而非手数）**：
  - `and`/`or` 各 **6 个 `callA` 终结符、6 个不同目标**：`ctFuncA:6002`（`TriVec::replace_unknowns`）、`__rust_no_alloc_shim_is_unstable_v2`（`ctNoAllocShim`）、`__rust_alloc`（`ctRustAlloc`）、`RawVec::<u64>::grow_one`（`ctGrowOne`）、`handle_error`（`ctHandleError`）、`cold_path`（`ctColdPath`）。`and`/`or` 各有 **2 个 `dropT` 终结符**（1 个 `dkOptVec`、1 个 `dkVec`）。
  - **跨函数 `Call` 真实执行被调方 MIR**：`evalBlocks`（[evalBlocks](compiler-aeneas-proof/MirAllocSemantics.lean#L819)）在 `ctFuncA` 分支用 `findMFunc` 找到被调函数（即 `parseMirAllocWholeString` 解析出的 `REPL_FN`），经 `initLocals` 绑定参数后在真实被调 MIR 块上递归调用 `evalBlocks` 并传播 `ok`/`ub`/`outOfBudget`/`terminated`/`panicked`（含 `uwT` 展开目标块恢复）。因此 `replace_unknowns` 不是手写替代函数，而是真实 15 块 MIR 的执行：`planes.iter().all` 全零时把 `self.unknowns` 置 `None` 并释放临时 `planes` 缓冲区，非零时替换 `self.unknowns` 并 Drop 旧 `unknowns`（若原为 `Some`），由 MIR `drop` 标志局部变量防止对移动后的 `new_unknowns` 二次释放。
  - **扩容分支诚实定位**：在 `th1000` MIR 中 `Vec::with_capacity(self.ones.len())` 的分配走 `__rust_alloc`（容量等于 `ones` 词数时循环内 `push` 不超容量，故正常循环不触发扩容）；`grow_one` 是 MIR 中存在的容量兜底冷分支，本轮已完整建模并用 13 组原生实测容量与普适公式定理证明，未声称正常路径执行了 `grow_one`。

- **显式分配器状态与 Drop 胶水模型（[MirAllocSemantics.lean](compiler-aeneas-proof/MirAllocSemantics.lean)，`MirAlloc` 命名空间；全部为具体可执行 `def`，0 `axiom` 声明）**：
  - `MState`（[MState](compiler-aeneas-proof/MirAllocSemantics.lean#L127)）含五字段：`mem : List (Nat × MVal)`（字节地址关联表，`setLocal` 前插、`lookupL` 从头查找）、`live : List (Nat × Nat)`（活跃块 `(base, byteSize)`）、`nextPtr : Nat`（单调递增 bump 游标，初值 `HEAP_LO = 4294967296`，**绝不复用已释放地址**）、`allocLog` 与 `freeLog`（分配/释放日志）。
  - [freeBlock](compiler-aeneas-proof/MirAllocSemantics.lean#L608)（`freeBlock`）：按精确 `(base, byteSize)` 二元组检查是否属于 `live`（杜绝仅凭地址忽略尺寸的错误释放），匹配则移除该 `live` 项、向 `freeLog` 追加并把所有释放字槽写为 `.undef`，否则返回 `none`；`freeVecVal`（[freeVecVal](compiler-aeneas-proof/MirAllocSemantics.lean#L643)）对 `cap = 0` 不调用 `freeBlock`（Rust 零容量不释放约定），对 `cap > 0` 释放 `cap * 8` 字节（`cap` 取自 `RawVecInner.1` 容量字段而非 `Vec.len`）。
  - [mallocBlock](compiler-aeneas-proof/MirAllocSemantics.lean#L619)（`mallocBlock`）：`alignUp nextPtr al` 计算对齐基址、推进 `nextPtr`（`nextPtr' = b + sz`）、追加 `live`/`allocLog`、新字槽初始化为 `.undef`。
  - [doDrop](compiler-aeneas-proof/MirAllocSemantics.lean#L648)（`doDrop`）在真实 MIR `drop`/`dropS` 与 `dropT` 上执行上述释放并把目标局部/位置置为 `.undef`；非法/重复释放返回 UB 码 `UB_FREE_INVALID = 900021`，Drop `.undef`/非预期值返回 `UB_DROP_BADVAL = 900022`。`Outcome`（`.ok`/`.panicked`/`.ub`/`.terminated`/`.outOfBudget`）覆盖 `unwind terminate(cleanup)` 终止与分配失败处理。`handle_error` 模型：布局/容量溢出 panic 记为 `.cPan PC_CAP_OVERFLOW (700101)`，`AllocError` 触发默认分配错误 abort 在模型中显式记为 `.cTerm PC_ALLOC_ABORT (700100)`——这是明确的模型约定，未冒充对 OS/libc `malloc` 的证明。`HeapInv`（[HeapInv](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L14)）给出 5 个普适堆不变量字段（`next_lo`、`live` 正尺寸与下界/上界、`live` 区间两两不交、`allocLog` 正尺寸与上下界、`allocLog` 区间两两不交）。

**普适符号 `∀` 定理（对所有满足前提的输入值/状态成立，不是枚举测试）**：

| 定理（链接到交付源码行号） | 结论要点 | 前提与适用范围 |
|---|---|---|
| [mallocBlock_spec](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L317)（`mallocBlock_spec`） | 分配后 `nextPtr = b + sz`、`(b, sz) ∈ live`、旧活跃块区间全部位于 `b` 之前、`b % al = 0`、`HeapInv` 保持、`live` 成员精确刻画（仅新增该块）、新字槽全为 `.undef` 且新区间外 `lookupL` 完全不变 | `HeapInv s`、`0 < sz`、`0 < al`、`mallocBlock s sz al = (b, s')` |
| [freeBlock_spec](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L254)（`freeBlock_spec`）与 [freeBlock_live_not_mem_after](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L302)（`freeBlock_live_not_mem_after`） | `freeBlock` 成功后精确刻画 `live`（仅移除 `base` 匹配项）、`nextPtr`/`allocLog` 不变、`freeLog` 精确追加、`HeapInv` 保持、被释放字全变 `.undef` 且释放区间外 `lookupL` 不变；释放后 `(base, sz)` 不在 `live` 中 | `HeapInv s`、`0 < sz`、`(base, sz) ∈ live` |
| [doDrop_optNone_local](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L387)（`doDrop_optNone_local`）、[doDrop_double_free_local](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L392)（`doDrop_double_free_local`）、[doDrop_live_vec_local](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L404)（`doDrop_live_vec_local`） | `None` 的 `dkOptVec` Drop 只把局部槽置 `.undef`、`s` 完全不变；对不在 `live` 的 `(base, cap*8)` 执行 `dkVec` Drop 精确返回 `UB_FREE_INVALID` UB 且 `s` 不变；活跃 Vec Drop 释放精确 `cap*8` 字节并给出完整 `HeapInv`/`freeLog`/`live` 规格 | 局部槽初始值与指针/容量提取匹配；`dkVec` 两定理分别要求非活跃（重复释放/错配）与 `0 < cap` 且在 `live` 中 |
| [growOneCap_eq](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L429)（`growOneCap_eq`）、[growOneCap_gt_cap](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L433)（`growOneCap_gt_cap`）、[growOneCap_le_max_layout](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L441)（`growOneCap_le_max_layout`）、[growOneCap_native_measured_table](compiler-aeneas-proof/MirAllocHeapLemmas.lean#L453)（`growOneCap_native_measured_table`） | `growOneCap cap = max (2*cap) 4`、严格大于旧容量、`<= MAX_LAYOUT_SZ` 界；13 组原生实测容量表内核成立 | `growOneCap_le_max_layout` 需 `growOneCap cap ≤ MAX_CAP_U64`；对应本地 rust-src `raw_vec/mod.rs` 的 `min_non_zero_cap(8)=4` 与 `grow_amortized` 公式 |
| [evalBlocks_mono](compiler-aeneas-proof/MirAllocMono.lean#L33)（`evalBlocks_mono`） | 非 `.outOfBudget` 结果在燃料增大后保持完全相同 | 原运行 `r` 非预算耗尽且 `fuel ≤ fuel'` |
| [parsed_and_shape_err_whole_string](compiler-aeneas-proof/MirAllocSymShape.lean#L189)（`parsed_and_shape_err_whole_string`）、[parsed_or_shape_err_whole_string](compiler-aeneas-proof/MirAllocSymShape.lean#L203)（`parsed_or_shape_err_whole_string`）、[parsedWholeString_shape_err](compiler-aeneas-proof/MirAllocWholeBridge.lean#L93)（`parsedWholeString_shape_err`）、[and_shape_err_ast](compiler-aeneas-proof/MirAllocSymShape.lean#L153)（`and_shape_err_ast`）、[or_shape_err_ast](compiler-aeneas-proof/MirAllocSymShape.lean#L168)（`or_shape_err_ast`） | **普适形状错误等价**：返回 `.ok (.en 1 [.prod [.u lenW1, .u lenW2]])`（`Result::Err` 包 `ShapeError` 结构体 `left`/`right`），且**整个终止状态 `sFin = s`（`MState` 逐字段完全相等：零分配、零释放、零 `mem` 写入）**；底层块链由 [shape_err_blocks_gen](compiler-aeneas-proof/MirAllocSymShape.lean#L106)（`shape_err_blocks_gen`）经真实 `bb0 → bb25 → bb19`（含 `assume` 分支判别与 `Result`/`ShapeError` 枚举构造）证明 | **任意** `lenW1 lenW2 : BitVec 64` 满足 `lenW1 ≠ lenW2`、**任意** `algTag : Nat`（即使非 0/1/2，因为形状检查在代数分支之前）、任意 `extraMem`/`live`/`nextPtr`/`allocLog`/`freeLog`、任意 `fuel ≥ 3`；初始 `mem` 头部为固定 `shapeTri` 模板（`T_SELF`/`T_OTHER` 处字段 0 分别为 `lenW1`/`lenW2` 的 `TriVec` 值） |

**正常路径 `Ok` 的后条件与 128 用例有限内核语料（诚实区分符号桥与有限 `by decide`）**：

- **纯参考规格 `refAssignSpec`**（[refAssignSpec](compiler-aeneas-proof/MirAllocSemantics.lean#L1043)）：`bitLen1 ≠ bitLen2` 时 `.shapeErr bitLen1 bitLen2`；否则 `bothBin = (u1, u2 均为 None)`，按 [specWordAnd](compiler-aeneas-proof/MirAllocSemantics.lean#L991)（`specWordAnd`）/对应 `specWordOr` 逐字计算（`algTag = 2` 为 Bochvar 毒值语义；`algTag = 0/1` 为 Kleene/Ł 格序语义——与 `bulk.rs` 源码把 `Algebra::Kleene` 和 `Algebra::Lukasiewicz` 写在同一分支、以及 `algebra.rs` 声明顺序 `Kleene=0, Lukasiewicz=1, Bochvar=2` 完全对应，原生差分也已对 `alg = 1` 0 失配核验），`last_mask`/`mask_of` 由 `specLastMask`/`specMaskOf` 给出，非 `bothBin` 时若推出字全零则折叠为 `None`（对应 `replace_unknowns`），否则 `Some`。
- **符号后条件与符号桥**：[MirAllocCheck.lean](compiler-aeneas-proof/MirAllocCheck.lean) 定义 `RunGoodOn`/`RunGood` 与 Bool 检查器 `checkCaseB`，证明符号桥 [checkCaseB_sound](compiler-aeneas-proof/MirAllocCheck.lean#L333)（`checkCaseB_sound`：`checkCaseB c = true → RunGood c`）。正常 `Ok` 分支后条件 [okFieldsProp](compiler-aeneas-proof/MirAllocCheck.lean#L261)（`okFieldsProp`）检查：`Result::Ok(())` 精确返回值、`T_SELF` 处完整 `TriVec` 扁平头（`len`、`ones` 指针/容量/长度、`unknowns` 的 tag/指针/容量/长度）、`DO_SELF` 处 `ones` 全部字等于规格输出、`HEAP_LO` 处新分配 `unknowns` 字（`some` 情形）等于规格输出、`T_OTHER` 处 `other` 头部与 `ones`/`unknowns` 字完全不变、初始 `other` 活跃块全部仍在 `live` 中、[heapAccountingProp](compiler-aeneas-proof/MirAllocCheck.lean#L210)（`heapAccountingProp`）七项记账性质（`live`/`allocLog`/`freeLog` 基址 `Nodup`；`freeLog` 基址不在当前 `live`；当前 `live ⊆ 初始live ∪ allocLog`；初始 `live ⊆ 当前live ∪ freeLog`；`allocLog ⊆ 当前live ∪ freeLog`——即**无泄漏且无重复释放的记账刻画**），以及 `allocLog.length = expectedAllocCount`（双 `None` 或 `ones1` 为空时 0 次分配，否则 1 次分配）。形状错误分支 `errFieldsProp` 额外断言在形状错误用例上 `live`/`allocLog`/`freeLog`/`nextPtr` 与 `s0` 相等（更强的整状态不变已由上面的普适定理给出）。
- **整段 `String` 解析结果上的纯桥（不重复跑解析器）**：[MirAllocWholeBridge.lean](compiler-aeneas-proof/MirAllocWholeBridge.lean) 用 `congrArg`/`Eq.trans` 证明 [parsedProgOf_raw_whole](compiler-aeneas-proof/MirAllocWholeBridge.lean#L26)（`parsedProgOf_raw_whole`：对三个 `RAW_WHOLE_*_STR` 分别跑 `parseMirAllocWholeString` 组合后等于 `some PROG`），进而证明 [evalParsedFromWhole_eq](compiler-aeneas-proof/MirAllocWholeBridge.lean#L51)（`evalParsedFromWhole_eq`：`evalParsedFromWhole ... = evalFn PROG ...`）与 [parsedRunGoodOn_at_fid](compiler-aeneas-proof/MirAllocWholeBridge.lean#L63)（`parsedRunGoodOn_at_fid`）。桥接证明用 `rw [evalParsedFromWhole_eq]` 对单个 `Outcome` 变量做重写，**避免**在包含具体大 `fuel` 的 `Outcome` 上做 `Eq.rec`/`Eq.mpr` 高阶 motive 归约（后者会在内核/ elaborator 中把整段 MIR 执行跑出来并触发 `maxRecDepth`/`std::bad_alloc`）。
- **128 个原生可构造语料用例的内核验证**：每个用例 `CORP_CASE_i`（`i = 0..127`）都能由原生 `TriVec::from_ternary`/`from_bools`/`from_binary` 构造（输入 `[128 语料输入 JSON](compiler-research-r29-corpus-128-cases.json)`），覆盖 Kleene/`Lukasiewicz`/`Bochvar` 三种 `alg`、两个方法、位长 `0` 到 `2048`（含 `1024`/`1025`/`2048` 大用例与 `0/1/63/64/65/127/128/129/511/513` 边界），分布为 `both_bin_none` 33 例、`fold_to_none`（`Some` 折叠为 `None`）22 例、`keep_some` 44 例（合计 99 个 `Ok`）与形状错误 29 例。每个 `i` 的 `checkCaseB CORP_CASE_i = true` 都由内核 `by decide` 在真实 AST `PROG` 上证明，并经上述纯桥得到 `RunGoodOn CORP_CASE_i (evalParsedFromWhole ...)`（定理名 `MirAlloc.corp_parsed_runGood_0` … `MirAlloc.corp_parsed_runGood_127`，分别位于 18 个均衡拆分模块 `[MirAllocCorpus1.lean](compiler-aeneas-proof/MirAllocCorpus1.lean)`…`[MirAllocCorpus18.lean](compiler-aeneas-proof/MirAllocCorpus18.lean)` 中，汇总入口 [MirAllocCorpus.lean](compiler-aeneas-proof/MirAllocCorpus.lean)）。
- **范围声明（绝不夸大）**：正常路径 `Ok` 的函数值/堆记账等价在本轮是**对这 128 个显式有限用例的内核 `by decide` 定理**（符号层面证明了它们的检查器充分性 `checkCaseB_sound` 与从 AST `PROG` 到整段 `String` 解析结果的等价传输）；**尚未**给出对任意位长/任意字向量的正常路径循环不变量普适 `∀` 证明。形状错误路径、分配/释放/Drop 规格与不变量、`grow_one` 容量公式、燃料单调性则是普适符号 `∀` 定理。

**外部动态实证（非 Lean 形式证明，独立报告）**：

| 实证项（日志链接） | 实测命令口径与结果 | 覆盖/说明 |
|---|---|---|
| 744 用例原生差分（[744 用例原生差分日志](compiler-research-r29-native-diff-miralloc.log)，输入输出 txt 亦已入清单） | 未改 Rust `TriVec::and_assign`/`or_assign`（`nightly-2026-11-25`、`--release`、独立 harness `assign_dump`）对比 Python `MirAlloc` 解释器在真实解析 MIR 上的执行：`cases=744`（720 `Ok`、24 `shape_err`），`mismatches=0`，`NATIVE_DIFF_MIRALLOC_ALL_MATCH=1` | 比较 `Result` 状态、`ShapeError` 左右长度、`self.len`、`self.ones()` 全部字、`self.unknowns()` 的 `None`/`Some` 及全部字 |
| Python 原型自测（[原型自测日志](compiler-research-r29-proto-selftest.log)） | 干净重跑 `mir_alloc_proto.py`（交付为 `compiler-research-r29-mir-alloc-proto.py`）：`PROTO_EXIT=0` | 2032 次正常 MIR 运行全过；42 个形状错误用例终止状态 100% 不变；负向堆安全测试（非法释放、别名重复释放拒绝、释放后字 `.undef` 且不在 `live`）；13 组 `grow_one` 原生实测容量与元素拷贝保持全过 |
| 128 语料三方对拍（[128 语料三方对拍日志](compiler-research-r29-corpus-128-verification.log)） | 新鲜重跑未改原生 `assign_dump`（WSL `exit=0`、`ASSIGN_DUMP_OK cases=128`），原生输出 == 纯参考 `ref_assign` == Python MIR 解释器逐字段比较：`mismatches=0`，`CORPUS_128_NATIVE_SPEC_MODEL_ALL_MATCH=1` | 输入文件与输出文件 sha256 已记录并经交付后核验脚本重算一致，同时核验了全部 128 个 `CORP_CASE_i` 字面量与 JSON 完全一致 |
| 原生全量与官方 Miri SB/TB（[Miri/native 原生全量日志](compiler-research-r29-miri-assign-native.log)、[Miri SB 日志](compiler-research-r29-miri-assign-sb.log)、[Miri TB 日志](compiler-research-r29-miri-assign-tb.log)；脚本 [Miri 运行脚本](compiler-research-r29-miri-assign-script.sh)） | 原生 `R29_NATIVE_FULL=1`：`MIRI_ASSIGN_PASS` 且 `MIRI_ASSIGN_NATIVE_EXIT=0`；Miri Stack Borrows（`MIRIFLAGS=""`）：`MIRI_ASSIGN_SB_EXIT=0`；Miri Tree Borrows（`MIRIFLAGS="-Zmiri-tree-borrows"`）：`MIRI_ASSIGN_TB_EXIT=0`；日志均无 `Undefined Behavior` | 日志 `cases=` 字段只打印随机循环参数 `n_rand`（原生 20000、Miri 各 800），实际还先执行了 264 个结构化边界用例（共 11 位长 × 3 代数 × 2 方法 × 4 模式），故原生实际执行 **20264** 次、SB/TB 各执行 **1064** 次；Miri **未传 `-Zmiri-ignore-leaks`**（默认泄漏检查开启），四个覆盖计数桶（双 `None`、`Some` 折叠为 `None`、保留 `Some`、形状错误）均非零；断言逐位 `get(i)` 三值、`ones` 原字、`unknowns` 规范化字与形状错误后状态不变。属于外部动态 UB/别名/泄漏检查，不是 Lean 内形式化的 SB/TB 模型证明 |

### 2. 第 2 段边界推进：片段语义边界与未改源码 Charon/Aeneas 直接推回

- **本轮在“未改源码直接经 Charon/Aeneas 推回”上的真实推进（仅限 Aeneas 能直接处理的函数）**：
  - 运行位置与未改源码证明：Charon 直接在交付 `trit-separation` 工作区以 `cargo --preset=aeneas` 运行（脚本 [未改源码 Charon/Aeneas 批量脚本](compiler-aeneas-r29-unmod-ws-batch-script.sh)，汇总日志 [未改源码批量 Charon/Aeneas 汇总日志](compiler-aeneas-r29-unmod-batch-summary.log)），`WS_HASH_BEFORE == WS_HASH_AFTER` 且日志明确记录 `UNMODIFIED_SOURCE_WORKSPACE_VERIFIED_UNCHANGED=YES`；[未改源码与交付源哈希对照 JSON](compiler-aeneas-r29-unmod-source-sha256.json) 记录 `trit-core` 全部相关源文件 sha256，经交付后核验脚本逐一断言与交付磁盘文件及 `SHA256SUMS` 清单哈希完全一致（含 `src/bulk.rs` 的 `0077cda3...`）。
  - 工具与选项（版本实测于 [未改源码批量 Charon/Aeneas 汇总日志](compiler-aeneas-r29-unmod-batch-summary.log)）：Charon `0.1.343 (bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9)`（`nightly-2026-11-25`），Aeneas `aeneas nightly-2026.12.22-6aaefc2`，Aeneas 选项 `-backend lean -no-progress-bar -split-files -filter-trait-methods -subdir ...`。
  - 结果：对 `count_unknowns` 与四个读取方法（`len` 在生成代码中为 `TriVec.impl.len`、`is_empty`、`words`、`try_get`），未改 Charon 生成 LLBC `EXIT=0`，未改 Aeneas 提取 `Types.lean`/`Funs.lean` `EXIT=0`。我们在干净重跑 Aeneas（新鲜目录、同一 `.llbc`、同一命令行）后做了逐字节 SHA-256 比对（[新鲜 Aeneas 重跑与字节一致日志](compiler-aeneas-r29-fresh-unmod-aeneas-verify.log)、[新鲜 Aeneas 重跑字节比对 JSON](compiler-aeneas-r29-fresh-unmod-aeneas-verify.json)）：交付的 [UnmodCountAeneas/Types.lean](compiler-aeneas-proof/UnmodCountAeneas/Types.lean)、[UnmodCountAeneas/Funs.lean](compiler-aeneas-proof/UnmodCountAeneas/Funs.lean)、[UnmodReadersAeneas/Funs.lean](compiler-aeneas-proof/UnmodReadersAeneas/Funs.lean) 及 `UnmodReadersAeneas/Types.lean`（`compiler-aeneas-proof/UnmodReadersAeneas/Types.lean`）与 Aeneas 原始输出**逐字节相同**（`FunsExternal.lean` 文件名按 Aeneas 模板机制从 `FunsExternal_Template.lean` 复制命名后填写函数体，`Types`/`Funs` 未动一字节）。
  - **`FunsExternal` 外部模型诚实声明（关键模型边界）**：[UnmodCountAeneas/FunsExternal.lean](compiler-aeneas-proof/UnmodCountAeneas/FunsExternal.lean) 与 [UnmodReadersAeneas/FunsExternal.lean](compiler-aeneas-proof/UnmodReadersAeneas/FunsExternal.lean) 只含具体 `noncomputable def` 定义，**0 条 `axiom` 声明**，全部 `#print axioms` 均 ⊆ STD3（已纳入本次公理审计）。但必须如实说明它们为什么是手写/填写的外部模型而非工具自动证明的 std 模型：Aeneas 日志明确警告 `could not find the information for item 'map'`、`'sum'`（`core::iter::traits::iterator::Iterator` trait 模型缺对应字段），故 `FunsExternal` 中 `Iterator.map.default`、`Iterator.sum.default`、`Map` 的 `next`、`usize` 的 `Sum.sum` 循环、`u64::count_ones`（`count_ones` 位计数 `BitVec.setWidth`）、`Option.as_ref`（按 Aeneas 生成模板签名 `Option T → Result (Option T)` 返回 `ok o`）与 `Option.map_or` 是我们按 Rust std 契约填写的具体模型定义。**下面定理证明的是 Aeneas 提取代码在这些具体 `FunsExternal` 模型语义下的 `WP.spec` 规格，并未从 Rust std 源码证明这些外部模型等价于 std 实现。**
- **未改源码 Aeneas 提取上的形式化规格定理（Aeneas `WP.spec` 即 `Result`/`ITree` 上的 Hoare 后条件谓词，`open Aeneas Aeneas.Std` 记号 `m ⦃ P ⦄`）**：

| 定理（链接到交付源码行号） | 精确结论 | 前提与说明 |
|---|---|---|
| [count_unknowns_spec](compiler-aeneas-proof/UnmodCountAeneasSpec.lean#L278)（`UnmodCountSpec.count_unknowns_spec`） | `trit_core.bulk.TriVec.count_unknowns self ⦃ fun r => r.val = popSumOpt self.unknowns ⦄`（`r.val` 即 `usize` 的 `Nat` 值等于纯 popcount 和：`None` 为 0，`Some` 对 `Vec` 字列表逐字 `cpop.toNat` 求和） | 无溢出前提 `popSumOpt self.unknowns < 2 ^ UScalarTy.Usize.numBits`（64 位平台 `UScalarTy.Usize.numBits = System.Platform.numBits`，由 `System.Platform.numBits_eq` 对应 `2^64`）；`self.unknowns` 实际 `usize` 值仅在总 popcount 超出 `usize` 时才有溢出风险 |
| [len_eq](compiler-aeneas-proof/UnmodReadersAeneasSpec.lean#L66)（`len_eq`）、[is_empty_eq](compiler-aeneas-proof/UnmodReadersAeneasSpec.lean#L71)（`is_empty_eq`）、[words_eq](compiler-aeneas-proof/UnmodReadersAeneasSpec.lean#L77)（`words_eq`） | `TriVec.impl.len self = ok self.len`；`is_empty self = ok (decide (self.len.val = 0))`；`words self = ok r` 且 `r.val = self.ones.val.length`（注意 `words()` 在 `bulk.rs` 中返回词数 `usize` 而非切片） | 对任意 `self : trit_core.bulk.TriVec` 无条件成立（`Result.ok` 纯计算） |
| [try_get_oob](compiler-aeneas-proof/UnmodReadersAeneasSpec.lean#L84)（`try_get_oob`） | `i.val ≥ self.len.val` 时 `try_get self i = ok (core.result.Result.Err (TriVecError.IndexOutOfRange i self.len))` | 外层 `ok` 表示 Aeneas 执行未 panic，内层 `Result.Err` 是 Rust `Result` 返回值的错误构造子（携带索引与长度） |
| [try_get_inbounds](compiler-aeneas-proof/UnmodReadersAeneasSpec.lean#L172)（`try_get_inbounds`） | `i.val < self.len.val` 时 `try_get self i = ok (Result.Ok (specTernaryU (wordShiftBit onesWord bitPos) (unkBitAt unknowns wordIdx bitPos)))` | 另需 `i.val / 64` 在 `ones` 切片长度内与 `Some` 的 `unknowns` 长度内（正常 `TriVec` 形状不变式所保证的切片界），`specTernaryU` 实现 `(1,0)→True`、`(0,1)→Unknown`、其余→`False` 的位决策表 |

  - 证明方法：[count_unknowns_spec](compiler-aeneas-proof/UnmodCountAeneasSpec.lean#L278) 的子证明 [sum_map_spec](compiler-aeneas-proof/UnmodCountAeneasSpec.lean#L188)（`sum_map_spec`）用 Aeneas 标准库引理 `Aeneas.Std.loop.spec_decr_nat` 对 `usize` `Sum` 循环做良基归纳：循环不变量为 `p.2.f = ()`（`Unit` 闭包环境）、`p.2.iter.slice = s`、`p.1.val = sumUpTo s.val p.2.iter.i` 与 `iter.i ≤ s.val.length`，测度为 `s.val.length - iter.i`，每步非溢出由前缀和单调引理与总 popcount 上界推出；顶层经 `WP.spec_bind` 与 `WP.spec_ok` 组合。所有 14 个 `UnmodCountSpec` 定理与 21 个 `UnmodReadersSpec` 定理以及两组全部 `FunsExternal` 模型 `def` 均已进入下述 `#print axioms` 审计且公理 ⊆ STD3、0 `sorryAx`。为避免同名外部模型常量冲突（`UnmodCountAeneas/FunsExternal` 与 `UnmodReadersAeneas/FunsExternal` 都定义 `core.option.Option.as_ref`/`map_or`），两组 `Funs` 从未在同一个 Lean 文件中共同导入（审计脚本 [AuditUnmodCountAeneasR29.lean](compiler-aeneas-proof/AuditUnmodCountAeneasR29.lean) 与 [AuditUnmodReadersAeneasR29.lean](compiler-aeneas-proof/AuditUnmodReadersAeneasR29.lean) 分开编译并由核验脚本机器断言不互相引用对方目录）。

- **第 2 段仍未闭合的硬边界（如实保留，未闭合绝不写成闭合）**：
  - **未改源码 `and_assign`/`or_assign` 直接 Charon → Aeneas 推回仍然失败**：未改 Charon 生成 LLBC 成功（`CHARON_EXIT=0`），但未改 Aeneas **退出码 `AENEAS_EXIT=1`**——既在批量 `splitfilter` 模式（[未改 andor splitfilter Aeneas 失败日志](compiler-aeneas-r29-unmod-aeneas-andor-splitfilter-fail.log)）中失败，也在我们本轮新鲜目录 `-subdir AndOrRepro` 复现（[未改 andor 新鲜 Aeneas 失败日志](compiler-aeneas-r29-unmod-aeneas-andor-fail.log)，[新鲜 Aeneas 重跑与字节一致日志](compiler-aeneas-r29-fresh-unmod-aeneas-verify.log) 中记录 `JOB=andor_unmod SUB=AndOrRepro AENEAS_EXIT=1`）中失败。失败原文（去 ANSI 色码）为：`[Error] Could not match the contexts`，位置 `crates/trit-core/src/bulk.rs` 的 **341:25-352:17**（`and_assign` 循环体内 `let (o, x) = match alg` 表达式区间）与 **382:25-393:17**（`or_assign` 同一结构区间），编译器源码位置 `interp/Interp.ml` 第 684 行；随后 Aeneas 报告 `Could not translate the body of function '...and_assign'` 与 `...or_assign`，并生成 partial 文件（`2 errors, including 1 unique errors`）。
  - **与此前“改写副本 Aeneas 精化”严格区分**：更早轮次能过 Aeneas 的 `and_assign`/`or_assign` 使用的是把 `let (o, x) = match alg` 拆成各分支直接赋值的**最小源码改写副本/fixture**（绕开 Aeneas 对该 `match` 的 context 匹配失败），不是未改源码；本轮没有把它冒充成未改源码直接推回。本轮对 `and_assign`/`or_assign` 的 MIR 级结果来自 `rustc` 对**未改 `bulk.rs`** 导出的真实 MIR（`and.mir`/`or.mir`），执行的是 `MirAlloc.evalBlocks` 解释器而非 Aeneas 翻译器。
  - **片段语义与翻译器/编译器可靠性边界不变**：MIR 侧等价仍在我们的显式 `MirAlloc.evalBlocks`（及 `mem`/`locs`/`MState` 模型）片段语义内；Aeneas 侧 `WP.spec` 等价在 Aeneas `Result`/`ITree` 语义与上述具体 `FunsExternal` 模型内。它们都**不证明 Charon/Aeneas 翻译器可靠性或 rustc MIR 内联器正确性**，也不是与官方 Miri/rustc 操作语义的全形式等价证明。对任意 Rust/MIR 语法的解析器完备性/可靠性也未作全称声称。

### 3. 干净从源码整链重编译、全量定理公理审计与交付后核验实测

| 核验项 | 实测口径与结果（本次真实命令输出/日志） | 证据链接 |
|---|---|---|
| 干净从源码重编译（**83 个模块**） | 全新空目录 `D:\tmp\trit-parity-tools-20261222\r29-clean-rebuild` 与空 `out/`，复制 **79 个非审计 `.lean` 源文件**（1 个从交付目录复制并逐一核对 `SHA256SUMS.before-round29` 清单 sha256 的既有依赖 `MirStrCore.lean` + 70 个 Track 1 新模块 + 8 个 Track 2 源/规格模块，其中 Track 2 保持 `UnmodCountAeneas/` 与 `UnmodReadersAeneas/` 子目录模块路径）加 **4 个审计脚本**。严格拓扑序、一次仅运行一个 `lean.exe`，**`LEAN_PATH` 只含干净 `out/` 与工具链外部库 `AENEAS_LIB`**（不引用任何其他轮次/预编译项目目录），Windows Job Object **6144 MB** 进程/作业双硬内存上限。结果：**83/83 `EXIT=0`、0 条 `warning:`、0 条 `: error`**；4 个审计模块连同合计共 **83 行 `EXIT=0`**（核验脚本逐行计数断言） | [83 模块干净从源码重编译日志](compiler-research-r29-clean-typecheck.log) |
| 内存与墙钟实测 | 83 个模块合计墙钟约 **1032.7s**，最大单模块峰值进程内存 **5474 MB**（Job 硬上限 6144 MB；`module_stats` 记录每个模块墙钟与峰值并断言全部 `< 6144` 且 `job_assigned=true`） | [83 模块干净从源码重编译日志](compiler-research-r29-clean-typecheck.log) 与 [R29 汇总 JSON](compiler-research-r29-verification-summary.json) |
| `#print axioms` 公理审计（4775 条指令，逐一对应报告） | 4 个独立审计脚本分别编译：[AuditMirAllocR29Core.lean](compiler-aeneas-proof/AuditMirAllocR29Core.lean) 审计 **51 个非语料 Track 1 模块中的全部 4344 个 `theorem` 声明**（不是抽样！）；[AuditMirAllocR29Corpus.lean](compiler-aeneas-proof/AuditMirAllocR29Corpus.lean) 审计 **18 个语料模块中的全部 384 个 `theorem` 声明**（128 用例 × 3 定理）；[AuditUnmodCountAeneasR29.lean](compiler-aeneas-proof/AuditUnmodCountAeneasR29.lean) 审计全部 14 个 `UnmodCountSpec` 定理 + 7 个 count `FunsExternal` 模型 `def` + 3 个生成的 `count_unknowns` 相关 `def`（共 24 项）；[AuditUnmodReadersAeneasR29.lean](compiler-aeneas-proof/AuditUnmodReadersAeneasR29.lean) 审计全部 21 个 `UnmodReadersSpec` 定理 + 2 个 readers `FunsExternal` 模型 `def`（共 23 项）。合计 **4775 条指令、4775 条报告**（每模块报告数 == 指令数、模块内名字唯一、零 `Unknown constant`），全部 ⊆ `{propext, Classical.choice, Quot.sound}`，**0 `sorryAx`、0 `_native`/`ofReduce` 原生公理**。公理分布：`{Classical.choice, Quot.sound, propext}`：4139 项；`{propext}`：310 项；`{无公理}`：296 项；`{Quot.sound, propext}`：30 项 | [4775 项公理审计日志](compiler-research-r29-axioms.log)、[AuditMirAllocR29Core.lean](compiler-aeneas-proof/AuditMirAllocR29Core.lean)、[AuditMirAllocR29Corpus.lean](compiler-aeneas-proof/AuditMirAllocR29Corpus.lean)、[AuditUnmodCountAeneasR29.lean](compiler-aeneas-proof/AuditUnmodCountAeneasR29.lean)、[AuditUnmodReadersAeneasR29.lean](compiler-aeneas-proof/AuditUnmodReadersAeneasR29.lean) |
| 交付后源码、切片、AST 与语料逐字节核验 | 核验脚本直接读交付目录最终文件并与干净重编译目录对比：**82/82 `.lean` 逐字节相同、纯 LF（0 CR）、去注释后 0 禁用词（且字符串字面量内也为 0）**；`MirStrCore.lean` 与旧清单 sha256 一致；3 个交付 `.mir` 切片与新鲜完整 dump 指定行区间逐字节相等；全部 **3366** 个逐行 `line_str_*` `by decide` 定理 LHS 字符码列表 == RHS `List Nat` 且 `STRS` 拼接 == `.mir` 字节；`EXPECT_CODES` 一致；全部 **281** 个 `C_*` 码表块拼接 == 切片 `.split('\n')` 且 281 个 `chunk_*_ok` 均为 `by decide`；`MirAllocAst.lean` 三个 `Func` 与 Python `ser_fn` 逐字节一致；128 个 `CORP_CASE` 与 JSON 一致且全部 `by decide` 定理在文件中逐一存在；原生/原型/Miri/未改 Charon/Aeneas 日志退出码与 `Types`/`Funs` 新鲜 Aeneas 逐字节哈希全部复核通过 | [交付源码与切片/模型核验日志](compiler-research-r29-source-and-model-verify.log) |
| 旧文件完整性与清单两遍法 | 既有 5526 条清单对应文件中，除本 4 份文档、bridge JSON、gap-matrix JSON 这 **6 个**按计划更新的文件外，其余 **5520 个文件 sha256 与 `SHA256SUMS.before-round29` 完全一致**（manifest 脚本显式计算 `changed_old` 集合并断言等于这 6 个路径，`missing_hist` 为空） | [bridge JSON](compiler-research-real-dependency-bridge.json)、[gap-matrix JSON](compiler-research-gap-matrix.json) 及 `SHA256SUMS` |

详情与机器可读字段见 [R29 汇总 JSON](compiler-research-r29-verification-summary.json)、[bridge JSON](compiler-research-real-dependency-bridge.json) 的 `round29_mir_heap_allocator_and_unmod_aeneas` 键以及 [gap-matrix JSON](compiler-research-gap-matrix.json)；以上全部新文件均在重算后的 `SHA256SUMS` 内。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5647 条 = 二十七续清单 5526 条 + 二十八续新增 121 条，exit 0、5647 行 `: OK`、0 FAILED）。

## 2026-12-29 三十七续（R37）：cEval 侧 did12/did13 主循环链与统一导入接口

- **正式仿真模块库（133 个）**：`MirCharonSimAnd*` / `MirCharonSimOr*` 覆盖 did12/did13 的 pre-loop、循环体单步与展开、退出、post-loop 与七支总结论；`MirCharonSimAndOrAll` 统一导入，`MirCharonSimAndOrSmoke` 提供接口烟测。映射表：`compiler-research-r37-module-map.json`。
- **核心结论**：`and_total_*` / `or_total_*`、`init_dispatch_total` / `or_init_dispatch_total`、`and_assign_shape_cEvalBody_total` / `or_assign_shape_cEvalBody_total`；`main_loop_w_invariant_proved := true`（cEval 侧 did12+did13）。
- **evalFn 接口**：`MirCharonSimAndEvalFnAlign` / `MirCharonSimOrEvalFnAlign` 的 `init_dispatch_evalFn_total` / `or_init_dispatch_evalFn_total` 保持 `hbr` 整函数桥前提未实例化；一般 hbr 桥、n1=0 空路径、`outcomeState (evalBlocks … REPL_FN …)` 项级相等仍开放（`whole_function_evalfn_bridge_proved = false`）。

## 2026-12-27 三十六续（R36）：`replace_unknowns` total 精确等式与 `cEval` 循环展开接口

- **`MirCharonSimRUTotal.ru_exact_total`**（[MirCharonSimRUTotal](compiler-aeneas-proof/MirCharonSimRUTotal.lean#L16)）：`cEvalBody F charonAst_did34 s ARGS` 对充分大燃料等于 `if (全部字为零) then <全零状态> else <非零状态>` 的 `Outcome.ok (MVal.prod [])` 精确状态等式（无条件版本）。
- **`MirCharonSimLoopStep`**（[MirCharonSimLoopStep](compiler-aeneas-proof/MirCharonSimLoopStep.lean#L23)）：`cEvalF_inLoop_cont` / `cEvalF_inLoop_break` / `cEvalF_inLoop_next` / `cEvalF_inLoop_unroll` / `cEvalF_inLoop_terminates` —— cEval `inLoop` 的单步展开、w 步归纳展开与展开+退出接口。
- 主循环 w 不变式（did12/did13 正常 Ok 分支）仍未闭合，接口同上轮（R35）不变。

## 2026-12-27 三十五续（R35）：`cEval` 仿真接口（`CEnv`/`CRes`/`EvalSpec`/`Outcome`）与 12 函数体解析接口

- **解析接口**（`MirCharonAllBodyParse` / `MirCharonAstBridge`）：对每个 `did ∈ {12,13,23,25,34,36,40,41,155,156,191,212}`，切片定义 `charonSliceBuf_didX (extra : List Nat) := R35TCS_s ++ 125 :: extra`、`charon_body_parse_didX : ∀ extra, cBody 1000000 (charonSliceBuf_didX extra) = some (R35TAST_k, 125 :: extra)`、闭式 `*_closed`、偏移核对 `*_span_offsets`、`charon_ast_def_eq_didX : R35TAST_k = charonAst_didX := by rfl` 与 `charon_body_parse_charonAst_didX`；[charon_all_12_bodies_parse](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L198) 为 12 合取。
- **解释器接口**（[MirCharonCEval](compiler-aeneas-proof/MirCharonCEval.lean#L1)）：`CEnv { locs, st, uw, frameId, nextFrame }`、`CRes`（`cRet e` / `cUb ub st` / …）、`CInput`（`inStmts`/`inUserBody`/`inModelCall`/`inIterAll` 等）、`encSlot f s = f * 1048576 + s`、[cEvalStep](compiler-aeneas-proof/MirCharonCEval.lean#L554)、[cEvalBody](compiler-aeneas-proof/MirCharonCEval.lean#L748)（fuel 递归）、[cOutcomeOfFrame](compiler-aeneas-proof/MirCharonCEval.lean#L336)（把帧结果映射为 `Outcome.ok v st | Outcome.ub ub st`）。
- **仿真接口**：`EvalSpec`（`MirCharonCSimCore` 的规则库 + [cEvalBody_at_fuel_of_evalSpec](compiler-aeneas-proof/MirCharonCSimCore.lean#L136) 把 `EvalSpec` 转为 `∃ f0, ∀ F ≥ f0, cEvalBody F … = cOutcomeOfFrame …`）；`inModelCall`/`inUserBody` 桥（`MirCharonCSimCallLemmas`）；`iterAll` 步进（[evalSpec_iterAll_step_true](compiler-aeneas-proof/MirCharonCSimExtraLemmas.lean#L105)、[evalSpec_inModelCall_iterAll](compiler-aeneas-proof/MirCharonCSimExtraLemmas.lean#L83)）。
- **本轮新增假设**：无（本轮不引入新公理/假设常量；所有定理公理 ⊆ `{propext, Classical.choice, Quot.sound}`）。各函数体仿真定理携带其自然定义域前提（如 `bitLen < 2^64`、`heapAddrOk s.live a = true`、`lookupL s.mem … = some …`、`w < innerL` 等），均在各定理语句中显式给出。
- **仍未证明**：Aeneas/Charon 翻译语义可靠性；`and_assign`/`or_assign` 主循环 `w` 不变式（R36）；`replace_unknowns` 非零路线的整函数 `Outcome.ok` 闭合。

## 2026-12-26 三十四续（R34）：`and/or_assign` 显式终止状态等式与任意初态 `InitStateSpec` 接口

本轮上下文：R33-C 交付后用户用 `<选中文本>` 选中了 R33 回复中关于“正常 `Ok` 仍用 `RunGoodOn`、`.panicked` 用 `∃ s_fin`、初态为 `s0Of`、D1 修正版与 E 未启动”的两段说明，随后回复 `继续` 执行既定顺序与拆分（先整轮 **R34 = 选项 1 + 选项 2**，再依次整轮选项 3 修正版 D1 与选项 4 E，不交付半轮）。本轮完整交付 **选项 1（去 `RunGoodOn`/`∃ s_fin` 包装的显式纯 `MState` 项精确 `Outcome` 等式）** 与 **选项 2（从固定 `s0Of` 推广到任意满足显式 `InitStateSpec` 初态的 `s`，并机器证明零假设任意 `s` 一致 `Ok` 为假）**；选项 3、4 本轮保持未启动。

> 注：本节为最新（R34）状态；下文 R33-C/R32/R31/R30 历史小节内的“本轮”“仍用 `RunGoodOn`/`∃ s_fin`”“D1/E 未启动”等描述对应其各自历史轮次。本轮新增 **53 个 `.lean` 文件**（47 个 R34 库模块 + 6 个 `#print axioms` 审计脚本），共 **583 个新内核定理**全量审计公理 ⊆ `{propext, Classical.choice, Quot.sound}`（0 `sorryAx`、0 警告）。

### 1. 选项 1：显式纯 `MState` 项精确 `Outcome` 等式（无 `RunGoodOn`、无 `∃ s_fin`）

循环前缀状态用纯结构折叠 [loopStateAt_and_bb](compiler-aeneas-proof/MirAllocLoopStateDefsC.lean#L20)（单步 [loopStepS_and_bb](compiler-aeneas-proof/MirAllocLoopStateDefsC.lean#L17)，只展开循环体中对堆内存写作用的块 `59` 与非 `bothbin` 的块 `63`，`live`/`nextPtr`/`allocLog`/`freeLog` 不变）刻画循环执行 `w` 步后的精确 `MState`；循环归纳引理 [and_to_loop_state_bb](compiler-aeneas-proof/MirAllocAndLoopStateBB.lean#L971)、[and_to_loop_state_p10](compiler-aeneas-proof/MirAllocAndLoopStateP10.lean#L1083)、[or_to_loop_state_p11](compiler-aeneas-proof/MirAllocOrLoopStateP11.lean#L1115) 在不变量中携带 `s = loopStateAt_* ... sLoop0`，把循环入口堆状态 `sLoop0` 与记账基准 `sInit` 解耦。块 `42` 起的后置段改用精确 `Outcome.ok` 定理（8 个 `ExactPost` 模块共 120 定理，代表 [and_pok_bb](compiler-aeneas-proof/MirAllocAndExactPostBB.lean#L195)、[and_pok_allzero_p10](compiler-aeneas-proof/MirAllocAndExactPostP10.lean#L542)），结论直接为 `evalBlocks ... 42 ... = .ok unit S_post_closed`（`S_post_closed` 不含 `s_fin_c` 等自由局部变量）。拼上预链、前缀循环、块 `7` 退出/起始分支清理链后得到 96 个逐 tag 精炼定理（8 个 `ExactBr` 模块；含 `evalFn` 与 `evalParsedFromWhole`）与 8 个 `c` 级分类定理。

| 层级 | 定理（锚点） | 结论形式（全部为显式 `Outcome` 等式，无 `RunGoodOn`/无 `∃`） |
|---|---|---|
| 逐 tag 正常 `Ok`（代表） | [and_ex_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L27)、[and_ex_ok_full_evalFn_p10](compiler-aeneas-proof/MirAllocAndExactBrP10.lean#L28)、[or_ex_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocOrExactBrBB.lean#L29) | `evalFn PROG f FID_* (s0Of ...) (makeArgs algTag) = .ok (MVal.en 0 [MVal.prod []]) S_post_explicit` |
| 逐 tag 正常 `Ok` 解析执行（代表） | [and_ex_ok_full_parsed_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L902) | `evalParsedFromWhole ... = .ok ... S_post_explicit` |
| 越界 `.panicked`（代表） | [and_ex_oob43_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L499)、[and_ex_oob46_evalFn_p10](compiler-aeneas-proof/MirAllocAndExactBrP10.lean#L1585)、[and_ex_oob50_evalFn_p01](compiler-aeneas-proof/MirAllocAndExactBrP01.lean#L1540) | `evalFn ... = .panicked 7043/7046/7050 [23] drops S_fin_explicit`（`drops` 为 `[]` 或 `[11]`） |
| 高判别值 `.ub`（代表） | [and_ex_ub55_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L715) | `evalFn ... = .ub UB_UNREACH S_fin_explicit`（`UB_UNREACH` 见 [def_UB_UNREACH](compiler-aeneas-proof/MirAllocSemantics.lean#L166)） |
| 逐 tag 5 路分类（代表） | [and_tag_exact_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndExactBrP11.lean#L3629)、[and_tag_exact_classify_parsed_p11](compiler-aeneas-proof/MirAllocAndExactBrP11.lean#L3698)、[or_tag_exact_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrExactBrP11.lean#L3631) | 5 个显式 `Outcome` 等式析取（正常 `Ok` 1 支 + `.panicked` 3 支 + `.ub` 1 支），无 `RunGoodOn`、无 `∃` |
| `c` 级 `hbl` 下 5 路分类 | [and_assign_exact_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L22)、[and_assign_exact_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L120)、[or_assign_exact_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L23)、[or_assign_exact_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L121) | 5 个显式 `Outcome` 等式析取（状态项按 `(c.unk1, c.unk2)` 纯 `match` 给出各 tag 显式项） |
| `c` 级不带 `hbl` 总 6 路分类 | [and_assign_exact_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L134)、[and_assign_exact_total_classify_parsed](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L155)、[or_assign_exact_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L135)、[or_assign_exact_total_classify_parsed](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L156) | 第 1 支为 R32 精确形状错误 `.ok (en 1 ...) (s0Of c)` 等式（[r32_and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80)）；第 2 支为 `c.bitLen1 = c.bitLen2 ∧` 显式 `.ok` 等式；后 4 支为 3 个显式 `.panicked` 与 1 个显式 `.ub` 等式 |

燃料下界：逐 tag `c` 级分类定理的 `F_CL` 分别为各 tag 内各精炼定理线性燃料界的最大值汇总；`c` 级顶层定理统一为 `f ≥ 140 * c.ones1.length + 1553`（与 R33-C 同形量级）。对照旧 R33-C 形式 [r33_and_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L23) / [r33_and_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L135)（`RunGoodOn` + `∃ s_fin`），本轮 `ExactTopC` 把包装全部去掉。

### 2. 选项 2：任意初态 `s` + 显式 `InitStateSpec` 与零假设 `Ok` 为假的机器证明

- **初始状态谓词**：[InitStateSpec](compiler-aeneas-proof/MirAllocInitStateSpecC.lean#L25)（`InitStateSpec s bitLen1 bitLen2 ones1 u1 ones2 u2`）为 15 个括号合取项的合取：`HeapInv s`；`s.nextPtr = HEAP_LO`；两个头部等式 `lookupL s.mem T_SELF/T_OTHER = some (triHdrSpec ...)`；`MemWordsAt`（`DO_SELF`/`DO_OTHER` 与可选 `DU_SELF`/`DU_OTHER`）；初始存活成员（`DO_SELF`/`DO_OTHER` 及可选 `DU_SELF`）；初始日志 `s.allocLog = []`、`s.freeLog = []`；存活块地址下界与 `T_SELF` 字偏移不重叠（`∀ q ∈ s.live, q.1 < HEAP_LO ∧ ...`）；以及 `heapAccountingProp s s`。这些字段正好替换原证明中对 `s0Of`/`makeInitS` 特定引理的全部调用（参数化的精确后置定理 `pok_arb_*` 把 `hx_hacct` 的基准堆从 `s0Of` 改为显式绑定变量 `sInit`，8 个 `ArbPost` 模块共 120 定理，代表 [and_pok_arb_bb](compiler-aeneas-proof/MirAllocAndArbPostBB.lean#L195)）。
- **非空虚性（假设可满足）**：[initStateSpec_s0Of](compiler-aeneas-proof/MirAllocInitStateSpecC.lean#L43) 证明只要满足原有 `hfit : InitFitOk ...`，`s0Of` 本身即满足 `InitStateSpec`（`s0Of` 是 `InitStateSpec` 的具体模型见证，故选项 2 定理不是因假设矛盾而空虚成立）。
- **任意 `s` 下的显式 `Outcome` 分类定理**：8 个 `ArbInitBr` 模块给出 96 个定理（代表 [and_arb_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L29)、[and_arb_ok_full_parsed_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L904)、[and_arb_oob43_evalFn_p10](compiler-aeneas-proof/MirAllocAndArbInitBrP10.lean#L987)、[and_arb_oob46_evalFn_p10](compiler-aeneas-proof/MirAllocAndArbInitBrP10.lean#L1587)、[and_arb_oob50_evalFn_p11](compiler-aeneas-proof/MirAllocAndArbInitBrP11.lean#L2279)、[and_arb_ub55_evalFn_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L717)、[and_tag_arb_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndArbInitBrP11.lean#L3637)、`or` 代表 [or_arb_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocOrArbInitBrBB.lean#L31)、[or_tag_arb_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrArbInitBrP11.lean#L3639)）；2 个 `ArbInitTopC` 模块给出 8 个 `c` 级定理：

| 方向与执行器 | 任意 `s` + `InitStateSpec` 定理 | 结论结构 |
|---|---|---|
| `and` `evalFn` 5 路（`hbl`） | [and_assign_arb_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L23) | 5 个显式 `Outcome` 等式析取（含 `s` 上的显式堆项与 `match`/`if` 分支选择） |
| `and` `evalParsedFromWhole` 5 路 | [and_assign_arb_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L122) | 同上（`evalParsedFromWhole`） |
| `or` `evalFn` / `evalParsedFromWhole` 5 路 | [or_assign_arb_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L24)、[or_assign_arb_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L123) | 同上（`FID_OR`/`OR_FN`） |
| `and` `evalFn` 6 路（无 `hbl`） | [and_assign_arb_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L137) | 形状不等精确 `.ok (MVal.en 1 ...) s` 等式（任意初态 `s` 原样保留，见 [r32_and_shape_err_exact_evalFn_s](compiler-aeneas-proof/MirAllocShapeExact.lean#L56)）∨ (`hbl` ∧ 正常 `.ok` 显式等式) ∨ 3 个 `.panicked` 显式等式 ∨ `.ub` 显式等式 |
| `and` `evalParsedFromWhole` 6 路 | [and_assign_arb_total_classify_parsed](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L162) | 同上 |
| `or` `evalFn` / `evalParsedFromWhole` 6 路 | [or_assign_arb_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L138)、[or_assign_arb_total_classify_parsed](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L163) | 同上 |

- **零初始假设任意 `s` 一致 `Ok` 为假（机器证明，非仅文字声明）**：定义纯初态 [badMemS](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L15)（`mem = []`、`live = []`、`nextPtr = HEAP_LO`、`allocLog = []`、`freeLog = []`）。块 `0` 第一条语句 `readP` 槽 `1`（`T_SELF` 指针参数）解引用字段 `0` 时查 `s.mem` 得 `none`，`evalR = none` 使 `evalStmts` 返回 `.sUb UB_BADVAL`（`UB_BADVAL` 见 [def_UB_BADVAL](compiler-aeneas-proof/MirAllocSemantics.lean#L168)）。精确等式定理 [and_badMemS_evalFn_ub](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L28) 与 [or_badMemS_evalFn_ub](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L33) 证明对任意 `algTag` 与任意 `f ≥ 1` 都有 `evalFn PROG f FID_* badMemS (makeArgs algTag) = .ub UB_BADVAL badMemS`；由此否定定理 [and_no_uniform_ok_arb_init](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L38) 与 [or_no_uniform_ok_arb_init](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L45) 证明 `¬ (∀ (s : MState) (f : Nat), 1 ≤ f → ∃ v st, evalFn ... = .ok v st)`。

### 3. 保留/移除的假设对照与证明组成统计

| 假设 | 本轮选项 1（`s0Of` 初态） | 本轮选项 2（任意 `s` 初态） |
|---|---|---|
| `hn12`/`hu1l`/`hu2l`/`halg` | 无（同 R33-C 移除） | 无（越界与 `algTag ≥ 3` 由显式等式分类支覆盖） |
| `hfit`（`InitFitOk`） | 保留 | 保留（另加 `InitStateSpec`） |
| `u64` 长度/位宽界 `hhl`/`hnm1`/`hnm2`/`hws1lt`/`hws2lt` | 保留 | 保留 |
| `halg64`（`algTag < 2^64`） | 保留（非 `algTag < 3`） | 保留 |
| 初态布局/头部/内存字/日志/堆记账初态性质 | 由 `s0Of` 定义直接推出（`s0Of` 固定初态） | 显式打包为 `hI : InitStateSpec s ...`（15 合取项） |
| 结论包装 | 无 `RunGoodOn`、无 `∃`、无 `okFieldsProp` | 无 `RunGoodOn`、无 `∃`、无 `okFieldsProp` |

R34 各组成模块定理计数（均来自干净重建摘要 `module_theorem_counts`）：`LoopStateDefsC` 16 + 8 `LoopState` 112 + 8 `ExactPost` 120 = 选项 1 基础层 248；8 `ExactBr` 96 + 2 `ExactTopC` 8 = 选项 1 顶层 104；`InitStateSpecC` 1 + `ArbInitCounterexC` 6 + 8 `ArbPost` 120 = 选项 2 基础层 127；8 `ArbInitBr` 96 + 2 `ArbInitTopC` 8 = 选项 2 顶层 104。合计 **583 个新定理**、**47 个新库模块**。

### 4. R34 干净从源码重建、全量公理审计、基线保护与 `SHA256SUMS` 核验

- **干净目录与五级依赖哈希锁定**：在全新目录 `F:\r34-clean-rebuild-20261226`（运行前断言不存在）中按拓扑序编译 R34 全部 `47` 个库模块并运行 6 个审计脚本。`LEAN_PATH` 只含干净 `.olean` 目录与已核验依赖：`<R34 干净目录>/out`（初始为空）+ R33 干净重建 `out`（37 个 `.olean` 与仓库 `.lean` 哈希逐一等于 R33 干净摘要）+ R32 干净 `out`（8 个）+ R31 干净 `out`（18 个）+ R30 v3 干净 `out`（43 个）+ R29 依赖 `out`（71 个 `.lean` 与基线清单哈希逐一相等）+ Aeneas 库；**完全不包含任何开发目录 `.olean`**。基线清单本身在干净重建前核验 sha256 等于 `508fae6e9bef46eb65c1ace5f10f908c1cc26c20da3dd836bf64a7d9d8cd964c`（5791 条）。
- **串行 Job Object 与零警告**：单进程串行执行，Windows Job Object 内存上限 `6144` MB。`47` 个模块 `lean -o` 全部出 `.olean`、`rc=0`、0 警告，6 个审计脚本 `lean` 执行全部 `rc=0`、0 警告，外加 1 次 `EnvFullNamesCheck`（`rc=0`、0 警告，环境内全名计数 `583`）。模块峰值最大 `5970` MB，审计峰值最大 `4060` MB。
- **全量 `#print axioms`**：`583` 个 R34 定理被 6 个审计脚本无遗漏无重复划分（各脚本 `#print axioms` 指令数 `[98, 98, 98, 98, 95, 96]`，合计 `583`）：实测 `583` 条带公理 + `0` 条无公理 = `583`，交付脚本独立重解析 6 份原始审计日志复核集合精确相等；`sorryAx` 为 0，非 STD3 公理为 0（只允许 `{propext, Classical.choice, Quot.sound}`）。公理分布 `{"Classical.choice,Quot.sound,propext": 295, "Quot.sound,propext": 288}`。
- 全部 `53` 个交付 `.lean` 纯 LF、禁用词检查通过（`sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial` 正则零命中），库模块字节与干净构建目录源文件逐一相等；定理陈述头由脚本逐条断言不含 `RunGoodOn`/`okFieldsProp`/`∃`（负命题反例定理除外，其结论显式否定全称 `.ok` 命题）。合并日志见 [clean-rebuild-and-axiom-audit.log](compiler-research-r34-clean-rebuild-and-axiom-audit.log)，结构化摘要见 [clean-rebuild.json](compiler-research-r34-clean-rebuild.json)。
- **基线保护**：交付前 R33-C 原 `SHA256SUMS`（`5791` 条，sha256 `508fae6e9bef46eb65c1ace5f10f908c1cc26c20da3dd836bf64a7d9d8cd964c`）原字节归档在 [compiler-research-r34-r33-baseline-sha256sums.txt](compiler-research-r34-r33-baseline-sha256sums.txt)。新清单保留全部 `5791` 个旧路径，**只更新 6 个旧文件**（4 份文档 + bridge JSON + gap-matrix JSON），其余 **5785 个旧文件（含全部 636 个基线 `.lean` 文件）哈希不变**（`--apply` 逐个从磁盘重算断言）。
- 本轮新增 **57 个文件**（53 个 `.lean` + 4 个证据/清单/汇总非 Lean 文件），重算后的 `SHA256SUMS` 共 **5848 条**。`--apply` 在写出前后执行 `sha256sum -c`（前验 `5791` 行全 OK，后验两次各 `5848` 行全 OK），之后在独立 Bash shell 再跑第三次 `sha256sum -c` 并留存日志。

### 5. 关键定理与定义行号锚点（均在交付 `.lean` 上核验行首匹配）

| 名称 | 位置 |
|---|---|
| `InitStateSpec` | [InitStateSpec](compiler-aeneas-proof/MirAllocInitStateSpecC.lean#L25)（第 25 行） |
| `initStateSpec_s0Of` | [initStateSpec_s0Of](compiler-aeneas-proof/MirAllocInitStateSpecC.lean#L43)（第 43 行） |
| `loopStateAt_and_bb` | [loopStateAt_and_bb](compiler-aeneas-proof/MirAllocLoopStateDefsC.lean#L20)（第 20 行） |
| `loopStepS_and_bb` | [loopStepS_and_bb](compiler-aeneas-proof/MirAllocLoopStateDefsC.lean#L17)（第 17 行） |
| `and_to_loop_state_bb` | [and_to_loop_state_bb](compiler-aeneas-proof/MirAllocAndLoopStateBB.lean#L971)（第 971 行） |
| `and_to_loop_state_p10` | [and_to_loop_state_p10](compiler-aeneas-proof/MirAllocAndLoopStateP10.lean#L1083)（第 1083 行） |
| `or_to_loop_state_p11` | [or_to_loop_state_p11](compiler-aeneas-proof/MirAllocOrLoopStateP11.lean#L1115)（第 1115 行） |
| `and_pok_bb` | [and_pok_bb](compiler-aeneas-proof/MirAllocAndExactPostBB.lean#L195)（第 195 行） |
| `and_pok_allzero_p10` | [and_pok_allzero_p10](compiler-aeneas-proof/MirAllocAndExactPostP10.lean#L542)（第 542 行） |
| `and_pok_arb_bb` | [and_pok_arb_bb](compiler-aeneas-proof/MirAllocAndArbPostBB.lean#L195)（第 195 行） |
| `and_ex_ok_full_evalFn_bb` | [and_ex_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L27)（第 27 行） |
| `and_ex_ok_full_parsed_bb` | [and_ex_ok_full_parsed_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L902)（第 902 行） |
| `or_ex_ok_full_evalFn_bb` | [or_ex_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocOrExactBrBB.lean#L29)（第 29 行） |
| `and_ex_ok_full_evalFn_p10` | [and_ex_ok_full_evalFn_p10](compiler-aeneas-proof/MirAllocAndExactBrP10.lean#L28)（第 28 行） |
| `and_ex_oob43_evalFn_bb` | [and_ex_oob43_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L499)（第 499 行） |
| `and_ex_oob46_evalFn_p10` | [and_ex_oob46_evalFn_p10](compiler-aeneas-proof/MirAllocAndExactBrP10.lean#L1585)（第 1585 行） |
| `and_ex_oob50_evalFn_p01` | [and_ex_oob50_evalFn_p01](compiler-aeneas-proof/MirAllocAndExactBrP01.lean#L1540)（第 1540 行） |
| `and_ex_ub55_evalFn_bb` | [and_ex_ub55_evalFn_bb](compiler-aeneas-proof/MirAllocAndExactBrBB.lean#L715)（第 715 行） |
| `and_tag_exact_classify_evalFn_p11` | [and_tag_exact_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndExactBrP11.lean#L3629)（第 3629 行） |
| `and_tag_exact_classify_parsed_p11` | [and_tag_exact_classify_parsed_p11](compiler-aeneas-proof/MirAllocAndExactBrP11.lean#L3698)（第 3698 行） |
| `or_tag_exact_classify_evalFn_p11` | [or_tag_exact_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrExactBrP11.lean#L3631)（第 3631 行） |
| `and_assign_exact_classify_shape_eq_evalFn` | [and_assign_exact_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L22)（第 22 行） |
| `and_assign_exact_classify_shape_eq_parsed` | [and_assign_exact_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L120)（第 120 行） |
| `and_assign_exact_total_classify_evalFn` | [and_assign_exact_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L134)（第 134 行） |
| `and_assign_exact_total_classify_parsed` | [and_assign_exact_total_classify_parsed](compiler-aeneas-proof/MirAllocAndExactTopC.lean#L155)（第 155 行） |
| `or_assign_exact_classify_shape_eq_evalFn` | [or_assign_exact_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L23)（第 23 行） |
| `or_assign_exact_classify_shape_eq_parsed` | [or_assign_exact_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L121)（第 121 行） |
| `or_assign_exact_total_classify_evalFn` | [or_assign_exact_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L135)（第 135 行） |
| `or_assign_exact_total_classify_parsed` | [or_assign_exact_total_classify_parsed](compiler-aeneas-proof/MirAllocOrExactTopC.lean#L156)（第 156 行） |
| `and_arb_ok_full_evalFn_bb` | [and_arb_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L29)（第 29 行） |
| `and_arb_ok_full_parsed_bb` | [and_arb_ok_full_parsed_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L904)（第 904 行） |
| `or_arb_ok_full_evalFn_bb` | [or_arb_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocOrArbInitBrBB.lean#L31)（第 31 行） |
| `and_arb_oob43_evalFn_p10` | [and_arb_oob43_evalFn_p10](compiler-aeneas-proof/MirAllocAndArbInitBrP10.lean#L987)（第 987 行） |
| `and_arb_oob46_evalFn_p10` | [and_arb_oob46_evalFn_p10](compiler-aeneas-proof/MirAllocAndArbInitBrP10.lean#L1587)（第 1587 行） |
| `and_arb_oob50_evalFn_p11` | [and_arb_oob50_evalFn_p11](compiler-aeneas-proof/MirAllocAndArbInitBrP11.lean#L2279)（第 2279 行） |
| `and_arb_ub55_evalFn_bb` | [and_arb_ub55_evalFn_bb](compiler-aeneas-proof/MirAllocAndArbInitBrBB.lean#L717)（第 717 行） |
| `and_tag_arb_classify_evalFn_p11` | [and_tag_arb_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndArbInitBrP11.lean#L3637)（第 3637 行） |
| `or_tag_arb_classify_evalFn_p11` | [or_tag_arb_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrArbInitBrP11.lean#L3639)（第 3639 行） |
| `and_assign_arb_classify_shape_eq_evalFn` | [and_assign_arb_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L23)（第 23 行） |
| `and_assign_arb_classify_shape_eq_parsed` | [and_assign_arb_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L122)（第 122 行） |
| `and_assign_arb_total_classify_evalFn` | [and_assign_arb_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L137)（第 137 行） |
| `and_assign_arb_total_classify_parsed` | [and_assign_arb_total_classify_parsed](compiler-aeneas-proof/MirAllocAndArbInitTopC.lean#L162)（第 162 行） |
| `or_assign_arb_classify_shape_eq_evalFn` | [or_assign_arb_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L24)（第 24 行） |
| `or_assign_arb_classify_shape_eq_parsed` | [or_assign_arb_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L123)（第 123 行） |
| `or_assign_arb_total_classify_evalFn` | [or_assign_arb_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L138)（第 138 行） |
| `or_assign_arb_total_classify_parsed` | [or_assign_arb_total_classify_parsed](compiler-aeneas-proof/MirAllocOrArbInitTopC.lean#L163)（第 163 行） |
| `badMemS` | [badMemS](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L15)（第 15 行） |
| `and_badMemS_evalFn_ub` | [and_badMemS_evalFn_ub](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L28)（第 28 行） |
| `or_badMemS_evalFn_ub` | [or_badMemS_evalFn_ub](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L33)（第 33 行） |
| `and_no_uniform_ok_arb_init` | [and_no_uniform_ok_arb_init](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L38)（第 38 行） |
| `or_no_uniform_ok_arb_init` | [or_no_uniform_ok_arb_init](compiler-aeneas-proof/MirAllocArbInitCounterexC.lean#L45)（第 45 行） |
| `r33_and_assign_classify_shape_eq_evalFn` | [r33_and_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L23)（第 23 行） |
| `r33_and_assign_total_classify_evalFn` | [r33_and_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L135)（第 135 行） |
| `r32_and_shape_err_exact_evalFn_s0` | [r32_and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80)（第 80 行） |
| `def_oobDropVecState` | [def_oobDropVecState](compiler-aeneas-proof/MirAllocChainExtraC2.lean#L15)（第 15 行） |
| `def_PC_ASSERT_BASE` | [def_PC_ASSERT_BASE](compiler-aeneas-proof/MirAllocSemantics.lean#L173)（第 173 行） |
| `def_UB_UNREACH` | [def_UB_UNREACH](compiler-aeneas-proof/MirAllocSemantics.lean#L166)（第 166 行） |
| `def_UB_BADVAL` | [def_UB_BADVAL](compiler-aeneas-proof/MirAllocSemantics.lean#L168)（第 168 行） |

### 6. R34 后仍保留的诚实边界与后续可选项

- 保留的初态/表示假设：`InitFitOk`（`hfit` 固定槽位间距，在 `s0Of` 固定布局下去之正常 `Ok` 为假）、`bitLen < 2^64`（`hhl`/`hhl2`）、`ones.length ≤ 1152921504606846975`（`hnm1`/`hnm2`）、`ws.length < 2^64`（`hws1lt`/`hws2lt`）、`algTag < 2^64`（`halg64` 为 `disc` 的 `BitVec.ofNat 64` 非回绕编码界，**不是** `algTag < 3`），以及各分支自身的触发条件（`hbl` 仅 `shape_eq` 定理需要；精炼分支定理带各自长度/判别值分支条件）。`hn12`/`hu1l`/`hu2l`/`halg` 沿用 R33-C 保持移除。
- 选项 1 的“显式状态 `Outcome` 等式”含义：所有结论左端为 `evalFn PROG f FID_* ...` 或 `evalParsedFromWhole f FID_* ...`，右端为 `.ok`/`.panicked`/`.ub` 构造子直接作用的显式等式，定理陈述头中 **0 个 `RunGoodOn`、0 个 `okFieldsProp`、0 个 `∃` 存在量词**（脚本逐定理断言）。右端 `MState` 是显式纯项：由 `s0Of`/`sArb`、`loopStateAt_*`（块 `59`/`63` 写字的纯函数折叠）、`mallocBlock`、`oobDropVecState` 以及内层 `replace_unknowns` 子调用的纯解释器结果提取 `outcomeState (evalBlocks PROG ... REPL_FN ...)` 组合而成（该子调用为 `REPL_FN` 的纯 `evalBlocks` 求值项，非被证 `evalFn` 定理自引用循环）；多分支拼接处以可判定的纯 `if`/`match`（`ones1.length = 0`、`pushOut.all (...) = true`、`(u1, u2)` 构造子匹配）选择对应分支的显式状态项，在相应分支假设下由 `ite_eq_left`/`ite_eq_right` 或 iota 归约化为单一分支项。
- 选项 2 不是“零假设任意 `s` 都正常 `Ok`”：该命题为假已由本轮定理机器证明（`and_no_uniform_ok_arb_init`/`or_no_uniform_ok_arb_init` 否定任意 `s` 在 `f ≥ 1` 均返回 `.ok` 的全称命题，反例 `badMemS` 的 `mem = []` 在块 `0` 首次读 `T_SELF` 内存即 `evalR = none` 而进入 `.ub UB_BADVAL = 900003`）。因此选项 2 显式引入 15 合取项的 `InitStateSpec s bitLen1 bitLen2 ones1 u1 ones2 u2`（`HeapInv`、`nextPtr = HEAP_LO`、两个头部 `lookupL`、`MemWordsAt`、存活块成员、初始 `allocLog/freeLog = []`、`live` 地址界、`heapAccountingProp s s` 等），其可满足性（非空虚）由 `initStateSpec_s0Of` 在 `InitFitOk` 下对 `s0Of` 证明。其他不满足 `InitStateSpec` 的非法初态还可能有 `UB_ASSUME`、`UB_BADVAL` 或其他早期退出，本轮不对所有未分类非法初态断言统一的单一 UB 码。
- 作用域仍为 `MirAlloc` 片段解释器模型（`PROG` 的 `CallKindA` 简化内建调用、`evalFn` 纯 fuel 语义），以及 `evalParsedFromWhole` 经既有 `evalParsedFromWhole_eq` 引理的桥接（与 R31–R33 相同作用域）；不冒充 Charon/Aeneas AST 到 `PROG` 的全翻译等价、Charon/Aeneas/rustc 工具链可靠性、与官方 Miri/rustc 等价或完整 SB/TB provenance 模型。修正版 D1（选项 3，Lean 内 Charon 子集解析器 + 显式建模映射桥）与 E（选项 4，SB provenance 插桩解释器）本轮按预定拆分保持未启动，留作后续各自独立整轮。

**后续可选项（按预定向后顺序，本轮均未启动）**：
- **选项 3（修正版 D1：Lean 内 Charon 子集解析器 + 显式建模映射桥，独立整轮）**：在 Lean 内写纯结构递归（禁 `partial`/`native_decide`/`sorry`/`axiom`）的 Charon `.llbc` JSON 子集解析器，按切片组装解析证明，写显式 Charon 切片 AST 解释器与显式建模映射（含 `CallKindA` 映射、`alg`→`algTag` 实例化）并证明前向模拟；显式声明不声称 Charon AST 与 `PROG` 相等或同义、不冒充 Charon 工具链普遍可靠性或 Aeneas 正确性。
- **选项 4（E：SB provenance 插桩解释器，独立整轮）**：实现 Stacked Borrows 权限模型（`Unique`/`SharedReadOnly`/`SharedReadWrite`、retag/访问检查）插桩解释器，证明擦除精化及初始合法 retag/不重叠假设下 `and/or_assign` 零 SB 违规；显式限定为 SB 片段模型，不冒充完整 Miri SB 或 TB。

## 2026-12-26 三十三续（R33-C）：去掉 `hn12/hu1l/hu2l/halg` 后的 `and/or_assign` 完整 `Outcome` 分支分类

本轮上下文：R32 交付后用户在 R32 回复给出的 R33 可选项中以 `<选中文本>` 单独选中了 **选项 1（C：去掉 `hn12`/`hu1l`/`hu2l` 的全长度越界分类 + `halg` 补全）**，并附了用户对 AST 细节的核实（三处越界分别走块 `43`/`46`/`50` 的 `assertTerm` → `uBlock 23` 清理后 `Tm.resume` 得 `.panicked`（PC 码 `7043`/`7046`/`7050`），`algTag ≥ 3` 走块 `55` 的 `oth = 1` `Tm.unreachable` 得 `.ub UB_UNREACH = 900001`（仅当 `ones1.length > 0` 进入循环时触发，`ones1.length = 0` 时不触发）以及固定槽位 `InitFitOk` 仍保留）。本轮完整交付 C，不交付半成品的 D1/E。

> 注：本节为最新（R33-C）状态；下文 R32/R31/R30 历史小节内的“本轮”“仍开放 C”等描述对应其各自历史轮次（R32 末轮把 C 列为开放，本轮已闭合）。本轮新增 **41 个 `.lean` 文件**（37 个 R33 库模块 + 4 个 `#print axioms` 审计脚本），共 **462 个新内核定理**全量审计公理 ⊆ `{propext, Classical.choice, Quot.sound}`（0 `sorryAx`、0 警告）。

### 1. 移除了哪些假设、保留了哪些假设（对照 R31 统一全形状定理）

对照 R31 的 `and_assign_total_runGoodOn_evalFn`（[r31_and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15)）与 `or_assign_total_runGoodOn_evalFn`（[r31_or_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L64)）以及正常路径 `and_assign_forall_ok_evalFn`：

| 假设 | R31 统一/正常定理 | 本轮 R33-C 的 `c` 级顶层定理 |
|---|---|---|
| `hn12`（`c.ones1.length ≤ c.ones2.length`） | 有 | **已移除**（越界时给出精确 `.panicked 7043` 分类） |
| `hu1l`（`c.unk1 = some ws → c.ones1.length ≤ ws.length`） | 有 | **已移除**（越界时给出精确 `.panicked 7046` 分类） |
| `hu2l`（`c.unk2 = some ws → c.ones1.length ≤ ws.length`） | 有 | **已移除**（越界时给出精确 `.panicked 7050` 分类） |
| `halg`（`c.algTag < 3`） | 有 | **已移除**（补全 `3 ≤ algTag` 的 `.ub UB_UNREACH` 分支；`ones1.length = 0` 正常 `Ok` 亦覆盖任意 `algTag`） |
| `halg64`（`c.algTag < 2^64`） | 由 `halg < 3` 蕴含未单列 | 显式保留（`disc` 的 `BitVec.ofNat 64` 编码非回绕界，非 `alg < 3` 语义限制） |
| `hfit`（`InitFitOk` 固定槽位间距） | 有 | 保留（`s0Of` 固定布局下去之数学上为假） |
| `hhl`（`bitLen1 < 2^64`）、`hnm1`/`hnm2`（`ones.length ≤ MAX_CAP_U64`）、`hws1lt`/`hws2lt` | 有 | 保留（`u64` 字长表示界） |
| `hbl`（`bitLen1 = bitLen2`） | total 版无、normal 版有 | `shape_eq` 版有；`total_classify` 版无（形状不等分支直接给精确 `Err` `Outcome` 等式，另需 `hhl2`） |

### 2. 旗舰 `c` 级分类定理（`evalFn` 与字符串解析执行 `evalParsedFromWhole`）

先定义精确释放字列表 [oobDropList](compiler-aeneas-proof/MirAllocClassDefsC.lean#L14)（`bothBinB u1 u2` 为真即双二进制路径无 `dropT` 槽 `11` 释放 → `[]`，否则为 `[11]`；四个具体构造子下均为 `rfl` 等式），以及清理块 `22` 对 Vec 释放后的精确状态闭式 [doDrop_dkVec_opt11_exact](compiler-aeneas-proof/MirAllocChainExtraC2.lean#L22)（`oobDropVecState`）。

**（a）形状相等 `hbl : c.bitLen1 = c.bitLen2` 下的 5 路穷举分类**（无 `hn12`/`hu1l`/`hu2l`/`halg`）：

| 方向与执行器 | 定理 | 结论析取结构 |
|---|---|---|
| `and_assign` `evalFn` | [and_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L23) | `RunGoodOn c out` ∨ `∃ s_fin, out = .panicked 7043 [23] (oobDropList ...) s_fin` ∨ `7046` 同理 ∨ `7050` 同理 ∨ `∃ s_fin, out = .ub UB_UNREACH s_fin` |
| `and_assign` `evalParsedFromWhole` | [and_assign_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L121) | 同上，左端换为 `evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag)` |
| `or_assign` `evalFn` | [or_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L24) | 同上（`FID_OR`/`OR_FN`） |
| `or_assign` `evalParsedFromWhole` | [or_assign_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L122) | 同上（`evalParsedFromWhole f FID_OR ...`） |

这些定理的燃料下界统一为 `f ≥ 140 * c.ones1.length + 1553`（由预链、`B_STEP ∈ {95,99,100}` 的前缀循环预算与裁剪后置/分支链预算的线性上界汇总并加常数余量得到，对任意满足该下界的燃料 `f` 成立）。正常析取支 `RunGoodOn c out` 在 `hbl` 下即 `okFieldsProp` 功能规格（单位返回、`expOnes`/`expUnk` 字内容、堆记账），并非空泛的存在某个 `.ok`。

**（b）不带 `hbl` 的总 6 路分类定理**（同样去掉 `hn12`/`hu1l`/`hu2l`/`halg`）：

| 方向与执行器 | 定理 | 第 1、2 析取支与其余 4 支 |
|---|---|---|
| `and_assign` `evalFn` | [and_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L135) | 第 1 支：`bitLen1 ≠ bitLen2` 时的精确 `Err(ShapeError)` `.ok (en 1 [prod [u bitLen1, u bitLen2]]) (s0Of c)` 等式（复用 R32 [r32_and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80)，终止状态字面为 `s0Of c`）；第 2 支：`bitLen1 = bitLen2 ∧ RunGoodOn c out`；后 4 支同上述 3 个 `.panicked` PC 与 1 个 `.ub UB_UNREACH` |
| `and_assign` `evalParsedFromWhole` | [and_assign_total_classify_parsed](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L156) | 同上，`evalParsedFromWhole` |
| `or_assign` `evalFn` | [or_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L136) | 同上（`FID_OR`） |
| `or_assign` `evalParsedFromWhole` | [or_assign_total_classify_parsed](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L157) | 同上（`evalParsedFromWhole`） |

### 3. 证明结构：前缀循环参数化、块 7 起始分支精确链与清理路径

- **循环段改为局部步界 + 前缀长度 `N` 归纳**：R30/R31 的 `and_loop_*`/`or_loop_*` 把 `hx_n12`/`hx_halg`/`hx_u1l`/`hx_u2l` 作为全程全局假设，无法走到首个越界点。本轮新增 8 个 `LoopTo` 模块（代表：[and_to_loop_bb](compiler-aeneas-proof/MirAllocAndLoopToBB.lean#L944)、[and_to_loop_p11](compiler-aeneas-proof/MirAllocAndLoopToP11.lean#L1087)、[or_to_loop_bb](compiler-aeneas-proof/MirAllocOrLoopToBB.lean#L945)），复用 R30/R31 已交付的 `LoopSteps` 步引理（`ls_*`/`or_ls_*`）和循环不变量 `AndLoopInv_*`/`OrLoopInv_*`，循环参数 `N` 只需 `N ≤ ones1.length`、`N ≤ ones2.length` 及对应 `ws` 的 `N ≤ ws.length`；全局界中仅保留 `algTag < 3`（用于前缀完整迭代的块 `55` 三臂分支）以及槽 `55`（清理 drop 标志，预链各分支写入 `.b true` 并在循环体中不变，作为不变量附加合取项透传到 `h_tail`）。主定理为 CPS 形式（任意谓词 `P` 与任意尾部 `h_tail`），不限制迭代结束时的去向。
- **块 7 起始的精确 `Outcome` 直线链**：新增块链引理 `chain_assert_false_ublock_p`（[chain_assert_false_ublock_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L14)，`assertTerm` 为 `.b false` 且目标为 `uBlock lbl` 时构造 `uw` 的 `code = PC_ASSERT_BASE + cur`、`cblocks ++ [lbl]`）、`chain_resume_p`（[chain_resume_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L29)，`Tm.resume` → `.panicked uw.code uw.cblocks uw.drops s1`）与 `chain_unreachable_p`（[chain_unreachable_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L43)，`Tm.unreachable` → `.ub UB_UNREACH s1`）。在此基础上证明：
  - 块 `43` 越界 `[and_oob43_from7_bb](compiler-aeneas-proof/MirAllocAndBranchOOB43.lean#L659)` 等（4 个 tag 全有，PC 码 `[def_PC_ASSERT_BASE](compiler-aeneas-proof/MirAllocSemantics.lean#L173)` `+ 43 = 7043`）；
  - 块 `46` 越界（`u1 = some ws1` 的 `p10`/`p11` tag，代表 [and_oob46_from7_p10](compiler-aeneas-proof/MirAllocAndBranchOOB46.lean#L371)，PC 码 `7046`）；
  - 块 `50` 越界（`u2 = some ws2` 的 `p01`/`p11` tag，代表 [and_oob50_from7_p01](compiler-aeneas-proof/MirAllocAndBranchOOB50.lean#L376)、[and_oob50_from7_p11](compiler-aeneas-proof/MirAllocAndBranchOOB50.lean#L454)，PC 码 `7050`）；
  上述三条路径在 `assertTerm` 为假进入 `uBlock 23` 后逐块展开清理：块 `23` 计算 `disc 11`；`bothbin` 槽 `11` 为 `.opt none`（`disc` 为 `0`）直接到块 `20`，槽 `11` 未发生新释放，得到 `drops = uw.drops`；非 `bothbin` 槽 `11` 为 `.opt (some tv)` 走 `23 → 21`（`55 = .b true` 故 switch 到 `22`）→ `22` 的 `dropT dkVec`（由 `doDrop_dkVec_opt11_exact` 给出 `.dOk` 与显式释放后状态）→ `20`，`drops` 追加 `11` 得到 `[11]`（以 `uw.drops` 为基础）。三条路径都在块 `55` 之前终止，故不需要 `algTag < 3`。
- **块 `55` `otherwise` 与 `ones1.length = 0`**：[and_ub55_from7_bb](compiler-aeneas-proof/MirAllocAndBranchUB.lean#L309)（及 `p10/p01/p11` 与 `or` 对应定理）在 `3 ≤ algTag`、`algTag < 2^64`、当前 `w` 通过块 `41/43/46/50` 全部前置边界检查后，经块 `55` switch `tg = algTag` 落入 `oth = 1` 到块 `1` 的 `Tm.unreachable`，得精确 `.ub UB_UNREACH` 等式。`ones1.length = 0` 时不进块 `41`，经块 `7` `exit` 到块 `42` 走裁剪后置得正常 `RunGoodOn`（代表 `and_c_ok_empty_evalFn_bb`，见 [and_c_ok_empty_evalFn_bb](compiler-aeneas-proof/MirAllocAndClassBrBB.lean#L260)）。
- **裁剪后置段**：8 个 `TrimPost` 模块（代表 [and_tpost_bb](compiler-aeneas-proof/MirAllocAndTrimPostBB.lean#L194)、[or_tpost_bb](compiler-aeneas-proof/MirAllocOrTrimPostBB.lean#L195)）用 R30 `build_post_thm` 机器在移除 `hx_n12`/`hx_halg`/`hx_u1l`/`hx_u2l` 后重新证明后置段（块 `42` 起的 drop/`replace_unknowns`/`ret` 及 `RunGoodOn`/`okFieldsProp` 结论）——编译与公理审计确认后置段本身不需要这四个被移除假设。
- **分支到 `c` 级穷举拼接**：8 个 `ClassBr` 模块给出按内层 `u1`/`u2` 四种 `none/some` 组合的精炼 `evalFn` 与 `evalParsedFromWhole` 定理及逐 tag 5 路分类（代表 [and_c_ok_full_evalFn_bb](compiler-aeneas-proof/MirAllocAndClassBrBB.lean#L25)、[and_c_oob46_evalFn_p10](compiler-aeneas-proof/MirAllocAndClassBrP10.lean#L1551)、[and_c_oob43_evalFn_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L1001)、[and_c_oob50_evalFn_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L2229)、[and_c_ub55_evalFn_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L2843)、[and_tag_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L3557)、[and_tag_classify_parsed_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L3622)、`or` 代表 [or_c_ok_full_evalFn_p11](compiler-aeneas-proof/MirAllocOrClassBrP11.lean#L28)、[or_c_ub55_evalFn_p11](compiler-aeneas-proof/MirAllocOrClassBrP11.lean#L2844)、[or_tag_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrClassBrP11.lean#L3558)），再由 `cases c`、`cases u1/u2` 拼成 `MirAllocAndClassifyTopC`/`MirAllocOrClassifyTopC` 的 `c` 级定理。

### 4. R33 干净从源码重建、全量公理审计、基线保护与 `SHA256SUMS` 核验

- **干净目录与四级依赖哈希锁定**：在全新空目录 `F:\r33-clean-rebuild-20261226`（运行前断言不存在）中编译 R33 全部 `37` 个库模块与 4 个审计脚本。`LEAN_PATH` 只含干净 `.olean` 目录与 R29 已核验依赖：`<R33 干净目录>/out`（初始为空）+ R32 干净重建 `out`（8 个 `.olean` 与仓库 `.lean` 均按 R32 干净摘要哈希逐一相等）+ R31 干净重建 `out`（18 个）+ R30 v3 干净重建 `out`（43 个）+ R29 依赖 `out`（71 个 `.lean` 与清单哈希逐一相等）+ Aeneas 库；**完全不包含任何开发目录 `.olean`**。
- **串行 Job Object 与零警告**：单进程串行执行，Windows Job Object 内存上限 `6144` MB。`37` 个模块 `lean -o` 全部出 `.olean`、`rc=0`、0 警告，4 个审计脚本 `lean` 执行全部 `rc=0`、0 警告，外加 1 次 `EnvFullNamesCheck`（`rc=0`、0 警告，环境内全名计数 `462`）。模块峰值最大 `5620` MB，审计峰值最大 `4002` MB。
- **全量 `#print axioms`**：`462` 个 R33 定理被 4 个审计脚本无遗漏无重复划分（各脚本 `#print axioms` 指令数 `[115, 115, 116, 116]`，合计 `462`）：实测 `458` 条带公理 + `4` 条无公理 = `462`，交付脚本独立重解析 4 份原始审计日志复核集合精确相等；`sorryAx` 为 0，非 STD3 公理为 0（只允许 `{propext, Classical.choice, Quot.sound}`）。公理分布 `{"Quot.sound,propext": 259, "Classical.choice,Quot.sound,propext": 199, "(none)": 4}`。
- 全部 `41` 个交付 `.lean` 纯 LF、禁用词检查通过（`sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial` 正则零命中），字节与干净构建目录源文件逐一相等。合并日志见 [clean-rebuild-and-axiom-audit.log](compiler-research-r33-clean-rebuild-and-axiom-audit.log)，结构化摘要见 [clean-rebuild.json](compiler-research-r33-clean-rebuild.json)。
- **基线保护**：交付前 R32 原 `SHA256SUMS`（`5746` 条，sha256 `9746ed29e8ad55c099ae143ad1e3ad6eb986158dd17affcce7f0be775bdfecd8`）原字节归档在 [compiler-research-r33-r32-baseline-sha256sums.txt](compiler-research-r33-r32-baseline-sha256sums.txt)。新清单保留全部 `5746` 个旧路径，**只更新 6 个旧文件**（4 份文档 + bridge JSON + gap-matrix JSON），其余 **5740 个旧文件（含全部 595 个基线 `.lean` 文件）哈希不变**（`--apply` 逐个从磁盘重算断言）。
- 本轮新增 **45 个文件**（41 个 `.lean` + 4 个证据/清单/汇总非 Lean 文件），重算后的 `SHA256SUMS` 共 **5791 条**。`--apply` 在写出前后执行 `sha256sum -c`（前验 `5746` 行全 OK，后验两次各 `5791` 行全 OK），之后在独立 Bash shell 再跑第三次 `sha256sum -c` 并留存日志。

### 5. 关键定理行号锚点（均在交付 `.lean` 上核验行首匹配）

| 名称 | 位置 |
|---|---|
| `and_assign_classify_shape_eq_evalFn` | [and_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L23)（第 23 行） |
| `or_assign_classify_shape_eq_evalFn` | [or_assign_classify_shape_eq_evalFn](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L24)（第 24 行） |
| `and_assign_classify_shape_eq_parsed` | [and_assign_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L121)（第 121 行） |
| `or_assign_classify_shape_eq_parsed` | [or_assign_classify_shape_eq_parsed](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L122)（第 122 行） |
| `and_assign_total_classify_evalFn` | [and_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L135)（第 135 行） |
| `or_assign_total_classify_evalFn` | [or_assign_total_classify_evalFn](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L136)（第 136 行） |
| `and_assign_total_classify_parsed` | [and_assign_total_classify_parsed](compiler-aeneas-proof/MirAllocAndClassifyTopC.lean#L156)（第 156 行） |
| `or_assign_total_classify_parsed` | [or_assign_total_classify_parsed](compiler-aeneas-proof/MirAllocOrClassifyTopC.lean#L157)（第 157 行） |
| `oobDropList` | [oobDropList](compiler-aeneas-proof/MirAllocClassDefsC.lean#L14)（第 14 行） |
| `chain_assert_false_ublock_p` | [chain_assert_false_ublock_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L14)（第 14 行） |
| `chain_resume_p` | [chain_resume_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L29)（第 29 行） |
| `chain_unreachable_p` | [chain_unreachable_p](compiler-aeneas-proof/MirAllocChainExtraC.lean#L43)（第 43 行） |
| `doDrop_dkVec_opt11_exact` | [doDrop_dkVec_opt11_exact](compiler-aeneas-proof/MirAllocChainExtraC2.lean#L22)（第 22 行） |
| `and_to_loop_bb` | [and_to_loop_bb](compiler-aeneas-proof/MirAllocAndLoopToBB.lean#L944)（第 944 行） |
| `or_to_loop_bb` | [or_to_loop_bb](compiler-aeneas-proof/MirAllocOrLoopToBB.lean#L945)（第 945 行） |
| `and_to_loop_p11` | [and_to_loop_p11](compiler-aeneas-proof/MirAllocAndLoopToP11.lean#L1087)（第 1087 行） |
| `and_oob43_from7_bb` | [and_oob43_from7_bb](compiler-aeneas-proof/MirAllocAndBranchOOB43.lean#L659)（第 659 行） |
| `and_oob46_from7_p10` | [and_oob46_from7_p10](compiler-aeneas-proof/MirAllocAndBranchOOB46.lean#L371)（第 371 行） |
| `and_oob50_from7_p11` | [and_oob50_from7_p11](compiler-aeneas-proof/MirAllocAndBranchOOB50.lean#L454)（第 454 行） |
| `and_ub55_from7_bb` | [and_ub55_from7_bb](compiler-aeneas-proof/MirAllocAndBranchUB.lean#L309)（第 309 行） |
| `and_ub55_from7_p11` | [and_ub55_from7_p11](compiler-aeneas-proof/MirAllocAndBranchUB.lean#L1098)（第 1098 行） |
| `and_tag_classify_evalFn_p11` | [and_tag_classify_evalFn_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L3557)（第 3557 行） |
| `and_tag_classify_parsed_p11` | [and_tag_classify_parsed_p11](compiler-aeneas-proof/MirAllocAndClassBrP11.lean#L3622)（第 3622 行） |
| `or_tag_classify_evalFn_p11` | [or_tag_classify_evalFn_p11](compiler-aeneas-proof/MirAllocOrClassBrP11.lean#L3558)（第 3558 行） |
| `r31_and_assign_total_runGoodOn_evalFn` | [r31_and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15)（第 15 行） |
| `r32_and_shape_err_exact_evalFn_s0` | [r32_and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80)（第 80 行） |

### 6. R33-C 后仍保留的诚实边界与后续可选项

- 固定槽位 `InitFitOk` 仍保留：在 `s0Of` 的固定地址布局（`DO_SELF/DU_SELF/DO_OTHER/DU_OTHER` 槽距固定）下，若 `ones`/`unknowns` 长度超出对应槽距，初始缓冲区会重叠，`InitFitOk` 去假设后的正常 `Ok` 命题为假，因此 `InitFitOk` 不删；同时保留 `bitLen < 2^64`、`ones.length ≤ 1152921504606846975`、`ws.length < 2^64`（`u64` 字/切片长度表示范围）以及 `algTag < 2^64`（`disc` 使用 `BitVec.ofNat 64` 编码判别值的非回绕表示界，**不是** `algTag < 3`，`algTag ≥ 3` 已全部覆盖）。
- 正常 `Ok` 分支结论仍以仓库既有的 `RunGoodOn`（在 `bitLen1 = bitLen2` 下等价于 `okFieldsProp`，包含单位返回枚举值、`triFlat`/`wordsWList` 匹配 `expOnes`/`expUnk` 规格、堆记账等性质）陈述，未改写成整个终止堆记录的单个闭式项；形状不匹配分支给的是 R32 已证的精确 `Outcome` 等式（`sFin = s0Of c` 字面等式，该分支本身另有不需 `InitFitOk` 的 R32 定理）。
- 越界 `.panicked` 结论在块 7 起始引理中是带显式状态的精确等式（`bothbin` 为 `.panicked pc (uw.cblocks ++ [23]) uw.drops s`，非 `bothbin` 为 `.panicked pc (uw.cblocks ++ [23]) (uw.drops ++ [11]) (oobDropVecState s uBase ones1.length)`，`pc` 分别为 `7043`/`7046`/`7050`）；提升到整个 `evalFn`/`evalParsedFromWhole` 顶层时以 `∃ s_fin, ... = .panicked pc [23] drops s_fin` 陈述（`s_fin` 由纯函数 `evalFn` 确定性唯一决定，存在量词只是对循环前缀终止堆状态的打包，非放松 `code`/`cblocks`/`drops` 等式）。
- `algTag ≥ 3` 时不会进入任何 `w > 0` 的迭代（首次迭代就会分胜负）：若 `ones1.length = 0`，块 `7` 直接退出循环体到块 `42` 并返回正常 `Ok`（`RunGoodOn`）；若 `ones1.length > 0`，在首个迭代 `w = 0` 内，若块 `43`/`46`/`50` 检查全通过则于块 `55` `oth` 触发 `.ub UB_UNREACH`，否则在最早失败的检查处（块 `43`/`46`/`50`）先触发对应 `.panicked`——三种走向互斥且穷举，已由定理区分。
- 作用域仍是 `MirAlloc` 片段语义（`PROG` 是带 `CallKindA` 简化内建调用的 MIR 模型，`and_assign`/`or_assign` 入口初态为 `s0Of c`）及 `evalParsedFromWhole` 经 `evalParsedFromWhole_eq` 的桥接；不冒充 Charon/Aeneas AST 到 `PROG` 的完整翻译等价、官方 Miri/rustc 等价或 Lean 内 SB/TB provenance 模型。修正版 D1（Lean 内 Charon 子集解析器 + 显式建模映射桥）与 E（SB provenance 插桩解释器）本轮未启动，留作后续显式选项。

**后续可选项（本轮未提前开工，待用户指定）**：
- **修正版 D1（Lean 内 Charon 子集解析 + 显式建模映射桥）**：在 Lean 内解析未改源码 Charon `.llbc` JSON 的具体子集（禁 `native_decide`/`partial`/`sorry`），经显式 `CallKindA` 建模映射函数证明到 `PROG` 的语义模拟（映射函数作为显式建模定义列出，不冒充 Charon 工具链普遍可靠性）。
- **E（Stacked Borrows provenance 插桩执行器）**：在 Lean 内为 `MirAlloc` 片段实现 SB 权限栈与 retag/访问检查插桩执行器，证明擦除精化及合法初态下 `and/or_assign` 全程零 SB 违规（限定为 SB 片段模型，不冒充完整 Miri SB 或 TB）。

## 2026-12-26 三十二续：R32 跨解释器执行桥接、形状分支精化与 Charon/Aeneas 边界实证

本轮上下文：用户以 `<选中文本>` 选中 R31 交付说明中的三段开放边界（① `SState ↔ MState` 全状态模拟与 `stdOsFFI2` 接入 `evalBlocks`；② 全形状定理的 `errFieldsProp`/`Ok` 假设限制及片段/SB/翻译器边界；③ 翻译器可靠性、Miri 等价、SB/TB provenance、未改源码 Charon→Aeneas 推回），随后对具体选项回复「都可以」（委托助手在可证边界内全包推进）。交付前向用户说明的分批规则约定：若 E（SB provenance 插桩执行）体量过大，A–D 先作 R32 交付、E 单独作 R33 完整交付，绝不交半成品。

> 注：本节为最新（三十二续 / R32）状态；下文 R31/R30 等历史小节内的“本轮”“仍开放”描述对应其各自历史轮次。本轮交付 **A + B + D2 实测证据包**（8 个新库模块、67 个内核定理全量 STD3 审计通过，外加 2 个 `#print axioms` 审计脚本入库）；C、D1（原字面 AST 等价形式已证伪纠正，给出后续可选桥接形式）、E 未在 R32 交付，按选项留待下一轮明确选择后完整交付。

### 1. A：`stdOsFFI2` 经真实 `S_PROG` std ULLBC 链接入 `and/or_assign` 的 `evalBlocks` 同步执行与全程 `SState ↔ MState` 堆模拟

- **不是直接调模型函数，而是真跑 `S_PROG` ULLBC 解释器**：新增同步双状态执行器 [dualEvalBlocks](compiler-aeneas-proof/MirAllocDualTopA.lean#L22)（块级 `evalBlocks` 镜像）与 [evalFnDual](compiler-aeneas-proof/MirAllocDualTopA.lean#L604)（函数入口镜像），其 `MState` 分量调用原 `MirAlloc` 语义函数推进，同时在分配点（`ctRustAlloc` 与 `ctGrowOne` 内的 `mallocBlock`）用 [stdSProgAlloc](compiler-aeneas-proof/MirAllocStdHookA.lean#L14) 调用 **`sevalFn stdOsConfig2 S_PROG 64 0 ...`（真实 `S_PROG` 的 `alloc` 链 `fid = 0`）**、在释放点（`doDrop`/`freeVecVal` 的 `freeBlock` 及 `ctGrowOne` 内旧块释放）用 [stdSProgDealloc](compiler-aeneas-proof/MirAllocStdHookA.lean#L19) 调用 **`sevalFn stdOsConfig2 S_PROG 64 1 ...`（真实 `S_PROG` 的 `dealloc` 链 `fid = 1`）**。`stdOsConfig2.ffi` 即 R31 精化模型 `stdOsFFI2`（等式定理 [stdDual_config_uses_stdOsFFI2](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L32)，模型契约非空见证引用 [stdDual_stdOsFFI2_satisfies_contracts](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L34)）。
- **`SState` 侧链式记账基础引理**：[sevalBlocks_book_trace](compiler-aeneas-proof/MirAllocStdBookA.lean#L99) 与 [sevalFn_book_trace](compiler-aeneas-proof/MirAllocStdBookA.lean#L214) 证明：对任意 `S_PROG` 块/函数执行，只要结果是 `.ok`，就存在 FFI 调用列表 `L` 使 `s_fin.calls = s.calls ++ L` 且 4 个堆记账字段沿 `L` 依次按 `stdOsFFI2` 执行（`FfiBook` 关系，[FfiBook](compiler-aeneas-proof/MirAllocStdBookA.lean#L60)）。结合 R30 参数化链定理 `alloc_ex_std_chain`/`dealloc_std_chain` 锁定具体 `L`（分配 `[(7,[]),(10,[u sz,u al])]`、释放 `[(20,[ptr p,u sz,u al])]`），得到 [stdSProgAlloc_book](compiler-aeneas-proof/MirAllocStdHookA.lean#L36) 与 [stdSProgDealloc_book](compiler-aeneas-proof/MirAllocStdHookA.lean#L88) 的精确 `live`/`nextPtr`/`allocLog`/`freeLog`/`calls` 公式——这些公式与 `mallocBlock`/`freeBlock` 的堆记账更新逐字一致。
- **全程 `accInv` 保持与 `Outcome` 字面相同**：不变量 [accInv](compiler-aeneas-proof/MirAllocStdSRelA.lean#L43)（定义在 [SAcc](compiler-aeneas-proof/MirAllocStdSRelA.lean#L39) 累加器上，`SAcc` 同时携带 `ss` 与符号 FFI 调用轨迹 `tr`）包含 `SRel`（[SRel](compiler-aeneas-proof/MirAllocStdSRelA.lean#L14)：`ss.live/nextPtr/allocLog/freeLog` 与 `ms` 对应四字段相等）和 `ss.calls = c0 ++ tr`。证明语句级 [dualEvalStmts_inv](compiler-aeneas-proof/MirAllocDualStmtsB2.lean#L111)、非函数调用级 [dualEvalNonFnCall_inv](compiler-aeneas-proof/MirAllocDualCallsA.lean#L433)、块级 [dualEvalBlocks_inv](compiler-aeneas-proof/MirAllocDualTopA.lean#L312) 与函数级 [evalFnDual_inv](compiler-aeneas-proof/MirAllocDualTopA.lean#L623)：**只要初始 `accInv` 成立，整条 `evalBlocks`/`evalFn` 双状态执行到达的所有终止 `Outcome` 分支（`ok`/`panicked`/`ub`/`terminated`/`outOfBudget`）都保持 `SRel` 与精确 `calls` 轨迹等式**。同时 [dualEvalBlocks_sr](compiler-aeneas-proof/MirAllocDualTopA.lean#L115) 与 [evalFnDual_sr](compiler-aeneas-proof/MirAllocDualTopA.lean#L612) 证明双状态执行的 `Outcome` 分量与原 `evalBlocks`/`evalFn` **字面完全相等**（`evalFnDual_spec` 汇总于 [evalFnDual_spec](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L16)）。

**A 的 4 条旗舰实例定理**（起始于 `s0Of c` 与满足 `SRel` 初始关系的 `ss0Of c`，`c0 = []`）：

| 定理 | 结论（`dr = evalFnDual ... (ss0Of c)`） | 保留的显式业务假设 |
|---|---|---|
| [and_assign_stdDual_total](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L37) | `dr.1 = evalParsedFromWhole ...` ∧ `RunGoodOn c dr.1` ∧ `checkOutcomeB c dr.1 = true` ∧ `SRel dr.2.ss (outcomeState dr.1)` ∧ `dr.2.ss.calls = dr.2.tr` | 同 R31 全形状 `and_assign` 定理（不含 `bitLen1 = bitLen2`） |
| [or_assign_stdDual_total](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L66) | 同上（`FID_OR` 对应 `evalParsedFromWhole`） | 同 R31 全形状 `or_assign` 定理（不含 `bitLen1 = bitLen2`） |
| [and_assign_stdDual_normalOk](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L95) | 同上，正常路径 | 在 total 版上另加 `hbl : bitLen1 = bitLen2` |
| [or_assign_stdDual_normalOk](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L113) | 同上，正常路径 | 在 total 版上另加 `hbl : bitLen1 = bitLen2` |

- **诚实边界**：`SRel` 模拟的是堆记账四字段 + `SState` 端 FFI 调用序列，`MState` 端 `mem` 与原执行 100% 相同；不声称 `SState.mem`（模型写 `SVal.u 0`）与 `MState.mem`（`mallocBlock` 写 `uninit` 字）逐字相等，也不做全语言 `SVal ≅ MVal` 双射。R31 的 `stdOsFFI2` 写 `u 0` 与 libc C 源码边界不变。

### 2. B：形状不匹配分支精确 `Outcome` 等式（`sFin = s` 字面相等，零布局/容量/长度阶/`algTag` 假设）

形状不匹配时真实程序返回 `Err(ShapeError{left, right})`，证正常 `Ok` 数学上为假；但此前 `errFieldsProp` 包装及统一顶层打包的 `InitFitOk`/容量/`hn12`/`halg`/`hu` 假设都不是早退路径需要的。模块 `MirAllocShapeExact.lean` 在 [shape_err_evalFn_general_s](compiler-aeneas-proof/MirAllocShapeExact.lean#L15) 中推广 R31 的 `step_sh_bb0_gen2`/`step_sh_bb25_gen2` 链到**任意初始 `MState s`**：只需两个 header 单元 `lookupL s.mem T_SELF/T_OTHER = some (triValA ...)`、`bitLen1 ≠ bitLen2`、两 `bitLen < 2^64`、`3 ≤ fuel`，就证明 `evalFn PROG fuel fid s (makeArgs algTag) = .ok (shapeErrResVal ...) s`（**终止状态字面相等 `s`，无任何 `live`/堆不相交/`InitFitOk` 假设**）。

| 层级/函数 | `and_assign` | `or_assign` | 显式假设 |
|---|---|---|---|
| 任意 `s`（精确 `Outcome` 等式） | [and_shape_err_exact_evalFn_s](compiler-aeneas-proof/MirAllocShapeExact.lean#L56) | [or_shape_err_exact_evalFn_s](compiler-aeneas-proof/MirAllocShapeExact.lean#L68) | `hne`、两 `< 2^64`、两 header `lookupL`、`3 ≤ fuel` |
| 固定初态 `s0Of`（精确 `Outcome` 等式） | [and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80) | [or_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L91) | `hne`、两 `< 2^64`、`3 ≤ fuel`（零布局/容量/`algTag`/长度阶假设） |
| 字符串整段解析执行 `evalParsedFromWhole` | [and_shape_err_exact_parsed](compiler-aeneas-proof/MirAllocShapeExact.lean#L102) | [or_shape_err_exact_parsed](compiler-aeneas-proof/MirAllocShapeExact.lean#L110) | 同上（`3 ≤ c.fuel`） |

另给出 `fuel = 0` 时精确 `.outOfBudget` 等式 [and_fuel_zero_exact](compiler-aeneas-proof/MirAllocShapeExact.lean#L118)/[or_fuel_zero_exact](compiler-aeneas-proof/MirAllocShapeExact.lean#L126) 与 `RunGoodOn` 最小假设版本 `and_shape_err_runGoodOn_min`/`or_shape_err_runGoodOn_min`（同文件）。正常 `Ok` 分支的 `InitFitOk` 等对固定槽位 `s0Of` 数学上不可去（槽距固定、长度超出会重叠），解释见开放边界。

### 3. D2 未改源码 Charon/Aeneas 工具实测证据包（真实运行日志、脚本、原始 `.llbc` 入库）

- **未改源码核验**：在 WSL 用 tar 把仓库 `trit-separation`（排除 `target`）复制到全新 `/tmp/r32-d-extract/ws`，`bulk.rs` 的 sha256 与当前仓库逐字节相同（`0077cda3...`）；6+1 个 Charon 任务前后整个 workspace 文件哈希不变（`e3b2f890...`），未改任何 `.rs` 字符、未加属性、未篡改 Charon JSON 的 `preset` 字段。
- **Charon 全部成功**：6 个配置（`preset=aeneas` LLBC、`--ullbc` ULLBC、`old-defaults`、`raw-mir` 等）全部 `EXIT=0`；其中 `preset=aeneas` LLBC 的 sha256 `0aa24c...` **与 R29 归档的未改源码 `andor_unmod.llbc` 逐字节一致**（跨轮复现确认）。另抽 `--no-dedup-serialized-ast` 版（`Deduplicated` 引用数 `0`，sha256 `5f7962...`）也 `EXIT=0`。两份原始 `.llbc` 原件已归档：[preset-aeneas.llbc](compiler-research-r32-andor-unmod-preset-aeneas.llbc) 与 [nodedup.llbc](compiler-research-r32-andor-unmod-nodedup.llbc)。
- **Aeneas 21 次实测全记录**：`preset=aeneas` LLBC 在 5 种标志组合（baseline、`-loops-no-rec`、`-eval-drops`、`-strict-joins`、`-split-files -filter-trait-methods`）及非去重版 baseline 共 **11 次全部 `EXIT=1`**，均只在 `and_assign`/`or_assign` 报 `Could not match the contexts`（`bulk.rs` 行 `341:25–352:17` 与 `382:25–393:17` 的 `match alg`），partial 文件无 `and_assign`/`or_assign` 函数体；`old-defaults`/`raw-mir` **10 次**全部被 Aeneas 以“非 `--preset=aeneas`”拒绝导入；`--ullbc` 输入 **5 次** `EXIT=0` 无 context 错误，但生成的 `Input.lean` 中 `and_assign`/`or_assign` 是 **`axiom` 空壳公理**（无函数体，原文行已入日志证据包，本项目禁用 `axiom` 故不采用）。完整脚本与原始日志见 [experiment.log](compiler-research-r32-charon-aeneas-unmod-experiment.log)，结构化汇总与脚本级 AST 比较数据见 [experiment-summary.json](compiler-research-r32-charon-aeneas-experiment-summary.json)。
- **D1 字面形式纠正**：由于 `PROG` 是带 `CallKindA` 抽象内建算子的简化 MIR 模型 AST（`AND_FN`/`OR_FN` 各 66 块），而 Charon LLBC 是 70 顶层语句/外部 `Fun` DeclId 调用的 `Structured` AST，二者 AST 类型与表示层不同（Charon AST 并非 `MirAlloc.Func`），不能不经建模映射直接做字面相等；本轮拒绝伪造该等价。可做的诚实 D1 后续形式见末小节选项说明。

### 4. R32 干净从源码重建、全量公理审计、R29/R30/R31 基线保护与新 `SHA256SUMS` 核验

- **干净目录与三级依赖锁定**：在全新空目录 `F:\r32-clean-rebuild-20261226`（运行前确认不存在）中放入 8 个 R32 库 `.lean` 源文件与 2 个审计脚本。`LEAN_PATH` 顺序为 `<R32 干净目录>/out`（初始为空，只放本轮 `.olean`）+ R31 干净重建 `out`（**18 个 R31 `.olean` sha256 逐一与 R31 干净摘要 `olean_sha256` 相等**且 **18 个 R31 仓库 `.lean` sha256 与 R31 干净源相等**）+ R30 v3 干净重建 `out`（43 个 R30 `.olean` 与仓库 `.lean` 同样逐一哈希核验相等）+ R29 依赖 `out`（71 个非审计 R29 `.lean` 与仓库清单哈希逐一相等）+ Aeneas 库；不使用任何开发目录 `.olean`。
- **编译与公理审计实测**：8 个 R32 库模块 `lean -o` 全部出 `.olean` + 2 个审计脚本 `lean` 执行 `#print axioms` 共 **10 次模块/审计 Lean 调用全部 `rc=0`、0 警告**，另有 **1 次 `EnvFullNamesCheck`** 环境全名检查也 `rc=0`、0 警告（合计 11 次 Lean 进程全部 `rc=0`、0 警告；串行单进程、Job Object 内存上限 `6144` MB，模块峰值最大 `3929` MB、审计峰值最大 `3905` MB）。`67` 个 R32 定理被 2 个审计脚本无遗漏无重复划分（`#print axioms` 指令数 `[35, 32]`，合计 `67`）：实测 `61` 条带公理 + `6` 条无公理 = `67`，期望全名集合精确相等（交付脚本对原始审计日志独立二次解析验证）；`sorryAx` 为 0，非 STD3 公理为 0。公理分布 `{"Quot.sound,propext": 5, "Classical.choice,Quot.sound,propext": 40, "propext": 16, "(none)": 6}`。
- 10 个 R32 新 `.lean` 全部纯 LF、禁用词正则检查为 0（`sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial`），交付 `.lean` 字节与干净构建源逐一相等。
- 干净编译原始日志与全部 `#print axioms` 输出合并见 [clean-rebuild-and-axiom-audit.log](compiler-research-r32-clean-rebuild-and-axiom-audit.log)，结构化摘要见 [clean-rebuild.json](compiler-research-r32-clean-rebuild.json)。
- **基线保护**：交付前 R31 `SHA256SUMS`（`5725` 条，sha256 `53f02e2acb9f0a7f3dd5c47beb1b0ee62bbebd89afdb55d4b727ab55d0209dc6`）原字节归档在新文件 [compiler-research-r32-r31-baseline-sha256sums.txt](compiler-research-r32-r31-baseline-sha256sums.txt)。新清单保留全部 `5725` 个旧路径，**只更新 6 个旧文件**（4 份文档 + bridge JSON + gap-matrix JSON），其余 **5719 个旧文件（含全部 585 个基线 `.lean` 文件：R29/R30/R31 已交付 `.lean` 全部未动）哈希逐字节不变**（`--apply` 逐个从磁盘重算 sha256 断言，不相等即中止）。
- 本轮新增 **21 个文件**（10 个 `.lean` = 8 个库模块 + 2 个审计脚本，以及 11 个证据/日志/脚本/清单/汇总文件）；重算后的 `SHA256SUMS` 共 **5746 条**。`--apply` 在写出后原子执行两次 `sha256sum -c`（任一次非全 OK 即报错中止、不写成功回执；应用前也对旧清单跑一次 `sha256sum -c` 要求 `5725` 行全 OK），之后另在独立 Bash shell 再跑一次 `sha256sum -c` 并留存日志。

### 5. 关键定理与执行器行号锚点（均在交付 `.lean` 上核验行首匹配）

| 名称 | 位置（`#L` 链接） |
|---|---|
| `and_assign_stdDual_total` | [and_assign_stdDual_total](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L37)（第 37 行） |
| `or_assign_stdDual_total` | [or_assign_stdDual_total](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L66)（第 66 行） |
| `and_assign_stdDual_normalOk` | [and_assign_stdDual_normalOk](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L95)（第 95 行） |
| `or_assign_stdDual_normalOk` | [or_assign_stdDual_normalOk](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L113)（第 113 行） |
| `evalFnDual_spec` | [evalFnDual_spec](compiler-aeneas-proof/MirAllocStdBridgeTopA.lean#L16)（第 16 行） |
| `dualEvalBlocks` | [dualEvalBlocks](compiler-aeneas-proof/MirAllocDualTopA.lean#L22)（第 22 行） |
| `evalFnDual` | [evalFnDual](compiler-aeneas-proof/MirAllocDualTopA.lean#L604)（第 604 行） |
| `dualEvalBlocks_sr` | [dualEvalBlocks_sr](compiler-aeneas-proof/MirAllocDualTopA.lean#L115)（第 115 行） |
| `dualEvalBlocks_inv` | [dualEvalBlocks_inv](compiler-aeneas-proof/MirAllocDualTopA.lean#L312)（第 312 行） |
| `evalFnDual_sr` | [evalFnDual_sr](compiler-aeneas-proof/MirAllocDualTopA.lean#L612)（第 612 行） |
| `evalFnDual_inv` | [evalFnDual_inv](compiler-aeneas-proof/MirAllocDualTopA.lean#L623)（第 623 行） |
| `stdSProgAlloc_book` | [stdSProgAlloc_book](compiler-aeneas-proof/MirAllocStdHookA.lean#L36)（第 36 行） |
| `stdSProgDealloc_book` | [stdSProgDealloc_book](compiler-aeneas-proof/MirAllocStdHookA.lean#L88)（第 88 行） |
| `stdSProgAlloc` | [stdSProgAlloc](compiler-aeneas-proof/MirAllocStdHookA.lean#L14)（第 14 行） |
| `stdSProgDealloc` | [stdSProgDealloc](compiler-aeneas-proof/MirAllocStdHookA.lean#L19)（第 19 行） |
| `sevalBlocks_book_trace` | [sevalBlocks_book_trace](compiler-aeneas-proof/MirAllocStdBookA.lean#L99)（第 99 行） |
| `sevalFn_book_trace` | [sevalFn_book_trace](compiler-aeneas-proof/MirAllocStdBookA.lean#L214)（第 214 行） |
| `FfiBook` | [FfiBook](compiler-aeneas-proof/MirAllocStdBookA.lean#L60)（第 60 行） |
| `SBookEq` | [SBookEq](compiler-aeneas-proof/MirAllocStdBookA.lean#L14)（第 14 行） |
| `SRel` | [SRel](compiler-aeneas-proof/MirAllocStdSRelA.lean#L14)（第 14 行） |
| `SAcc` | [SAcc](compiler-aeneas-proof/MirAllocStdSRelA.lean#L39)（第 39 行） |
| `accInv` | [accInv](compiler-aeneas-proof/MirAllocStdSRelA.lean#L43)（第 43 行） |
| `dualDoDrop_inv` | [dualDoDrop_inv](compiler-aeneas-proof/MirAllocStdSRelA.lean#L192)（第 192 行） |
| `dualEvalStmts_inv` | [dualEvalStmts_inv](compiler-aeneas-proof/MirAllocDualStmtsB2.lean#L111)（第 111 行） |
| `dualEvalNonFnCall_inv` | [dualEvalNonFnCall_inv](compiler-aeneas-proof/MirAllocDualCallsA.lean#L433)（第 433 行） |
| `shape_err_evalFn_general_s` | [shape_err_evalFn_general_s](compiler-aeneas-proof/MirAllocShapeExact.lean#L15)（第 15 行） |
| `and_shape_err_exact_evalFn_s0` | [and_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L80)（第 80 行） |
| `or_shape_err_exact_evalFn_s0` | [or_shape_err_exact_evalFn_s0](compiler-aeneas-proof/MirAllocShapeExact.lean#L91)（第 91 行） |
| `and_shape_err_exact_parsed` | [and_shape_err_exact_parsed](compiler-aeneas-proof/MirAllocShapeExact.lean#L102)（第 102 行） |
| `or_shape_err_exact_parsed` | [or_shape_err_exact_parsed](compiler-aeneas-proof/MirAllocShapeExact.lean#L110)（第 110 行） |
| `r31_and_assign_total_runGoodOn_evalFn` | [r31_and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15)（第 15 行） |
| `r31_or_assign_total_runGoodOn_evalFn` | [r31_or_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L64)（第 64 行） |
| `r31_stdOsFFI2` | [r31_stdOsFFI2](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L57)（第 57 行） |

### 6. R32 后仍保留的诚实开放边界与下一轮可选项

- A 的 `SState ↔ MState` 模拟关系 `SRel` 覆盖堆记账四字段（`live`、`nextPtr`、`allocLog`、`freeLog` 逐字段相等）并配 `ss.calls = c0 ++ tr` 精确 FFI 调用序列等式；`MState` 分量（含全部 `mem`）与 `Outcome` 与原 `evalBlocks`/`evalFn` 字面相等。不声称对任意程序建立 `SVal` 与 `MVal` 的 `mem` 全字双射：`SVal` 无 `.undef` 构造子，精化模型 `stdOsFFI2` 写显式 `SVal.u 0`，而 `MState.mallocBlock` 写 `uninitWordsFrom`，两侧 `mem` 字内容不在 `SRel` 内。
- B 只把形状不匹配分支提升为精确 `Outcome` 等式并去掉布局/容量/长度阶/`algTag` 假设：`bitLen1 ≠ bitLen2` 时真实 Rust `check_shape` 返回 `Err(ShapeError)`，正常 `Ok` 在此分支数学上为假，不能证也不应证。正常 `Ok` 分支对固定地址初态 `s0Of` 仍依赖 `InitFitOk`（固定槽位间距，长度超槽距时 `s0Of` 缓冲区重叠，去假设命题为假）及容量、`hn12`、`halg`、`hu1l/hu2l` 等显式假设。
- C（去掉 `hn12`/`hu1l`/`hu2l` 的全长度越界分类与 `halg` 补全）本轮未交付，不拿半成品冒充。源码核查事实（供下轮直接使用）：`AND_FN` 中 `other.ones[w]`、`self.unknowns[w]`、`other.unknowns[w]` 分别在块 `43/46/50` 的 `assertTerm`（`uBlock 23` 清理展开后块 `20` `Tm.resume` 产生 `.panicked`，PC 为 `PC_ASSERT_BASE + cur = 7043/7046/7050`）；`algTag ≥ 3` 在循环内块 `55` `switchInt`（`[(0,8),(1,8),(2,9)]`，`oth = 1`）走块 `1` `Tm.unreachable`（`.ub UB_UNREACH = 900001`），仅当循环进入迭代（`ones1.length > 0`）时触发，`ones1.length = 0` 时不进入循环体。R30 循环定理及阶段段定理（如 `and_loop_bb`、`bb_g0`）以全局 `hx_n12`/`hx_halg` 为前提，需重新参数化循环前缀归纳（以当步 `w < ones2.length` 局部条件代替全局长度序）才能证明越界前缀与清理展开路径。
- D1 原表述「把 Charon 导出 AST 直接等同为 `PROG`（`AND_FN`/`OR_FN`）」经源码核查在 AST 类型与表示层上不可直接成立，已明确纠正而非伪造定理：`PROG` 的 `AND_FN`/`OR_FN`（各 66 个 `Blk.mk`）是简化 MIR 模型 AST，使用自定义 `CallKindA`（`ctRustAlloc`、`ctGrowOne` 等）内建分配/增长语义；Charon 从未改 `bulk.rs` 抽出的 `and_assign`/`or_assign`（`def_id` `12`/`13`）LLBC 是 `Structured` 块（顶层 `statements` 各 70 条，含嵌套 `Loop`/`Switch`）并调用外部 `Fun` DeclId。二者 AST 类型与表示层不同（Charon AST 并非 `MirAlloc.Func`），无法不经建模映射直接做字面相等；按原字面表述直接交付不成立。本轮入库两份 Charon 原始 `.llbc`（`0aa24c...` 与无去重引用 `5f7962...`）及提取脚本供后续在 Lean 内写 Charon AST 解析器并证经显式建模映射的语义桥接。
- D2 实测表明未改源码 `Charon→Aeneas` 推回 `and_assign`/`or_assign` 仍未打通：21 次 Aeneas 运行中，`--preset=aeneas` LLBC（含非去重版）共 11 次全部 `EXIT=1` 且报 2 处 `Could not match the contexts`（`bulk.rs` 行 `341:25–352:17` 与 `382:25–393:17` 的 `let (o, x) = match alg {...}`，`Interp.ml` line 684），partial 文件未生成 `and_assign`/`or_assign` 函数体；`old-defaults` 与 `raw-mir` 10 次被 Aeneas 以非 `--preset=aeneas` 拒绝导入（未篡改 JSON preset 字段）；`--ullbc` 5 次 `EXIT=0` 但生成 `Input.lean` 把 `and_assign`/`or_assign` 输出为 `axiom` 空壳公理（原文行已归档），无函数体且本项目禁用 `axiom`。
- D2 关于 Charon 非去重 LLBC 中 `and_assign`/`or_assign` 对齐 574 个语句节点的比较结论（字符串叶差异仅 9 处 `BitAnd`/`BitOr` 互换、键集/列表长度差异 0 等）是随附 Python 脚本可复现的脚本级事实，不是 Lean 内核定理。
- E（Lean 内 SB/TB provenance 插桩执行模型及 `and/or_assign` 无 SB 违规证明）本轮未交付，按交付前向用户说明的分批规则推迟到下一轮：`ResearchStackedBorrowsProbe` 等现有文件仍是孤立探针，未接入 `MirAlloc` 的 `evalBlocks`；SB 与 TB 严格区分，本轮不声称 SB 或 TB 已闭合。
- libc C 源码（`malloc`、`free`、`posix_memalign`、`abort`）不在 Rust sysroot MIR 内，未从 C 源码证明；`SVal` 无 `.undef` 故模型写显式 `u 0` 而非 Rust `undef` 证明；`StdAllocFFIContracts` 对一般 `cfg` 仍是显式假设结构（非空见证为纯模型 `stdOsConfig2`）；Charon/Aeneas/rustc 普遍翻译可靠性、与官方 Miri/rustc 全语义等价未证明（外部二进制未在 Lean 内形式化，可做单次提取工件的内核等价桥接而非工具普遍正确性证明）；各解释器片段语义限制继续显式保留；TB（Tree Borrows）未做。

**下一轮（R33）可选方向（待用户指定编号组合或「都可以」后启动，本轮不提前开工）**：
- **R33-C（全长度越界与 `algTag` 补全）**：重新参数化 R30 循环段生成机器，把全局 `hx_n12`/`hx_halg` 换成当步局部条件，证明到首个越界点或 `otherwise` 块的前缀执行与块 `23`→`20` 清理 `resume` 展开（精确 `.panicked` 码 `7043`/`7046`/`7050`）及非零长 `algTag ≥ 3` 的 `.ub UB_UNREACH` 定理，从而给出无 `hn12`/`hu1l`/`hu2l`（和 `halg`）的完整 `Outcome` 分类。固定槽位 `InitFitOk` 仍需保留。
- **R33-D1（修正版 Charon 单次工件内核桥接）**：在 Lean 内写 Charon LLBC（非去重 JSON 子集或逐语句 JSON 切片）解析器（不用 `native_decide`/`partial`/`sorry`，全部公理 ⊆ STD3），把 Charon 从未改 `bulk.rs` 抽出的具体 `.llbc` AST 解析证明在 Lean 内建立，再经显式 `CallKindA` 建模映射函数证到 `PROG` 语义模拟/等价（映射函数本身的合理性作为显式建模定义写明，不冒充 Charon 普遍可靠）。
- **R33-E（Stacked Borrows provenance 插桩执行器）**：在 Lean 内为 `MirAlloc` 片段实现 SB 权限栈插桩状态与 retag/访问检查，证明擦除精化与 `and/or_assign` 在初始合法 retag 且不重叠下的全程零 SB 违规（明确是 SB 片段模型，不冒充完整 Miri SB 或 TB）。TB 另算。

## 2026-12-26 三十续：R31 循环与分配器边界推进（`or_assign` 普适、`and`/`or` 总定理与精化 FFI 模型）

本轮上下文：用户以 `<选中文本>` 选中了 R30 末尾的 4 段剩余边界原文，随后对范围选项回复「都可以」（将具体范围选择权交给助手）。助手选择了**能在本轮干净证完、全量内核审计并完成清单交付、不出半成品**的三块组合：`or_assign` 普适正常 `Ok` 定理、`and`/`or` 不区分形状的统一普适 `RunGoodOn` 定理、分配器精化纯模型与统一显式 FFI 契约结构。跨解释器全状态模拟、SB/TB provenance 模型、翻译器/rustc 可靠性证明属多轮独立工程，本轮明确保留为开放边界而不拿半成品冒充。

> 注：本节为最新（三十续 / R31）状态；下文 R30/R29 等历史小节内的“本轮”“仍开放”描述对应其各自历史轮次，最新边界以本节末小节为准。

### 1. 循环 `∀` 与统一形状分支：`or_assign` 普适正常 `Ok` + `and`/`or` 去形状假设的总 `RunGoodOn`/`RunGood` 定理

**（1a）`or_assign` 普适正常路径 `Ok` 定理（闭合 R30 留下的 `or_assign` 循环 `∀` 边界）**：对比真实 AST 后确认 `or.mir` 与 `and.mir` 66 个块中有 **64 个块逐字节相同**，仅块 `8`/`9` 中 3 条 `bitAnd`/`bitOr` 互换；因此把 R30 生成机器参数化为 `is_or`（并先做 18 项 `and` 产物 SHA256 黄金回归确保 `and` 输出逐字节不变）后直接形式化生成了 `or` 的全套模块：
- `MirAllocOrSpecBridge`（`specWordSel_true`、`expOnesOr`/`expUnkOr`、`refAssignSpec_or_eq`、`runGoodOn_or_of_okFields`、`evalFn_or_entry_eq`）；`MirAllocOrLoopSteps`（109 条 `or` 循环单步定理，模块文件 [MirAllocOrLoopSteps.lean](compiler-aeneas-proof/MirAllocOrLoopSteps.lean)）。
- 4 条 `or` 循环 `∀` 定理：`or_loop_bb`、`or_loop_p10`、`or_loop_p01`、`or_loop_p11`（`B_STEP` 与 `and` 相同，为 `95/99/99/100`，不变量分别为 [OrLoopInv_bb](compiler-aeneas-proof/MirAllocOrLoopBB.lean#L15)、[OrLoopInv_p10](compiler-aeneas-proof/MirAllocOrLoopP10.lean#L15)、[OrLoopInv_p01](compiler-aeneas-proof/MirAllocOrLoopP01.lean#L15)、[OrLoopInv_p11](compiler-aeneas-proof/MirAllocOrLoopP11.lean#L15)；示例行号链接 [or_loop_p10](compiler-aeneas-proof/MirAllocOrLoopP10.lean#L1046)）。
- 10 条 `or` 后循环定理（含 `n = 0` 内联无分配变体 `or_post_allzero0_*` 与非零 `repl` 分支 `or_post_nz_*`，如 [or_post_bb](compiler-aeneas-proof/MirAllocOrPostBB.lean#L194)、[or_post_allzero_p10](compiler-aeneas-proof/MirAllocOrPostP10.lean#L541)、[or_post_allzero0_p10](compiler-aeneas-proof/MirAllocOrPostP10.lean#L838)、[or_post_nz_p10](compiler-aeneas-proof/MirAllocOrPostP10.lean#L1125)）与 4 个从标签 `0` 到 `7` 的前循环段定理（[or_assign_top_bb](compiler-aeneas-proof/MirAllocOrTopBB.lean#L625)、[or_assign_top_p10](compiler-aeneas-proof/MirAllocOrTopP10.lean#L2515)、[or_assign_top_p01](compiler-aeneas-proof/MirAllocOrTopP01.lean#L2575)、[or_assign_top_p11](compiler-aeneas-proof/MirAllocOrTopP11.lean#L2515)）。

| `or_assign` 普适正常 `Ok` 定理（链接） | 假设（与 `and` 正常定理同型，`isOr = true`） | 结论 |
|---|---|---|
| [or_assign_forall_ok_evalFn](compiler-aeneas-proof/MirAllocOrForallTop.lean#L19) | `hOr : c.isOr = true`，`hbl : c.bitLen1 = c.bitLen2`，`hfit : InitFitOk ...`，`bitLen < 2^64`，`ones ≤ MAX_CAP_U64`，`ones1 ≤ ones2`，`algTag < 3`，`unk` 长度与 `< 2^64` 条件 | `∀ f, 120 * c.ones1.length + 552 ≤ f → RunGoodOn c (evalFn PROG f FID_OR (s0Of c) (makeArgs c.algTag))` |
| [or_assign_forall_runGood](compiler-aeneas-proof/MirAllocOrForallTop.lean#L151) | 同上，`hfuel ≤ c.fuel` | `RunGood c` |
| [or_assign_forall_parsed_ok](compiler-aeneas-proof/MirAllocOrForallTop.lean#L166) | 同上，`hfuel ≤ c.fuel` | `RunGoodOn c (evalParsedFromWhole c.fuel FID_OR (s0Of c) (makeArgs c.algTag))` |

**（1b）去掉 `bitLen1 = bitLen2` 限制的 `and`/`or` 全分支统一普适定理**：R30 正常 `Ok` 定理要求 `hbl : bitLen1 = bitLen2`；本轮在 [and_shape_err_runGoodOn_s0Of](compiler-aeneas-proof/MirAllocShapeS0.lean#L119) / [or_shape_err_runGoodOn_s0Of](compiler-aeneas-proof/MirAllocShapeS0.lean#L128) 中把 R29 形状错误证明从简化的 `shapeTri` 推广到真实 `triValA` 头部与 `s0Of c`（`makeInitS`）初始内存，并证明 `RunGoodOn` 形状错误分支（`errFieldsProp`）后，合并成 6 条**不含 `hbl` 假设**的普适定理（在 [and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15) 等同一文件中）：

| 函数 | `evalFn` 版（`RunGoodOn`） | `RunGood` 版 | `evalParsedFromWhole` 版 |
|---|---|---|---|
| `and_assign`（`FID_AND`，`hOr : c.isOr = false`） | [and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15) | [and_assign_total_runGood](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L36) | [and_assign_total_parsed_runGoodOn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L49) |
| `or_assign`（`FID_OR`，`hOr : c.isOr = true`） | [or_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L64) | [or_assign_total_runGood](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L85) | [or_assign_total_parsed_runGoodOn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L98) |

- 统一定理显式假设为 `hOr`（`c.isOr = false` 或 `true`）、`hfit`（`InitFitOk`）、`hhl`（`bitLen1 < 2^64`）与新增的 `hhl2`（`bitLen2 < 2^64`，形状错误路径 `u64` 转换需要）、`hnm1/hnm2`（`≤ MAX_CAP_U64 = 1152921504606846975`）、`hn12`、`halg` 与 `hu1l/hu2l`、`hws1lt/hws2lt`；燃料界与正常 `Ok` 定理同为线性 `120 * c.ones1.length + 552`。
- 结论 `RunGoodOn c` 在 `c.bitLen1 = c.bitLen2` 时是正常 `Ok` 的 10 项 `okFieldsProp`；在 `c.bitLen1 ≠ c.bitLen2` 时是 `errFieldsProp`（返回 `.en 1` 的 `ShapeError` 值且 `live`/`allocLog`/`freeLog`/`nextPtr` 与 `triFlat` 全不变）。`RunGood` 版同理覆盖两种分支。
- 关于 `replace_unknowns`：其 MIR 本体 `REPL_FN`（`FID_REPL = 6002`）的任意长度普适 `evalFn` 定理自 R30 起已成立（[repl_evalFn_allzero](compiler-aeneas-proof/MirAllocReplTop.lean#L547) 与 [repl_evalFn_nz](compiler-aeneas-proof/MirAllocReplTop.lean#L577)，`List.all` 二分覆盖全零/非零全部情况）；`RunGoodOn`/`CaseInput` 是 `and/or_assign` 专用规格谓词，因此本轮未给 `repl` 另套不匹配的 `RunGood` 外壳。

### 2. 分配器：精化纯模型 `stdOsFFI2`（同步更新 `mem` 字与 `freeLog`）+ 统一 `StdAllocFFIContracts` 契约结构

在新增模块 `MirAllocStdModelRefined.lean`（不改动 R30 已交付模块）中给出精化纯模型 [stdOsFFI2](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L57)（以及配置 `stdOsConfig2`），并给出统一契约结构与全部证明：
- **消除的 R30 模型记账简化项**：`10`/`25` 分配不再只改 `live/nextPtr/allocLog` 而不动 `mem`，而是通过 [sWriteWords](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L20) 把新区间 `sz/8` 个字槽写入显式初值 `sModelZeroWord`；`20` `dealloc` 同步写字槽并追加 `freeLog`；`26` `free` 用 `findLiveSz` 在 `s.live` 中查出块大小 `sz` 后删除 `live` 项、**追加 `freeLog`** 并写 `sz/8` 个字槽（R30 的 `26` 不追加 `freeLog`）。配 [slookup_sWriteWords_at](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L25) 与 `slookup_sWriteWords_outside` 读写引理，以及带 `slookup` 字值断言的 [stdOsFFI2_alloc10_bump_word_spec](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L248)、[stdOsFFI2_free26_live_word_spec](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L266) 规格定理。
- **诚实边界不变的部分**：`StdChain` 的 `SVal` 类型本身没有 `.undef` 构造子，因此模型写的是显式值 `SVal.u 0`（`sModelZeroWord`）而非 Rust `undef` 语义证明；`7`（`__rust_no_alloc_shim_is_unstable_v2`，shim feature-flag）在该模型中取显式标志值 `u 1`；`malloc`/`free`/`posix_memalign`/`abort` 是 libc C 实现、不在 Rust sysroot MIR 中，仍未从 C 源码证明。
- **统一显式 FFI 契约结构**：[StdAllocFFIContracts](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L109) 把 8 个 extern 符号（`7, 10, 20, 22, 25, 26, 31, 44`）的 FFI 假设汇总为 8 个命名字段（`shim_ok`、`alloc10_ok`、`dealloc20_ok`、`malloc25_ok`、`free26_ok`、`pm44_ok`、`div22_ok`、`div31_ok`）。证明精化纯模型 `stdOsConfig2`/`stdOsFFI2` 满足全部契约字段（非空见证：[stdOsFFI2_satisfies_contracts](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L125)），并在任意满足 `hC : StdAllocFFIContracts cfg` 的 `cfg` 上直接推出 7 条契约链定理 `contract_*`（`hub : cfg.ubChecks = false` 及路径条件为显式参数）与 7 条模型实例定理 `std_model2_*`（如 `std_model2_alloc_chain` 燃料 9 且带 `calls` 追加等式、`std_model2_rdl_alloc_malloc_chain` 燃料 15、`std_model2_handle_alloc_error_chain` 到 `.extDiv 22`、`std_model2_process_abort_chain` 到 `.extDiv 31`）。

### 3. R31 干净从源码重建、全量公理审计、R30/R29 基线保护与新 `SHA256SUMS` 双重核验

- **干净目录与依赖锁定**：在全新空目录 `F:\r31-clean-rebuild-20261226`（运行前确认不存在）中放入 18 个 R31 `.lean` 源文件与 2 个审计脚本。`LEAN_PATH` 顺序为 `<R31 干净目录>/out`（初始为空，只放本轮新生成的 `.olean`）+ R30 干净重建目录的 `out`（**43 个 R30 `.olean` 的 sha256 逐一与 R30 干净摘要中记录的 `olean_sha256` 相等**，且 **43 个 R30 `.lean` 在交付仓库中的 sha256 与干净构建源相等**）+ R29 依赖 `.olean` 目录（其 **71 个非审计 R29 `.lean` 哈希与清单逐一核验相等**）+ Aeneas 库；不读取开发目录 `r30-src/out` 的 `.olean`。
- **编译与公理审计实测**：18 个 R31 库模块 `lean -o` 全部生成 `.olean`，2 个审计脚本 `lean` 直接执行 `#print axioms`；**20 次 Lean 调用全部 `rc=0`、0 警告**（串行单进程、Job Object 内存上限 `6144` MB，单模块峰值最大 `5088` MB、审计脚本峰值最大 `3904` MB）。`434` 个 R31 定理被 2 个审计脚本无遗漏无重复划分（`#print axioms` 指令数 `[217, 217]`，合计 `434`）：实测 `434` 条带公理 + `0` 条无公理 = `434`，与期望全名集合精确相等（交付脚本对原始日志独立二次解析验证）；`sorryAx` 为 0，非 STD3 公理为 0。公理分布 `{"Classical.choice,Quot.sound,propext": 154, "Quot.sound,propext": 279, "propext": 1}`。干净 `.olean` 环境全名门另验证 `434/434` 定理全名在对应模块存在（`EnvFullNamesCheck`）。
- 20 个 R31 `.lean` 全部纯 LF、禁用词正则检查为 0（`sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial`），交付文件 sha256 与干净构建源逐一相等。
- 原始编译日志与全部 `#print axioms` 输出合并见 [clean-rebuild-and-axiom-audit.log](compiler-research-r31-clean-rebuild-and-axiom-audit.log)，结构化摘要见 [clean-rebuild.json](compiler-research-r31-clean-rebuild.json)。
- **基线保护**：交付时仓库的 R30 `SHA256SUMS`（`5701` 条）原字节归档在新文件 [compiler-research-r31-r30-baseline-sha256sums.txt](compiler-research-r31-r30-baseline-sha256sums.txt)。新清单保留全部 `5701` 个旧路径，**只更新与 R29/R30 相同的 6 个文件**（4 份文档 + bridge JSON + gap-matrix JSON），其余 **5695 个旧文件（含全部 565 个基线 `.lean` 文件）哈希逐字节不变**（`--apply` 已逐个从磁盘重算 sha256 断言）。
- 本轮新增 **24 个文件**（20 个 `.lean` = 18 个模块 + 2 个审计脚本，以及 4 个非 Lean 证据/日志/汇总文件）；重算后的 `SHA256SUMS` 共 **5725 条**（按路径排序、纯 LF、两空格分隔、`SHA256SUMS` 自身不在清单内）。`sha256sum -c` 独立运行两次均 `exit 0`、恰 `5725` 行 `: OK`、0 `FAILED`（两次日志另存 F:/C: 交付备份目录）。

### 4. 关键定理与契约行号锚点（均在交付 `.lean` 上核验行首匹配）

| 名称 | 位置（`#L` 链接） |
|---|---|
| `or_assign_forall_ok_evalFn` | [or_assign_forall_ok_evalFn](compiler-aeneas-proof/MirAllocOrForallTop.lean#L19)（第 19 行） |
| `or_assign_forall_runGood` | [or_assign_forall_runGood](compiler-aeneas-proof/MirAllocOrForallTop.lean#L151)（第 151 行） |
| `or_assign_forall_parsed_ok` | [or_assign_forall_parsed_ok](compiler-aeneas-proof/MirAllocOrForallTop.lean#L166)（第 166 行） |
| `and_assign_total_runGoodOn_evalFn` | [and_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L15)（第 15 行） |
| `and_assign_total_runGood` | [and_assign_total_runGood](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L36)（第 36 行） |
| `and_assign_total_parsed_runGoodOn` | [and_assign_total_parsed_runGoodOn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L49)（第 49 行） |
| `or_assign_total_runGoodOn_evalFn` | [or_assign_total_runGoodOn_evalFn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L64)（第 64 行） |
| `or_assign_total_runGood` | [or_assign_total_runGood](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L85)（第 85 行） |
| `or_assign_total_parsed_runGoodOn` | [or_assign_total_parsed_runGoodOn](compiler-aeneas-proof/MirAllocTotalAssignTop.lean#L98)（第 98 行） |
| `or_loop_bb` | [or_loop_bb](compiler-aeneas-proof/MirAllocOrLoopBB.lean#L934)（第 934 行） |
| `or_loop_p10` | [or_loop_p10](compiler-aeneas-proof/MirAllocOrLoopP10.lean#L1046)（第 1046 行） |
| `or_loop_p01` | [or_loop_p01](compiler-aeneas-proof/MirAllocOrLoopP01.lean#L1032)（第 1032 行） |
| `or_loop_p11` | [or_loop_p11](compiler-aeneas-proof/MirAllocOrLoopP11.lean#L1077)（第 1077 行） |
| `StdAllocFFIContracts` | [StdAllocFFIContracts](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L109)（第 109 行） |
| `stdOsFFI2` | [stdOsFFI2](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L57)（第 57 行） |
| `stdOsFFI2_satisfies_contracts` | [stdOsFFI2_satisfies_contracts](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L125)（第 125 行） |
| `stdOsFFI2_alloc10_bump_word_spec` | [stdOsFFI2_alloc10_bump_word_spec](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L248)（第 248 行） |
| `stdOsFFI2_free26_live_word_spec` | [stdOsFFI2_free26_live_word_spec](compiler-aeneas-proof/MirAllocStdModelRefined.lean#L266)（第 266 行） |
| `and_shape_err_runGoodOn_s0Of` | [and_shape_err_runGoodOn_s0Of](compiler-aeneas-proof/MirAllocShapeS0.lean#L119)（第 119 行） |
| `or_shape_err_runGoodOn_s0Of` | [or_shape_err_runGoodOn_s0Of](compiler-aeneas-proof/MirAllocShapeS0.lean#L128)（第 128 行） |

### 5. R31 后仍保留的诚实开放边界

- 跨解释器完整状态模拟（`StdChain` 的 `SState`/`SVal` 与 `MirAlloc` 的 `MState`/`MVal` 之间的模拟等价关系）本轮未做，精化模型 `stdOsFFI2` 也未接入 `and_assign`/`or_assign` 的 `MirAlloc` `evalBlocks` 执行；桥接仍在 `AllocContract`、`StdAllocFFIContracts` 与字段/字值规格层面。
- extern 符号下方的 libc C 源码（`malloc`、`free`、`posix_memalign`、`abort`）不在 Rust sysroot 的 MIR 中，未从 C 源码证明。`StdChain` 的 `SVal` 类型没有 `.undef` 构造子，精化模型写入的初始字是显式值 `sModelZeroWord = SVal.u 0` 并配有 `slookup` 读写定理，这不是 Rust `undef` 未初始化语义的证明；`7`（shim feature-flag）模型值仍为显式 `SVal.u 1`。
- `StdAllocFFIContracts` 对一般 `cfg` 仍是显式 FFI 契约假设结构（7 条 `contract_*` 定理把 `hC : StdAllocFFIContracts cfg` 作为显式前提参数）；其非空性由纯模型 `stdOsConfig2` 的满足定理 `stdOsFFI2_satisfies_contracts` 给出，而非证明 libc 实现满足契约。
- 统一 `RunGoodOn` 定理在 `c.bitLen1 ≠ c.bitLen2` 分支的结论是 `errFieldsProp`（返回 `Result::Err` 形状错误且 `live`/`allocLog`/`freeLog`/`nextPtr`/`triFlat` 不变），不是正常 `Ok` 业务值；正常 `Ok` 分支仍依赖 `InitFitOk`、容量上界 `MAX_CAP_U64`、长度与 `algTag < 3` 等显式假设以及线性燃料下界 `120 * c.ones1.length + 552`。
- `replace_unknowns` 的 MIR 本体 `REPL_FN`（`FID_REPL = 6002`）在 R30 已有任意长度普适 `evalFn` 定理 `repl_evalFn_allzero` 与 `repl_evalFn_nz`（全零与非零两分支穷尽）；本轮未新增以 `CaseInput`/`RunGoodOn` 包装它的规格定理，因为 `RunGoodOn`/`CaseInput` 是 `and_assign`/`or_assign` 的规格结构。
- 全部定理仍在各自显式片段语义内（`MirAlloc.evalBlocks`、`StdChain.sevalFn`），不证明 Charon/Aeneas/rustc 翻译或内联可靠性，不证明与官方 Miri/rustc 操作语义的等价，Lean 内未嵌入 SB/TB provenance 模型；未改源码直接 Charon→Aeneas 推回 `and_assign`/`or_assign` 的限制沿用此前状态、本轮未解决。

## 2026-12-26 二十九续：`and_assign` 普适循环不变量/正常 `Ok` 闭合与分配器 std MIR 链到 extern 边界推进

本轮处理用户从 R29 边界列表中选定的一段原文，并在追问选项中分别选定两条推进路线（分配器选「沿 std MIR 链证到 extern 符号」，循环 `∀` 选「先把 `and_assign` 彻底证透」，`or_assign` 留到下一轮）：

> `未证明任意长度/任意输入的正常路径 Ok 循环不变量普适 ∀ 定理（当前为 128 例内核验证）；分配器为显式抽象 bump 模型与默认 abort 模型，未从 std/OS 源码证明。`

本轮新增 **54 个文件**（其中 **47 个 `.lean`** = 43 个 R30 模块 + 4 个独立公理审计脚本，以及 **7 个非 Lean 证据/溯源/日志/汇总文件**）。既有 R29 清单的 **5647 个旧文件**中**仅 6 个**更新（本 4 份文档 + bridge JSON + gap-matrix JSON，与 R29 更新范围完全一致的 6 个位置），其余 **5641 个旧文件（含此前所有已交付 `.lean` 源码）字节不变**；R29 原清单 `SHA256SUMS` 另以原字节新文件归档备查。全部形式定理均给出源码 `#L` 行号链接，明确区分**纯符号普适 `∀` 定理**、R29 保留的**有限语料 `by decide` 定理**与**外部模型/FFI 假设**。

> 注：本节为最新（二十九续 / R30）状态；下文 R28/R29 等历史轮次小节内的“本轮”“仍开放”字样均指其各自历史轮次，R30 之后的最新边界以本节第 5 小节为准。

### 1. Track A（循环 `∀`）：`and_assign` 任意长度/任意输入正常路径 `Ok` 普适符号定理（闭合 `and_assign` 的循环 `∀` 缺口）

本轮在 R29 的 `128` 例内核 `by decide` 有限语料之外，新增了**纯符号 `∀ c : CaseInput` 普适定理**（不按语料长度逐个 `by decide` 实例化，也不只证循环体单步）：在真实 `and.mir` 解析得到的 `AND_FN`/`PROG` 与 `MirAlloc.evalBlocks` 语义上，对所有满足下列显式假设的 `CaseInput c` 与所有足够燃料 `f` 证明正常 `Ok` 后条件 `RunGoodOn`：

- 目标与形状：`hOr : c.isOr = false`（`and_assign`，`FID_AND = 6000`）、`hbl : c.bitLen1 = c.bitLen2`（形状匹配的正常路径，返回 `Result::Ok` 单元变体 `.en 0 [.prod []]`）。
- 布局不变量：`hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2)`（初始四个静态缓冲区 `DO_SELF/DU_SELF/DO_OTHER/DU_OTHER` 之间以及与堆起点 `HEAP_LO` 的区间不重叠上界）。
- `usize`/容量上界：`hhl : c.bitLen1 < 2^64`、`hnm1/hnm2 : c.ones1.length, c.ones2.length ≤ 1152921504606846975`（`MAX_CAP_U64`），`hn12 : c.ones1.length ≤ c.ones2.length`。
- 算法分支与 `unk` 参数长度：`halg : c.algTag < 3`（对应真实 MIR `match alg` 的 3 个分支），`hu1l/hu2l : ∀ ws, c.unk = some ws → c.ones1.length ≤ ws.length`，`hws1lt/hws2lt : ∀ ws, c.unk = some ws → ws.length < 2^64`（`u = none` 时传类型标注后的 `([] : List W)` 实例化辅助引理）。
- 燃料下界为 `c.ones1.length` 的**显式线性函数** `120 * c.ones1.length + 552`（`evalFn` 版本写成 `∀ f, (120 * c.ones1.length + 552) ≤ f → ...` 的燃料单调普适形式）。

| 普适定理（源码行号链接） | 结论形式 | 证据种类 |
|---|---|---|
| [and_assign_forall_ok_evalFn](compiler-aeneas-proof/MirAllocAndForallTop.lean#L25) | `∀ f, (120 * c.ones1.length + 552) ≤ f → RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag))` | 纯符号 `∀ c ∀ f` 定理，0 语料枚举 |
| [and_assign_forall_runGood](compiler-aeneas-proof/MirAllocAndForallTop.lean#L157) | 在 `hfuel : 120 * c.ones1.length + 552 ≤ c.fuel` 下证明 `RunGood c`（即 `RunGoodOn c (runOfCase c)`，`runOfCase` 使用 `c.fuel`） | 纯符号 `∀ c` 定理 |
| [and_assign_forall_parsed_ok](compiler-aeneas-proof/MirAllocAndForallTop.lean#L172) | 在同样 `hfuel` 下证明 `RunGoodOn c (evalParsedFromWhole c.fuel FID_AND (s0Of c) (makeArgs c.algTag))` | 纯符号 `∀ c` 定理（经符号等式桥接，不对整段 `String` 做 `by decide`） |

- `RunGoodOn` 在 `isOr = false` 与 `bitLen1 = bitLen2` 下由 [runGoodOn_and_of_okFields](compiler-aeneas-proof/MirAllocAndTopPure.lean#L37)（内部用 `refAssignSpec_and_eq` 把 `refAssignSpec` 化到 `.ok expOnes expUnk` 分支）给出完整 10 项 `okFieldsProp`：返回值 `.en 0 [.prod []]`、`triFlat` 自头为 `expTriFlat`、`wordsWList` 自 `ones` 等于 `expOnesAnd`（即 `refLoopGo` 的 `isOr = false` 第 1 分量功能规格）、`unkWordsProp`（`expUnkAnd`）、对方 `T_OTHER` 的 `triFlat`/`wordsWList`/`otherUnkProp` 不变、`otherLiveProp`、`heapAccountingProp (s0Of c) sFin` 与 `allocLog.length = expectedAllocCount c`。
- 整段 `String` 执行桥：`evalParsedFromWhole` 在 `MirAllocWholeBridge` 中定义为 `runWithProgOpt (parsedProgOf (parseMirAllocWholeString FID_AND RAW_WHOLE_AND_STR) (parseMirAllocWholeString FID_OR RAW_WHOLE_OR_STR) (parseMirAllocWholeString FID_REPL RAW_WHOLE_REPL_STR)) ...`（R29 单整段原始 `.mir` 字符串在内核中切行解析并经 `parsedProgOf_raw_whole` 与 `PROG` 相等）；`and_assign_forall_parsed_ok` 用 R29 的符号引理 `evalParsedFromWhole_eq` 桥到 `evalFn PROG` 后应用普适定理。

**内部证明链路与分支完备性（全部在 `MirAlloc` 语义内闭合）：**

1. **通用循环 `∀` 定理（4 种 `Option` 组合各一条）**：显式循环不变量 `AndLoopInv_*` 打包 7 项关键局部变量值（槽 `1,2,3,7,11,14,113`）、`HeapInv`、自/对方 header `lookupL`、`OnesMemAt`/`MemWordsAt`、`PlanesMemAt`/`PlanesUndef`（非 `bothBin`）、`live` 成员、字地址与 `T_SELF` 隔离、`heapAccountingProp sInit`、`allocLog = alExp`、`freeLog = []`。每条循环定理对任意谓词 `P : Outcome → Prop`、任意剩余步数 `k`（`w + k = ones1.length`）和出口延续 `h_exit`（在标签 `42` 给出退出不变量下的 `K_tail` 后延续）成立：

| `u1/u2` 组合 | 不变量定义 | 循环 `∀` 定理 | 每轮燃料常数（另含 `M_loop = 16` 项） |
|---|---|---|---|
| `unk1 = none, unk2 = none`（`bothBin = true`，循环内不写 `uBase` 平面） | [AndLoopInv_bb](compiler-aeneas-proof/MirAllocAndLoopBB.lean#L13) | [and_loop_bb](compiler-aeneas-proof/MirAllocAndLoopBB.lean#L932) | `B_STEP = 95`，燃料 `95 * k + (K_tail + 16)`，归纳变量 `k` 满足 `w + k = ones1.length` |
| `unk1 = some ws1, unk2 = none` | [AndLoopInv_p10](compiler-aeneas-proof/MirAllocAndLoopP10.lean#L13) | [and_loop_p10](compiler-aeneas-proof/MirAllocAndLoopP10.lean#L1044) | `B_STEP = 99`，燃料 `99 * k + (K_tail + 16)`，归纳变量 `k` 满足 `w + k = ones1.length` |
| `unk1 = none, unk2 = some ws2` | [AndLoopInv_p01](compiler-aeneas-proof/MirAllocAndLoopP01.lean#L13) | [and_loop_p01](compiler-aeneas-proof/MirAllocAndLoopP01.lean#L1030) | `B_STEP = 99`，燃料 `99 * k + (K_tail + 16)`，归纳变量 `k` 满足 `w + k = ones1.length` |
| `unk1 = some ws1, unk2 = some ws2` | [AndLoopInv_p11](compiler-aeneas-proof/MirAllocAndLoopP11.lean#L13) | [and_loop_p11](compiler-aeneas-proof/MirAllocAndLoopP11.lean#L1075) | `B_STEP = 100`，燃料 `100 * k + (K_tail + 16)`，归纳变量 `k` 满足 `w + k = ones1.length` |

- 配套循环单步定理共 **109** 条集中在 [MirAllocAndLoopSteps.lean](compiler-aeneas-proof/MirAllocAndLoopSteps.lean)（线性段/stage 定理共 `13×4 = 52` 条在各 `MirAllocAndLoop*` 模块内），循环入口 `w = 0`、出口 `w = ones1.length`。

2. **循环后 Drop/`repl`/返回段（10 条后循环定理）**：在标签 `42` 按局部变量 `_11` 的 `Option` 判别分派到 `bothBin` 路径（[and_post_bb](compiler-aeneas-proof/MirAllocAndPostBB.lean#L192)）或非 `bothBin` 路径。非 `bothBin` 路径对 `pushOut` 做 `all (w == 0)` 二分：`allzero` 调 [repl_evalFn_allzero](compiler-aeneas-proof/MirAllocReplTop.lean#L547)（燃料 `10 * xs.length + 256`），非全零 `nz` 先经 `exists_first_nonzero` 取出首个非零下标 `j0` 再调 [repl_evalFn_nz](compiler-aeneas-proof/MirAllocReplTop.lean#L577)（燃料 `10 * j0 + 256`）。10 条定理分布在这 4 个模块：[MirAllocAndPostBB.lean](compiler-aeneas-proof/MirAllocAndPostBB.lean)、[MirAllocAndPostP10.lean](compiler-aeneas-proof/MirAllocAndPostP10.lean)、[MirAllocAndPostP01.lean](compiler-aeneas-proof/MirAllocAndPostP01.lean)、[MirAllocAndPostP11.lean](compiler-aeneas-proof/MirAllocAndPostP11.lean)。清单：`and_post_bb`（1 条）+ 对 `p10/p01/p11` 各 3 条（常规 `and_post_allzero_{tag}` 对应 `alExp = [(uBase, ones1.length*8)]` 且 `n > 0`；`n = 0` 内联无堆分配变体 `and_post_allzero0_{tag}` 对应 `alExp = []`、对齐悬空地址 `uBase = 8`；`and_post_nz_{tag}`），共 `1 + 3×3 = 10` 条。
   - `repl` 后条件 [DropSum](compiler-aeneas-proof/MirAllocDropHdrSum.lean#L37) 扩展了 `live_sub` 与 `fl_keys_nodup` 两字段，`repl_evalFn_allzero`/`repl_evalFn_nz` 的 `ReplPost` 末字段给出 `∃ fr, DropSum ...` 见证；配合 [heapAccountingProp_dropSum](compiler-aeneas-proof/MirAllocHeapAcct.lean#L26)、[heapAccountingProp_addBlock](compiler-aeneas-proof/MirAllocHeapAcct.lean#L143) 等引理把 `repl` 后条件桥成 `okFieldsProp` 的 10 项。

3. **前循环与分配入口（4 个按 `Option` 组合特化的顶层段定理）**：[and_assign_top_bb](compiler-aeneas-proof/MirAllocAndTopBB.lean#L623)、[and_assign_top_p10](compiler-aeneas-proof/MirAllocAndTopP10.lean#L2513)、[and_assign_top_p01](compiler-aeneas-proof/MirAllocAndTopP01.lean#L2573)、[and_assign_top_p11](compiler-aeneas-proof/MirAllocAndTopP11.lean#L2513) 从标签 `0` 与 `initUw` 起步，完整走过：
   - `0 → 24 → (26 | 27) → 28`：形状位长相等检查（`bitLen1 = bitLen2` 走正常分支到 `24`）与末字掩码 `specLastMask bitLen` 计算（`bitLen % 64 = 0` 走 `27` 的 `constMax`，`≠ 0` 走 `26` 的移位减 1）。
   - `28 → 3/2 → 5/4 → ...`：`unk1`/`unk2` 的 `disc`/`switchInt` 分派；`bothBin` 走 `4` 直接构造 `unk = None` 到 `6`（不分配堆块），非 `bothBin` 走 `5` 的容量 `assume` 检查与 `8 * ones1.length` 溢出标志检查（无溢出到 `33`），再经 `33` 布局大小上界检查到 `34`。
   - `n = ones1.length = 0` 非 `bothBin`：走 `34 → 29`（内联 `ptrConst 8`、`cap = 0`，`expectedAllocCount = 0`）`→ 65 → 6`，在标签 `7` 经块 `7` 出口分支到标签 `42` 接 `and_post_allzero0_{tag}`。
   - `n > 0` 非 `bothBin`：走 `34 → 30`（`ctNoAllocShim`）`→ 38`（`ctRustAlloc`，用 `evalNonFnCall_rustAlloc8` 在 `nextPtr = HEAP_LO` 上取得分配基址 `HEAP_LO`、新状态 `(mallocBlock ...).2` 并用 `mallocBlock_spec` 取得对齐/live/字 `.undef`/帧性质）`→ 37 → 40 → 65 → 6`，在标签 `7` 以 `uBase = HEAP_LO` 建立 `AndLoopInv`（`w = 0`）并调用 `and_loop_{tag}`（`K_tail` 取两种后循环燃料之和），`h_exit` 内 `by_cases hall_b` 选择 `and_post_allzero_{tag}` 或 `and_post_nz_{tag}`。
   - `uw` 前循环全程保持 `initUw`；由 [evalFn_and_entry_eq](compiler-aeneas-proof/MirAllocAndTopPure.lean#L101)（`rfl`）接回 `evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag)`，并由 [runGoodOn_fuel_irrel](compiler-aeneas-proof/MirAllocAndForallTop.lean#L18) 消除 `CaseInput.fuel` 字段差，得到统一系数 `120 * ones1.length + 552` 的三条普适定理。

### 2. Track B（分配器）：沿 Charon 真实 `std`/`core` ULLBC 链证到 8 个 extern FFI 符号 + 显式契约/非空模型与 bump 契约桥接

按用户选定的 Track B 方向（「沿 std MIR 链证到 extern 符号」），本轮从本地 `rustc` sysroot 完整 MIR 用 Charon 真实抽出了 `std`/`alloc`/`core` 分配入口的 ULLBC（不是手写伪代码 MIR），把其 23 个 ULLBC 函数体编码为 `MirAlloc.StdChain` 的 `S_PROG` AST 字面量，在显式解释器 `StdChain.sevalFn`/`sevalBlocks` 上证明沿真实 MIR 基本块与 `Call` 边到达 extern 符号，并给出具体纯 FFI 模型实例化全部 extern 假设：

- **Charon ULLBC 溯源与可复现输入**：Charon `0.1.343`，工具链 `nightly-2026-11-25`，本地 full-MIR sysroot `/home/lbx13/.cache/charon/miri-sysroot/nightly-2026-11-25`；关键参数 `--ullbc --mir elaborated --no-dedup-serialized-ast`（避免按类型命名空间的 `Deduplicated` 引用被朴素合并破坏），`--start-from` 7 个入口函数（`alloc`、`dealloc`、`handle_alloc_error`、`__rdl_alloc`、`__rdl_dealloc`、`rust_oom`、`std::process::abort`）。完整抽取命令脚本见 [run-charon-std-chain.sh](compiler-research-r30-run-charon-std-chain.sh)，干净 LLBC 原文见 [std_alloc_chain_v3_nodedup.llbc](compiler-research-r30-std-alloc-chain-v3-nodedup.llbc)（`972059` B，sha256 `f1ca100c56948c8e8d53a5ec1389a13d2a58e193acbb6a351ec8a0c50487fe93`，`has_errors = false`，`Deduplicated` 出现次数 `0`）。机器核验的函数映射与字段明细见 [std-chain-provenance.json](compiler-research-r30-std-chain-provenance.json)。
- **`S_PROG` 组成（[S_PROG](compiler-aeneas-proof/MirAllocStdChain.lean#L524)，42 个 `FnD` 项）**：`23` 个 `kBody` 是真实 Charon ULLBC 函数体（`fid` 列表 `[0, 1, 2, 3, 4, 6, 8, 9, 12, 13, 15, 16, 17, 19, 21, 23, 24, 27, 37, 41, 42, 52, 70]`）；`8` 个 `kExt` 是 extern FFI 符号（`fid` `7, 10, 20, 22, 25, 26, 31, 44`，下表列出 `extSymbol` 与 LLBC 中实测源文件行号）；`11` 个 `kPure` 槽位由 [pureLeaf](compiler-aeneas-proof/MirAllocStdChain.lean#L211) 处理，其中 `8` 个（`[11, 35, 43, 45, 46, 54, 55, 104]`）有按源码语义写出的纯模型（如 `11` 指针恒等、`35` alignment 转 usize 恒等、`43` `Nat.max`、`54` 整数转指针、`55` thin slice 取数据指针、`46` `is_null`、`45` 原子指针读、`104` `add_with_overflow`），其余 `3` 个（`[38, 39, 51]`）在 `pureLeaf` 中返回 `none`、不在任何已证链路径上。

| extern `fid` | `kExt` `extSymbol` | Rust 声明路径（LLBC `fun_decls` 实测） | LLBC 源文件与行号 | 参数个数 |
|---|---|---|---|---|
| `7` | `__rust_no_alloc_shim_is_unstable_v2` | `alloc::alloc::__rust_no_alloc_shim_is_unstable_v2` | `/rustc/library/alloc/src/alloc.rs:43` | `0` |
| `10` | `__rust_alloc` | `alloc::alloc::__rust_alloc` | `/rustc/library/alloc/src/alloc.rs:22` | `2` |
| `20` | `__rust_dealloc` | `alloc::alloc::__rust_dealloc` | `/rustc/library/alloc/src/alloc.rs:26` | `3` |
| `22` | `__rust_alloc_error_handler` | `alloc::alloc::__rust_alloc_error_handler` | `/rustc/library/alloc/src/alloc.rs:635` | `2` |
| `25` | `malloc` | `libc::unix::malloc` | `.../cargo-registry/...libc-0.2.191/src/unix/mod.rs:779` | `1` |
| `26` | `free` | `libc::unix::free` | `.../cargo-registry/...libc-0.2.191/src/unix/mod.rs:781` | `1` |
| `31` | `abort` | `libc::unix::abort` | `.../cargo-registry/...libc-0.2.191/src/unix/mod.rs:782` | `0` |
| `44` | `posix_memalign` | `libc::unix::posix_memalign` | `.../cargo-registry/...libc-0.2.191/src/unix/mod.rs:1209` | `3` |

- **解释器与 extern 边界语义**：`sevalBlocks` 遇到 `.sCallFn` 且目标 `cfn.kind = .kExt` 时，先把 `(fid, vals)` 追加到 `s.calls` 调用日志，再调用 `cfg.ffi fid vals s1log`；若返回 `.cRet rv s2` 则把 `rv` 写入目的局部变量并继续目标基本块；若返回 `.cDiv s2` 则整个执行返回 `SOutcome.extDiv fid vals s2`（外部发散边界结果，不是普通 `.ok`）。`kBody` 真实递归调用函数体（`initSArgs` 绑定参数，`kBody` 函数帧记录于 `nextH`），`kPure` 走 `pureLeaf`。燃料为结构递归参数 `fuel : Nat`，链定理统一写成 `∀ f, 燃料下界 ≤ f → sevalFn cfg S_PROG f ... = ...` 的形式。

**显式 FFI 假设下的链定理 vs 非空纯模型 `stdOsFFI`/`stdOsConfig` 下无 FFI 假设的实例定理：**

- 下表共 17 条顶层 `sevalFn` 链定理：前 10 行是显式 FFI 假设下的通用 `cfg` 定理（7 个基础入口链定理——`alloc_std_chain`、`dealloc_std_chain`、`handle_alloc_error_std_chain`、`process_abort_std_chain`、`rdl_alloc_malloc_std_chain`、`rdl_dealloc_std_chain`、`rdl_alloc_posix_memalign_std_chain`——加上 `alloc_ex_std_chain`/`rdl_alloc_malloc_ex_std_chain`/`rdl_alloc_posix_memalign_ex_std_chain` 3 个存在性返回变体），后 7 行是具体模型下无 FFI 假设的 `std_model_*`。通用定理显式列出 `cfg.ffi` 契约假设（如 `hffi_shim`/`hffi_alloc`/`hffi_dealloc`/`hffi_malloc`/`hfree`/`hffi_pm` 的 `.cRet` 返回存在性，或 `hdiv22`/`hdiv31` 的 `.cDiv` 发散假设；其中 `alloc_ex_std_chain` 的 `hffi_shim` 更具体地固定 `SVal.u 1` 返回值）与 `cfg.ubChecks = false`、`al ≤ cfg.minAlign`、`al ≤ size`、`¬ (al ≤ cfg.minAlign)` 等路径条件，**没有任何 FFI 假设被隐藏成全局公理**（全部是定理的显式箭头参数）。其中 `handle_alloc_error` 与 `abort` 的结论是 `.extDiv 22`/`.extDiv 31`（外部不返回错误处理/OOM/abort 发散边界）。此外模块内还有 `sfn_*_blocks` 等块级中间定理（含 `sfn_aligned_malloc_ok_blocks`），其陈述签名见源码链接。
- 表中 `std_model_*` 共 **7** 条使用具体纯定义 [stdOsFFI](compiler-aeneas-proof/MirAllocStdChainModel.lean#L15) / [stdOsConfig](compiler-aeneas-proof/MirAllocStdChainModel.lean#L51)（见下方链接），`stdOsConfig` 固定 `ubChecks = false, minAlign = 16, sizeOfUsize = 8`，因此这 7 条定理**不再带任何 FFI 或 `ubChecks` 假设**，是非空模型上的无条件 `∀ s` 定理。模型 `stdOsFFI` 行为：`7` 固定返回 `u 1`；`10` 在 `alignUp nextPtr al` 处做 bump 并更新 `live/nextPtr/allocLog`；`20`（`sz ≠ 0` 时）过滤 `live` 并追加 `freeLog`；`25` 按对齐 `16` 做 bump；`26` 过滤 `live`（不追加 `freeLog`）；`44` 在 `alignUp nextPtr alM` 处做 bump、向 `outA` 地址写入 `SVal.ptr b` 并返回 `u 0`；`22/31` 返回 `.cDiv`。模型不模拟分配/释放字槽的 `.undef` 写入（除 `44` 写 `outA` 外不改 `mem`），是分配记账抽象。

| 链定理（`#L` 链接） | 模块 | 燃料下界（`∀ f, 下界 ≤ f`） | `sevalFn` 结果构造子 | 结论含 `s_fin.calls` 精确追加等式 | 定理性质 |
|---|---|---|---|---|---|
| [handle_alloc_error_std_chain](compiler-aeneas-proof/MirAllocStdChainBasic.lean#L569) | `MirAllocStdChainBasic` | `9` | `extDiv (diverging extern)` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [process_abort_std_chain](compiler-aeneas-proof/MirAllocStdChainBasic.lean#L588) | `MirAllocStdChainBasic` | `6` | `extDiv (diverging extern)` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [alloc_std_chain](compiler-aeneas-proof/MirAllocStdChainAllocG.lean#L339) | `MirAllocStdChainAllocG` | `9` | `ok` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [dealloc_std_chain](compiler-aeneas-proof/MirAllocStdChainAllocG.lean#L211) | `MirAllocStdChainAllocG` | `10` | `ok` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [rdl_alloc_malloc_std_chain](compiler-aeneas-proof/MirAllocStdChainRdl.lean#L433) | `MirAllocStdChainRdl` | `15` | `ok` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [rdl_dealloc_std_chain](compiler-aeneas-proof/MirAllocStdChainRdl.lean#L112) | `MirAllocStdChainRdl` | `8` | `ok` | 否（该合取项为 `True`，证结果与指针存在性） | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [rdl_alloc_posix_memalign_std_chain](compiler-aeneas-proof/MirAllocStdChainPm.lean#L470) | `MirAllocStdChainPm` | `19` | `ok` | 否（该合取项为 `True`，证结果与指针存在性） | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [alloc_ex_std_chain](compiler-aeneas-proof/MirAllocStdChainEx.lean#L128) | `MirAllocStdChainEx` | `9` | `ok` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [rdl_alloc_malloc_ex_std_chain](compiler-aeneas-proof/MirAllocStdChainEx.lean#L449) | `MirAllocStdChainEx` | `15` | `ok` | 是 | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [rdl_alloc_posix_memalign_ex_std_chain](compiler-aeneas-proof/MirAllocStdChainEx.lean#L922) | `MirAllocStdChainEx` | `19` | `ok` | 否（该合取项为 `True`，证结果与指针存在性） | 显式 FFI/路径假设下的通用 `cfg` 链定理 |
| [std_model_alloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L108) | `MirAllocStdChainModel` | `9` | `ok` | 是 | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_dealloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L118) | `MirAllocStdChainModel` | `10` | `ok` | 是 | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_rdl_alloc_malloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L125) | `MirAllocStdChainModel` | `19` | `ok` | 是 | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_rdl_alloc_posix_memalign_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L137) | `MirAllocStdChainModel` | `23` | `ok` | 否（该合取项为 `True`，证结果与指针存在性） | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_rdl_dealloc_free_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L151) | `MirAllocStdChainModel` | `8` | `ok` | 否（该合取项为 `True`，证结果与指针存在性） | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_handle_alloc_error_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L156) | `MirAllocStdChainModel` | `9` | `extDiv (diverging extern)` | 是 | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |
| [std_model_process_abort_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L162) | `MirAllocStdChainModel` | `6` | `extDiv (diverging extern)` | 是 | 具体 `stdOsConfig`/`stdOsFFI` 无条件模型定理 |

- **与 bump/`AllocContract` 分配契约的桥接**：[AllocContract](compiler-aeneas-proof/MirAllocContract.lean#L38) 定义分配/释放抽象契约（`malloc_ok` 对齐与规格、`free_ok`、`free_not_mem`、`free_zero`、`free_exists`），[bumpAllocContract](compiler-aeneas-proof/MirAllocContract.lean#L54) 证明 `MirAlloc` 抽象 bump `mallocBlock`/`freeBlock` 满足该契约（基于 R29 `mallocBlock_spec`/`freeBlock_spec` 的 `HeapInv`、对齐、live/`allocLog`/`freeLog`、`.undef` 初始化与帧定理），并附 `contract_*`/`freeVecWith_bump_eq`/`doDropWith_bump_eq` 等契约参数化引理。`stdOsFFI` 侧由 [stdOsFFI_alloc10_bump_contract_spec](compiler-aeneas-proof/MirAllocStdChainModel.lean#L168) 与 [stdOsFFI_dealloc20_free_contract_spec](compiler-aeneas-proof/MirAllocStdChainModel.lean#L199) 在 `HeapInv` 与 `SState`/`MState` 的 `live`/`nextPtr`/`allocLog`/`freeLog` 字段对齐假设下证明 extern `10`/`20` 模型满足对应的 `b % al = 0`、bump `nextPtr` 推进、`live` 成员更新与 `allocLog`/`freeLog` 记账等式。注意桥接粒度是记账字段与契约规格，不是 OS 源码证明，也不是 `StdChain` 到 `MirAlloc` 的完整状态模拟定理（见第 5 节开放边界）。

### 3. 干净从源码全量重建、全量定理公理审计、基线保护与新 `SHA256SUMS` 双重核验

- **干净目录与隔离 `LEAN_PATH`**：在全新空目录 `F:\r30-clean-rebuild-v3-20261226`（先检查不存在再创建，`src/`/`out/`/`logs/` 全部新建）中放入 R30 的 **43 个新 `.lean` 模块**与 **4 个独立公理审计脚本** `AuditMirAllocR30Part1..4.lean`，以及重算审计用的输入源副本。`LEAN_PATH` 被限制为 `<干净目录>/out`（起始为空，只放本次重建产物 `.olean`）+ R29 `MirAlloc` 预编译依赖目录（其 **71 个非审计 R29 `.lean` 源文件全部通过 sha256 与 R29 交付清单逐字节相等核验**）+ Aeneas 库；**不读取 `r30-src/out` 的开发期旧 `.olean`**。
- **编译与审计实测结果（全部串行 1 进程、Windows Job Object 内存上限 `6144` MB）**：43 个模块均以 `lean -o` 从源码生成 `.olean`，4 个审计脚本均以 `lean` 直接类型检查并执行 `#print axioms`；47 次 Lean 调用**全部 `EXIT=0`、`warning:` 计数 0**。单模块峰值进程内存最大 `5079` MB、单审计脚本峰值最大 `3858` MB，43 个模块编译累计墙钟 `631.2` s、4 个审计脚本最终复跑累计墙钟 `29.41` s。交付的 47 个 `.lean` 与干净目录 `src/` 内实测源文件 sha256 逐一相等（脚本机器断言）。
- **覆盖全部 R30 定理的公理审计**：43 个模块共 **1042** 个 `theorem` 声明，4 个审计脚本把全部定理**无遗漏、无重复地划分**（`#print axioms` 指令数分别为 `[260, 260, 261, 261]`，合计 `1042`），实测报告 `790` 条带公理列表 + `252` 条无公理依赖，合计 `1042` 条与期望定理全名集合完全相等（交付脚本从原始审计日志独立二次解析核验）；`sorryAx` 出现次数 **0**，超出 `{propext, Classical.choice, Quot.sound}` 的公理数 **0**。公理组合分布：`{"Classical.choice,Quot.sound,propext": 348, "propext": 64, "Quot.sound,propext": 378, "(none)": 252}`。
- **源码清洁度**：43 个模块与 4 个审计脚本全部 LF 行尾（0 CR 字节），通过机器禁用词正则检查（独立词边界匹配 `sorry`/`admit`/`axiom`/`native_decide`/`bv_decide`/`unsafe`/`partial` 均为 0），无 `native_decide`/外部公理/占位定理。
- **可核查原始日志与干净摘要**：全部 43 个模块编译日志、干净 `.olean` 全名存在性核验日志、驱动标准输出日志（含驱动在全部检查通过后写 JSON 时的 Python 格式化异常 traceback，已如实记录在 `clean_rebuild.json` 的 `summary_materialization_note` 中）与 4 个审计脚本完整 `#print axioms` 输出合并交付于 [clean-rebuild-and-axiom-audit.log](compiler-research-r30-clean-rebuild-and-axiom-audit.log)；结构化逐模块 `rc/warns/wall/peak/olean` 与公理汇总见 [clean-rebuild.json](compiler-research-r30-clean-rebuild.json)。
- **R29 基线保护**：R29 原交付清单 `SHA256SUMS`（5647 条，纯 LF、按路径排序）原字节归档在新文件 [compiler-research-r30-r29-baseline-sha256sums.txt](compiler-research-r30-r29-baseline-sha256sums.txt)。新清单完整保留全部 **5647 个 R29 路径**；R29 的 5647 个旧文件中**仅 6 个**按 R29 既定做法更新（4 份文档 + bridge JSON + gap-matrix JSON），其余 **5641 个旧文件（含全部 R29 `.lean` 源码）逐字节哈希不变**（与 R29 原清单逐项机器断言核验）。
- **本轮新增文件数与重算清单**：新增 **54 个文件**（47 个 `.lean` = 43 个模块 + 4 个审计脚本，以及 7 个非 Lean 证据/溯源/日志/汇总文件）。重算后的 `SHA256SUMS` 共 **5701 条**（= 5647 个 R29 旧路径 + 54 个 R30 新文件路径；`SHA256SUMS` 自身不在清单内，仓库中未被 R29 清单跟踪的历史构建产物也不混入清单），按相对路径字典序排列、纯 LF、`hash` 与路径间两个空格分隔。已独立执行两次 `sha256sum -c SHA256SUMS`：两次均 `exit 0`、输出恰为 **5701 行 `: OK`**、**0 行 `FAILED`**（两次运行日志另存于 F:/C: 交付备份目录）。

### 4. 关键定理与定义行号锚点表（全部按交付 `.lean` 逐行核验 `needle` 在行首）

| 名称 | 交付文件与行号 | 定理/定义说明 |
|---|---|---|
| `and_assign_forall_ok_evalFn` | [and_assign_forall_ok_evalFn](compiler-aeneas-proof/MirAllocAndForallTop.lean#L25)（第 25 行） | Track A 旗舰：`∀ f` 线性燃料下 `evalFn` 的 `RunGoodOn` |
| `and_assign_forall_runGood` | [and_assign_forall_runGood](compiler-aeneas-proof/MirAllocAndForallTop.lean#L157)（第 157 行） | `RunGood c` 推论（`hfuel ≤ c.fuel`） |
| `and_assign_forall_parsed_ok` | [and_assign_forall_parsed_ok](compiler-aeneas-proof/MirAllocAndForallTop.lean#L172)（第 172 行） | `evalParsedFromWhole` 全字符串解析执行推论 |
| `and_loop_bb` | [and_loop_bb](compiler-aeneas-proof/MirAllocAndLoopBB.lean#L932)（第 932 行） | 源码签名/定理陈述见链接 |
| `and_loop_p10` | [and_loop_p10](compiler-aeneas-proof/MirAllocAndLoopP10.lean#L1044)（第 1044 行） | 源码签名/定理陈述见链接 |
| `and_loop_p01` | [and_loop_p01](compiler-aeneas-proof/MirAllocAndLoopP01.lean#L1030)（第 1030 行） | 源码签名/定理陈述见链接 |
| `and_loop_p11` | [and_loop_p11](compiler-aeneas-proof/MirAllocAndLoopP11.lean#L1075)（第 1075 行） | 源码签名/定理陈述见链接 |
| `alloc_std_chain` | [alloc_std_chain](compiler-aeneas-proof/MirAllocStdChainAllocG.lean#L339)（第 339 行） | 源码签名/定理陈述见链接 |
| `dealloc_std_chain` | [dealloc_std_chain](compiler-aeneas-proof/MirAllocStdChainAllocG.lean#L211)（第 211 行） | 源码签名/定理陈述见链接 |
| `rdl_alloc_malloc_std_chain` | [rdl_alloc_malloc_std_chain](compiler-aeneas-proof/MirAllocStdChainRdl.lean#L433)（第 433 行） | 源码签名/定理陈述见链接 |
| `rdl_alloc_posix_memalign_std_chain` | [rdl_alloc_posix_memalign_std_chain](compiler-aeneas-proof/MirAllocStdChainPm.lean#L470)（第 470 行） | 源码签名/定理陈述见链接 |
| `handle_alloc_error_std_chain` | [handle_alloc_error_std_chain](compiler-aeneas-proof/MirAllocStdChainBasic.lean#L569)（第 569 行） | 源码签名/定理陈述见链接 |
| `process_abort_std_chain` | [process_abort_std_chain](compiler-aeneas-proof/MirAllocStdChainBasic.lean#L588)（第 588 行） | 源码签名/定理陈述见链接 |
| `std_model_alloc_chain` | [std_model_alloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L108)（第 108 行） | 非空模型下 `alloc` 沿 std 链到 extern 7/10（燃料 9，含 `calls` 轨迹） |
| `std_model_dealloc_chain` | [std_model_dealloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L118)（第 118 行） | 源码签名/定理陈述见链接 |
| `std_model_rdl_alloc_malloc_chain` | [std_model_rdl_alloc_malloc_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L125)（第 125 行） | 源码签名/定理陈述见链接 |
| `std_model_rdl_alloc_posix_memalign_chain` | [std_model_rdl_alloc_posix_memalign_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L137)（第 137 行） | 源码签名/定理陈述见链接 |
| `std_model_rdl_dealloc_free_chain` | [std_model_rdl_dealloc_free_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L151)（第 151 行） | 源码签名/定理陈述见链接 |
| `std_model_handle_alloc_error_chain` | [std_model_handle_alloc_error_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L156)（第 156 行） | 源码签名/定理陈述见链接 |
| `std_model_process_abort_chain` | [std_model_process_abort_chain](compiler-aeneas-proof/MirAllocStdChainModel.lean#L162)（第 162 行） | 非空模型下 `abort` 沿 std 链到 extern 31 `.extDiv`（燃料 6） |
| `bumpAllocContract` | [bumpAllocContract](compiler-aeneas-proof/MirAllocContract.lean#L54)（第 54 行） | 抽象 bump `mallocBlock`/`freeBlock` 满足 `AllocContract` |
| `repl_evalFn_allzero` | [repl_evalFn_allzero](compiler-aeneas-proof/MirAllocReplTop.lean#L547)（第 547 行） | `repl` 全零分支跨函数函数体定理与 `ReplPostZero` |
| `repl_evalFn_nz` | [repl_evalFn_nz](compiler-aeneas-proof/MirAllocReplTop.lean#L577)（第 577 行） | `repl` 非零分支跨函数函数体定理与 `ReplPostNz` |

### 5. R30 后仍保留的诚实开放边界（未闭合部分绝不冒充完成）

- `or_assign`（`OR_FN` / `FID_OR`）的普适 `∀` 正常路径循环不变量与正常 `Ok` 端到端定理本轮仍未证明（用户在 R30 明确选择“先把 `and_assign` 彻底证透”，`or_assign` 留待下一轮）；R29 的 128 例内核 `by decide` 语料（含 `or_assign` 语料）保持原样、仍然有效，但只是有限语料而非普适 `∀` 定理。`replace_unknowns` 的普适 `∀` 正常路径端到端定理本轮同样未声称。
- `and_assign` 普适定理针对形状匹配的正常 `Ok` 路径：显式假设 `c.isOr = false`（`and_assign` 而非 `or_assign`）与 `c.bitLen1 = c.bitLen2`，以及 `InitFitOk` 静态内存区间不重叠布局、`bitLen < 2^64`、`ones.length ≤ MAX_CAP_U64 = 1152921504606846975`（即真实 MIR `Vec::with_capacity` 容量上界 `assume` 检查对应的常数）、`ones1.length ≤ ones2.length`、`algTag < 3`（`match alg` 三个分支）、`unk = some ws` 时的 `ones1.length ≤ ws.length` 与 `ws.length < 2^64`。形状不匹配（`ShapeError`）路径沿用 R29 已证的 `shape-error` 状态不变结果，不在本轮 `and_assign_forall_*` 定理结论中。
- Track B 的 extern FFI 符号本身（`__rust_alloc`、`__rust_dealloc`、`__rust_no_alloc_shim_is_unstable_v2`、`__rust_alloc_error_handler`、`malloc`、`free`、`abort`、`posix_memalign`）及其下方 OS / libc / compiler-builtins 实现未从源码证明。`kExt` 边界在解释器中显式调用参数 `cfg.ffi`；具体模型 `stdOsFFI` 是纯函数式 bump/记账抽象（`SState` 上的 `nextPtr`/`live`/`allocLog`/`freeLog`/`calls` 与 `posix_memalign` 的 `outA` 指针写入；`7` 固定返回 `u 1`；`26` 只过滤 `live` 不追加 `freeLog`；除 `44` 写 `outA` 外不更新 `mem` 字内容、不写 `.undef`；`22`/`31` 返回 `.cDiv`），不是 OS 分配器实现的字节级模型。
- Track B 的 `StdChain.sevalFn`（`MirAlloc.StdChain` 命名空间，状态为 `SState`、值为 `SVal`、程序为 `S_PROG`）与 Track A / R29 的 `MirAlloc.evalBlocks`（`MState`、`MVal`、`PROG`）是两套不同的显式解释器。本轮在 `AllocContract`（`bumpAllocContract` 及 11 个契约参数化引理）与共享字段记账规格（`stdOsFFI_alloc10_bump_contract_spec`、`stdOsFFI_dealloc20_free_contract_spec`）层面桥接两者，但未证明 `SState` 与 `MState` 之间的完整模拟等价定理，也未把 `stdOsFFI` 替换进 `and_assign` 的 `MirAlloc` `ctRustAlloc`/`ctNoAllocShim` 执行中。Track A 的 `and_assign` 证明直接依据 `MirAlloc` 自己的 `evalNonFnCall_rustAlloc8` 与 `repl_evalFn_*` 定理。
- `S_PROG` 中 11 个 `kPure` 槽位里，`pureLeaf` 只对 8 个（`11, 35, 43, 45, 46, 54, 55, 104`）给出按源码语义写的显式模型，对另外 3 个（`38, 39, 51`，格式化/非展开 panic/alignment 辅助叶）返回 `none`（若被调用会落到 `.ub 900003`）；这 3 个不在任何已证链路径上（已证链在全部 `f ≥ 燃料下界` 下给出确定的 `.ok` 或 `.extDiv` 结果）。`cfg.dynCall` 在 `stdOsConfig` 中建模为 `.cDiv`，同样不在已证链路径上。
- Track B 链定理显式假设 `cfg.ubChecks = false`（release std 分支选择；原始 LLBC 构建配置 `runtime_checks.ub_checks` 为 `true`，解释器在 `UbChecks` 分支读取 `cfg.ubChecks`）以及目标参数（`stdOsConfig` 取 x86_64 Linux 的 `minAlign = 16`、`sizeOfUsize = 8`，目标三元组 `x86_64-unknown-linux-gnu`、`target_pointer_size = 8`）。各链定理显式携带 `al ≤ cfg.minAlign`/`al ≤ size`/`¬ (al ≤ cfg.minAlign)` 等路径条件与 FFI 假设；`handle_alloc_error`/`abort` 链结论是外部不返回发散结果 `.extDiv 22`/`.extDiv 31`（配合 `.cDiv` FFI 发散假设），不是 `.ok` 返回。
- 全部等价与后条件仍在各自显式片段语义内（`MirAlloc.evalBlocks` 与 `StdChain.sevalFn`），不证明 Charon/Aeneas 翻译器可靠性、rustc MIR 内联器正确性，也不证明与官方 Miri/rustc 操作语义的完整等价；Lean 内未嵌入 Rust 借用/栈式树借用（SB/TB）所有权来源（provenance）模型（R29 的 Miri 运行为外部测试输入上的动态实证）。未改源码经 Charon → Aeneas 直接推回 `and_assign`/`or_assign` 本身的限制沿用 R29 状态、本轮未解决。

## 5. 假设与未证明缺口清单

### A. 本轮接口/证明直接依赖的假设

- **A1 `PackedTriVecInterface`**：使用 `interface_packed_correct` / `interface_heap_invariants` 前必须满足第 3 节五个字段。`interface_heap_disjoint` 只是把接口中的 `disjoint` 字段转到 `HeapVec.Disjoint`；它不是对任意无前提输入自动产生该字段。
- **A2 组合构造/修改的起点**：若从 `HeapVec` 构造器开始并使用已建模修改操作，构造器建立 `WellFormed ∧ TailZero ∧ Disjoint`，修改器的 `*_preserves_all` 保持这三项。该组合仍停留在 `TritFormal.HeapVec` 模型；接入 Aeneas 局部模型还需要第 3 节接口前提。
- **A3 `try_from_binary`/`from_binary` 错误路径**：`try_from_binary` 对 `.ok h` 证明三项不变式，错误是 `Except` 值；`from_binary` 的 panic 包装以 `ConstructOutcome.panicked` 抽象，未建模 unwind/abort 运行时。
- **A4 文档模型对应**：第 4 节表格中的“Rust 操作 ↔ HeapVec 模型”是人工功能模型对应（按 `bulk.rs` 控制流/掩码定义），不是自动化翻译正确性证明。
- **A5 `&mut self` 写回时序模型**：`MutOutcome`/`HeapOp` 只刻画“成功写回、失败/panic 不写回、顺序短路”的纯函数语义；不包含 Rust 借用/别名/Stacked Borrows、`Vec` 容量与重分配或 unwind 运行时。
- **A6 试点中的具体 std 模型**：4.6 节的 `try_from_binary_refines` 依赖 `ExtractBulkConcrete.lean` 中手写的 `vecTruncate`、`sliceLastMut` 替换 `alloc.vec.Vec.truncate`、`core.slice.Slice.last_mut` 两条 Aeneas 外部公理。该结论只说明“替换公理后的提取模型”与 `heapTryFromBinary` 一致，不证明这两个具体定义与真实 Rust 标准库实现等价，也不覆盖其他标准库操作。`try_from_binary` 无 `&mut self`，故不涉及 `MutOutcome`/`mut*` 封装。
- **A7 `from_bools` 试点依赖的 Aeneas std 定义**：4.7 节的 `from_bools_refines` 证明的是 `ExtractBulkConcrete` 中 Aeneas 具体 std 定义（`from_elem_global`、`Slice.iter`、`Iterator.enumerate`/`IteratorEnumerate.next`、`Vec.index_mut`、`CloneU64` 等）在 `from_bools` 路径上的具体行为；不证明这些 Aeneas 标准库模型与真实 Rust `core`/`alloc` 实现等价。`from_bools` 提取函数不可失败且恒返回 `ok v`，无错误/panic 分支，也无 `&mut self`，故不涉及 panic 包装或 `MutOutcome`/`mut*` 封装。
- **A8 `from_ternary` 试点依赖的具体 std 模型**：4.8 节的 `from_ternary_refines` 依赖 `ExtractBulkTernaryConcrete.lean` 中手写的 `optionGetOrInsertWith` 替换 `core.option.Option.get_or_insert_with` 外部公理，并依赖 Aeneas 具体的 `from_elem_global`、`Slice.iter`、`Iterator.enumerate`/`IteratorEnumerate.next`、`Vec.index_mut`、`CloneU64` 等定义。该结论只说明“替换公理后的提取模型”与 `heapFromTernary` 一致，不证明这些具体定义与真实 Rust 标准库实现等价。`from_ternary` 不可失败且恒返回 `ok v`，无错误/panic 分支，也无 `&mut self`，故不涉及 panic 包装或 `MutOutcome`/`mut*` 封装。
- **A9 `set`/`try_set` 试点依赖的具体 std 模型与 `SetLocalInv`**：4.9 节依赖 `ExtractBulkSetConcrete.lean` 中手写的 `optionGetOrInsertWith`、`resultUnwrapOrElse`、`sliceIterAllModel` 替换 `Option.get_or_insert_with`、`Result.unwrap_or_else`、slice `Iter::all` 三条外部公理；不证明这些具体模型及 Aeneas std 定义与真实 Rust 标准库实现等价。界内 `setAt`/`trySet`/`mutTrySet`/`mutSet` 对应需要 `SetLocalInv self`（`ones` 字数公式与 `unknowns` 等长前提）；`fail .panic`/`.panicked` 是抽象结果，不建模真实 panic 格式化、unwind/abort；`&mut self` 一致性只针对纯函数 `MutOutcome` 写回模型。
- **A10 `not` 试点依赖的具体 std/兼容适配器模型与 `NotLocalInv`**：4.10 节依赖 `ExtractBulkNotConcrete.lean` 中手写的 `optionAsRef`、`optionMapOr`，以及`enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 兼容适配器；原始 `not` 提取因 `IteratorMut`/`IteratorEnumerate` 与当前 prelude 的签名不兼容而不能直接类型检查。该结论只说明“修复后的具体副本 + 手写适配器”与 `HeapVec.not`/`mutNot` 一致，不证明这些适配器与 Aeneas 原生成语义或真实 Rust `core`/`alloc` 实现等价；界内对应需要 `NotLocalInv self`（`ones` 字数公式与 `unknowns` 等长前提）；`&mut self` 一致性只针对纯函数 `MutOutcome`/`mutNot` 写回模型。
- **A11 `and_assign`/`or_assign` 试点依赖的具体 std 模型、夹具改写与 `AssignLocalInv`**：4.11 节依赖 `ExtractBulkAssignConcrete.lean` 中手写的 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel`，以及已移除未使用 `Iterator.all.default` 声明后的具体副本；夹具为可翻译性把 `bulk.rs` 的 `let (o,x) = match alg` 改写为等价的逐分支赋值。该结论只说明“具体副本 + 该夹具”与 `HeapVec.andAssign`/`orAssign`、`mutAndAssign`/`mutOrAssign` 一致，不证明手写模型或 Aeneas std 定义与真实 Rust `core`/`alloc` 实现等价，也不证明夹具改写保持翻译语义；等长对应需要 `AssignLocalInv self` 与 `AssignLocalInv other`（`ones` 字数公式与 `unknowns` 等长前提）；`&mut self` 一致性只针对纯函数 `MutOutcome` 写回模型。
- **A12 `replace_unknowns` 试点依赖的具体 std 模型与测试夹具调整**：4.12 节依赖 `ExtractBulkReplaceConcrete.lean` 中以手写 `sliceIterAllAux`/`sliceIterAllModel` 替换 slice `Iter::all` 公理；夹具仅将 `bulk.rs` 的私有 `replace_unknowns` 提升为 `pub`，不改变方法体。该结论只说明“替换公理后的提取模型”与既有纯函数 `HeapVec.replaceUnknownsHeap` 一致，不证明手写模型或 Aeneas std 定义与真实 Rust `core`/`alloc` 实现等价，也不证明 Aeneas/Charon 翻译语义；`replace_unknowns` 无错误/panic 分支，`&mut self` 写回仅由纯函数 `replaceUnknownsHeap` 模型表示。

- **A13 读取/查询试点依赖的具体 std 模型、夹具占位与 `ReadLocalInv`/`TailZero`**：4.13 节依赖 `ExtractBulkQueryConcrete.lean` 中手写的 `optionAsRef`/`optionMapOr`/`optionIsNoneOr`/`resultUnwrapOrElse`/`sliceIterAllAux`/`sliceIterAllModel`/`vecTruncate`/`sliceLastMut`，夹具的 `TriVecError::Display` 仅为占位字符串；该结论只说明替换公理后的提取模型与 `HeapVec.get`/`Packed.tryGet`/`tryWord`/`isBinaryB`/`toBools`/`heapTryFromBinary`/`heapFromBinary` 一致，不证明手写模型、占位 Display 或 Aeneas std 定义与真实 Rust `core`/`alloc` 实现等价。读取成功对应需要 `ReadLocalInv self`（`ones` 字数公式、`unknowns` 等长与有效位 `toPacked.WellFormed` 互斥）；`try_word`/`is_binary`/`to_bools` 另需 `(convQueryTriVec self).TailZero` 以对齐物理 padding；`get`/`from_binary` 的 panic 以抽象 `fail .panic`/`.panicked` 表示，其中 `from_binary_refines` 的 panic 分支精确到 `.planeTooSmall len.val (wordCount len.val) ones.val.length`；`read_inv_of_heap_invariants` 证明 `ReadLocalInv self` 可由 `(convQueryTriVec self).WellFormed`、`Disjoint`、`TailZero` 推导。不建模真实格式化文本、unwind/abort 或运行时。
- **A14 共享辅助模块整理**：4.14 节把掩码/向量/范围/字视图/通用 slice `Iter::all` 归纳合并到 `ExtractBulkShared.lean`；各具体模型相关的 Option/Result/闭包包装仍保留在各自模块，且旧试点语义证明内容不变（仅去重并改为 open 共享模块）。整理后的旧试点与 query 试点均在独立检查目录重新编译并通过 `#print axioms` 审计，但不改变 A6–A13 的模型等价性与翻译语义边界。
- **A15 计数/平凡读取试点依赖的 `count_ones`/Option 模型、夹具循环改写与溢出界**：4.15 节依赖 `ExtractBulkCountConcrete.lean` 中手写的 `popcount64`/`count_ones` 与 `optionAsRef`，夹具把原 `planes.iter().map(count_ones).sum()` 改写为等价索引循环；该结论只说明替换公理、改写循环后的提取模型与 `HeapVec.countUnknowns`/`Packed.countUnknowns` 一致，不证明 `popcount64` 与硬件 intrinsic、Option/Vec 模型或夹具改写与真实 Rust `core`/`alloc` 实现等价。`count_unknowns_refines` 直接界版本需要 `(convCountTriVec self).countUnknowns ≤ Usize.max`；`count_unknowns_refines_of_wellFormed` / `count_unknowns_refines_packed_of_wellFormed` 将其归结为 `WellFormed` + `len.val + 63 ≤ Usize.max`（packed 版本另需 `TailZero`）；`len`/`is_empty`/`words` 无前提、无错误/panic 分支。
- **A16 读取入口/平面访问器试点依赖的 `Vec.as_slice` 夹具适配与 Option/Result 模型**：4.16 节夹具把 `Option::as_deref` 改写为 `match` + `Vec::as_slice` 以避开 Aeneas 通用 `DerefVec` 隐式参数不兼容；该结论只说明替换 4 条外部公理（`Option.as_ref`/`map_or`、`Result.unwrap_or_else`、`Vec.as_slice := ok (Vec.deref v)`）后的具体副本与 `HeapVec` 切片/字视图及 `tryWord` 模型一致，不证明夹具改写、Option/Vec 模型、占位 Display 或 Aeneas std 定义与真实 Rust `core`/`alloc` 实现等价。`reader_ones_refines`/`reader_unknowns_refines` 无前提；`reader_try_word_refines`/`reader_word_lt` 需 `ReaderLocalInv` 与 `TailZero`；`reader_word_ge_panic` 需 `ReaderLocalInv` 且为抽象 `fail .panic`。
- **A17 查询前提包装与组合定理的桥接前提**：4.17 节把查询读取精化包装为直接接受 `InvHeap (convQueryTriVec self)` 或 `InvHeap h + convQueryTriVec self = h` 的形式，并用既有 `*_preserves_all`/构造器不变式给出修改/构造后读取组合定理；这些组合定理仍依赖显式桥接等式 `convQueryTriVec self = modified_heap`（只读夹具不提供本地修改构造器），不改变 A13/A15 的手写 std 模型与翻译语义边界。
- **A18 本地修改后读取组合的前提**：4.18 节的 `replace_unknowns_refines`/`invHeap_after_replace_unknowns`/`*_after_replace_unknowns` 只覆盖真实 `bulk.rs` 修改 `replace_unknowns`，前提为 `InvHeap` 及平面长度/尾零/互斥条件；`try_set`/`not` 因独立 concrete 类型与 `TriVecError` discriminant 未合并，组合定理不外推它们；仍不建模 Rust 借用/别名或完整编译链。
- **A19 研究级局部探针的边界**：4.19 节的 `ExtractPackedPackageConcrete`/`ExtractPackedPackageProof` 通过把包依赖的 `TriVec` 替换为 `extract_local.TriVec` 结构代理来消除包模型 5 条公理，并复用 `ExtractLocalProof`/`ExtractPackedProof` 证明 `entry_correct`；这不证明真实 `trit-core` 依赖实现、包夹具翻译语义或 Vec 内存/借用语义。`ResearchVecMemoryProbe` 是独立平坦堆与三状态权限探针；`ResearchVecRelationProbe` 已把其与 Aeneas `alloc.vec.Vec` 的 deref/index/push/index_mut/deref_mut 及 concrete `extract_bulk_query` 的 truncate/last_mut 夹具模型建立局部表示关系，但 `repr_truncate`/`repr_last_mut` 对应的 `vecTruncate`/`sliceLastMut` 仍是夹具模型而非真实 `alloc`/`core` 实现等价。`ResearchBorrowProvenanceProbe` 只是简化 LIFO 借用栈 + 确定性 allocator/provenance 模型，不是完整 Stacked Borrows/Tree Borrows。包依赖方向新增从真实 `trit-core` 选择性提取的 `TriVec`/访问器模型与 `ExtractPackedRealProof.entry_correct` 桥接，但未证明 Charon/Aeneas 翻译语义、三条 std 具体模型与真实 `core`/`alloc` 等价、整个 crate/其他操作、ABI/布局/allocator 或机器执行；Aeneas/Charon 翻译语义与完整编译链仍未证明。十七续补充：`ResearchStackedBorrowsProbe` 是 Stacked Borrows 风格局部栈模型而非完整 Stacked Borrows/Tree Borrows；`ExtractPackedRealOpsProof` 只桥接真实 `len`/`is_empty`/`words`，不改变翻译语义、std 实现等价、其余操作或机器执行边界。十八续补充：`ExtractPackedRealTryGetProof` 仅桥接真实 `try_get`，且需移除 concrete 判别元数据属性以避免与 query concrete 的根实例名冲突；翻译语义、std 等价与其余操作/机器语义仍开放。十九续补充：真实 `try_from_binary`/`replace_unknowns` 已标准公理精化；真实 `from_binary`/`get` 的闭包相关定理在公理审计中显式包含 `Display.fmt` 外部函数常量；`try_set` 仅越界；`assign` 部分 `sorry` 文件不用于证明，`not` 原始 `EXIT=1`。二十续更新（覆盖十九续对应边界）：`from_binary`/`get` 经 `&T` Display 委托具体化后所有主定理审计仅标准三公理；真实 `try_set`/`set`（源未改）与 `not`（源未改但用 Lean `IterMut` 兼容适配器）已精化；`and_assign`/`or_assign` 在最小改写副本上精化；`from_bools`/`from_ternary`（源未改）已精化。翻译语义、std 模型与真实 `core`/`alloc` 等价及完整编译链边界不变。 二十一续补充：`is_binary`/`to_bools`/`try_word`/`word`（源 `src/` 逐字节未改）与 `count_unknowns`（`count_unknowns` 最小循环改写副本）已完成真实 crate 本地模型精化，审计仅标准三公理；至此 `bulk.rs` 21 个公开方法（18 个源未改、3 个最小改写副本）加私有 `replace_unknowns` 均有提取模型级精化。另给出纯表达式/列表模型层的改写等价定理（`CountRewriteEquiv`/`AssignBlockRewriteEquiv`），不构成 Rust/MIR 语义等价或 `IterMut` 适配器等价证明。翻译语义、std 模型与真实 `core`/`alloc` 等价、完整借用/分配器与完整编译链边界不变。 二十二续补充：新增 `StdRichFmtProofs`（手写 std 模型性质与纯归纳 `popcount64=BitVec.cpop` 桥接、调用 `fmt` 并解码真实字节码的平行富 `ByteArray` fmt 模型）、`IterMutAdapterModelProofs`（逐字适配器性质 + 单 loan 状态机契约与对应）、`BorrowTreeAllocLayoutProofs`（局部借用树/抽象分配器 provenance/`repr(C)` 布局模型）三组机器证明与 19.3M 原生差分、借用检查、LLVM/MIR 证据；均不改变端到端开放结论，且实测纠正 std `IterMut` 可同时持有多个不相交 `&mut` 项（单 loan 模型仅限 lending/`for` 体作用域契约）。 二十三续补充：新增 `VerbatimCoreFmtSubstProof` 在 `VerbatimSubst` 命名空间以具体 `ByteArray` `Formatter` 对 18 段逐字 Aeneas 函数体做 namespace 替换 elaboration（0 `axiom`、32 项审计标准公理），证明逐字体格式化出精确字节并桥接 concrete 精化；另增 `MirFragmentRewriteEquiv` 与 `LlvmFragmentSemanticsProofs` 在各自显式片段解释器内的等价定理。以上均不证明 Charon/Aeneas 翻译器可靠性，也未替换 prelude 包或证明官方 LLVM/rustc MIR 语义等价。

### B. 未完成的端到端证明（仍不能声称已证）

- **B1 Rust → TritFormal HeapVec 模型精化（十个夹具试点与真实 `bulk.rs` 全部 21+1 方法的提取模型均有精化；源码到模型的端到端仍未完成）**：2026-12-23/24 用隔离 Charon/Aeneas 对 `try_from_binary`/`from_bools`、`from_ternary`、`try_set`/`set`、`not`、`and_assign`/`or_assign`、`replace_unknowns`、读取/查询组（`try_get`/`get`/`try_word`/`is_binary`/`to_bools`/`from_binary`）、计数/平凡读取组（`len`/`is_empty`/`words`/`count_unknowns`）以及读取入口组（`ones`/`unknowns`/`word`）分别建立简化夹具和探测提取（[compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean)、[compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean)、[compiler-bulk-set-aeneas-probe.lean](compiler-bulk-set-aeneas-probe.lean)、[compiler-bulk-not-aeneas-probe.lean](compiler-bulk-not-aeneas-probe.lean)、[compiler-bulk-assign-aeneas-probe.lean](compiler-bulk-assign-aeneas-probe.lean)、[compiler-bulk-replace-aeneas-probe.lean](compiler-bulk-replace-aeneas-probe.lean) 及对应日志/夹具），原始模型分别残留 2 条、1 条、3 条、2 条、4 条、1 条外部公理；`not` 原始模型还因 `IteratorMut` 与 prelude 的 `Iterator.next` 签名不兼容而类型检查失败（[日志](compiler-bulk-not-raw-typecheck.log)）；`and_assign`/`or_assign` 夹具为可翻译性将 `let (o,x) = match alg` 改写为等价逐分支赋值；`replace_unknowns` 夹具仅把私有方法提升为 `pub`。4.6 节对 `try_from_binary` 用 `vecTruncate`/`sliceLastMut` 替换并对上 `heapTryFromBinary`/`heapFromBinary`；4.7 节对 `from_bools` 对上 `heapFromBools`；4.8 节对 `from_ternary` 用 `optionGetOrInsertWith` 替换并对上 `heapFromTernary`；4.9 节对 `try_set`/`set` 用 `optionGetOrInsertWith`/`resultUnwrapOrElse`/`sliceIterAllModel` 替换并对上 `setAt`/`trySet`/`mutTrySet`/`mutSet`；4.10 节对 `not` 用 `optionAsRef`/`optionMapOr` 替换并对上 `HeapVec.not`/`mutNot`，同时移除不合法 `IteratorMut` impl 并改用手写 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 兼容适配器；4.11 节对 `and_assign`/`or_assign` 移除未使用 `Iterator.all.default` 并用 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 替换，对上 `HeapVec.andAssign`/`orAssign`、`mutAndAssign`/`mutOrAssign`；4.12 节对 `replace_unknowns` 用 `sliceIterAllAux`/`sliceIterAllModel` 替换，对上 `HeapVec.replaceUnknownsHeap`；4.13 节对 query 夹具的 8 条外部公理（未使用 `Iterator.all.default` 删除，其余 7 条以手写 Option/Result/slice-Iter/truncate/last_mut 模型替换）建立 `try_get`/`get`、`try_word`、`is_binary`/`to_bools`、`try_from_binary`/`from_binary` 的机械化对应，requires `ReadLocalInv` 与所需 `TailZero`；4.15 节对 count 夹具的 2 条外部公理（`count_ones`、`Option.as_ref`）建立 `len`/`is_empty`/`words`/`count_unknowns` 的机械化对应（`count_unknowns` 有显式溢出界，索引循环为夹具适配）；4.16 节对 readers 夹具的 4 条外部公理（`Option.as_ref`/`map_or`、`Result.unwrap_or_else`、`Vec.as_slice`；夹具将 `as_deref` 改写为 `match` + `as_slice`）建立 `ones`/`unknowns`/`try_word`/`word` 的机械化对应（原始模型类型检查 exit 0）；4.18 节在 query 夹具补上 `replace_unknowns` 并建立同 `self1` 的修改后读取组合。其余 `TriVec` 操作（如 `packed`/`entry` 等）仍没有这种机械化精化，完整 `bulk.rs`（以及 crate 级源码）也未覆盖；所有手写 std 模型、兼容适配器、夹具改写及 Aeneas std 定义本身均未与真实 Rust std 实现建立精化关系。Aeneas 本身没有提供 Rust→Lean 翻译可靠性证明，因此真实 `bulk.rs` Rust 源码到 `HeapVec` 的端到端机械化精化仍未完成。二十续补充：在简化夹具试点之外，现已对来自本地 `trit-core` crate 提取的类型增加真实提取精化（`try_set`/`set`/`not`/`try_from_binary`/`from_binary`/`get`/`try_get`/`replace_unknowns`/`from_bools`/`from_ternary` 及最小改写副本上的 `and_assign`/`or_assign`）；其中 `assign` 有显式源码夹具改写、`not` 有 Lean `IterMut` 适配器、std 具体模型未与真实实现等价，且仍无翻译可靠性证明，故真实源码端到端精化仍未完成。 二十一续补充：再完成未改源的 `is_binary`/`to_bools`/`try_word`/`word`（及本地 `try_get`/`get`）与最小循环改写副本上的 `count_unknowns` 精化后，`bulk.rs` 全部 21 个公开方法（18 个源未改、3 个最小源码改写副本）及私有 `replace_unknowns` 均有真实 crate 提取模型精化定理，主定理审计仅标准三公理。但这仍是 concrete std 模型替换、`Display` 委托/fmt `Unit` 抽象、`IterMut` 适配器和 3 处源码改写后的模型级覆盖；Rust/MIR 翻译可靠性、源码级改写等价与 `IterMut` 适配器等价均未证明。 二十三续补充：`MirFragmentRewriteEquiv` 在显式无 fuel `MCode` 解释器中证 `and_assign`/`or_assign` 循环体位级公式在原汇合块与逐分支写回 CFG 下任意 `n` 步等价；`VerbatimCoreFmtSubstProof` 把 `word`/`get` 等逐字函数体在具体 `core.fmt` 下 elaboration 并迁移精化。但 MIR 程序为标量化循环体抽象而非真实 rustc MIR AST（未模拟 `zip`/`map`/`sum` 迭代器闭包），`IterMut` 适配器真实 Rust 语义等价仍未证。 二十四续补充：`CountIteratorMirEquiv` 在统一预算化 MIR 片段解释器 `CountMir.evalBlocks` 内，对对应真实 rustc 发射 MIR（块标签与非 `Storage` 语句数经程序核验）的未改 `map_or`/`Iter::fold`/`map_fold`/`Sum`/`ctpop` 迭代器闭包链与改写 `while` 10 块循环，证明了所有满足 `len ≤ 2^60-1` 输入下结果相等并桥到精确 `Nat` popcount 和（26 项审计仅标准公理）。等价仍属 `evalBlocks` 片段语义而非官方 MIR/Miri 语义，`and_assign`/`or_assign` 闭包 MIR 等价与未改源 Charon 提取推回仍未完成。 二十五续补充：新增形式 `.mir` 解析器（`MirTokenParser`/`MirAsciiParser`），对 rustc MIR 内联器展开后的真实 `count_unknowns` `.mir` 文本给出内核 `by decide` 解析定理（`parse_mir_lines_u_ok`/`parse_mir_lines_r_ok`，公理仅 `propext`），并在显式字节地址指针/`mem` 与四态 `Outcome` 解释器 `MirFull.evalBlocks` 上证明解析后 AST 在非溢出输入下结果相等且等于精确 `Nat` popcount 和、改写 `FR` 无条件满足 `% 2^64` 模和（无需 `sum < 2^64`）；同时证明真实 `Sum` 溢出时 `AddWithOverflow`+`assert` 走 `.panicked` 而改写回绕 `Add` 回绕（两者溢出情形不等价）。仍为本文片段解释器语义，未证官方 Miri 等价或 rustc 内联器可靠性。 二十六续补充：用逐行小 `String` 内核 `by decide`（497 个逐行定理）证明 `parseMirStringLines`（`String` 行经 `s.toList.map Char.toNat` 进入已证 `parseMirLinesC`）在 `.mir` 逐行文本上解析结果等于 `FU`/`FR`，直接给出 `String` 解析后的等价/精确 `Nat` 和/无条件模和定理（583 项审计含 R26 34 项全 ⊆ 标准公理，0 `sorryAx`）。等价仍为 `MirFull.evalBlocks` 片段语义；`parseMirStringLines` 输入为 `List String` 行列表（行切分未做内核 `String` 切分函数证明）。 二十七续补充：把 R27 `List String` 逐行桥的「外部切行」缺口进一步闭合为单整段 `String` 入口 `parseMirWholeString`（内部 `splitCodesNL` 切行，普适符号定理 `splitCodesNL_flattenWithNl`/`parseMirWholeString_join_generic` 证明切行正确），`parse_mir_whole_u_ok`/`r_ok` 与 `whole_string_mir_*` 直接作用在单整段 `String` 参数上；`not` 侧也给出单整段 `String` 解析到 `NOT_FN` 的内核定理。等价仍在 `MirFull.evalBlocks` 片段语义内，不含 Charon/Aeneas 或 rustc 内联器可靠性证明。 二十八续补充：新增 `MirAlloc` 解析器的单整段 `String` 内部切行入口 `parseMirAllocWholeString` 及普适符号引理 `parseMirAllocWholeString_join_generic`，对真实 `and_assign`/`or_assign`（1546 行）与内联 `replace_unknowns`（274 行）证明 `parse_mir_alloc_*_whole_string_ok`；并用纯 `congrArg`/`Eq.trans` 与 `rw [evalParsedFromWhole_eq]` 把 128 用例和形状错误定理桥接到三函数整段 `String` 解析出的 `PROG`，全程避免对大 `String` 归约整段解析器。
- **B2 Aeneas 翻译语义**：没有证明 Charon/Aeneas 的 Rust→Lean 翻译保持语义；`ExtractLocalConcrete.lean`、`ExtractBulkConcrete.lean`、`ExtractBulkTernaryConcrete.lean`、`ExtractBulkSetConcrete.lean`、`ExtractBulkNotConcrete.lean`、`ExtractBulkAssignConcrete.lean`、`ExtractBulkReplaceConcrete.lean`、`ExtractBulkQueryConcrete.lean`、`ExtractBulkCountConcrete.lean`、`ExtractBulkReadersConcrete.lean` 都是对生成模型外部公理的手工具体化副本；`ExtractBulkNotConcrete` 还额外移除了不合法 `IteratorMut` impl 并加入手写 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 兼容适配器；`ExtractBulkAssignConcrete` 移除了未使用的 `Iterator.all.default` 声明并替换了 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel`；`ExtractBulkReplaceConcrete` 以 `sliceIterAllAux`/`sliceIterAllModel` 替换 slice `Iter::all`；`ExtractBulkQueryConcrete` 删除未使用 `Iterator.all.default` 并以上述 7 个手写 helper 替换其余外部公理（含 `TriVecError` Display 占位夹具）；`ExtractBulkReadersConcrete` 替换 4 条 Option/Result/`Vec.as_slice` 公理（夹具以 `match` + `Vec::as_slice` 改写 `as_deref`）；`ExtractBulkQueryConcrete` 也包含 query 夹具新增的 `replace_unknowns`。随后的 `ExtractBulkProof`/`ExtractBulkFromBools`/`ExtractBulkFromTernary`/`ExtractBulkFromSet`/`ExtractBulkFromNot`/`ExtractBulkFromAssign`/`ExtractBulkFromReplace`/`ExtractBulkQuery*`/`ExtractBulkFromQuery`/`ExtractBulkQueryCorollaries`/`ExtractBulkQueryReplace`/`ExtractBulkQueryMutRead`/`ExtractBulkCount*`/`ExtractBulkFromCount`/`ExtractBulkReadersConcrete`/`ExtractBulkFromReaders` 在这些具体副本上证明与 `HeapVec`/`Packed` 模型一致；其中旧 proof 模块与 query 模块因各自 concrete 定义 `TriVecError` discriminant 而在独立 Lean 进程中验证。
- **B3 Aeneas 局部模型 ↔ HeapVec 模型**：`localToHeapVec` 及接口字段转移（含 `Disjoint`）已证；`packed`/`entry` 以及 4.6 节的 `try_from_binary`、4.7 节的 `from_bools`、4.8 节的 `from_ternary`、4.9 节的 `try_set`/`set`、4.10 节的 `not`、4.11 节的 `and_assign`/`or_assign`、4.12 节的 `replace_unknowns` 、4.13 节的读取/查询组（`try_get`/`get`、`try_word`、`is_binary`/`to_bools`、`try_from_binary`/`from_binary`）以及 4.15 节的计数/平凡读取组（`len`/`is_empty`/`words`/`count_unknowns`）、4.16 节的读取入口组（`ones`/`unknowns`/`try_word`/`word`）以及 4.17 节的查询包装/组合定理以及 4.18 节的 query `replace_unknowns` + 同 `self1` 读取组合已完成局部检查副本到 `HeapVec`/`Packed`/`MutOutcome` 或 `replaceUnknownsHeap` 模型的对应。其余 `TriVec` 操作（如 `packed`/`entry` 等）尚未提取并机械化到该局部模型，也没有它们对应的 `extracted op` ↔ `HeapVec`/`mut*` 精化定理；三个构造器不适用 `mut*` 封装，`set`/`try_set`、`not` 与 `and_assign`/`or_assign` 仅对上纯函数 `MutOutcome`/`mutTrySet`/`mutSet`/`mutNot`/`mutAndAssign`/`mutOrAssign` 写回模型；`replace_unknowns` 对上既有纯函数 `replaceUnknownsHeap` 状态更新。
- **B4 Vec/内存/借用**：`Vec<u64>`、`Option<Vec<u64>>` 被抽象为列表/结构；`vecTruncate` 只是列表 `take` 的具体模型，`from_bools`/`from_ternary`/`set`/`try_set` 路径中的 `Vec.index_mut` 也只在列表模型上证明读改写回；`not` 路径的 `IterMut` 兼容适配器只通过 `Slice.setAtNat` 在列表切片上写回，不建模迭代器/借用的真实内存语义；`and_assign`/`or_assign` 路径的 `Vec.with_capacity` 被抽象为空向量，`Vec.push`/`index_mut` 只在列表模型上证明追加/读改写回，不建模容量/扩容或真实分配行为；`replace_unknowns` 路径的 `Slice.iter` 与手写 `sliceIterAllAux` 只在列表模型上遍历判定全零；读取/查询路径的 `Vec.truncate`/`Slice.last_mut`/`Vec.push`/`Option`/`Result::unwrap_or_else` 及位读写 `queryBitWord` 也只在列表/字位模型上对应，不建模真实内存/别名/未定义行为。计数路径的 `count_ones`（`popcount64` 位计数模型）、`Option.as_ref` 及索引循环同样只在列表/字位模型上对应；`usize` 累加以显式溢出界前提处理，不建模真实内存/别名/未定义行为。读取入口路径的 `ones`/`unknowns` 返回 `Slice`/`Option Slice`，夹具以 `match` + `Vec.as_slice` 适配，`Vec.as_slice`/`Vec.deref` 通过列表模型对应，不建模真实内存/借用/别名。没有建模堆分配、容量/扩容、`push`/`truncate` 的实际内存行为、别名、借用栈/Stacked Borrows 或指针来源。`&mut self` 仅有纯函数写回时序模型（4.5），不等同于 Rust 借用检查器或机器内存语义。 4.19 节的 `ResearchVecMemoryProbe` 是独立平坦堆/容量/权限探针；`ResearchVecRelationProbe` 已把其与 Aeneas `alloc.vec.Vec Std.U64` 建立 deref/index/push/重分配/index_mut 写回/deref_mut 视图关系，并补上 concrete `extract_bulk_query` 的 `truncate` 与 `Slice.last_mut` 夹具模型关系；`ResearchBorrowProvenanceProbe` 增加了简化 LIFO 借用栈（顶层 tag/权限）+ 确定性 allocator/provenance 模型，证明 30 条局部性质；但 `vecTruncate`/`sliceLastMut` 不是真实 `alloc`/`core` 实现等价，借用栈不是完整 Stacked Borrows/Tree Borrows（无 retag/保护/两阶段借用/内部可变性/树形 reactivation/raw pointer provenance），也不对应真实 allocator 布局/ABI。十七续补充：`ResearchStackedBorrowsProbe` 进一步建模 `unique`/`sharedRW`/`sharedRO`/`disabled`、按 tag 查找、写禁用上层、`guarded` pop 与 `retag` 栈操作，证明 18 条局部性质；但仍不是完整 Stacked Borrows 或 Tree Borrows，未建模 `UnsafeCell`/两阶段借用/raw pointer/树形 reactivation 或真实 allocation/deallocation。 二十二续补充：4.21 新增父指针借用树局部模型（含树形重激活、`frozen` 兄弟失效、`reserved` 两阶段权限状态与 `cell` 内部可变标志的局部规则）与抽象 `allocId` provenance/对齐/边界/写回分配器模型及简单 `repr(C)` 字段布局证明；它们扩展了局部模型覆盖面，但仍是自定义规则的局部模型，未证明与官方 Miri SB/TB、真实 `GlobalAlloc` 或完整 ABI 等价。 二十三续补充：`RawIterMutMultiLoanProofs` 建立 raw-pointer 游标与 `allocId`/`live` 句柄多 loan 模型，证连续 `next` 地址两两不同、并存句柄写入全部成功且各自读回、其余地址与 `endAddr` 后地址不变，并在顺序写回纪律下与 Aeneas `enumerate(IterMut)` 延迟写回循环任意 `n` 步精确相等；`VecReallocAllocProofs` 在已证字节分配器上证容量原地写/alloc-copy-dealloc 扩容 UAF/任意 `push` 序列与 `truncate` 保持 `cap` 定理。仍未建模官方 SB/TB、真实 `realloc` 原地扩块/溢出/OOM 或任意交错多 loan 时序与延迟 `back` 模型的等价。
- **B5 完整编译链**：没有 rustc/LLVM/机器码端到端精化；此前只有特定 `carry_word` 汇编/COFF 叶产物证书，不能外推到 `packed`/`TriVec`/已试点操作；4.19 节仅记录研究路线分解，仍未新增语义保持证明。
- **B6 包依赖提取模型**：原始 `compiler-aeneas-package.lean` 仍有 5 条公理；4.19 节的具体副本 `ExtractPackedPackageConcrete.lean` 以 `extract_local` 结构/访问器与具体模型替换后无剩余 `axiom`，并证明 `entry_correct`（复用 `packed_correct`），但该副本只用 `extract_local.TriVec` 作为真实依赖的结构代理。十六续已从真实 `trit-core` crate 选择性提取出实际 `trit_core.bulk.TriVec` 结构与 `ones`/`unknowns` 函数体（`compiler-aeneas-package-real-raw.lean` 仅余 3 条 std 公理，另有 `DerefVec` 显式 `@` 修正），在 `ExtractPackedRealConcrete.lean` 中以 `extract_local` 具体模型替换三条 std 公理后，由 `ExtractPackedRealProof.entry_correct` 证明真实提取 `entry` 与 `packedFold` 一致。仍未证明：Charon/Aeneas 翻译语义、三条 std 具体模型与真实 `core`/`alloc` 等价、整个 crate/其他 `bulk.rs` 操作、ABI/布局/allocator/借用或机器语义；详见 `compiler-research-real-dependency-bridge.json`。十七续补充：真实 `len`/`is_empty`/`words` 已选择性提取（`compiler-aeneas-package-real-ops-raw.lean` 无外部公理）并由 `ExtractPackedRealOpsProof` 桥接；其余真实 `bulk.rs` 操作、std 实现等价与翻译语义仍未证明。十八续补充：真实 `try_get`（含真实 `TriVecError`/`Ternary`）已选择性提取并证明 `real_try_get_refines` 映射到 `tryGet`（复用 query 的 `try_get_refines`）；仅 2 条 std 公理替换，`get` 及其他真实操作与翻译语义/std 等价仍未证明。十九续补充：真实 `try_from_binary` 与私有 `replace_unknowns` 已精化到 `heapTryFromBinary`/`replaceUnknownsHeap`（仅标准三公理）；真实 `from_binary`/`get` 已分别证明二分返回/越界 panic 和界内/越界定理，但其公理审计显式列出 `extract_packed.Shared0T.Insts.CoreFmtDisplay.fmt`；`try_set` 仅越界，`set`/`and_assign`/`or_assign`/`not` 仍无有效真实精化。二十续补充：`from_binary` 与 `get` 的 concrete 已去除最后一条 `&T` Display 公理（改为委托定义），所有已审计主定理审计仅标准三公理；并新增同 crate 本地提取的 `try_set`/`set`/`not`/`from_bools`/`from_ternary` 与最小改写副本 `and_assign`/`or_assign` 精化，均审计仅标准三公理，但保留各自源改写/适配器/std 模型与翻译语义边界。 二十一续补充：`is_binary`/`to_bools`/`try_word`/`word` 在未改本地 `src/` 上提取并由 `ExtractAdaptedRealQuery` 证明（审计 `compiler-adapted-real-qbw-axioms.log` 仅标准三公理）；`count_unknowns` 在仅改写该方法循环的副本上提取并由 `ExtractAdaptedRealCount` 证明对 `HeapVec.countUnknowns`/`Packed.countUnknowns`（审计 `compiler-adapted-real-count-axioms.log` 仅标准三公理，diff 已归档）。`bulk.rs` 方法级模型覆盖已无空缺（21 公开 + 1 私有），但包/本地提取的翻译语义、std 具体模型等价、源码改写与 `IterMut` 适配器的 Rust 语义等价、借用/ABI 与机器链仍开放。 二十三续补充：包依赖公理侧新增 `LlvmFragmentSemanticsProofs`（`LlvmFrag` 小步 CFG/PHI 解释器对 5 个 LLVM 探针全输入桥接到 `StdRichFmtProof` std 模型，26 项审计标准公理）；LLVM 等价仅在自定义片段语义内成立，非官方 LLVM LangRef/Alive2 或机器码语义证明。 二十四续补充：包依赖侧新增 `CountIteratorMirEquiv`（在 `CountMir.evalBlocks` 内直接执行对应真实 rustc MIR 的函数/闭包 AST 与按 `rust-src` 体建模的 std `MFunc` AST，证明 `count_unknowns` 未改迭代器链与 `while` 改写等价）；这不替代 Charon/Aeneas 翻译可靠性或完整 std 源码语义证明。 二十五续补充：包依赖侧新增 9 个 `MirFull*`/`MirTokenParser`/`MirAsciiParser` 模块（34 项 `#print axioms` 审计全为标准三公理子集，0 `sorryAx`），以 rustc 自身内联后的真实 crate MIR（剩余 `Call` 仅 `ctpop`/`ptr_offset_from_unsigned` 内建）替代手工 `rust-src` std AST；外部辅以 `-Z ub-checks=yes`（跨 crate 200 万例差分 + 原 harness `HARNESS_ALL_PASS`）和 CTFE 1620 条编译期断言（均 `EXIT=0`，明确非官方 Miri SB/TB）。 二十六续补充：用户授权联网安装官方 `miri` 组件（`miri 0.1.0 (739adecd44)`）并构建 scratch sysroot；官方 Miri 在默认 Stacked Borrows 与 Tree Borrows（隔离默认开启）下各跑 2000 例真实未改 `count_unknowns` vs `count-real-ws` 改写对拍均 `EXIT=0` 无 UB，故意越界负对照在 SB/TB 下均被官方 Miri 以 `Undefined Behavior` 捕获并原始退出码 1 终止；`AddWithOverflow` vs release `+` 溢出算术对照在 Miri 下亦 `EXIT=0` 印证形式发现。上述 Miri 结果为运行时实证而非形式等价定理。 二十七续补充：新增显式可写 `mem` 模型 `MirStore`（地址关联表前插更新、`lookupL_set_self`/`_ne` 帧引理、局部字段写与经指针内存写，明确不支持 `Call` 且有内核定理 `store_parser_rejects_call_line` 证明 `Call` 行被拒绝），对真实内联 `TriVec::not`（`bulk.rs:317-323`，19 块 65 赋值 0 `Call`）证明内核解析到 `NOT_FN` 及可写 `mem` 后条件 `not_fn_mem_post`（返回 unit、所有 `ones` 字变为精确 `(!(ow|x)) & mask`、所有 `ones` 字地址之外地址含 `TriVec` 头与 `unknowns` 字保持初值）以及越界 `unknowns = Some []` 时的真实 bounds panic 定理。`and_assign`/`or_assign` 的 `Vec` 堆分配器 `Call` 模型及其 MIR 等价仍未做。 二十八续补充：建立显式五字段堆状态 `MState`（`mem`/`live`/`nextPtr`/`allocLog`/`freeLog`）、单调不复用地址的 `mallocBlock`/`freeBlock`、`grow_amortized` 容量模型 `growOneCap = max(2*cap,4)` 与 MIR `drop`/`dropT` 上的 `doDrop` 释放胶水，支持跨函数 MIR `Call` 执行解析出的 `replace_unknowns`（`REPL_FN`）。普适符号 `∀` 定理证明 `HeapInv` 与 `mallocBlock`/`freeBlock`/Drop 规格、`growOneCap` 公式及形状错误路径整个 `MState` 不变（`fuel ≥ 3`、任意 `lenW1 ≠ lenW2`）；正常路径 `Ok` 函数与无泄漏/无重复释放记账后条件通过 `checkCaseB_sound` 与 128 个原生可构造用例的内核 `by decide` 定理（并桥到整段 `String` 解析 `PROG`）验证。未改源码 `and_assign`/`or_assign` 经 Charon 生成 LLBC 成功但经 Aeneas 推回仍失败（`AENEAS_EXIT=1`，`Could not match the contexts` 于 `match alg`）；未改源码 Aeneas 直接推回与 `WP.spec` 证明本轮推进到 `count_unknowns` 与四个读取器（`len`/`is_empty`/`words`/`try_get`），外部 `FunsExternal` 为 0 `axiom` 具体模型。等价仍在各自片段语义内，不证明翻译器或内联器可靠性。
- **B7 `usize`/平台与 panic 边界**：`packed` 局部证明与试点 `last_mask`/`div_ceil`、`div64_eq`/迭代计数、`not` 的 `last_mask`/`mask_of`/`NotIterState` 、`and_assign`/`or_assign` 的 `Range` 迭代/向量长度/`mask_of` 计数及 `replace_unknowns` 的全零字判定覆盖 Aeneas 模型内 `Usize`/`U64` 运算（含所需加/取模/移位与迭代计数界限）；实际 Rust `usize` 的 32/64 位平台行为、release 溢出策略、`set` 越界 panic 的真实格式化/unwind/abort 以及 `get`/`from_binary`/`word` panic 包装未在机器层建模（仅抽象 `fail .panic`/`.panicked`）；`count_unknowns` 的 `usize` 累加在 `countUnknowns ≤ Usize.max`（或 `WellFormed` + `len.val + 63 ≤ Usize.max` 推导界）内对齐 `Nat` 求和，越界行为未在机器层建模。

## 6. 本轮验证记录

| 检查 | 结果 | 证据 |
|---|---|---|
| `ExtractInvariants.lean` 归档副本编译（依赖归档 `ExtractLenProof`/`ExtractPackedProof`/`ExtractLocalProof`/`ExtractLocalConcrete` 及从 `trit-separation/lean` 源编译的 TritFormal olean） | exit 0（仅有 linter 警告） | [compiler-aeneas-invariants-typecheck.log](compiler-aeneas-invariants-typecheck.log) |
| `sorry`/`admit` 扫描 | 0 处 | `compiler-aeneas-proof/ExtractInvariants.lean`（SHA-256 `c0d2bf3d…`） |
| `#print axioms` | 新增构造/修改保持定理（含 `Disjoint`）与接口定理仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [compiler-aeneas-invariants-axioms.log](compiler-aeneas-invariants-axioms.log) |
| 机器摘要 | 文件哈希、定理列表与边界 | [compiler-aeneas-invariants-milestone.json](compiler-aeneas-invariants-milestone.json) |
| 试点 `ExtractBulkConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-refinement-concrete-typecheck.log](compiler-bulk-refinement-concrete-typecheck.log) |
| 试点 `ExtractBulkProof.lean` 归档副本编译（依赖 `ExtractBulkConcrete`、`ExtractInvariants` 及已有 TritFormal/proof olean） | exit 0（仅有 deprecation 警告） | [compiler-bulk-refinement-typecheck.log](compiler-bulk-refinement-typecheck.log) |
| 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `compiler-aeneas-proof/ExtractBulkConcrete.lean`（SHA-256 `691b1454…`）、`compiler-aeneas-proof/ExtractBulkProof.lean`（SHA-256 `b3bb5327…`） |
| 试点 `#print axioms` | `try_from_binary_refines`、`try_from_binary_construct_wrapper` 及支撑引理仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [compiler-bulk-refinement-axioms.log](compiler-bulk-refinement-axioms.log) |
| 试点机器摘要 | 文件哈希、替换公理、定理列表、边界 | [compiler-bulk-refinement-milestone.json](compiler-bulk-refinement-milestone.json) |
| `from_bools` 试点 `ExtractBulkFromBools.lean` 归档副本编译（依赖归档 `ExtractBulkProof`/`ExtractBulkConcrete`、`ExtractInvariants` 及已有 TritFormal/proof olean） | exit 0（仅有 deprecation 警告） | [compiler-bulk-from-bools-typecheck.log](compiler-bulk-from-bools-typecheck.log) |
| `from_bools` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `compiler-aeneas-proof/ExtractBulkFromBools.lean`（SHA-256 `b2fad8b2…`） |
| `from_bools` 试点 `#print axioms` | `from_bools_refines`、`from_bools_loop_correct_aux`、循环体步骤及前缀字引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [compiler-bulk-from-bools-axioms.log](compiler-bulk-from-bools-axioms.log) |
| `from_bools` 试点机器摘要 | 文件哈希、定理列表、边界 | [compiler-bulk-from-bools-milestone.json](compiler-bulk-from-bools-milestone.json) |
| `from_ternary` 试点 `ExtractBulkTernaryConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-from-ternary-concrete-typecheck.log](compiler-bulk-from-ternary-concrete-typecheck.log) |
| `from_ternary` 试点 `ExtractBulkFromTernary.lean` 归档副本编译（依赖归档 `ExtractBulkTernaryConcrete`、`ExtractBulkFromBools`、`ExtractInvariants` 及已有 olean） | exit 0（仅有 deprecation 警告） | [compiler-bulk-from-ternary-typecheck.log](compiler-bulk-from-ternary-typecheck.log) |
| `from_ternary` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean`（SHA-256 `bc51aa50…`）、`compiler-aeneas-proof/ExtractBulkFromTernary.lean`（SHA-256 `f38c74b2…`） |
| `from_ternary` 试点 `#print axioms` | `from_ternary_refines`、`from_ternary_loop_correct_aux`、循环体步骤、`update_vec_cont` 及前缀/最终对应引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [compiler-bulk-from-ternary-axioms.log](compiler-bulk-from-ternary-axioms.log) |
| `from_ternary` 试点机器摘要 | 文件哈希、替换公理、定理列表、边界 | [compiler-bulk-from-ternary-milestone.json](compiler-bulk-from-ternary-milestone.json) |
| `set`/`try_set` 试点 `ExtractBulkSetConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-set-concrete-typecheck.log](compiler-bulk-set-concrete-typecheck.log) |
| `set`/`try_set` 试点 `ExtractBulkSetHelpers.lean` 归档副本编译（依赖 `ExtractBulkSetConcrete`、`ExtractInvariants` 及已有 olean） | exit 0（仅有 linter 警告） | [compiler-bulk-set-helpers-typecheck.log](compiler-bulk-set-helpers-typecheck.log) |
| `set`/`try_set` 试点 `ExtractBulkFromSet.lean` 归档副本编译（依赖 `ExtractBulkSetHelpers`） | exit 0（仅有 linter 警告） | [compiler-bulk-from-set-typecheck.log](compiler-bulk-from-set-typecheck.log) |
| `set`/`try_set` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `ExtractBulkSetConcrete.lean`（SHA-256 `fd2e714b…`）、`ExtractBulkSetHelpers.lean`（`fc03e55c…`）、`ExtractBulkFromSet.lean`（`0cb23416…`） |
| `set`/`try_set` 试点 `#print axioms` | `try_set_refines`、`set_refines_lt`/`_ge`、`try_set_lt`、`try_set_unknown_cont`、`try_set_clear_cont` 及局部词更新引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [compiler-bulk-from-set-axioms.log](compiler-bulk-from-set-axioms.log) |
| `set`/`try_set` 试点机器摘要 | 文件哈希、替换公理、定理列表、边界 | [compiler-bulk-from-set-milestone.json](compiler-bulk-from-set-milestone.json) |
| `not` 试点原始提取归档模型编译（预期类型不兼容） | exit 1（`IteratorMut`/`IteratorEnumerate` 与 prelude `Iterator.next` 签名不兼容） | [compiler-bulk-not-raw-typecheck.log](compiler-bulk-not-raw-typecheck.log) |
| `not` 试点 `ExtractBulkNotConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-not-concrete-typecheck.log](compiler-bulk-not-concrete-typecheck.log) |
| `not` 试点 `ExtractBulkNotHelpers.lean` 归档副本编译（依赖 `ExtractBulkNotConcrete`、`ExtractBulkFromBools`、`ExtractInvariants` 及已有 olean） | exit 0（仅有 linter 警告） | [compiler-bulk-not-helpers-typecheck.log](compiler-bulk-not-helpers-typecheck.log) |
| `not` 试点 `ExtractBulkFromNot.lean` 归档副本编译（依赖 `ExtractBulkNotHelpers`） | exit 0（仅有 linter 警告） | [compiler-bulk-from-not-typecheck.log](compiler-bulk-from-not-typecheck.log) |
| `not` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `ExtractBulkNotConcrete.lean`（SHA-256 `4ff9bbac…`）、`ExtractBulkNotHelpers.lean`（`6a23bd41…`）、`ExtractBulkFromNot.lean`（`a6a9d239…`） |
| `not` 试点 `#print axioms` | `not_refines`、`not_loop_correct_aux`、循环体步骤、`NotBackSpec_step`、适配器/掩码/词引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [compiler-bulk-from-not-axioms.log](compiler-bulk-from-not-axioms.log) |
| `not` 试点机器摘要 | 文件哈希、替换公理、兼容修复、定理列表、边界 | [compiler-bulk-from-not-milestone.json](compiler-bulk-from-not-milestone.json) |
| `and_assign`/`or_assign` 试点原始提取归档模型编译 | exit 0（4 条外部公理，原始模型类型检查通过） | [compiler-bulk-assign-raw-typecheck.log](compiler-bulk-assign-raw-typecheck.log) |
| `and_assign`/`or_assign` 试点 `ExtractBulkAssignConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-assign-concrete-typecheck.log](compiler-bulk-assign-concrete-typecheck.log) |
| `and_assign`/`or_assign` 试点 `ExtractBulkAssignHelpers.lean` 归档副本编译（依赖 `ExtractBulkAssignConcrete`、`ExtractBulkFromBools`、`ExtractInvariants` 及已有 olean） | exit 0（仅有 linter 警告） | [compiler-bulk-assign-helpers-typecheck.log](compiler-bulk-assign-helpers-typecheck.log) |
| `and_assign`/`or_assign` 试点 `ExtractBulkAssignAnd.lean`/`ExtractBulkAssignOr.lean` 归档副本编译（依赖 `ExtractBulkAssignHelpers`） | exit 0（仅有 linter 警告） | [and 日志](compiler-bulk-assign-and-typecheck.log)、[or 日志](compiler-bulk-assign-or-typecheck.log) |
| `and_assign`/`or_assign` 试点 `ExtractBulkFromAssign.lean` 归档副本编译（依赖 And/Or 模块） | exit 0（仅有 linter 警告） | [compiler-bulk-from-assign-typecheck.log](compiler-bulk-from-assign-typecheck.log) |
| `and_assign`/`or_assign` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `ExtractBulkAssignConcrete.lean`（SHA-256 `5bb58b79…`）、`ExtractBulkAssignHelpers.lean`（`6804bbd5…`）、`ExtractBulkAssignAnd.lean`（`f3d256e4…`）、`ExtractBulkAssignOr.lean`（`a82defe8…`）、`ExtractBulkFromAssign.lean`（`2ddc1144…`） |
| `and_assign`/`or_assign` 试点 `#print axioms` | `and_assign_refines_eq`/`_shape_error`、`or_assign_refines_eq`/`_shape_error`、四个循环定理、循环体步骤、`replace_unknowns_model`、`option_pair_cont` 及辅助引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [compiler-bulk-from-assign-axioms.log](compiler-bulk-from-assign-axioms.log) |
| `and_assign`/`or_assign` 试点机器摘要 | 文件哈希、替换公理、夹具改写、定理列表、边界 | [compiler-bulk-from-assign-milestone.json](compiler-bulk-from-assign-milestone.json) |
| `replace_unknowns` 试点原始提取归档模型编译 | exit 0（1 条外部公理，原始模型类型检查通过） | [compiler-bulk-replace-raw-typecheck.log](compiler-bulk-replace-raw-typecheck.log) |
| `replace_unknowns` 试点 `ExtractBulkReplaceConcrete.lean` 归档副本编译（依赖 Aeneas 库 olean） | exit 0 | [compiler-bulk-replace-concrete-typecheck.log](compiler-bulk-replace-concrete-typecheck.log) |
| `replace_unknowns` 试点 `ExtractBulkFromReplace.lean` 归档副本编译（依赖 `ExtractBulkReplaceConcrete`、`ExtractBulkFromBools`、`ExtractInvariants` 及已有 olean） | exit 0（仅有 linter 警告） | [compiler-bulk-from-replace-typecheck.log](compiler-bulk-from-replace-typecheck.log) |
| `replace_unknowns` 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `ExtractBulkReplaceConcrete.lean`（SHA-256 `c321f1f2…`）、`ExtractBulkFromReplace.lean`（`f4239cc5…`） |
| `replace_unknowns` 试点 `#print axioms` | `replace_unknowns_refines`、`replace_unknowns_model`、`sliceIterAllAux_unit_zero` 及 `replace_unknowns` 仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [compiler-bulk-from-replace-axioms.log](compiler-bulk-from-replace-axioms.log) |
| `replace_unknowns` 试点机器摘要 | 文件哈希、替换公理、定理列表、边界 | [compiler-bulk-from-replace-milestone.json](compiler-bulk-from-replace-milestone.json) |
| `ExtractBulkShared.lean` 归档副本独立编译（依赖 `ExtractInvariants` 与已有 olean） | exit 0 | [compiler-bulk-shared-typecheck.log](compiler-bulk-shared-typecheck.log) |
| 读取/查询试点原始模型 `ExtractBulkQuery.lean` 归档副本类型检查 | exit 0（8 条外部公理，原始模型通过） | [compiler-bulk-query-raw-typecheck.log](compiler-bulk-query-raw-typecheck.log) |
| 读取/查询试点 `ExtractBulkQueryConcrete.lean` 归档副本独立编译 | exit 0 | [compiler-bulk-query-concrete-typecheck.log](compiler-bulk-query-concrete-typecheck.log) |
| 读取/查询试点 Helpers/Read/Word/Bool/Binary/FromQuery 归档副本独立编译 | 全部 exit 0 | [helpers](compiler-bulk-query-helpers-typecheck.log)、[read](compiler-bulk-query-read-typecheck.log)、[word](compiler-bulk-query-word-typecheck.log)、[bool](compiler-bulk-query-bool-typecheck.log)、[binary](compiler-bulk-query-binary-typecheck.log)、[from-query](compiler-bulk-from-query-typecheck.log) |
| 读取/查询试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `ExtractBulkQueryConcrete.lean`（SHA-256 `40b994f9…`）及 5 个 query proof 模块 |
| 读取/查询试点 `#print axioms` | `try_get_refines`/`get_lt`/`get_ge_panic`/`try_word_refines`/`is_binary_refines`/`to_bools_refines`/`try_from_binary_refines`/`try_from_binary_construct_wrapper`/`from_binary_refines` 仅依赖 `propext`/`Classical.choice`/`Quot.sound` | [compiler-bulk-from-query-axioms.log](compiler-bulk-from-query-axioms.log) |
| 读取/查询试点机器摘要 | 文件哈希、替换公理、定理列表、共享整理与边界 | [compiler-bulk-from-query-milestone.json](compiler-bulk-from-query-milestone.json) |
| 共享辅助整理后旧试点（set/bools/ternary/not/replace/assign）独立检查目录重编译与公理审计 | 全部 exit 0；日志已同步更新 | 见 [compiler-bulk-set-helpers-typecheck.log](compiler-bulk-set-helpers-typecheck.log)、[compiler-bulk-from-set-axioms.log](compiler-bulk-from-set-axioms.log) 以及 `final-*-check` 生成的旧试点日志 |
| `ExtractBulkCountConcrete.lean` 归档副本独立编译 | exit 0 | [compiler-bulk-count-concrete-typecheck.log](compiler-bulk-count-concrete-typecheck.log) |
| 计数试点 `ExtractBulkCountHelpers.lean`/`ExtractBulkFromCount.lean` 归档副本独立编译 | exit 0 | [helpers](compiler-bulk-count-helpers-typecheck.log)、[from-count](compiler-bulk-from-count-typecheck.log) |
| 计数试点原始模型类型检查与公理审计 | raw exit 0（2 条公理）；主定理仅依赖 `propext`/`Classical.choice`/`Quot.sound` | [raw](compiler-bulk-count-raw-typecheck.log)、[axioms](compiler-bulk-from-count-axioms.log) |
| 计数试点机器摘要 | 哈希、替换公理、定理列表、溢出界与边界 | [compiler-bulk-from-count-milestone.json](compiler-bulk-from-count-milestone.json) |
| 查询试点边界收紧后重编译与公理审计 | 全部 exit 0；`extractBulkQuery` 边界日志已刷新 | [helpers](compiler-bulk-query-helpers-typecheck.log)、[binary](compiler-bulk-query-binary-typecheck.log)、[axioms](compiler-bulk-from-query-axioms.log) |
| `ExtractBulkReadersConcrete.lean` 归档副本独立编译 | exit 0（原始模型因 `DerefVec` 隐式参数 exit 1，concrete 修正） | [raw](compiler-bulk-readers-raw-typecheck.log)、[concrete](compiler-bulk-readers-concrete-typecheck.log) |
| `ExtractBulkFromReaders.lean` 归档副本独立编译与公理审计 | exit 0；仅 `propext`/`Classical.choice`/`Quot.sound` | [typecheck](compiler-bulk-from-readers-typecheck.log)、[axioms](compiler-bulk-from-readers-axioms.log) |
| 读取入口试点机器摘要 | 哈希、替换公理、修正、定理列表、边界 | [compiler-bulk-from-readers-milestone.json](compiler-bulk-from-readers-milestone.json) |
| `ExtractBulkQueryCorollaries.lean` 独立编译与公理审计 | exit 0；仅 `propext`/`Classical.choice`/`Quot.sound` | [typecheck](compiler-bulk-query-corollaries-typecheck.log)、[axioms](compiler-bulk-query-corollaries-axioms.log) |
| 查询包装/组合定理机器摘要 | 包装定理、保持别名、组合定理、桥接边界 | [compiler-bulk-from-query-corollaries-milestone.json](compiler-bulk-from-query-corollaries-milestone.json) |
| `ExtractBulkQueryConcrete.lean`（含 replace_unknowns）独立编译 | exit 0 | [compiler-bulk-query-concrete-typecheck.log](compiler-bulk-query-concrete-typecheck.log) |
| `ExtractBulkQueryReplace.lean` / `ExtractBulkQueryMutRead.lean` 独立编译与公理审计 | exit 0；仅标准三公理 | [replace](compiler-bulk-query-replace-typecheck.log)、[mutread](compiler-bulk-query-mutread-typecheck.log)、[axioms](compiler-bulk-query-mutread-axioms.log) |
| 本地修改后读取里程碑 | 哈希、定理列表、前提与边界 | [compiler-bulk-query-mutread-milestone.json](compiler-bulk-query-mutread-milestone.json) |
| `ExtractBulkCountHelpers`/`ExtractBulkFromCount`（含语义溢出界版本）重编译 | exit 0 | [helpers](compiler-bulk-count-helpers-typecheck.log)、[from-count](compiler-bulk-from-count-typecheck.log) |
| `ExtractBulkReaders` 夹具/原始模型重提取与审计 | raw exit 0（4 条公理）；concrete/proof exit 0 | [raw](compiler-bulk-readers-raw-typecheck.log)、[concrete](compiler-bulk-readers-concrete-typecheck.log)、[axioms](compiler-bulk-from-readers-axioms.log) |
| 包依赖具体副本 `ExtractPackedPackageConcrete.lean` 独立编译 | exit 0，无剩余 `axiom` 声明 | [compiler-package-concrete-typecheck.log](compiler-package-concrete-typecheck.log) |
| 包依赖证明 `ExtractPackedPackageProof.lean` 独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-package-proof-typecheck.log)、[axioms](compiler-package-proof-axioms.log) |
| Vec 内存/借用探针 `ResearchVecMemoryProbe.lean` 独立编译/公理审计 | exit 0；仅 `propext`/`Quot.sound` 等 | [typecheck](compiler-research-vec-memory-typecheck.log)、[axioms](compiler-research-vec-memory-axioms.log) |
| 研究级路线分解与缺口矩阵 | 工作流 A/C 开放，B/D 局部探针状态记录 | [roadmap](compiler-research-roadmap.md)、[gap matrix](compiler-research-gap-matrix.json) |
| Aeneas Vec 表示关系探针 `ResearchVecRelationProbe.lean`（含 `repr_truncate`/`repr_deref_mut`/`repr_last_mut`，依赖 fresh `ExtractBulkQueryConcrete`）独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log) |
| 依赖源码文本对齐记录 | 字段/访问器/`carry_word` 片段匹配均为 true；声明非语义证明 | [compiler-research-dependency-alignment.json](compiler-research-dependency-alignment.json) |
| 借用栈/provenance/allocator 探针 `ResearchBorrowProvenanceProbe.lean` 独立编译/公理审计 | exit 0；30 条定理仅基础公理 | [typecheck](compiler-research-borrow-provenance-typecheck.log)、[axioms](compiler-research-borrow-provenance-axioms.log) |
| 真实依赖提取 `compiler-aeneas-package-real-raw.lean` / 具体模型 / 桥接证明 | 提取 exit 0；concrete/proof exit 0；审计仅标准三公理 | [charon](compiler-package-real-charon.log)、[aeneas](compiler-package-real-aeneas.log)、[concrete](compiler-package-real-concrete-typecheck.log)、[proof](compiler-package-real-proof-typecheck.log)、[axioms](compiler-package-real-axioms.log) |
| Stacked Borrows 风格栈探针 `ResearchStackedBorrowsProbe.lean` 独立编译/公理审计 | exit 0；18 条定理仅 `propext` | [typecheck](compiler-research-stacked-borrows-typecheck.log)、[axioms](compiler-research-stacked-borrows-axioms.log) |
| 真实 `len`/`is_empty`/`words` 提取、桥接证明与公理审计 | raw/proof exit 0；审计仅标准三公理 | [charon](compiler-package-real-ops-charon.log)、[aeneas](compiler-package-real-ops-aeneas.log)、[raw](compiler-package-real-ops-raw-typecheck.log)、[proof](compiler-package-real-ops-proof-typecheck.log)、[axioms](compiler-package-real-ops-axioms.log) |
| 真实 `try_get` 提取、桥接证明与公理审计 | raw/concrete/proof exit 0；审计仅标准三公理 | [charon](compiler-package-real-tryget-charon.log)、[aeneas](compiler-package-real-tryget-aeneas.log)、[raw](compiler-package-real-tryget-raw-typecheck.log)、[concrete](compiler-package-real-tryget-concrete-typecheck.log)、[proof](compiler-package-real-tryget-proof-typecheck.log)、[axioms](compiler-package-real-tryget-axioms.log) |
| 真实 `try_from_binary` 精化 | concrete/proof exit 0；审计仅标准三公理 | [proof](compiler-package-real-trybinary-proof-typecheck.log)、[axioms](compiler-package-real-trybinary-axioms.log) |
| 真实 `from_binary` 与 `get` 精化（十九续历史记录，二十续已清理，见下） | 十九续时闭包相关定理审计含 `Display.fmt`；二十续 concrete 去公理后已改为仅标准三公理（见下方更新行） | [frombinary axioms](compiler-package-real-frombinary-axioms.log)、[get axioms](compiler-package-real-get-axioms.log) |
| 私有 `replace_unknowns` 精化与 `try_set` 越界定理 | concrete/proof exit 0（0 axiom/sorry）；审计仅标准三公理 | [replace axioms](compiler-package-real-replace-axioms.log)、[tryset axioms](compiler-package-real-tryset-axioms.log) |
| 真实 `not` / `assign` 提取阻塞证据 | `not` raw EXIT=1；`assign` partial Lean EXIT=0 但 2 条 `sorry` 警告 | [not](compiler-package-real-not-raw-typecheck.log)、[assign](compiler-package-real-assign-partial-typecheck.log)、[assign aeneas](compiler-package-real-replace-aeneas.log) |
| 真实 `try_set`/`set` 精化（源未改） | concrete/proof/audit exit 0；审计仅标准三公理 | [proof](compiler-adapted-real-set-proof-typecheck.log)、[axioms](compiler-adapted-real-set-axioms.log) |
| 真实 `not` 精化（源未改，Lean 适配器） | concrete/helpers/proof/audit exit 0；审计仅标准三公理 | [proof](compiler-adapted-real-not-proof-typecheck.log)、[axioms](compiler-adapted-real-not-axioms.log) |
| `and_assign`/`or_assign` 最小改写副本精化 | raw/concrete/4 proof modules/audit exit 0，0 `sorry`；审计仅标准三公理 | [diff](compiler-real-assign-minimal-rewrite.diff)、[proof](compiler-adapted-real-assign-proof-typecheck.log)、[axioms](compiler-adapted-real-assign-axioms.log) |
| 清理后 `from_binary` 与 `get` 公理审计 | concrete 0 axiom/sorry；所有主定理审计仅标准三公理 | [from_binary axioms](compiler-package-real-frombinary-axioms.log)、[get axioms](compiler-package-real-get-axioms.log) |
| 真实 `from_bools`/`from_ternary` 精化（源未改） | concrete/proof/audit exit 0；审计仅标准三公理 | [from_bools](compiler-adapted-real-bools-axioms.log)、[from_ternary](compiler-adapted-real-ternary-axioms.log) |
| 真实 `is_binary`/`to_bools`/`try_word`/`word` 及本地 `try_get`/`get`（源 `src/` 逐字节未改） | raw EXIT=0（8 公理）；concrete/proof/audit 全部 EXIT=0，concrete/proof 0 axiom/sorry；审计仅标准三公理 | [raw](compiler-local-real-qbw-raw-typecheck.log)、[concrete](compiler-adapted-real-qbw-concrete-typecheck.log)、[bool proof](compiler-adapted-real-qbw-bool-typecheck.log)、[wordmethod proof](compiler-adapted-real-qbw-wordmethod-typecheck.log)、[axioms](compiler-adapted-real-qbw-axioms.log) |
| `count_unknowns` 最小循环改写副本提取与精化 | src/ 仅 `bulk.rs` 该方法体改写；raw/concrete/proof/audit 全部 EXIT=0；审计仅标准三公理 | [diff](compiler-real-count-minimal-rewrite.diff)、[raw](compiler-adapted-local-count-raw-typecheck.log)、[proof](compiler-adapted-real-count-proof-typecheck.log)、[axioms](compiler-adapted-real-count-axioms.log) |
| 范围限定纯模型改写等价（`CountRewriteEquiv` 与 `AssignBlockRewriteEquiv`） | 独立进程编译 EXIT=0；审计仅 `propext`/`Quot.sound` 或标准三公理；明确非 Rust MIR 语义等价 | [count typecheck](compiler-adapted-real-count-rewrite-equiv-typecheck.log)、[count axioms](compiler-adapted-real-count-rewrite-equiv-axioms.log)、[block typecheck](compiler-adapted-real-assign-block-equiv-typecheck.log)、[block axioms](compiler-adapted-real-assign-block-equiv-axioms.log) |
| `StdRichFmtProofs.lean` 编译与 `#print axioms` 审计 | EXIT=0 0 警告；0 axiom/sorry/admit；38 项审计仅标准三公理子集 | [typecheck](compiler-research-std-richfmt-typecheck.log)、[axioms](compiler-research-std-richfmt-axioms.log) |
| `IterMutAdapterModelProofs.lean` 编译与公理审计 | EXIT=0 0 警告；0 axiom/sorry/admit；26 项审计仅标准三公理子集 | [typecheck](compiler-research-itermut-model-typecheck.log)、[axioms](compiler-research-itermut-model-axioms.log) |
| `BorrowTreeAllocLayoutProofs.lean` 编译与公理审计 | EXIT=0 0 警告；0 axiom/sorry/admit；36 项审计仅标准公理（3 项 0 公理） | [typecheck](compiler-research-borrow-alloc-layout-typecheck.log)、[axioms](compiler-research-borrow-alloc-layout-axioms.log) |
| 原生真实 crate 差分测试（未改源码 + 最小改写副本 + 模型移植） | 19,300,000 用例 0 失配；`BUILD_EXIT=0`、`RUN_EXIT=0`、`HARNESS_ALL_PASS`（含真实源码 `kani` cfg 警告） | [harness 源码](compiler-research-native-diff-harness.rs)、[完整日志](compiler-research-native-diff-harness.log) |
| 三组借用检查实测（std `IterMut` 多 loan / 切片重借 / lending loan 重叠） | A `EXIT=0`（允许 std 多 `IterMut` 项并存）；B `EXIT=1` `E0503`/`E0506`；C `EXIT=1` `E0499` | [borrowck 日志](compiler-research-itermut-borrowck-tests.log)、[A](compiler-research-bcA_multi_itermut_items_live.rs)、[B](compiler-research-bcB_slice_reborrow_while_itermut_live.rs)、[C](compiler-research-bcC_lending_reborrow_iterator_overlap.rs) |
| LLVM IR 与真实 `not` MIR 文本观察、ABI 三方核验 | LLVM 编译 `EXIT=0`；MIR cargo `CARGO_MIR_EXIT=0`；ABI `ABI_CROSSCHECK_OK`（均为经验/文本证据） | [LLVM default excerpt](compiler-research-std-probes-default-functions.ll)、[not MIR excerpt](compiler-research-real-not-mir-excerpt.txt)、[完整 MIR](compiler-research-trit-core-orig-full.mir)、[ABI 核验](compiler-research-abi-crosscheck.log) |
| `VerbatimCoreFmtSubstProof.lean` 编译与 `#print axioms` 审计 | EXIT=0 0 警告；0 axiom/sorry/admit；32 项审计仅标准三公理；18 段替换块溯源回放 18/18 通过 | [typecheck](compiler-research-verbatim-fmt-subst-typecheck.log)、[axioms](compiler-research-verbatim-fmt-subst-axioms.log)、[溯源 JSON](compiler-research-verbatim-fmt-subst-rename-map.json) |
| `MirFragmentRewriteEquiv.lean` 编译与公理审计 | EXIT=0 0 警告；17 项审计仅标准公理（4 项 0 公理）；片段内循环体等价 | [typecheck](compiler-research-mir-fragment-equiv-typecheck.log)、[axioms](compiler-research-mir-fragment-equiv-axioms.log) |
| `RawIterMutMultiLoanProofs.lean` 编译与公理审计 | EXIT=0 0 警告；37 项审计仅标准公理（10 项 0 公理）；多 loan 不相交写与顺序纪律桥 | [typecheck](compiler-research-rawiter-multiloan-typecheck.log)、[axioms](compiler-research-rawiter-multiloan-axioms.log) |
| `VecReallocAllocProofs.lean` 编译与公理审计 | EXIT=0 0 警告；19 项审计仅标准公理（6 项 0 公理）；容量/重分配/UAF/序列 push/truncate | [typecheck](compiler-research-vec-realloc-typecheck.log)、[axioms](compiler-research-vec-realloc-axioms.log) |
| `LlvmFragmentSemanticsProofs.lean` 编译与公理审计 | EXIT=0 0 警告；26 项审计仅标准公理（5 项 0 公理）；片段内 5 个 LLVM 探针等价 | [typecheck](compiler-research-llvm-frag-typecheck.log)、[axioms](compiler-research-llvm-frag-axioms.log) |
| 二十三续原生 Rust corroboration 与汇总核验 | `BUILD_EXIT=0`、`RUN_EXIT=0`、0 编译警告、`R24_NATIVE_ALL_PASS`（经验测试，非形式证明） | [源码](compiler-research-r24-native-corroboration.rs)、[日志](compiler-research-r24-native-corroboration.log)、[汇总 JSON](compiler-research-r24-verification-summary.json) |
| `VerbatimCoreFmtSubstProof.lean` 编译与 `#print axioms` 审计 | EXIT=0 0 警告；0 axiom/sorry/admit；32 项审计仅标准三公理；18 段替换块溯源回放 18/18 通过 | [typecheck](compiler-research-verbatim-fmt-subst-typecheck.log)、[axioms](compiler-research-verbatim-fmt-subst-axioms.log)、[溯源 JSON](compiler-research-verbatim-fmt-subst-rename-map.json) |
| `MirFragmentRewriteEquiv.lean` 编译与公理审计 | EXIT=0 0 警告；17 项审计仅标准公理（4 项 0 公理）；片段内循环体等价 | [typecheck](compiler-research-mir-fragment-equiv-typecheck.log)、[axioms](compiler-research-mir-fragment-equiv-axioms.log) |
| `RawIterMutMultiLoanProofs.lean` 编译与公理审计 | EXIT=0 0 警告；37 项审计仅标准公理（10 项 0 公理）；多 loan 不相交写与顺序纪律桥 | [typecheck](compiler-research-rawiter-multiloan-typecheck.log)、[axioms](compiler-research-rawiter-multiloan-axioms.log) |
| `VecReallocAllocProofs.lean` 编译与公理审计 | EXIT=0 0 警告；19 项审计仅标准公理（6 项 0 公理）；容量/重分配/UAF/序列 push/truncate | [typecheck](compiler-research-vec-realloc-typecheck.log)、[axioms](compiler-research-vec-realloc-axioms.log) |
| `LlvmFragmentSemanticsProofs.lean` 编译与公理审计 | EXIT=0 0 警告；26 项审计仅标准公理（5 项 0 公理）；片段内 5 个 LLVM 探针等价 | [typecheck](compiler-research-llvm-frag-typecheck.log)、[axioms](compiler-research-llvm-frag-axioms.log) |
| 二十三续原生 Rust corroboration 与汇总核验 | `BUILD_EXIT=0`、`RUN_EXIT=0`、0 编译警告、`R24_NATIVE_ALL_PASS`（经验测试，非形式证明） | [源码](compiler-research-r24-native-corroboration.rs)、[日志](compiler-research-r24-native-corroboration.log)、[汇总 JSON](compiler-research-r24-verification-summary.json) |
| `CountIteratorMirEquiv.lean` 编译与公理审计 | EXIT=0 0 警告；26 项审计仅标准公理（5 项 0 公理）；`count_unknowns` MIR 迭代器/闭包链与 `while` 片段内等价 | [typecheck](compiler-research-count-mir-iter-typecheck.log)、[axioms](compiler-research-count-mir-iter-axioms.log)、[改写 MIR 日志](compiler-research-count-rewrite-mir-cargo.log)、[汇总 JSON](compiler-research-r25-verification-summary.json) |
| `MirFull*`/`MirTokenParser`/`MirAsciiParser` 9 模块编译与公理审计 | 9 模块干净 staging `EXIT=0`、0 警告；34 项审计全 ⊆ STD3（0 `sorryAx`/`_native`）；解析后 AST 片段内等价与无条件模和定理 | [typecheck](compiler-research-r26-mir-full-typecheck.log)、[axioms](compiler-research-r26-mir-full-axioms.log)、[解析溯源日志](compiler-research-r26-parser-provenance.log)、[UB-check 跨 crate](compiler-research-r26-ubchecks-count-real-ws.log)、[CTFE 日志](compiler-research-r26-ctfe-rustc.log)、[汇总 JSON](compiler-research-r26-verification-summary.json) |
| `parseMirStringLines` 逐行 `String` 桥与官方 Miri 交叉实证 | 19 文件干净整链重编译 EXIT=0 0 警告；583 项公理审计全 ⊆ STD3（0 `sorryAx`）；官方 Miri SB/TB 各 2000 例 `EXIT=0` 且越界负对照被 Miri 捕获（退出码 1） | [重编译日志](compiler-research-r27-string-bridge-typecheck.log)、[公理审计](compiler-research-r27-string-bridge-axioms.log)、[源码 String 核验](compiler-research-r27-string-source-verify.log)、[Miri SB 差分](compiler-research-r27-miri-sb-differential.log)、[Miri TB 差分](compiler-research-r27-miri-tb-differential.log)、[Miri UB 捕获](compiler-research-r27-miri-sb-oob-ub-caught.log)、[汇总 JSON](compiler-research-r27-verification-summary.json) |
| 单整段 `String` 内部切行桥与可写 `mem` 上 `TriVec::not` MIR 后条件 | 32 模块干净从源码重编译 EXIT=0 0 警告；627 项公理审计全 ⊆ STD3（含 473 个 `not` 逐行 `String` 定理与 40 个分块解析定理，0 `sorryAx`）；`Call` 行被内核证明拒绝 | [重编译日志](compiler-research-r28-clean-typecheck.log)、[公理审计](compiler-research-r28-axioms.log)、[源码与切片核验](compiler-research-r28-source-and-slice-verify.log)、[not 切片](compiler-research-r28-triVec-not-inlined.mir)、[溯源 JSON](compiler-research-r28-not-mir-provenance.json)、[汇总 JSON](compiler-research-r28-verification-summary.json) |
| `MirAlloc` 显式堆分配/Drop 与真实 `and_assign`/`or_assign` MIR 等价（含 128 用例语料）及未改源码 Aeneas `count_unknowns`/读取器规格 | 83 模块干净从源码重编译全部 EXIT=0 0 警告（LEAN_PATH 仅干净 out 与 AENEAS_LIB）；4775 项公理审计（覆盖全部 70 个新 Track 1 模块所有定理声明及 Track 2 规格与外部模型）全 ⊆ STD3、0 `sorryAx`；未改 `and_assign`/`or_assign` Aeneas 推回仍失败（如实保留） | [重编译日志](compiler-research-r29-clean-typecheck.log)、[公理审计](compiler-research-r29-axioms.log)、[交付核验](compiler-research-r29-source-and-model-verify.log)、[128 语料对拍](compiler-research-r29-corpus-128-verification.log)、[新鲜 Aeneas 字节比对](compiler-aeneas-r29-fresh-unmod-aeneas-verify.log)、[andor Aeneas 失败日志](compiler-aeneas-r29-unmod-aeneas-andor-fail.log)、[汇总 JSON](compiler-research-r29-verification-summary.json) |
