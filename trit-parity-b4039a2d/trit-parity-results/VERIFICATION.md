# trit：合法输入上的精确模三查询分离 · 核验单

## 最新进展（2026-12-29 三十七续，R37）：`and_assign`(did12) / `or_assign`(did13) cEval 侧主循环链合库 + 全量公理审计；`main_loop_w_invariant_proved := true`（cEval 侧），hbr 整函数桥前提仍开放

本轮上下文：在 R36 之后继续开发并完成正式命名与并库收尾。R37 新增 **133 个正式命名的仿真侧模块**（`MirCharonSimAnd*` 59 个、`MirCharonSimOr*` 61 个、共享辅助/统一导入模块 13 个；共 **686 条定理声明**、**641 个不同全名**），在全新目录 `F:\r37-clean-rebuild-20261229\out` 从干净源码副本编译（133 个模块全部 rc=0、0 warning，总墙钟 16614.77s），并完成全量 `#print axioms` 审计（`all_std3_only = true`，0 `sorryAx`）。

- **And 侧 cEval 链**：`MirCharonSimAndIter.andL_step_bb` 单步、`MirCharonSimAndPreTotal.and_total_{bb,lp10_all0,lp10_hasnz,lp01_all0,lp01_hasnz,lp11_all0,lp11_hasnz}` 七支总结论、`MirCharonSimAndInitDispatch.init_dispatch_total` 四类 `(unk1,unk2)` 组合分派、`MirCharonSimAndInitAlign.and_assign_shape_cEvalBody_total` 以 r34 `CaseInput` 口径包装（`hOr : c.isOr = false`）。
- **Or 侧 cEval 镜像链**：`MirCharonSimOrIter.orL_step_bb`（`OR_BODY = CAB_81`，110 条）、`MirCharonSimOrPreTotal.or_total_*` 七支、`MirCharonSimOrInitDispatch.or_init_dispatch_total`、`MirCharonSimOrInitAlign.or_assign_shape_cEvalBody_total`（本轮修正 `hOr : c.isOr = true` 语义翻转 bug）。`_orztest` 的 `specWordOr` / `refLoopGo true` 特殊修正已同步进正式源。
- **统一导入链**：`MirCharonSimAndOrAll`（120 条正式模块 import）+ `MirCharonSimAndOrSmoke`（接口 `#check` 烟测）；正式模块映射表随交付写入 `compiler-research-r37-module-map.json`。
- **evalFn 对齐层（仍未实例化 hbr）**：`MirCharonSimAndEvalFnAlign` / `MirCharonSimOrEvalFnAlign` 给出 `initShapeConclEvalFn` / `or_initShapeConclEvalFn`、`evalFn_ok_iff_cEvalBody` / `or_evalFn_ok_iff_cEvalBody`、`initShapeConclEvalFn_of_bridge` / `or_initShapeConclEvalFn_of_bridge`、`init_dispatch_evalFn_total` / `or_init_dispatch_evalFn_total`；四条总定理均以未实例化的整函数桥前提 `hbr : ∀ F ≥ F0, cEvalBody F … = evalFn PROG F FID_AND/FID_OR …` 为前提。
- **状态旗标**：`main_loop_w_invariant_proved := true`（**仅 cEval 侧 did12 + did13**）；`whole_function_evalfn_bridge_proved = false`、`hbr_premise_instantiated = false`。诚实边界不变：一般 hbr 桥、`n1 = 0` 空路径、`outcomeState (evalBlocks … REPL_FN …)` 项级相等仍未闭合；Aeneas/Charon/Rust/runtime 链未证。

## 最新进展（2026-12-27 三十六续，R36）：`replace_unknowns` 无条件（total）`Outcome.ok` 精确等式 + `cEval` `inLoop` 展开引理族

本轮上下文：R35 交付后用户要求继续推进 R36。本轮新增 2 个仿真侧模块（`MirCharonSimRUTotal` 1 条定理、`MirCharonSimLoopStep` 5 条定理），全量 sim 审计覆盖 13 个模块 265 条定理（`#print axioms` 全部 ⊆ `{propext, Classical.choice, Quot.sound}`，0 `sorryAx`）；两个新模块在全新目录 `F:\r36-clean-rebuild-20261227\out` 从源码干净编译（0 warning）。

- **`ru_exact_total`**（[MirCharonSimRUTotal](compiler-aeneas-proof/MirCharonSimRUTotal.lean#L16)）：把 R35 的两条条件精确等式 `ru_all0_exact`（全零路线）与 `ru_hasnz_exact`（非零路线，带“首个非零下标 j”假设）合并为一条**无条件（total）整函数等式**——在 `hmem1/hr1_ha/halign0/hwords/hl2C0/hpil2` 前提下，`cEvalBody F charonAst_did34 s ARGS` 对充分大燃料等于 `if (∀ k < l2L, 第 k 字为 0) then <全零结果状态> else <非零结果状态>` 的 `Outcome.ok (MVal.prod []) …` 精确状态等式，不再需要 j 的存在性假设。
- **`inLoop` 展开引理族**（[MirCharonSimLoopStep](compiler-aeneas-proof/MirCharonSimLoopStep.lean#L23)）：`cEvalF_inLoop_cont` / `cEvalF_inLoop_break` / `cEvalF_inLoop_next` 把一次循环体的 `EvalSpec` 变成 `cEvalF` 恰消耗 1 单位燃料的一步展开；`cEvalF_inLoop_unroll` 是 w 步归纳（一族单步展开合成 `n - w` 次迭代）；`cEvalF_inLoop_terminates` 由展开 + 退出给出整段循环的 `∃ B, ∀ F ≥ B, cEvalF F (.inLoop body (e 0)) = r`。这是 `and_assign`/`or_assign` 主循环 w 不变式在 `cEval` 侧的通用骨架。
- **诚实边界（本轮仍未完成）**：`and_assign`(did12)/`or_assign`(did13) 主循环 w 不变式本体尚未证明，正常 Ok 分支的整函数级 `cEvalBody F charonAst_did12 s (makeArgs algTag) = evalFn PROG F FID_AND s (makeArgs algTag)` 仍未闭合（R35 只到 shape-mismatch 与 badMemS 两条桥）。evalFn 侧对应物是 R34 的块级/循环级证明（`andst_*`/`ls_*` 与 `loopStateAt_*`，约 20MB Lean）；cEval 侧需镜像其 pre-loop（stmts 71..235）→ 每轮循环体（237..713，含内联 `mask_of` did36 帧；非 bb 标签还含 closure 40/41/155/156 帧）→ 退出轮 → post-loop（716..891，含 `replace_unknowns`）。本轮交付的 `inLoop` 展开骨架与 `ru_exact_total` 是 R37 的底座。其余边界同 R35。

## 最新进展（2026-12-27 三十五续，R35）：修正版 D1 完成——12 函数体真实 byte-slice 解析闭环（B1/甲）+ `cEval` 解释器仿真与 `Outcome`/UB 桥（A1）

本轮上下文：R34 交付后按既定顺序推进选项 3「修正版 D1」：**A1（仿真侧）** + **B1/甲（解析侧）** 整轮交付。解析侧对 12 个函数体（6 个函数 `did 12,13,23,25,34,36` + 6 个 closure `did 40,41,155,156,191,212`）在真实 Charon/Aeneas 输出的 byte slice 上证明 `parse (slice ++ rest) = some (ast, rest)`；仿真侧给出纯 Charon AST 解释器 `cEval` 与 `EvalSpec`/`Outcome` 语义模型，证明小函数（`last_mask`/`mask_of`/`check_shape`/`replace_unknowns`）与 6 个 closure 体的一般输入仿真、`Iter::all` 闭包两条路线，以及 `and_assign`/`or_assign` 形状失配与 `badMemS` 的 `Outcome` 桥；`and_assign`/`or_assign` 主循环 `w` 不变式留给 R36。

> 注：本节为最新（R35）状态；下文 R34/R33-C/R32/R31/R30 历史小节内的“本轮”“未启动”等描述对应各自历史轮次。本轮新增 **474 个 `.lean` 文件**（463 个解析侧模块 + 11 个仿真侧模块），共 **17938 个内核定理**全量审计公理 ⊆ `{propext, Classical.choice, Quot.sound}`（0 `sorryAx`、0 警告）。

### 1. B1/甲（解析侧）：12 函数体真实 byte slice 解析闭环（463 个模块 / 17679 条定理）

- **叶子→任务→总装三层结构**：`R35ALeaf*` 351 个叶子模块（每模块 31–32 条短定理，覆盖结构化 AST 节点解析的组合子步进，共 11208 条）；`R35ATask0..80` 81 个任务模块把叶子拼成整函数体的 `parse` 递推（共 6290 条；其中 `R35ATask79`/`R35ATask80` 需 `maxRecDepth 1000000`，`R35ATask80` 单模块 58.1s/5091MB）；`R35ALeavesAll` 汇总 351 叶子；顶层 [charon_all_12_bodies_parse](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L198) 所属 [MirCharonAllBodyParse](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L1) 给 12 个函数体的全部定理（37 条），[MirCharonAstBridge](compiler-aeneas-proof/MirCharonAstBridge.lean#L1) 把 `R35TAST_*` 别名改写到 `charonAst_did*` 名字上（24 条）。
- **12 个函数体的真实切片**（`charonSliceBuf_didX extra := R35TCS_s ++ 125 :: extra`，`125` 为切片后的 lookahead 字节；切片取自未改源码 LLBC `compiler-research-r32-andor-unmod-nodedup.llbc`，sha256 `5f79621d8c3594722c81e9812fa750d9be24a9b6f84ab56e7ce1725fb156a020`）：

| did | 角色 | byte span | 长度 | 解析定理（`∀ extra : List Nat, cBody 1000000 (charonSliceBuf_didX extra) = some (R35TAST_k, 125 :: extra)`） |
|---|---|---|---|---|
| 12 | `and_assign` 函数体 | 325667–583196 | 257529 | [charon_body_parse_did12](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L95) |
| 13 | `or_assign` 函数体 | 587047–845194 | 258147 | [charon_body_parse_did13](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L104) |
| 23 | `check_shape` | 872480–889050 | 16570 | [charon_body_parse_did23](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L113) |
| 25 | `last_mask` | 892647–904252 | 11605 | [charon_body_parse_did25](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L122) |
| 34 | `replace_unknowns` | 929958–984423 | 54465 | [charon_body_parse_did34](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L131) |
| 36 | `mask_of` | 989429–1005185 | 15756 | [charon_body_parse_did36](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L140) |
| 40 | `and_assign` `map_or` 闭包 A | 1017870–1029609 | 11739 | [charon_body_parse_did40](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L149) |
| 41 | `and_assign` `map_or` 闭包 B | 1033985–1045724 | 11739 | [charon_body_parse_did41](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L158) |
| 155 | `or_assign` `map_or` 闭包 A | 1137797–1149536 | 11739 | [charon_body_parse_did155](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L167) |
| 156 | `or_assign` `map_or` 闭包 B | 1153912–1165651 | 11739 | [charon_body_parse_did156](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L176) |
| 191 | `Iter::all` 闭包 191 | 1190468–1197243 | 6775 | [charon_body_parse_did191](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L185) |
| 212 | `Iter::all` 闭包 212 | 1222819–1228371 | 5552 | [charon_body_parse_did212](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L194) |

- **合取与闭式/偏移核对**：[charon_all_12_bodies_parse](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L198) 用一条定理合取 12 个 `∀ extra` 解析等式；[charon_body_parse_did12_closed](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L96)（及各 did 的 `*_closed`）为 `extra = []` 的闭式；[charon_body_span_offsets_did12](compiler-aeneas-proof/MirCharonAllBodyParse.lean#L97)（及各 did 的 `*_span_offsets`）以 `⟨rfl, rfl, rfl⟩` 用内核定义等价核对 `start/end/len` 三个切片偏移。`MirCharonAstBridge`：[charon_ast_def_eq_did12](compiler-aeneas-proof/MirCharonAstBridge.lean#L10) `: R35TAST_k = charonAst_did12 := by rfl`，[charon_body_parse_charonAst_did12](compiler-aeneas-proof/MirCharonAstBridge.lean#L11) 把 `charon_body_parse_didX` 重写到 `charonAst_didX` 上（12 个 did 各一对）。
- **skip 校验（[MirCharonSkipValidation](compiler-aeneas-proof/MirCharonSkipValidation.lean#L1)，100 条）**：`span`/`borrowck`/`comments` 三个 JSON 子句用真实 `skipJson` 校验并跳过（结构化 AST 不含这三个字段）：20 个真实 span（[skipJson_real_span_valid_0](compiler-aeneas-proof/MirCharonSkipValidation.lean#L12) 等 `skipJson_real_span_valid_0..19` 与 `skipJson_real_span_len_0..19`）+ 10 个 ty 校验（`skipJson_real_ty_valid_0..9`）+ 10 个拒绝样本（[skipJson_rejects_trunc_open_obj](compiler-aeneas-proof/MirCharonSkipValidation.lean#L180) 等）+ 10 个损坏 span 的语句层拒绝（[cStmt_rejects_corrupt_span_0](compiler-aeneas-proof/MirCharonSkipValidation.lean#L191) 等）。

### 2. A1（仿真侧）：`cEval` 解释器与 `Outcome` 桥（11 个模块 / 259 条定理）

- **解释器与语义模型**：[MirCharonCEval](compiler-aeneas-proof/MirCharonCEval.lean#L1) 定义 `CEnv`/`CRes`/`CInput`、槽位编码 `encSlot frame slot = frame * 1048576 + slot`、单步 [cEvalStep](compiler-aeneas-proof/MirCharonCEval.lean#L554)、燃料函数 `cEvalF` 与入口 [cEvalBody](compiler-aeneas-proof/MirCharonCEval.lean#L748)、帧收尾 [cOutcomeOfFrame](compiler-aeneas-proof/MirCharonCEval.lean#L336)，以及 `cModel*` 内建函数模型（`map_or`/`and_then`/`is_none`/`vec_len`/`index`/`option_as_ref`/`vec_deref`/`range_next`/`div_ceil` 等）。`cEval` 直接在 R29–R34 的 `MState`/`MVal`/`EvalSpec` 语义域里运行。
- **仿真规则库**：`MirCharonCSimCore`（31 条）给出 `EvalSpec` 单步/组合规则（`evalSpec_stmts_cons`、`evalSpec_assign`、[evalSpec_call_ok](compiler-aeneas-proof/MirCharonCSimCore.lean#L276)、`evalSpec_switch`、`evalSpec_drop_skip` 等）与燃料引理 [cEvalBody_at_fuel_of_evalSpec](compiler-aeneas-proof/MirCharonCSimCore.lean#L136)（`EvalSpec` 到 `∃ f0, ∀ F ≥ f0, cEvalBody F … = cOutcomeOfFrame …`）；`MirCharonCSimModels`（20 条）为 `cModel*` 每条模型函数给出正确性引理；`MirCharonCSimCallLemmas`（5 条）与 `MirCharonCSimExtraLemmas`（15 条）给出 `inModelCall`/`inUserBody` 桥、`drop_do`、`mapOr` 两分支、`iterAll` 步进（[evalSpec_iterAll_step_true](compiler-aeneas-proof/MirCharonCSimExtraLemmas.lean#L105)、[evalSpec_inModelCall_iterAll](compiler-aeneas-proof/MirCharonCSimExtraLemmas.lean#L83)）与 `lookupL` 切片引理。
- **小函数一般输入仿真**：
  - `last_mask`：[last_mask_cEval_exact](compiler-aeneas-proof/MirCharonSimLastMask.lean#L124)（`MirCharonSimLastMask`，5 条）与同型 [last_mask_cEval_exact_s3](compiler-aeneas-proof/MirCharonSimSmall3.lean#L168)（`MirCharonSimSmall3`）：`∃ f0, ∀ F ≥ f0, cEvalBody F charonAst_did25 s [MVal.u (BitVec.ofNat 64 bitLen)] = Outcome.ok (MVal.u (specLastMask bitLen)) s`（零/非零两分支由 `lm_stmts_zero`/`lm_stmts_nz` 经 `lm_body_*` 提升到 `cEvalBody`）；
  - `mask_of`：[mask_of_cEval_exact](compiler-aeneas-proof/MirCharonSimSmall3.lean#L376)（`charonAst_did36`，任意 `w bitLen lastM`）；
  - `check_shape`：[check_shape_cEval_exact](compiler-aeneas-proof/MirCharonSimSmall3.lean#L530)（`charonAst_did23`，任意两 `triValA` 头部，`Outcome.ok (if bitLen1 = bitLen2 then … else …) s`）；
  - `replace_unknowns`（`charonAst_did34` 闭环，`MirCharonSimReplaceUnknowns` 8 条）：全零路线 [ru_all0_chain](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L14)/[ru_all0_body](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L178)/[ru_all0_exact](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L192)/[ru_all0_unknowns_field](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L200) 闭合为 `Outcome.ok` 精确等式并给出 `unknowns` 字段的 `lookupL` 精确值；非零路线 [ru_hasnz_chain](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L208)/[ru_hasnz_exact](compiler-aeneas-proof/MirCharonSimReplaceUnknowns.lean#L390)/`ru_hasnz_unknowns_field` 给出在首个非零词 `j` 的循环前缀处的 `EvalSpec` 链、`∃ eF` 后状态性质与 `unknowns` 字段值（`chain` 结论统一为 `∃ eF, eF.st = s ∧ eF.uw = initUw ∧ (frame 1 非 5 号槽保持) ∧ EvalSpec (.inStmts …) r_fin`）。
- **6 个 closure 体一般输入仿真**（`MirCharonSimClosures`，20 条）：`did 40/41`（`and_assign` 的 `map_or` 闭包）、`did 155/156`（`or_assign` 的 `map_or` 闭包）、`did 191/212`（`Iter::all` 闭包）各有 `cl*_chain`（`EvalSpec` 链）/`cl*_body`（`∃ f0, ∀ F ≥ f0, cEvalBody F charonAst_did* s args = cOutcomeOfFrame 1 r_fin`）/`cl*_exact`（`Outcome.ok v s` 精确等式），代表 [cl40_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L66) / [cl41_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L126) / [cl155_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L186) / [cl156_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L246)，并为 191/212 另给化简版 [cl191_clean_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L303) / [cl212_clean_exact](compiler-aeneas-proof/MirCharonSimClosures.lean#L382)（`ea`, `ew : W`：`cEvalBody F charonAst_did191 s [MVal.prod [], MVal.prod [MVal.ptr (PRef.mk ea [] false)]] = Outcome.ok (MVal.b (ew.toNat == 0)) s`）。
- **`Iter::all` 路线**（`MirCharonCSimIterAll`，16 条）：[iterAll191_all_true](compiler-aeneas-proof/MirCharonCSimIterAll.lean#L160)（前 `n` 个词全零 ⇒ 迭代完成，结论 `∃ eF, eF.st = s ∧ eF.uw = uw ∧ (∀ sl < 1048576, sl ≠ 5 → lookupL eF.locs (encSlot 1 sl) = lookupL locs (encSlot 1 sl)) ∧ EvalSpec (.inIterAll charonAst_did191 …)`）与 [iterAll191_not_all](compiler-aeneas-proof/MirCharonCSimIterAll.lean#L238)（前 `j` 个零、第 `j` 个非零 ⇒ 提前返回），配 `iterAll191IterRef_*` 引用引理、`closure191_user_spec` 用户帧规格，以及 `applyStore_local_field0`/`cInvalidateRvMoves_use_move_field0` 等内存引理。
- **`Outcome` 桥（形状失配与 `badMemS` UB）**（`MirCharonSimEarlyBridge`，16 条；`and_assign` = `charonAst_did12`，`or_assign` = `charonAst_did13`）：
  - 形状失配分支：[and_se_c_exact](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L159) / [or_se_c_exact](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L357)（及各自 `*_chain`、`*_body`）给出 `cEvalBody` 的精确 `Outcome.ok (MVal.en 1 [...]) s` 等式；桥定理 [and_shape_err_bridge_evalFn](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L167) / [or_shape_err_bridge_evalFn](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L365)：形状失配假设（`bitLen1 ≠ bitLen2`、两 `triValA` 头字在 `s.mem`、`< 2^64`）下 `∃ f0, ∀ F ≥ max f0 3, cEvalBody F charonAst_did12 s (makeArgs algTag) = evalFn PROG F FID_AND s (makeArgs algTag)`，另有 [and_shape_err_bridge_cEvalEntry](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L175) 对 `cEvalEntry` 的版本；
  - `badMemS`（`mem = []` 的 R34 零假设初态 UB 见证）：[and_badMemS_cEval_exact](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L192) / [or_badMemS_cEval_exact](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L390)：`∃ f0, ∀ F ≥ f0, cEvalBody F charonAst_did12 badMemS (makeArgs algTag) = Outcome.ub UB_BADVAL badMemS`，桥定理 [and_badMemS_bridge_evalFn](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L206) / [or_badMemS_bridge_evalFn](compiler-aeneas-proof/MirCharonSimEarlyBridge.lean#L404) 将其等于 `evalFn PROG F FID_*`（`F ≥ max f0 1`）。

| 仿真模块 | 定理数 | 内容 |
|---|---|---|
| MirCharonCSimCore | 31 | `EvalSpec` 规则库、燃料 `cEvalBody_at_fuel_of_evalSpec`、观测等价 |
| MirCharonCSimModels | 20 | `cModel*` 内建模型正确性 |
| MirCharonCSimCallLemmas | 5 | `inModelCall`/`inUserBody` 桥 |
| MirCharonCSimExtraLemmas | 15 | assign UB、drop、mapOr、`iterAll` 步进、`lookupL` 引理 |
| MirCharonSimLastMask | 5 | `last_mask_cEval_exact` |
| MirCharonSimSmall3 | 23 | `mask_of_cEval_exact`、`check_shape_cEval_exact`、`last_mask_cEval_exact_s3` |
| MirCharonSkipValidation | 100 | 真实 `skipJson` 校验：span/ty/拒绝样本/损坏 span 拒绝 |
| MirCharonSimEarlyBridge | 16 | 形状失配 + `badMemS` 的 `Outcome` 桥（and/or） |
| MirCharonSimClosures | 20 | 6 个 closure 体（40/41/155/156/191/212）`chain`/`body`/`exact` |
| MirCharonCSimIterAll | 16 | `iterAll191_all_true` / `iterAll191_not_all` |
| MirCharonSimReplaceUnknowns | 8 | `ru_all0_*` / `ru_hasnz_*`（`did 34` 闭环） |

### 3. R35 干净从源码重建、全量公理审计、基线保护与 `SHA256SUMS` 核验

- **干净目录与依赖哈希锁定**：在全新目录 `F:\r35-clean-rebuild-20261227`（运行前断言不存在）中按拓扑序编译 R35 全部 `474` 个库模块（463 解析 + 11 仿真），再编译 `36` 个 `#print axioms` 审计脚本（每份约 500 条指令，合计 17938 条定理），外加 1 次 `EnvFullNamesCheck`（`rc=0`、0 警告、`count=17938`）。`LEAN_PATH` 只含 `<R35 干净目录>/out`（初始为空）+ R34 干净 `out`（47 个 `.olean` 与其仓库 `.lean` 哈希逐一等于 R34 干净摘要）+ R33（37）+ R32（8）+ R31（18）+ R30 v3（43）+ R29 依赖 `out`（71 个 `.lean` 与基线清单哈希逐一相等）+ Aeneas 库；**不含任何开发目录 `.olean`**。
- **串行 Job Object、零警告、零 sorry**：单进程串行执行，Windows Job Object 内存上限 `6144` MB；`474` 个模块 `lean -o` 全部 `rc=0`、0 警告、产出 `.olean`（模块总墙钟 0.49 h，峰值最大 `5075` MB）；`36` 个审计脚本全部 `rc=0`、0 警告（总墙钟 181.6 s）；`17938` 条定理的 `#print axioms` 逐条回报（`theorems_with_axioms + theorems_without_axioms = 17938`，`sorryAx` 未出现，非 STD3 公理 0 条，公理集合分布 `{'Classical.choice,Quot.sound,propext': 48, 'Quot.sound,propext': 12085, '(none)': 5720, 'propext': 85}`）。
- **基线保护与新清单**：旧清单 `SHA256SUMS`（5848 条，sha256 `3f883327a69c2d93a33ad0338e690be19f994e930a3b6dbd35dd4f8282ee97ca`）在应用前核验通过；本轮新增 478 个文件（474 个 `.lean` + 4 个 `compiler-research-r35-*` 结果文件），更新 6 个既有文档；其余 5842 条旧条目逐一哈希未变。新清单 6326 条，sha256 `cd3d54bf7ce2…2368`；清单自校验两遍均 `rc=0`、6326 行 OK、0 失败。

### 4. 保留的诚实边界与 R36 待办

- 仍未证明 Aeneas/Charon 翻译语义可靠性、Rust `core`/`alloc` 实现等价、借用模型、rustc/LLVM/硬件链（同 R34，不变）；本轮全部定理仍在 R29–R34 的具体 `MState`/`EvalSpec` 语义与 `cEval` 解释器内。
- `and_assign`/`or_assign` 主循环 `w` 不变式（`cEval` 侧）留给 **R36**；本轮只给到形状失配分支与 `badMemS` UB 的 `Outcome` 桥。
- `replace_unknowns` 非零路线（`ru_hasnz_*`）只给到首个非零词 `j` 的循环前缀 `EvalSpec` 链与字段性质，未闭合为整函数的 `Outcome.ok` 精确等式（全零路线已闭合）。
- `span`/`borrowck`/`comments` 不在结构化 AST 中：用真实 `skipJson` 校验并跳过（`MirCharonSkipValidation`），不是解析证明的组成字段。
- 6 个 closure 的一般输入仿真带实参形状假设（如 `hidx : w < innerL`、`hvec_mem`、`helem_mem` 等）；191/212 另有 `*_clean_exact` 化简版。

## 2026-12-26 三十四续（R34）：去 `RunGoodOn`/`∃` 显式 `Outcome` 等式与任意初态 `InitStateSpec` 推广核验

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

## 2026-12-26 三十三续（R33-C）：全长度越界 `.panicked` 分类与 `algTag` 全值补全核验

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

## 2026-12-26 三十二续：`stdOsFFI2`/`S_PROG` 双状态执行模拟、形状分支精确等式与未改源码工具实测核验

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

## 2026-12-26 三十续：`or_assign` 普适 `∀`、`and`/`or` 统一 `RunGoodOn` 与精化分配器模型/统一 FFI 契约核验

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

## 2026-12-26 二十九续：`and_assign` 普适 `∀` 正常路径 `Ok`、std ULLBC 链到 extern 与 43 模块干净重建/1042 定理公理审计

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

## 2026-12-25 二十八续：显式堆分配/Drop MIR 模型、128 用例内核语料与未改源码 Aeneas `count_unknowns`/读取器 `WP.spec` 证明及 83 模块干净重建审计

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

## 2026-12-25 二十七续：单整段 `String` 切行解析桥、可写 `mem` 与 `TriVec::not` 干净整链重编译与 627 项公理审计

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

## 2026-12-25 二十六续：官方 Miri SB/TB 运行与越界 UB 捕获核验、`String` 桥干净整链重编译与 583 项公理审计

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

## 2026-12-25 二十五续：9 个 `MirFull` 解析/指针/unwinding 模块干净编译、34 项公理审计、`.mir` 逐字节 provenance 与编译器 UB-check/CTFE 交叉核验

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

## 2026-12-25 二十四续（Option B）：`CountIteratorMirEquiv` 编译/公理审计、AST 与真实 MIR 对应核验及历史链接清理核验

**Lean 核验口径**：`CountIteratorMirEquiv.lean` 与 `AuditCountIteratorMir.lean` 在 D 盘独立目录、独立 `lean.exe` 进程（先删目标 `.olean`）重编译/审计，日志均 `EXIT=0`、0 警告、无 `sorryAx`；去注释代码正则断言 0 个 `axiom` 声明、0 个 `sorry`/`admit`。自写审计解析器处理跨行 `#print axioms` 并同时统计 `depends on axioms` 与 `does not depend on any axioms`（26 个预期审计项全部在解析结果中且数量相等），断言每项公理集合 ⊆ `{propext, Classical.choice, Quot.sound}`。

| 模块（命名空间） | 规模 / 卫生 | `#print axioms` 审计 | 主定理（在 `CountMir.evalBlocks` 片段语义内） | 实测日志 |
|---|---|---|---|---|
| [CountIteratorMirEquiv.lean](compiler-aeneas-proof/CountIteratorMirEquiv.lean)（`CountMir`）+ [AuditCountIteratorMir.lean](compiler-aeneas-proof/AuditCountIteratorMir.lean) | 1485 行；0 axiom/sorry/admit；`EXIT=0` 0 警告 | 26 项全为标准三公理子集（5 项 0 公理） | `count_unknowns_mir_rewrite_equiv`（第 1410 行，未改迭代器/闭包 MIR 与改写 `while` MIR 对所有 `len ≤ 2^60-1` 输入结果相等且等于 `unknownsSum`）；`count_unknowns_mir_toNat_spec`（第 1473 行，非回绕下 `.toNat` = 精确 `Nat` popcount 和）；`spec_iter_fold`/`rewrite_loop` 循环归纳 | [typecheck](compiler-research-count-mir-iter-typecheck.log)（EXIT=0 0 警告）；[axioms](compiler-research-count-mir-iter-axioms.log)（EXIT=0，26 项标准公理） |

**AST 与真实 `.mir` 程序对应核验（本次实测脚本输出）**：

| 函数 AST | 对应 `.mir` 与行号 | 块标签集合匹配 | 各块（真实非 Storage 语句数, 折叠指针临时数, Lean AST 语句数） | 核验结论 |
|---|---|---|---|---|
| `fnMainUnmod` | 未改全库 `.mir` 29106–29150 | 是（`0..5`） | b0:(1,0,1), b1:(0,0,0), b2:(0,0,0), b3:(0,0,0), b4:(1,0,1), b5:(2,0,2) | PASS（每块 1 终结符） |
| `fnOuterClosure` | 未改全库 `.mir` 29152–29263 | 是（`0..1`） | b0:(13,12,1), b1:(0,0,0)（b0 折叠 12 个 `NonNull`/`Transmute`/`Offset` 临时赋值进 `iterFromVec`） | PASS（每块 1 终结符） |
| `fnCountOnesClosure` | 未改全库 `.mir` 29265–29286 | 是（`0..1`） | b0:(1,0,1), b1:(1,0,1) | PASS（每块 1 终结符） |
| `fnMainRewrite` | 新导出改写 `.mir` 29106–29271（[MIR cargo 日志](compiler-research-count-rewrite-mir-cargo.log) `CARGO_MIR_EXIT=0`） | 是（`0..9`） | b0:(1,0,1), b1:(5,0,5), b2:(6,2,4), b3:(0,0,0), b4:(0,0,0), b5:(0,0,0), b6:(1,0,1), b7:(5,0,5), b8:(2,0,2), b9:(3,0,3)（b2 折叠 `_19`/`_17` 2 个裸指针临时赋值） | PASS（每块 1 终结符） |

- 改写工作区源一致性：程序断言 `count-real-ws` 的 `src/`（20 个文件）路径集合与真实 `src/` 相同，逐字节差异**仅 `bulk.rs`**，且 diff 仅为 `count_unknowns` 单个函数体（与 [最小改写 diff](compiler-real-count-minimal-rewrite.diff) 一致）。[改写版完整 MIR](compiler-research-count-rewrite-full.mir)SHA-256 已写入 cargo 日志 `MIR_FILE_SHA256=` 并经交付副本复核一致；[改写 `count_unknowns` MIR 摘录](compiler-research-count-rewrite-mir-excerpt.txt) 由交付完整 `.mir` 第 29106–29271 行直接生成。
- std 源码溯源：[core std 源码片段与哈希](compiler-research-r25-core-std-excerpts.txt) 包含 6 个 `core` 源文件的 SHA-256（已程序断言与工具链 `rust-src` 文件当前哈希相等）及 11 段逐字源码片段（`Option::map_or`、`Sum` 宏及 `usize` 实例、`map_fold`、`Map::next`、`Map::fold`、`is_empty`/`len`、`Iter::next`、`Iter::fold`、`count_ones`/`ctpop`、`Iterator::sum`）。
- **原生经验证据对照（非本轮形式定理的一部分）**：[第 23 轮原生差分日志](compiler-research-native-diff-harness.log) 中 `SECTION_C_count_unknowns PASS cases=2000000`（第 23 轮真实未改 crate vs 改写 crate 200 万例 0 失配）。

**历史相对链接清理核验（按用户确认顺手执行）**：`trit-parity-results/VERIFICATION.md` 原含 13 个形如 `](trit-parity-results/...)` 的相对链接实例（去重后 12 个不同字符串，位于原第 133–183 行历史段落），在 `trit-parity-results/` 目录内解析时会拼成双重 `trit-parity-results/trit-parity-results/...`。本轮仅把这 13 处链接目标 URL 的 `trit-parity-results/` 前缀去掉，13 个目标文件经程序断言**全部在磁盘存在且全部在 `SHA256SUMS` 中**；链接文字与历史正文未改一字。修复后全文件相对链接检查：**0 个断链**。

**明确边界**：上述等价在 `CountMir.evalBlocks` 预算化片段解释器语义内成立，非官方 rustc/Miri 语义或 Charon/Aeneas 翻译可靠性证明；手工 AST 转录无解析器正确性证明（仅有块/语句计数程序核验）；std 外部泛型按 `rust-src` 体建模为 AST；裸指针构造抽象为切片窗口；panic/UB 为终止错误码（已证 `.val` 路径不触发）；`usize` 加法回绕（`Nat` 精确和另需 `sum < 2^64`）。Option B 剩余 `and_assign`/`or_assign` 真实 MIR 闭包等价与未改源 Charon 提取 Lean 精化推回仍未完成。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5449 条 = 二十三续清单 5440 条 + 二十四续新增 9 条，exit 0、5449 行 `: OK`、0 FAILED）。

## 2026-12-25 二十三续：形式片段语义内 fmt 替换、MIR/LLVM 片段等价、raw-pointer 多 loan 与容量重分配证明核验

**Lean 核验口径**：5 组模块分别在 D 盘独立目录、独立 `lean.exe` 进程（先删目标 `.olean`）编译与审计，日志均 `EXIT=0` 且 0 警告、`sorryAx` 不存在；Python 去注释后正则断言 10 个 `.lean` 文件 0 个 `axiom` 声明、0 个 `sorry`/`admit`；自写解析器处理跨行 `#print axioms` 并同时统计 `depends on axioms` 与 `does not depend on any axioms`（避免漏计 0 公理项），断言全部 131 项公理集合 ⊆ `{propext, Classical.choice, Quot.sound}`。另对 18 段 Aeneas 替换块做了 raw 原文与交付 `.lean` 双向逐字子串回放断言（18/18 通过）。机器汇总见 [compiler-research-r24-verification-summary.json](compiler-research-r24-verification-summary.json)，[bridge JSON](compiler-research-real-dependency-bridge.json) 的 `round24_formal_semantics_equiv_and_rawiter_capvec`。

| 模块（命名空间） | 规模 / 行数 | `#print axioms` 审计（EXIT=0、0 警告） | 主定理覆盖（均为本文明确形式片段内的定理） | 实测日志 |
|---|---|---|---|---|
| [VerbatimCoreFmtSubstProof.lean](compiler-aeneas-proof/VerbatimCoreFmtSubstProof.lean)（`VerbatimSubst`）+ [AuditVerbatimCoreFmtSubst.lean](compiler-aeneas-proof/AuditVerbatimCoreFmtSubst.lean) | 660 行；0 axiom/sorry/admit | 32 项全部标准三公理子集（0 项 0 公理） | 18 段逐字 Aeneas `def` 在具体 `core.fmt`（`ByteArray` `Formatter`）上 elaboration；`verbatim_fmt_fresh_buf` 精确中文+十进制字节；`v_panic_format_sequence_exact` 精确消息序列而闭包仍 `fail .panic`；与 `trit_core` `word`/`try_word`/`get`/`try_get` 逐点相等及 `v_word_lt`/`v_word_ge_panic` 等迁移 | [typecheck](compiler-research-verbatim-fmt-subst-typecheck.log) EXIT=0 0 警告；[axioms](compiler-research-verbatim-fmt-subst-axioms.log) 32 项标准公理 |
| [MirFragmentRewriteEquiv.lean](compiler-aeneas-proof/MirFragmentRewriteEquiv.lean)（`MirFrag`）+ [AuditMirFragment.lean](compiler-aeneas-proof/AuditMirFragment.lean) | 480 行；0 axiom/sorry/admit | 17 项：13 定理标准三公理，4 CFG `def` 0 公理 | 无 fuel `MCode` 解释器下 `assign_loop_obs_equiv`（任意 `isOr`/`n`、`loopW+n ≤ selfOnes.length` 下 `(selfOnes, newUnk)` 等价）与 `count_loop_obs_equiv`（任意 `n`、初态 `(countAcc, loopW, selfOnes, newUnk)` 等价） | [typecheck](compiler-research-mir-fragment-equiv-typecheck.log) EXIT=0 0 警告；[axioms](compiler-research-mir-fragment-equiv-axioms.log) 17 项全 ⊆ 标准 3 |
| [RawIterMutMultiLoanProofs.lean](compiler-aeneas-proof/RawIterMutMultiLoanProofs.lean)（`RawIterModel`）+ [AuditRawIterMutMultiLoan.lean](compiler-aeneas-proof/AuditRawIterMutMultiLoan.lean) | 666 行；0 axiom/sorry/admit | 37 项全部标准三公理子集（10 项 0 公理） | `rawNext` 不结束旧 loan、释放/错 `allocId`/越界写拒绝；`rawIterCollect_fresh` 地址 `Nodup`；`raw_iter_multi_loan_disjoint_writeback` 多句柄并存写全成功、各自读回、其余地址与 `endAddr` 后地址不变；顺序写回纪律下与 Aeneas `enumerateIterMut*` 任意 `n` 步精确桥（含 `not` `~~~`） | [typecheck](compiler-research-rawiter-multiloan-typecheck.log) EXIT=0 0 警告；[axioms](compiler-research-rawiter-multiloan-axioms.log) 37 项标准公理 |
| [VecReallocAllocProofs.lean](compiler-aeneas-proof/VecReallocAllocProofs.lean)（`VecReallocModel`）+ [AuditVecReallocAlloc.lean](compiler-aeneas-proof/AuditVecReallocAlloc.lean) | 451 行；0 axiom/sorry/admit | 19 项全部标准三公理子集（6 项 0 公理） | 接已证 `BorrowAllocProof` 分配器：`vecNew_spec`、`vecPush_in_place_spec`（不改指针/`cap`/其他块读）、`vecPush_realloc_spec`（旧 `allocId` 所有读写 UAF `none`）、`vecPushList_spec`（`elems.flatten` 拼接）、`vecTruncate_spec`（堆/`cap` 不变）与 `truncate_then_push_in_place` | [typecheck](compiler-research-vec-realloc-typecheck.log) EXIT=0 0 警告；[axioms](compiler-research-vec-realloc-axioms.log) 19 项标准公理 |
| [LlvmFragmentSemanticsProofs.lean](compiler-aeneas-proof/LlvmFragmentSemanticsProofs.lean)（`LlvmFrag`）+ [AuditLlvmFragment.lean](compiler-aeneas-proof/AuditLlvmFragment.lean) | 903 行；0 axiom/sorry/admit | 26 项全部标准三公理子集（5 项 0 公理） | `LlvmFrag` 解释器下 5 个探针全输入桥接到 `StdRichFmtProof`：`count_ones`=`popcount64` 桥、LLVM `select` 的 `map_or`/`is_none_or`（`tag<2`）、无分支 `add` 的 `unwrap_or_else`、含 PHI/GEP/`load`/回边 `br` 的 `slice_all` 循环 = `sliceIterAllModel`（`s.1 < 2^60` 且栈槽与切片不交） | [typecheck](compiler-research-llvm-frag-typecheck.log) EXIT=0 0 警告；[axioms](compiler-research-llvm-frag-axioms.log) 26 项标准公理 |

**溯源回放核验**：`TritCoreQbwRaw.lean` 中 18 段 raw `def` 原文块与 [compiler-research-verbatim-fmt-subst-rename-map.json](compiler-research-verbatim-fmt-subst-rename-map.json) 的 `raw_block` 18/18 逐字子串匹配，映射后 `mapped_block` 18/18 逐字子串匹配交付 `VerbatimCoreFmtSubstProof.lean`。

**LLVM/MIR 与真实源码对照（文本/抽象对应，非解析证明）**：
- `default` 与 `+popcnt` 两份提取函数 `.ll`（[popcnt](compiler-research-std-probes-popcnt-functions.ll)、[default](compiler-research-std-probes-default-functions.ll)）经程序核验 **SHA-256 均为 `d8418102d31cf7c551e2da02a8eb8aa9ebe5a0c95f23ddd26d0fb45ca98130cf`（逐字节相同）**；IR 层均调用 `@llvm.ctpop.i64`，说明 `popcnt` 机器指令选择在后端进行（第 23 轮 `popcnt_text=False` 只是 IR 文本事实）。模块 C3 的 5 个 AST 对照该 `.ll` 逐指令转录（`!range !6 = {i64 0, i64 2}` 对应 `tag < 2` 前提，`%s.1` 的 `range(i64 0, 1152921504606846976)` 对应 `< 2^60` 前提）。
- [已归档全库 MIR](compiler-research-trit-core-orig-full.mir) 中 `count_unknowns` 在第 29106 行（含 `map`/`sum` 闭包，第 29152 行）、`and_assign` 第 30098 行、`or_assign` 第 31147 行。模块 B 公式与 `bulk.rs`（SHA-256 `0077cda3…`）第 326/367 行位运算一致，但**模块 B 程序是对循环体控制流模式的标量化抽象，未解析也未模拟真实 MIR 的 `zip`/`map`/`sum` 迭代器与闭包状态机**，循环次数 `n` 外部给定，观测不含循环后 `replace_unknowns`。

**原生 `rustc` corroboration（经验测试，非形式等价证明）**：[compiler-research-r24-native-corroboration.rs](compiler-research-r24-native-corroboration.rs) 经 `rustc 1.102.0-nightly (739adecd4 2026-11-24) -O` 编译运行，[日志](compiler-research-r24-native-corroboration.log) `BUILD_EXIT=0`、`RUN_EXIT=0`、0 编译警告、`R24_NATIVE_ALL_PASS`：

| 原生测试段 | 实测结果 | 性质 |
|---|---|---|
| `R24_NATIVE_itermut_multi_loan` | PASS `cases=100000` | 安全 Rust 同一 `IterMut` 收集全部 `&mut u64` 同时存活、随机排列乱序写回与纯模型一致 |
| `R24_NATIVE_raw_cursor_disjoint` | PASS `cases=100000` | 不相交元素 raw 指针多句柄写回与模型一致（无重叠引用同时物化） |
| `R24_NATIVE_vec_truncate` | PASS `cases=200000 in_place_push=198667 grow_push=1333` | `truncate` 保持 `capacity`/`as_ptr`；`len < cap` 后 `push` 全保持 `as_ptr`/`capacity` 不变 |
| `R24_NATIVE_vec_push_seq` | PASS `cases=20000 in_place_steps=702269 full_at_push_steps=87603` | 共 789,872 次 push 与列表模型全等（原地 702,269、满容量增长 87,603） |
| `R24_NATIVE_count_ones` / `option_result_select_add` / `slice_all` | 各 PASS `cases=1000000` | `count_ones` vs 64 位手算、Option/Result 闭包及 LLVM select/add 公式、slice all vs fold 全等 |

**本轮后仍开放的硬边界（诚实声明，不冒充完成）**：
1. **std / prelude / 真实 `core::fmt` 与 `core::alloc` 端到端等价未证**：namespace 替换只在本模块 elaboration 解析到具体 fmt，未替换 Aeneas 编译 prelude 包；`Formatter` 为简化字节缓冲，panic 仍为抽象 `fail .panic`；未证真实 `core::fmt`/`panic` 运行时机器码等价，也未证真实 `RawVec`/`GlobalAlloc`/`realloc` 原地扩块分支、容量溢出 panic、OOM 路径与机器码。
2. **LLVM 等价仅在 `LlvmFrag` 片段解释器语义内成立**：非官方 LLVM LangRef/Alive2 语义或后端/机器码证明；未建模 `poison`/`undef`、子字长内存访问/字节拼装；`asm sideeffect` 屏障与 `lifetime` 内建模为 `.nopInst`；AST 为手工对照转录而非经证解析器输出。
3. **MIR 改写等价仅在 `MirFrag` 标量化片段内成立**：未解析/模拟真实 rustc MIR 的 `zip`/`map`/`sum` 迭代器与闭包状态机，未证 `count_unknowns` 真实源码 `map().sum()` → `while` 在官方 Rust/MIR 语义下的等价（源码级该改写仍只有纯 List 模型等价与第 23 轮 200 万次原生差分经验证据）；未证 Charon/Aeneas 翻译器可靠性。
4. **raw-pointer 多 loan 与 Aeneas 模型的边界**：多句柄不相交写回在 `RawIterModel` 内证明（句柄由 `allocId`/`live`/`Option` 抽象）；与 Aeneas 延迟 `back` 闭包模型的任意 `n` 步等价仅在**顺序先写后 `next`** 纪律下证得，任意交错多 loan 写时序下的等价与官方 SB/TB/Miri 语义等价仍开放。

`SHA256SUMS` 已重算并全量 `sha256sum -c` 校验通过（共 5440 条 = 全部 5416 条历史路径 + 24 个二十三续新增文件，exit 0、5440 行 `: OK`、0 FAILED）。

## 2026-12-25 二十二续：std/fmt 模型规格、`IterMut` loan 模型、借用树/分配器/ABI 形式证明与原生 `rustc` 实测核验

**Lean 核验口径**：三组模块分别在 D 盘独立目录、独立 `lean.exe` 进程（先删目标 `.olean`）编译，`EXIT=0` 且 0 警告；Python 正则断言 6 个 `.lean` 文件 0 个 `axiom` 声明、0 个 `sorry`/`admit`；审计脚本解析多行 `#print axioms` 输出并断言每个公理集合 ⊆ `{propext, Classical.choice, Quot.sound}`。被证 std/适配器模型 `def` 直接从已用 concrete 逐字提取。

| 模块 / 内容 | 规模与卫生 | 主定理覆盖 | 实测日志 |
|---|---|---|---|
| [StdRichFmtProofs.lean](compiler-aeneas-proof/StdRichFmtProofs.lean)（`StdRichFmtProof`） | 595 行；0 axiom/sorry/admit | Option/Result 惰性（含 panic 闭包不调用）、`is_none_or=map_or(true)`、任意游标/谓词 `sliceIterAllModel` 规格、`truncate`/`sliceLastMut` 契约、`popcount64=BitVec.cpop.toNat`（纯归纳，无 `bv_decide` 原生公理）；富 `ByteArray` fmt 模型调用 `fmt`、解码精确 Aeneas 模板字节码，证明精确中文 `Display` 字节与 `rich_panic_model_spec`（`fail .panic` + 消息恢复） | [typecheck](compiler-research-std-richfmt-typecheck.log) EXIT=0 无警告；[axioms](compiler-research-std-richfmt-axioms.log) 38 项全为标准公理子集 |
| [IterMutAdapterModelProofs.lean](compiler-aeneas-proof/IterMutAdapterModelProofs.lean)（`IterMutModelProof`） | 490 行；0 axiom/sorry/admit | 逐字 `enumerateIterMut*`：`back` 写捕获 `idx` 忽略返回索引 tag、不同索引写回交换；单 loan 状态机 `WfLoan` 保持、活 loan/错 token 拒绝、槽位隔离/持久化、完整 loan 周期及适配器单周期对应 | [typecheck](compiler-research-itermut-model-typecheck.log) EXIT=0 无警告；[axioms](compiler-research-itermut-model-axioms.log) 26 项全为标准公理子集 |
| [BorrowTreeAllocLayoutProofs.lean](compiler-aeneas-proof/BorrowTreeAllocLayoutProofs.lean)（`BorrowAllocProof`） | 1522 行；0 axiom/sorry/admit | 父指针借用树 `BTreeWf` 保持/祖先不变/off-path 更新 + 6 组 `decide` 场景；抽象分配器 `WfM` 保持、use-after-free 拒绝、写后精确读回、地址重用下 provenance 分离；`repr(C)` 布局对齐/不重叠/界内定理与 0 公理闭实例 | [typecheck](compiler-research-borrow-alloc-layout-typecheck.log) EXIT=0 无警告；[axioms](compiler-research-borrow-alloc-layout-axioms.log) 36 项全为标准公理（3 项 0 公理） |

**原生 `rustc` 差分核验（真实编译未改 `trit-core` 源码）**：`rustc 1.102.0-nightly (739adecd4 2026-11-24)`，`cargo build --release --offline` `BUILD_EXIT=0`，`RUN_EXIT=0`，日志尾 `HARNESS_ALL_PASS`。scratch `trit-core-orig` 的 `src/`（20 文件）经程序逐字节断言等于真实 `src/`（仅包名改 `trit-core-orig`）；两个改写 crate 的 `src/` 分别逐字节等于 round21 `assign-real-ws` 与 round22 `count-real-ws`。固定种子 `0x20261225deadbeef`，用例数直接从日志解析求和：

| 差分套件 | 用例数（实测 PASS） | 对比内容 |
|---|---:|---|
| `count_ones` vs `popcount64` 模型 | 3,000,000 | 真实 `u64::count_ones()` 与列表位计数模型 |
| `Option`/`Result` 模型与闭包调用次数 | 2,000,000 | `map_or`/`is_none_or`/`as_ref`/`unwrap_or_else`/`get_or_insert_with` 值与闭包调用次数、惰性，`is_none_or=map_or(true)` |
| `slice Iter::all` 任意游标模型 | 2,000,000 | 跳过 `k` 项的真实迭代器 `.all` 与 `(slice.drop k).all` 模型，含短路谓词调用次数 |
| `Vec::truncate` 模型 | 2,000,000 | 真实 `truncate` 与 `List.take` 模型及 `n ≥ len` 不变 |
| `slice::last_mut` 写回模型 | 2,000,000 | 真实 `&mut` 读写、双写覆写与 `back(None)`/`back(Some)` 模型 |
| 富 fmt 模型（跑 Aeneas 模板字节码） | 2,000,000 | 模型输出与真实 `thiserror` `format!("{}")` 逐字节相等（另含逐字段十进制字节对比） |
| 真实 panic `String` 载荷三方一致 | 300,000 | `catch_unwind` 真实 `word`/`get`/`from_binary` panic 载荷 == `format!("{e}")` == 富模型输出 |
| `and_assign` 源改写三方一致 | 1,000,001 | 未改真实 crate vs 最小改写 crate vs 参考实现（`Result` 与物理切片） |
| `or_assign` 源改写三方一致 | 999,999 | 同上（`and_assign`+`or_assign` 合计 2,000,000） |
| `count_unknowns` 循环改写四方一致 | 2,000,000 | 原 `map().sum()`、改写循环、切片 popcount 和、逻辑 Unknown 数 |
| `not` 真实 `IterMut` vs 适配器循环移植 | 2,000,000 | 真实 `iter_mut().enumerate()` 与适配器写回循环（含注入错误索引 tag） |
| **合计（从日志解析求和）** | **19,300,000** | **0 失配**（[完整日志](compiler-research-native-diff-harness.log)，含真实 crate 预存 `kani` cfg 警告） |

**编译器文本与借用检查证据（如实分类为经验/文本证据）**：
- 借用检查三组实测（[源码与日志](compiler-research-itermut-borrowck-tests.log)）：A std `IterMut` 同时持有两个 `&mut` 元素 `EXIT=0`；B 迭代器存活时改写原切片 `EXIT=1`（`E0503`/`E0506`）；C reborrow 绑定 lending iterator 跨 `next` 双 loan `EXIT=1`（`E0499`）。**由 A 修正模型口径**：单 loan `LoanState` 对应 lending/`for` 循环体每轮作用域契约，不外推到 std `IterMut` 全部能力；std 多 loan 内部 raw pointer 不相交不变式未形式化。
- LLVM IR（构建 `LLVM_DEFAULT_EXIT=0`、`LLVM_POPCNT_EXIT=0`，[default excerpt](compiler-research-std-probes-default-functions.ll)、[full ll](compiler-research-std-probes-default.ll)）：`count_ones` → `@llvm.ctpop.i64` + `trunc`；`map_or`/`is_none_or` → `select`；`unwrap_or_else` → 优化为无分支 `add`。真实 `not` 完整 MIR（[excerpt](compiler-research-real-not-mir-excerpt.txt)、[full mir](compiler-research-trit-core-orig-full.mir)，`CARGO_MIR_EXIT=0`）含 `std::slice::IterMut`、`Enumerate` 与 `Option<(usize, &mut u64)>`。
- ABI：`repr(C)` S1/S2/S3 经程序核验 **Lean 定理值 == Lean `#eval` == rustc `size_of`/`align_of`/`offset_of!`**（[abi-crosscheck.log](compiler-research-abi-crosscheck.log) `ABI_CROSSCHECK_OK`，[Lean #eval](compiler-research-abi-lean-eval.log)）。`repr(Rust)` 类型尺寸仅观测记录。

**三项研究目标在本轮后仍开放的硬边界**：
1. **具体 std 模型与真实 `core`/`alloc` 等价：未证明**。模型性质证明、富平行 fmt 模型与 19.3M 差分/LLVM 观察均不构成对真实 `core`/`alloc` 实现或 LLVM 语义的形式等价证明；Aeneas prelude 的 fmt 桩未在原 prelude 中替换。
2. **Rust 语义层面的源码改写等价与 `IterMut` 适配器等价：未证明**。无形式化 Rust/MIR 语义下的改写等价或适配器等价证明；差分测试仅覆盖测试样本域。
3. **完整 Stacked Borrows/Tree Borrows 与 allocator/provenance/ABI：未完成**。借用树是自定义局部模型（非官方 Miri 规范，未与 Miri 对拍，无 protector/完整并发规则）；分配器为抽象模型（`Nat` 字节单元、bump+槽位重激活，无真实 `GlobalAlloc`/`realloc`/整数指针 provenance）；ABI 仅证简单 `repr(C)` 字段布局（`repr(Rust)` 无稳定 ABI 保证，未建模调用约定）。

## 2026-12-25 二十一续：剩余 5 个真实 `bulk.rs` 方法精化、`21+1` 方法模型全覆盖与范围限定改写等价

**核验方式**：在 D 盘 `lean-fixed` 工具链下，每个模块在独立目录、独立 `lean.exe` 进程编译，编译前删除目标 `.olean`；审计脚本解析全部 `#print axioms`（含跨行输出）断言仅含 `propext`/`Classical.choice`/`Quot.sound` 子集，且日志以 `EXIT=0` 结束、无 `sorryAx`/warning。本轮新增 concrete/proof `.lean` 文件经正则检查 0 个 `axiom` 声明、0 个 `sorry`/`admit`。未改源与最小改写的源码差异均以字节级断言验证。

| 组 / 覆盖方法 | 源保真度与 concrete 适配 | 主定理（模型类型） | 实测日志与公理审计 |
|---|---|---|---|
| QBW：`is_binary`、`to_bools`、`try_word`、`word`（另含本地 `try_get`、`get`） | 本地 `src/`（20 文件）与真实逐字节一致；raw 8 公理，concrete 替换 5 条 Option/Result/slice-all 公理、删未用 `Iterator.all.default`、`&T` Display 委托 `DisplayInst.fmt x f`（0 axiom/sorry） | `is_binary_refines`（对 `Packed.isBinaryB`）、`to_bools_refines`（对 `Packed.toBools`）、`try_word_refines`/`try_word_lt`/`try_word_ge_err`（对 `tryWord`）、`word_lt`/`word_ge_panic`（对 `TriPlane.wordAt` / `fail .panic`）、`try_get_refines`/`get_lt`/`get_ge_panic`；均在 `trit_core.bulk.TriVec` 上（前提 `ReadLocalInv` 及所需 `TailZero`/界条件） | [raw typecheck](compiler-local-real-qbw-raw-typecheck.log) EXIT=0；[concrete](compiler-adapted-real-qbw-concrete-typecheck.log)、[helpers](compiler-adapted-real-qbw-helpers-typecheck.log)、[read](compiler-adapted-real-qbw-read-typecheck.log)、[word](compiler-adapted-real-qbw-word-typecheck.log)、[bool](compiler-adapted-real-qbw-bool-typecheck.log)、[wordmethod](compiler-adapted-real-qbw-wordmethod-typecheck.log) 全部 EXIT=0；[axioms](compiler-adapted-real-qbw-axioms.log) 24 项仅标准公理 |
| COUNT：`count_unknowns`（另 `len`/`is_empty`/`words`） | scratch `src/` 仅 `bulk.rs` 的 `count_unknowns` 函数体由 `iter().map().sum()` 改为索引 `while` 循环（[diff](compiler-real-count-minimal-rewrite.diff)）；raw 2 公理，concrete 以 `popcount64`/`optionAsRef` 替换（0 axiom/sorry） | `count_unknowns_refines`/`_packed`/`_of_wellFormed`/`_packed_of_wellFormed`（对 `HeapVec.countUnknowns`/`Packed.countUnknowns`）、`len_refines`/`is_empty_refines`/`words_refines` | [raw typecheck](compiler-adapted-local-count-raw-typecheck.log) EXIT=0；[concrete](compiler-adapted-real-count-concrete-typecheck.log)、[helpers](compiler-adapted-real-count-helpers-typecheck.log)、[proof](compiler-adapted-real-count-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-count-axioms.log) 14 项仅标准公理 |
| 范围限定改写等价纯模型证明 | 纯 Lean `List`/`Nat`/`U64` 表达式模型（真实 `trit_core.algebra.Algebra` 与 `popcount64` 模型） | `idxLoopSum_eq_total_add_map_sum`、`count_unknowns_refines_map_sum`、`count_unknowns_refines_idx_loop_sum`、`and_block_rewrite_equiv`、`or_block_rewrite_equiv` | [count typecheck](compiler-adapted-real-count-rewrite-equiv-typecheck.log)、[count axioms](compiler-adapted-real-count-rewrite-equiv-axioms.log)、[block typecheck](compiler-adapted-real-assign-block-equiv-typecheck.log)、[block axioms](compiler-adapted-real-assign-block-equiv-axioms.log) 全部 EXIT=0；仅 `propext`/`Quot.sound` 或标准三公理 |

**全 `bulk.rs` 方法模型覆盖（更正计数后共 21 个公开 + 1 个私有方法）**：

- `bulk.rs` 实际 **21 个 `pub fn` 公开方法**（更正对话中“20 个”的口误），加私有 `replace_unknowns` 共 22 个方法，全部有真实 crate 提取模型精化定理且上述主定理审计仅标准三公理。
- **未改源码的公开方法（18 个）**：`from_binary`、`try_from_binary`、`from_bools`、`from_ternary`、`to_bools`、`len`、`is_empty`、`words`、`is_binary`、`ones`、`unknowns`、`get`、`try_get`、`set`、`try_set`、`word`、`try_word`、`not`。其中 `not` 源未改但 Lean 模型使用 `enumerateIterMut*` 兼容适配器（raw `not` 因 `IterMut` 签名 `EXIT=1`）；`len`/`is_empty`/`words`/`from_binary`/`try_from_binary`/`ones`/`unknowns` 的主未改源证明来自真实选择性包提取，`get`/`try_get` 同时有包提取与本地提取两套证明。
- **最小源码改写副本上的公开方法（3 个）**：`and_assign`、`or_assign`（`let (o,x)=match alg` 逐分支内联，[diff](compiler-real-assign-minimal-rewrite.diff)，审计 [assign axioms](compiler-adapted-real-assign-axioms.log) 仅标准三公理）和 `count_unknowns`（本轮索引循环改写）。私有 `replace_unknowns` 源函数体未改（审计 [replace axioms](compiler-package-real-replace-axioms.log) 仅标准三公理）。
- **明确边界**：这是真实 crate 提取模型在各自具体 std 模型替换、适配器与记录源码改写下的覆盖，**不是** Rust 源码到 `HeapVec` 的端到端语义证明。Charon/Aeneas 翻译可靠性、具体 std 模型与真实 `core`/`alloc` 等价（含 fmt `Unit` 模型与 `popcount64`）、Rust 源码/MIR 层面的改写等价与 `IterMut` 适配器等价、完整 Stacked Borrows/Tree Borrows 与 allocator/provenance/ABI、完整 rustc/LLVM/机器码链均仍未证明。

## 2026-12-25 二十续：五项选定任务推进——真实操作精化与 `Display` 公理清零

**本轮以下所有审计定理的 `#print axioms` 均只有 `[propext, Classical.choice, Quot.sound]`（无 `sorryAx`、无 `Display.fmt`、无自定义公理）。源改动与模型适配逐组如实列出；各组在独立 Lean 进程验证。**

| 项目 / 真实操作 | 源保真度与模型适配 | 证明定理 | 验证与审计证据 |
|---|---|---|---|
| 1. `try_set` / `set` | `src/` 与真实 crate 逐字节一致；concrete 做模式语法消歧、5 公理替换、去判别元数据（0 axiom/sorry） | `try_set_refines`、`set_refines_lt`、`set_refines_ge` | [proof](compiler-adapted-real-set-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-set-axioms.log) 仅标准三公理 |
| 2. `not` | `src/` 逐字节不变；Lean concrete 移除冲突 `IterMut` impl、用 `enumerateIterMut*` 适配器替换 `next`/`enumerate`、替换 2 条 Option 公理 | `not_refines`（同时证明 `HeapVec.not` 与 `mutNot`） | [proof](compiler-adapted-real-not-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-not-axioms.log) 仅标准三公理 |
| 3. `and_assign` / `or_assign` | scratch `src/` 仅 `bulk.rs` 内两块 `let (o,x)=match alg` 改写为逐分支赋值（[diff](compiler-real-assign-minimal-rewrite.diff)）；本地提取 0 `sorry` | `and_assign_refines_eq`、`and_assign_shape_error`、`or_assign_refines_eq`、`or_assign_shape_error` | [raw](compiler-adapted-local-assign-raw-typecheck.log) EXIT=0；[proof](compiler-adapted-real-assign-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-assign-axioms.log) 仅标准三公理 |
| 4a. `from_binary` 清理 | `&T` Display 公理替换为委托 `DisplayInst.fmt x f`，concrete 现 0 axiom/sorry | `real_from_binary_refines` 等全部审计定理 | [concrete](compiler-package-real-frombinary-concrete-typecheck.log) EXIT=0；[axioms](compiler-package-real-frombinary-axioms.log) 现仅标准三公理 |
| 4b. `get` 清理 | 同上，concrete 现 0 axiom/sorry | `real_get_lt`、`real_get_ge_panic`、`real_try_get_refines` | [concrete](compiler-package-real-get-concrete-typecheck.log) EXIT=0；[axioms](compiler-package-real-get-axioms.log) 现仅标准三公理 |
| 5a. `from_bools` | 源未改；本地原始提取已是 0 公理、EXIT=0 | `from_bools_refines`（对上 `heapFromBools`） | [proof](compiler-adapted-real-bools-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-bools-axioms.log) 仅标准三公理 |
| 5b. `from_ternary` | 源未改；concrete 替换 1 条 `get_or_insert_with` 公理并做模式语法消歧 | `from_ternary_refines`（对上 `heapFromTernary`） | [proof](compiler-adapted-real-ternary-proof-typecheck.log) EXIT=0；[axioms](compiler-adapted-real-ternary-axioms.log) 仅标准三公理 |

**证据与边界说明**：
- 审计实测：用旧 concrete 时连 `closure.call_once = closure.call_once := rfl` 都会因 `collectAxioms` 展开定理陈述里的定义而列出 `Display.fmt`；将 `&T` Display 改为委托定义后，`from_binary`/`get` 全部已审计定理均只剩标准三公理。Aeneas 自带的 `Argument.new_display`/`Arguments.new` 本身仍是 `Unit`/忽略 `fmt` 的简化模型，故 panic 格式化为抽象 `fail .panic`。
- 第 3 项试过的 Charon 参数/透明类型调整：`--opaque core` 曾使 `ControlFlow`/`Range` 成为不透明类型导致失败；显式 `--include` 它们后错误推进到 `let (o,x)=match alg` 的 `Could not match the contexts`；`--no-code-duplication`、`--mir built`、`--mir elaborated` 均不能给出无 `sorry` 结果，故采用显式最小源码改写并保存 diff。
- 翻译语义、具体 std 模型与真实 `core`/`alloc` 等价、`assign` 源码改写等价、`not` 适配器等价、完整 Stacked Borrows/Tree Borrows、ABI/allocator、rustc/LLVM/机器码链仍未证明。机器明细见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json) 的 `round21_real_operations`。

## 2026-12-25 十九续：真实 `bulk.rs` 更多操作提取、精化与阻塞证据

**本轮把真实 `trit-core` 的更多操作推进到不同证据等级；下面严格区分“仅标准三公理”“含外部 `Display.fmt` 函数常量”“部分定理”“部分文件含 `sorry` 或类型检查失败”，不把它们混成全部完成。**

| 真实操作 | 本轮完成内容 | 公理审计/类型检查 | 证据 |
|---|---|---|---|
| `try_from_binary` | `real_try_from_binary_refines`：无前提对上 `heapTryFromBinary` | EXIT=0；仅 `propext`/`Classical.choice`/`Quot.sound` | [proof](compiler-package-real-trybinary-proof-typecheck.log)、[axioms](compiler-package-real-trybinary-axioms.log) |
| `from_binary`（含真实 `Display`） | `real_from_binary_refines`：`.returned`/`.panicked (.planeTooSmall ...)` 二分；`real_try_from_binary_refines` 也对上 `heapTryFromBinary` | `real_try_from_binary_refines` 仅标准三公理；`real_from_binary_refines` 与 panic 闭包审计**含 `extract_packed.Shared0T.Insts.CoreFmtDisplay.fmt`** | [proof](compiler-package-real-frombinary-proof-typecheck.log)、[axioms](compiler-package-real-frombinary-axioms.log) |
| `get`（与 `try_get` 同夹具） | `real_get_lt`（界内对应 `HeapVec.get`）、`real_get_ge_panic`（越界 `fail .panic`） | `real_try_get_refines` 仅标准三公理；`real_get_lt`/`real_get_ge_panic` 审计**含 `Display.fmt`** | [proof](compiler-package-real-get-proof-typecheck.log)、[axioms](compiler-package-real-get-axioms.log) |
| 私有 `replace_unknowns` | 仅选成功翻译声明组成 0 axiom/0 sorry concrete；`real_replace_unknowns_refines` 对上 `HeapVec.replaceUnknownsHeap` | EXIT=0；仅标准三公理 | [concrete](compiler-package-real-replace-concrete-typecheck.log)、[proof](compiler-package-real-replace-proof-typecheck.log)、[axioms](compiler-package-real-replace-axioms.log) |
| `try_set` | raw 与 concrete（0 axiom/sorry）编译通过；仅证越界 `real_try_set_ge_err` | EXIT=0；仅标准三公理；**界内未证** | [raw](compiler-package-real-tryset-raw-typecheck.log)、[proof](compiler-package-real-tryset-proof-typecheck.log)、[axioms](compiler-package-real-tryset-axioms.log) |
| `and_assign`/`or_assign` | Aeneas partial 输出含 2 处显式 `sorry` 体；不导入任何证明 | Lean `EXIT=0` 但 **2 条 `uses sorry` 警告**；Aeneas 日志记录 2 处 `Interp.ml` 错误 | [partial raw](compiler-aeneas-package-real-assign-partial.lean)、[typecheck](compiler-package-real-assign-partial-typecheck.log)、[aeneas](compiler-package-real-replace-aeneas.log) |
| `not` | 原始提取完成但类型检查失败；未精化 | Lean **EXIT=1**（`IterMut` 签名/实例不匹配）；Aeneas 无 partial 翻译错误日志 | [typecheck](compiler-package-real-not-raw-typecheck.log)、[aeneas](compiler-package-real-not-aeneas.log) |
| `set` | 未做真实提取精化（依赖未完成的 `try_set` 完整精化） | — | — |

**共同边界**：不证明 Charon/Aeneas 翻译语义；concrete 中的 Option/Result/truncate/last_mut/Iter.all 替换仍是具体模型，未证明与真实 `core`/`alloc` 等价；每组证明在独立 Lean 进程中验证。

## 2026-12-25 十八续：真实 `try_get` 提取与精化桥接

**本轮只新增真实 `try_get` 的提取与精化桥接；其余真实操作、翻译语义、std 等价、完整 Stacked Borrows/Tree Borrows 与完整编译链仍未证明。**

- **真实 `try_get` 提取与桥接**：真实 `bulk.rs` 夹具 [compiler-extract-package-real-tryget.rs](compiler-extract-package-real-tryget.rs) 经选择性 Charon/Aeneas 生成 [compiler-aeneas-package-real-tryget-raw.lean](compiler-aeneas-package-real-tryget-raw.lean)（SHA-256 `d412a66b…`，含真实 `TriVecError`/`TriVec`/`Ternary` 与 `try_get` 函数体，仅 2 条 std 公理）；[ExtractPackedRealTryGetConcrete.lean](compiler-aeneas-proof/ExtractPackedRealTryGetConcrete.lean)（`248763c7…`）替换两条 std 公理并移除冲突的判别元数据属性；[ExtractPackedRealTryGetProof.lean](compiler-aeneas-proof/ExtractPackedRealTryGetProof.lean)（`bb801730…`）证明 `real_try_get_query_eq` 与 `real_try_get_refines`（`RealReadLocalInv` 下映射到 `tryGet (convRealTriVec x).toPacked i.val`，复用 `ExtractBulkFromQuery.try_get_refines`）。raw/concrete/proof/audit 全部 EXIT=0，仅标准三公理（[charon](compiler-package-real-tryget-charon.log)、[aeneas](compiler-package-real-tryget-aeneas.log)、[raw](compiler-package-real-tryget-raw-typecheck.log)、[concrete](compiler-package-real-tryget-concrete-typecheck.log)、[proof](compiler-package-real-tryget-proof-typecheck.log)、[axioms](compiler-package-real-tryget-axioms.log)）。
- **边界**：仅 `try_get`；`get` 及其他真实操作、翻译语义、std 实现等价、借用模型、完整编译链仍开放；详见 [real dependency bridge JSON](compiler-research-real-dependency-bridge.json)、接口 A19/B6。

| 检查 | 结果 | 证据 |
|---|---|---|
| 真实 `try_get` 提取、桥接证明与公理审计 | raw/concrete/proof exit 0；审计仅标准三公理 | [charon](compiler-package-real-tryget-charon.log)、[aeneas](compiler-package-real-tryget-aeneas.log)、[raw](compiler-package-real-tryget-raw-typecheck.log)、[concrete](compiler-package-real-tryget-concrete-typecheck.log)、[proof](compiler-package-real-tryget-proof-typecheck.log)、[axioms](compiler-package-real-tryget-axioms.log) |

## 2026-12-25 十七续：真实 `len`/`is_empty`/`words` 桥接 + Stacked Borrows 风格栈探针

**本轮推进真实简单操作提取桥接与 Stacked Borrows 风格局部栈模型；完整 Stacked Borrows/Tree Borrows、真实 `core`/`alloc` 等价、Rust/MIR 语义与 Aeneas 规则可靠性、完整编译链仍未证明。**

- **真实 `len`/`is_empty`/`words` 提取与桥接**：真实 `bulk.rs` 读取夹具经选择性 Charon/Aeneas 生成 [compiler-aeneas-package-real-ops-raw.lean](compiler-aeneas-package-real-ops-raw.lean)（SHA-256 `f4e5e0f4…`，0 条外部公理，含真实 `TriVec::len`/`is_empty`/`words` 函数体）；[ExtractPackedRealOpsProof.lean](compiler-aeneas-proof/ExtractPackedRealOpsProof.lean)（`f5b1c04f…`）证明 `real_len_eq_local`、`real_len_val`、`real_is_empty_eq`、`real_words_val`。日志/审计全部 exit 0，仅标准三公理（[charon](compiler-package-real-ops-charon.log)、[aeneas](compiler-package-real-ops-aeneas.log)、[raw](compiler-package-real-ops-raw-typecheck.log)、[proof](compiler-package-real-ops-proof-typecheck.log)、[axioms](compiler-package-real-ops-axioms.log)）。
- **Stacked Borrows 风格栈探针**：[ResearchStackedBorrowsProbe.lean](compiler-aeneas-proof/ResearchStackedBorrowsProbe.lean)（SHA-256 `aa39e68d…`）建模 `unique`/`sharedRW`/`sharedRO`/`disabled`、`guarded` 栈项、按 tag 读写、写禁用上层、`retag` 与 `pop`；18 条定理通过，仅 `propext`（[typecheck](compiler-research-stacked-borrows-typecheck.log)、[axioms](compiler-research-stacked-borrows-axioms.log)）。
- **边界**：仅覆盖三个简单真实操作与局部简化 Stacked Borrows 风格模型；`words` 依赖 Aeneas `alloc.vec.Vec.len` 模型；不是完整 Stacked Borrows/Tree Borrows（无两阶段借用、`UnsafeCell`、raw pointer/树形 reactivation、真实分配/释放或机器执行）；其他真实 `bulk.rs` 操作、翻译语义、std 实现等价与完整编译链仍开放。详见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json)、[gap matrix](compiler-research-gap-matrix.json)、接口 A19/B4/B6。

| 检查 | 结果 | 证据 |
|---|---|---|
| Stacked Borrows 风格栈探针独立编译/公理审计 | exit 0；18 条定理仅 `propext` | [typecheck](compiler-research-stacked-borrows-typecheck.log)、[axioms](compiler-research-stacked-borrows-axioms.log) |
| 真实 `len`/`is_empty`/`words` 提取、桥接证明与公理审计 | raw/proof exit 0；审计仅标准三公理 | [charon](compiler-package-real-ops-charon.log)、[aeneas](compiler-package-real-ops-aeneas.log)、[raw](compiler-package-real-ops-raw-typecheck.log)、[proof](compiler-package-real-ops-proof-typecheck.log)、[axioms](compiler-package-real-ops-axioms.log) |

## 2026-12-25 十六续：真实 `trit-core` 依赖提取桥接 + 借用栈/provenance/allocator 局部探针

**本轮推进了真实依赖提取桥接与简化借用栈/provenance/allocator 局部模型；Rust/MIR 语义与 Aeneas/Charon 规则可靠性、真实 `core`/`alloc` 实现等价、完整 Stacked Borrows/Tree Borrows、完整编译链仍未证明。**

- **真实依赖提取与桥接**：Charon 选择性提取真实 `trit-core` crate 并 Aeneas 生成 [compiler-aeneas-package-real-raw.lean](compiler-aeneas-package-real-raw.lean)（SHA-256 `d7570c09…`），包含真实 `trit_core.bulk.TriVec` 结构体与 `ones`/`unknowns` 函数体，仅余 3 条 std 公理（原始输出有 `DerefVec` 缺少显式 `@` 的 Aeneas 问题）。[ExtractPackedRealConcrete.lean](compiler-aeneas-proof/ExtractPackedRealConcrete.lean)（`4c1d96f3…`）修正 `@` 并替换 3 条 std 公理为 `extract_local` 具体模型，无剩余 `axiom`；[ExtractPackedRealProof.lean](compiler-aeneas-proof/ExtractPackedRealProof.lean)（`06963cc3…`）证明 `TriVec_ones_eq`/`TriVec_unknowns_eq`、`packed_eq`/`entry_eq`、`unknowns_slice_eq`/`ones_slice_eq`、`entry_correct`（真实提取 `entry` 输出等于 `packedFold`）。全新复验 exit 0，审计仅 `propext`/`Classical.choice`/`Quot.sound`（[charon](compiler-package-real-charon.log)、[aeneas](compiler-package-real-aeneas.log)、[concrete](compiler-package-real-concrete-typecheck.log)、[proof](compiler-package-real-proof-typecheck.log)、[axioms](compiler-package-real-axioms.log)）。
- **借用栈/provenance/allocator 局部探针**：[ResearchBorrowProvenanceProbe.lean](compiler-aeneas-proof/ResearchBorrowProvenanceProbe.lean)（SHA-256 `8cfb1f89…`）增加 `Block{allocId,cells}`、`Ptr{addr,allocId,tag}`、按地址 LIFO 借用栈、确定性分配/释放与带权限/provenance 的读写；30 条定理通过（分配新鲜地址/`allocId`、释放保持 `Wf`、错误 provenance 或非独占/错 tag 写拒绝、push 后旧 tag 拒绝、push/pop 恢复、写后读返回写入值）。全新复验 exit 0，仅基础公理（[typecheck](compiler-research-borrow-provenance-typecheck.log)、[axioms](compiler-research-borrow-provenance-axioms.log)）。
- **边界**：真实依赖提取仍不证明 Charon/Aeneas 翻译语义、3 条 std 具体模型与真实 `core`/`alloc` 等价、整个 crate/其他操作、ABI/布局/allocator 或机器语义；借用栈是简化 LIFO 顶层权限模型，不是完整 Stacked Borrows/Tree Borrows；Rust/MIR 语义、翻译规则可靠性、完整 rustc/LLVM/机器码链仍开放。详见 [compiler-research-real-dependency-bridge.json](compiler-research-real-dependency-bridge.json)、[gap matrix](compiler-research-gap-matrix.json)、接口 A19/B4/B6。

| 检查 | 结果 | 证据 |
|---|---|---|
| 借用栈/provenance/allocator 探针独立编译/公理审计 | exit 0；30 条定理仅基础公理 | [typecheck](compiler-research-borrow-provenance-typecheck.log)、[axioms](compiler-research-borrow-provenance-axioms.log) |
| 真实 `trit-core` 提取（Charon/Aeneas）与具体模型/桥接证明 | 提取/具体/证明/审计全部 exit 0；仅标准三公理 | [charon](compiler-package-real-charon.log)、[aeneas](compiler-package-real-aeneas.log)、[concrete](compiler-package-real-concrete-typecheck.log)、[proof](compiler-package-real-proof-typecheck.log)、[axioms](compiler-package-real-axioms.log) |

## 2026-12-25 十五续：Aeneas Vec 表示关系扩展 `truncate` 与 mutable Slice 写回

**本轮只扩展局部表示关系探针；Aeneas/Charon 翻译语义、真实 `alloc`/`core` 实现等价、Stacked Borrows/Tree Borrows、完整编译链与真实 `trit-core` 依赖精化仍未证明。**

- **关系探针扩展**：[ResearchVecRelationProbe.lean](compiler-aeneas-proof/ResearchVecRelationProbe.lean)（SHA-256 `19d87bff…`）新增 `repr_truncate`、`repr_deref_mut`、`repr_last_mut` 与 `getLast_bv_eq_getD`。`repr_truncate` 对 concrete `extract_bulk_query.alloc.vec.Vec.truncate`（`vecTruncate = List.take`）证明 `Repr` 保持到 `len := min n.val v.len`；`repr_deref_mut` 证明 `Vec.deref_mut` 的 Slice 视图及写回 continuation 对任意 `SliceRepr` 重建 `Repr`；`repr_last_mut` 对 concrete `extract_bulk_query.core.slice.Slice.last_mut`（`sliceLastMut = List.getLast`/`set`）证明末元素读出与写回 continuation 在 `writeCell` 后保持 `SliceRepr`。
- **fresh 链路**：在全新目录依次编译 `ExtractBulkQueryConcrete`、`ExtractBulkShared`、`ResearchVecMemoryProbe`、`ResearchVecRelationProbe`、`AuditResearchVecRelation`，全部 exit 0；审计输出仅 `propext`/`Classical.choice`/`Quot.sound`（[typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log)）。
- **边界**：`repr_truncate`/`repr_last_mut` 对应 `extract_bulk_query` 具体夹具模型而非真实 `alloc`/`core` 实现；未覆盖 mutable Slice 借用栈、Stacked Borrows/Tree Borrows、allocator 容量增长策略、provenance；Rust/MIR 语义、Aeneas 规则可靠性、完整 rustc/LLVM/机器码链与真实 `trit-core` 依赖的正式表示精化仍开放。缺口矩阵/路线图/接口 A19、B4 已同步。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ResearchVecRelationProbe.lean`（含 `repr_truncate`/`repr_deref_mut`/`repr_last_mut`）独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log) |
| fresh 依赖链 `ExtractBulkQueryConcrete` → `ExtractBulkShared` → 探针 → 审计 | 全部 exit 0 | 本轮执行记录 |

## 2026-12-24 十四续：Aeneas Vec 表示关系探针 + 依赖源码对齐记录

**本轮只新增局部表示关系探针与源码文本对齐记录；Aeneas/Charon 翻译语义、真实依赖实现等价、Stacked Borrows/Tree Borrows 与完整编译链仍未证明。**

- **Aeneas Vec 表示关系探针**：[ResearchVecRelationProbe.lean](compiler-aeneas-proof/ResearchVecRelationProbe.lean)（SHA-256 `409bc978…`）定义 `aeneasWords`/`Repr h v av`，证明 `repr_deref`（`Vec.deref` 切片视图等于堆视图）、`repr_index`（`alloc.vec.Vec.index` 的 `.bv` 等于堆视图 `getD`）、`repr_push_within_cap`（容量内 `Vec.push` 与 `writeCell` 保持关系）与 `repr_growth_alloc`（重新分配地址保持关系）。日志/审计 exit 0，仅 `propext`/`Classical.choice`/`Quot.sound`（[typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log)）。边界：未覆盖 `index_mut` 写回、`truncate`、Slice 借用/别名或 Rust 内存模型。
- **依赖源码对齐**：[compiler-research-dependency-alignment.json](compiler-research-dependency-alignment.json) 核对真实 `bulk.rs` 中 `TriVec` 字段与 `ones`/`unknowns` 访问器体、`carry_word` 片段与 `extract_local`/`mdd` 夹具文本一致（5 项检查均 true），并明确这不是行为/布局/分配器精化证明；研究路线与 [gap matrix](compiler-research-gap-matrix.json) 已同步。
- **仍开放**：Rust/MIR 语义与 Aeneas 规则可靠性、真实 `core`/`alloc` 实现等价、完整 rustc/LLVM/机器码链、真实 `trit-core` 依赖的正式表示精化。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ResearchVecRelationProbe.lean`（含 `repr_truncate`/`repr_deref_mut`/`repr_last_mut`）独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-research-vec-relation-typecheck.log)、[axioms](compiler-research-vec-relation-axioms.log) |
| 依赖源码对齐 JSON | 字段/访问器/片段检查均 true，声明非语义证明 | [compiler-research-dependency-alignment.json](compiler-research-dependency-alignment.json) |

## 2026-12-24 十三续：研究级完整路线启动（分解矩阵 + 包依赖去公理探针 + Vec 内存/借用局部探针）

**本轮按研究级完整路线只推进了可验证的局部探针与缺口分解；Aeneas/Charon 翻译语义、完整编译链、真实依赖实现等价与 Rust 借用模型仍未证明，不冒充完成。** 新增 [compiler-research-roadmap.md](compiler-research-roadmap.md) 与 [compiler-research-gap-matrix.json](compiler-research-gap-matrix.json)，汇总 10 个已提取原始模型的外部公理清单及四条工作流状态。

- **包依赖公理消除探针**：原始 [compiler-aeneas-package.lean](compiler-aeneas-package.lean) 的 5 条公理在 [ExtractPackedPackageConcrete.lean](compiler-aeneas-proof/ExtractPackedPackageConcrete.lean)（SHA-256 `5b2c1746…`）中替换为 `extract_local` 具体模型/结构代理（`count_ones`/`Option.map_or`/`trit_core.bulk.TriVec`/`ones`/`unknowns`），无剩余 `axiom` 声明；[ExtractPackedPackageProof.lean](compiler-aeneas-proof/ExtractPackedPackageProof.lean)（SHA-256 `a7368474…`）证明 `carry_word_correct`、`packed_eq`/`entry_eq` 与 `entry_correct`（包 `entry` 等于既有 `packedFold`）。日志 exit 0，公理审计仅 `propext`/`Classical.choice`/`Quot.sound`（[concrete](compiler-package-concrete-typecheck.log)、[proof](compiler-package-proof-typecheck.log)、[axioms](compiler-package-proof-axioms.log)）。**边界**：`extract_local.TriVec` 只是真实 `trit_core::bulk::TriVec` 的结构代理，未证明真实依赖实现等价或包夹具翻译语义。
- **Vec 内存/借用局部探针**：[ResearchVecMemoryProbe.lean](compiler-aeneas-proof/ResearchVecMemoryProbe.lean)（SHA-256 `e1039b94…`）定义平坦堆、`Vec` 长度/容量/view/良构，证明 `view_length`、`index_view`、`writeCell_wf`、`push_within_cap`（容量内 push 保持良构且 view 追加）、`truncate_wf`/`truncate_view`、`grow_push`（重新分配保持前缀追加）及三状态 `Perm` 互斥/共享规则。日志 exit 0，公理审计仅基础公理（[typecheck](compiler-research-vec-memory-typecheck.log)、[axioms](compiler-research-vec-memory-axioms.log)）。**边界**：未建立与 Aeneas `Vec`/`Slice`/`index_mut` 的表示关系；`Perm` 不是 Rust 借用检查器/Stacked Borrows/Tree Borrows；不建模 allocator/provenance/机器执行。
- **仍未证明**：Aeneas/Charon 翻译语义与 Rust/MIR 形式语义、真实 `core`/`alloc` 实现等价、完整 rustc/LLVM/机器码编译链（现有仅 `carry_word` 叶证书）、真实 `trit-core` 依赖的具体表示与访问器精化。详见接口文档 4.19、A19、B4–B6。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ExtractPackedPackageConcrete.lean` 独立编译 | exit 0；无剩余 `axiom` | [compiler-package-concrete-typecheck.log](compiler-package-concrete-typecheck.log) |
| `ExtractPackedPackageProof.lean` 独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-package-proof-typecheck.log)、[axioms](compiler-package-proof-axioms.log) |
| `ResearchVecMemoryProbe.lean` 独立编译/公理审计 | exit 0；基础公理 | [typecheck](compiler-research-vec-memory-typecheck.log)、[axioms](compiler-research-vec-memory-axioms.log) |
| 研究路线/缺口矩阵 | 四工作流状态、翻译边界公理清单与里程碑 | [roadmap](compiler-research-roadmap.md)、[gap matrix](compiler-research-gap-matrix.json) |

## 2026-12-24 十二续：本地 `replace_unknowns` 后直接读取组合 + 计数边界/Readers 夹具收紧

**本轮在 query 夹具补上本地 `replace_unknowns` 并证明同一 `self1` 的“修改后直接读取”组合，同时收紧 `count_unknowns` 溢出前提与 Readers 原始提取；不声称 Aeneas 翻译语义、真实标准库实现、Vec 内存/借用或完整编译链已证。** 更新后的 query 夹具仍以 8 条外部公理提取成功、原始类型检查 exit 0；具体副本 [ExtractBulkQueryConcrete.lean](compiler-aeneas-proof/ExtractBulkQueryConcrete.lean)（SHA-256 `40b994f9…`）复用既有 slice `Iter::all` 模型，无剩余 `axiom`（[日志](compiler-bulk-query-concrete-typecheck.log)，exit 0）。

- **同 self 修改后读取**：新增 [ExtractBulkQueryReplace.lean](compiler-aeneas-proof/ExtractBulkQueryReplace.lean)（`replace_unknowns_refines`）与 [ExtractBulkQueryMutRead.lean](compiler-aeneas-proof/ExtractBulkQueryMutRead.lean)（SHA-256 `a1fbcec1…`）：`invHeap_after_replace_unknowns` 结合 `replaceUnknownsHeap_preserves_all` 证明返回的本地 `self1` 仍满足 `InvHeap (convQueryTriVec self1)`；`try_get_refines_after_replace_unknowns`、`try_word_refines_after_replace_unknowns`、`is_binary_refines_after_replace_unknowns`、`to_bools_refines_after_replace_unknowns` 直接对同一 `self1` 给出读取精化，不再需要外部 `hconv` 桥接。前提为 `InvHeap` 与平面长度/尾零/互斥条件；`try_set`/`not` 因独立 concrete 类型/discriminant 未合并。类型检查 exit 0，公理审计仅 `propext`/`Classical.choice`/`Quot.sound`（[类型检查](compiler-bulk-query-replace-typecheck.log)、[类型检查](compiler-bulk-query-mutread-typecheck.log)、[公理审计](compiler-bulk-query-mutread-axioms.log)）。
- **计数溢出界收紧**：[ExtractBulkCountHelpers.lean](compiler-aeneas-proof/ExtractBulkCountHelpers.lean) 与 [ExtractBulkFromCount.lean](compiler-aeneas-proof/ExtractBulkFromCount.lean) 新增 `sumCountOnes_le`、`wordCount_mul_le_add`、`countUnknowns_le_of_wellFormed` 及 `count_unknowns_refines_of_wellFormed`/`_packed_of_wellFormed`，把溢出界从任意 `countUnknowns ≤ Usize.max` 收紧为 `WellFormed` + `len.val + 63 ≤ Usize.max` 自动推导；日志 exit 0。
- **Readers 原始模型收紧**：夹具把 `as_deref` 改写为 `match` + `Vec::as_slice`（夹具适配），原始提取 [compiler-bulk-readers-aeneas-probe.lean](compiler-bulk-readers-aeneas-probe.lean) 类型检查 exit 0，4 条外部公理为 `Option.as_ref`/`map_or`、`Result.unwrap_or_else`、`Vec.as_slice`；[ExtractBulkReadersConcrete.lean](compiler-aeneas-proof/ExtractBulkReadersConcrete.lean)（SHA-256 `8a533978…`）以 `Vec.as_slice := ok (Vec.deref v)` 等替换并证明同样入口定理，日志 exit 0，公理审计仅标准三公理。
- **边界**：`replace_unknowns` 组合仍只覆盖这一本地修改；Readers `as_deref → match/as_slice` 为夹具适配；Option/Vec 模型及 Aeneas std 定义未证明与真实 Rust `core`/`alloc` 等价；计数越界行为、Vec 分配/借用/别名和完整编译链仍未建模；详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.15/4.16/4.18、A15/A16/A18 与 [计数里程碑](compiler-bulk-from-count-milestone.json)、[Readers 里程碑](compiler-bulk-from-readers-milestone.json)、[mutread 里程碑](compiler-bulk-query-mutread-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 更新后 query concrete（含 replace_unknowns）编译 | exit 0 | [compiler-bulk-query-concrete-typecheck.log](compiler-bulk-query-concrete-typecheck.log) |
| QueryReplace / QueryMutRead 编译与审计 | exit 0；仅标准三公理 | [replace](compiler-bulk-query-replace-typecheck.log)、[mutread](compiler-bulk-query-mutread-typecheck.log)、[axioms](compiler-bulk-query-mutread-axioms.log) |
| Count 语义溢出界版本编译 | exit 0 | [helpers](compiler-bulk-count-helpers-typecheck.log)、[from-count](compiler-bulk-from-count-typecheck.log) |
| Readers 夹具重提取/编译/审计 | raw exit 0（4 条公理）；concrete/proof exit 0 | [raw](compiler-bulk-readers-raw-typecheck.log)、[concrete](compiler-bulk-readers-concrete-typecheck.log)、[proof](compiler-bulk-from-readers-typecheck.log)、[axioms](compiler-bulk-from-readers-axioms.log) |

## 2026-12-24 十一续：读取入口/平面访问器试点 + 查询前提包装与不变式组合

**本轮新增 `word`/`ones`/`unknowns` 读取入口试点，并给出查询读取精化的 `InvHeap` 包装与修改/构造后组合定理；不声称 Aeneas 翻译语义、真实标准库实现、Vec 内存/借用或完整编译链已证。** 新夹具 [compiler-bulk-readers-aeneas-probe.rs](compiler-bulk-readers-aeneas-probe.rs)（Display 占位）的原始提取 [compiler-bulk-readers-aeneas-probe.lean](compiler-bulk-readers-aeneas-probe.lean)（[提取日志](compiler-bulk-readers-aeneas-probe.log)）声明 4 条外部公理：`Option.as_ref`/`map_or`/`as_deref`、`Result.unwrap_or_else`。原始模型因 Aeneas 生成 `core.ops.deref.DerefVec Std.U64` 缺少显式 `@` 隐式参数而类型检查 exit 1（[日志](compiler-bulk-readers-raw-typecheck.log)）；具体副本 [ExtractBulkReadersConcrete.lean](compiler-aeneas-proof/ExtractBulkReadersConcrete.lean)（SHA-256 `8a533978…`）做一行 `@core.ops.deref.DerefVec Std.U64` 修正，并以手写 Option/Result 定义替换 4 条公理，无剩余 `axiom` 声明（[日志](compiler-bulk-readers-concrete-typecheck.log)，exit 0）。

- **读取入口主定理**：[ExtractBulkFromReaders.lean](compiler-aeneas-proof/ExtractBulkFromReaders.lean)（无 `sorry`/`admit`）证明：
  - `reader_ones_refines`：`impl.ones self` 返回 `Slice`，其 `localWords` 等于 `(convReaderTriVec self).ones`；
  - `reader_unknowns_refines`：`impl.unknowns self` 返回 `Option (Slice U64)`，按 `none`/`some` 分支对上 `(convReaderTriVec self).unknowns`；
  - `reader_try_word_refines`（需 `ReaderLocalInv` 与 `TailZero`）对上 `tryWord (toPacked)`；
  - `reader_word_lt`（需 `ReaderLocalInv`/`TailZero` 与 `word < wordCount len`）给出成功 `TriBit` 与 `wordAt` 对应；`reader_word_ge_panic`（需 `ReaderLocalInv`）证明越界 `word` 为抽象 `fail .panic`。
  各模块日志 exit 0；公理审计仅 `propext`/`Classical.choice`/`Quot.sound`（[日志](compiler-bulk-from-readers-axioms.log)）。
- **查询包装与组合定理**：[ExtractBulkQueryCorollaries.lean](compiler-aeneas-proof/ExtractBulkQueryCorollaries.lean)（SHA-256 `9be40e8b…`）提供 `read_local_inv_of_invHeap`/`read_inv_tail_of_invHeap`、`try_get_refines_of_invHeap`/`get_lt_of_invHeap`/`try_word_refines_of_invHeap`/`is_binary_refines_of_invHeap`/`to_bools_refines_of_invHeap`，以及经 `hconv : convQueryTriVec self = h` 桥接的 `*_of_conv_invHeap` 版本；并由既有 `*_preserves_all`/构造器不变式组合出 `invHeap_setAt`/`trySet`/`not`/`andAssign`/`orAssign`/`heapFromBinary`/`heapFromBools`/`heapFromTernary` 和 `try_get_refines_after_setAt`/`_not`/`_andAssign`/`_orAssign`/`_heapFromBinary`、`try_word_refines_after_setAt`。组合定理保留显式桥接等式（只读夹具无本地修改构造器），不建模 Rust 借用/别名模型；日志 exit 0，公理审计通过（[类型检查](compiler-bulk-query-corollaries-typecheck.log)、[公理审计](compiler-bulk-query-corollaries-axioms.log)）。
- **边界**：原始 Readers 提取需一行 `DerefVec` 修正；`Option.as_deref`/`DerefVec`/`Vec.deref` 与 Aeneas std 定义未证明与真实 Rust `core`/`alloc` 实现等价；占位 Display 与 panic 格式化/unwind 未建模；不建模 Vec 分配/借用/别名或完整编译链；详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.16/4.17、A16/A17 及 [读取入口里程碑](compiler-bulk-from-readers-milestone.json)、[组合定理里程碑](compiler-bulk-from-query-corollaries-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ExtractBulkReadersConcrete.lean` 独立编译 | exit 0（原始模型 exit 1 见日志） | [raw](compiler-bulk-readers-raw-typecheck.log)、[concrete](compiler-bulk-readers-concrete-typecheck.log) |
| `ExtractBulkFromReaders.lean` 独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-bulk-from-readers-typecheck.log)、[axioms](compiler-bulk-from-readers-axioms.log) |
| `ExtractBulkQueryCorollaries.lean` 独立编译/公理审计 | exit 0；仅标准三公理 | [typecheck](compiler-bulk-query-corollaries-typecheck.log)、[axioms](compiler-bulk-query-corollaries-axioms.log) |
| 读取入口/组合定理机器摘要 | 哈希、公理、定理列表、修正与桥接边界 | [readers](compiler-bulk-from-readers-milestone.json)、[corollaries](compiler-bulk-from-query-corollaries-milestone.json) |

## 2026-12-24 十续：计数/平凡读取试点（`count_unknowns`/`len`/`is_empty`/`words`）+ 查询边界收紧

**本轮新增计数/平凡读取组的独立机械化试点，并收紧上一轮查询试点的两个边界；不声称 Aeneas 翻译语义、真实标准库实现、Vec 内存/借用或完整编译链已证。** 简化夹具 [compiler-bulk-count-aeneas-probe.rs](compiler-bulk-count-aeneas-probe.rs)（把 `count_unknowns` 的原 `planes.iter().map(count_ones).sum()` 链改写为等价索引循环，属夹具适配）的原始提取 [compiler-bulk-count-aeneas-probe.lean](compiler-bulk-count-aeneas-probe.lean)（[提取日志](compiler-bulk-count-aeneas-probe.log)）仅声明 2 条外部公理：`core.num.U64.count_ones`、`core.option.Option.as_ref`；原始模型类型检查 exit 0（[日志](compiler-bulk-count-raw-typecheck.log)）。具体副本 [ExtractBulkCountConcrete.lean](compiler-aeneas-proof/ExtractBulkCountConcrete.lean)（SHA-256 `1ab8bcc3…`）以 `popcount64`/`count_ones` 与 `optionAsRef` 替换两公理，无剩余 `axiom` 声明（[日志](compiler-bulk-count-concrete-typecheck.log)，exit 0）。

- **主精化定理**：[ExtractBulkCountHelpers.lean](compiler-aeneas-proof/ExtractBulkCountHelpers.lean) 与 [ExtractBulkFromCount.lean](compiler-aeneas-proof/ExtractBulkFromCount.lean)（均无 `sorry`/`admit`）证明：
  - `len_refines`：`impl.len self = ok r` 且 `r.val = (convCountTriVec self).len`；
  - `is_empty_refines`：`is_empty self = ok b` 且 `b = decide ((convCountTriVec self).len = 0)`；
  - `words_refines`：`words self = ok r` 且 `r.val = (convCountTriVec self).words`；
  - `count_unknowns_refines`：在显式溢出界 `(convCountTriVec self).countUnknowns ≤ Usize.max` 下，`count_unknowns self = ok r` 且 `r.val = (convCountTriVec self).countUnknowns`；
  - `count_unknowns_refines_packed`：另需 `WellFormed`/`TailZero`，输出值等于 `(convCountTriVec self).toPacked.countUnknowns`（调用既有 `HeapVec.countUnknowns_toPacked`）。
- **关键证明/边界**：`count_ones_ok` 将具体 `popcount64`/`U32` 结果对上 `WordBits.countOnes`；`cast_usize_val`/`Usize_numBits_large` 处理 `U32 → usize`；`suffixSum_step`/`suffixSum_localWords_step`、`sumCountOnes_eq_map_sum`/`sumCountOnes_localWords_eq_suffix_zero` 与 `count_unknowns_loop_correct` 按剩余字数归纳，并通过 `UScalar.add_eq_ok` 使用溢出界证明每步加法不溢出。`popcount64` 是位级模型，不证明与硬件 `u64::count_ones` intrinsic 等价；Option/Vec 模型及夹具循环改写未证明与真实 Rust `core`/`alloc` 实现等价；不建模 Vec 分配/借用/别名或完整编译链。
- **查询试点边界收紧**：`read_inv_of_heap_invariants` 证明 `ReadLocalInv self` 可从 `(convQueryTriVec self).WellFormed`、`Disjoint`、`TailZero` 推导；`from_binary_refines` 的 panic 分支精确到 `heapFromBinary ... = .panicked (.planeTooSmall len.val (wordCount len.val) ones.val.length)`。查询各模块在独立检查目录重编译 exit 0，公理审计仅 `propext`/`Classical.choice`/`Quot.sound`；日志与 [查询里程碑](compiler-bulk-from-query-milestone.json) 已刷新。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ExtractBulkCountConcrete.lean` 独立编译 | exit 0 | [compiler-bulk-count-concrete-typecheck.log](compiler-bulk-count-concrete-typecheck.log) |
| `ExtractBulkCountHelpers.lean`/`ExtractBulkFromCount.lean` 独立编译 | exit 0 | [helpers](compiler-bulk-count-helpers-typecheck.log)、[from-count](compiler-bulk-from-count-typecheck.log) |
| 计数试点 `sorry`/`admit`/剩余 `axiom` 扫描 | 0 处 | `ExtractBulkCountConcrete.lean`、`ExtractBulkCountHelpers.lean`、`ExtractBulkFromCount.lean` |
| 计数试点 `#print axioms` | 主/辅助定理均仅依赖 `propext`/`Classical.choice`/`Quot.sound` | [compiler-bulk-from-count-axioms.log](compiler-bulk-from-count-axioms.log) |
| 计数试点机器摘要 | 哈希、替换公理、溢出界、夹具适配、边界 | [compiler-bulk-from-count-milestone.json](compiler-bulk-from-count-milestone.json) |
| 查询试点边界收紧重编译 + 审计 | 全部 exit 0 | [helpers](compiler-bulk-query-helpers-typecheck.log)、[binary](compiler-bulk-query-binary-typecheck.log)、[axioms](compiler-bulk-from-query-axioms.log) |

## 2026-12-24 九续：读取/查询类机械化试点 + 共享辅助模块整理

**本轮新增读取/查询组（`try_get`/`get`、`try_word`、`is_binary`/`to_bools`、`try_from_binary`/`from_binary`）的独立机械化试点，并整理共享辅助模块；不声称 Aeneas 翻译语义、真实标准库实现、Vec 内存/借用或完整编译链已证。** 简化夹具 [compiler-bulk-query-aeneas-probe.rs](compiler-bulk-query-aeneas-probe.rs)（`TriVecError` Display 为占位字符串）的原始提取 [compiler-bulk-query-aeneas-probe.lean](compiler-bulk-query-aeneas-probe.lean)（[提取日志](compiler-bulk-query-aeneas-probe.log)）声明 8 条外部公理：未使用 `Iterator.all.default`、`Option.is_none_or`/`as_ref`/`map_or`、`Result.unwrap_or_else`、slice `Iter::all`、`Slice.last_mut`、`Vec.truncate`；原始类型检查 exit 0（[日志](compiler-bulk-query-raw-typecheck.log)）。具体副本 [ExtractBulkQueryConcrete.lean](compiler-aeneas-proof/ExtractBulkQueryConcrete.lean)（SHA-256 `40b994f9…`）删除未用声明并以上述手写 helper 替换其余 7 条，无剩余 `axiom` 声明（[日志](compiler-bulk-query-concrete-typecheck.log)，exit 0）。

- **主精化定理**：Helpers/Read/Word/Bool/Binary 五个证明模块（聚合 [ExtractBulkFromQuery.lean](compiler-aeneas-proof/ExtractBulkFromQuery.lean)，均无 `sorry`/`admit`，<800 行）证明：
  - `try_get_refines`：`ReadLocalInv self` 下 `try_get self i = ok out` 且 `convQueryResult out = tryGet (convQueryTriVec self).toPacked i.val`（含 `IndexOutOfRange`）；`get_lt` 指定 `get` 成功值等于 `(convQueryTriVec self).get i.val`，`get_ge_panic` 得 `fail .panic`。
  - `try_word_refines`：另需 `TailZero`，成功时 `convQueryWordSlice b = wordAt (convQueryTriVec self).toPacked word.val ...`（逐 lane 对齐 padding），越界为 `WordOutOfRange`。
  - `is_binary_refines`：`TailZero` 下 `b = Packed.isBinaryB (convQueryTriVec self).toPacked`；`to_bools_refines` 对上 `Packed.toBools`，含 `Range` 循环归纳与 `bool_vec_push_ok`。
  - `try_from_binary_refines` / `try_from_binary_construct_wrapper` / `from_binary_refines`：构造结果对上 `heapTryFromBinary` 与 `heapFromBinary` 的 `.returned`/`.panicked` 二分（panic 为抽象 `fail .panic`）。
- **关键前提/边界**：`ReadLocalInv` = ones 字数公式 + unknowns 等长 + `toPacked.WellFormed` 有效位互斥（排除 `(1,1)` 口径分歧）；`try_word`/`is_binary`/`to_bools` 需 `TailZero` 以对齐物理 padding；夹具 Display 占位以及手写 Option/Result/slice-Iter/`vecTruncate`/`sliceLastMut` 模型和 Aeneas std 定义未证明与真实 Rust `core`/`alloc` 实现等价；`get`/`from_binary` panic 不建模真实格式化/unwind/abort；query concrete 定义 `TriVecError` discriminant，故 query 证明模块在独立 Lean 进程编译，不与旧 concrete 模块同进程导入；详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.13、A13。
- **共享辅助模块整理**：新增 [ExtractBulkShared.lean](compiler-aeneas-proof/ExtractBulkShared.lean)（SHA-256 `158d7dc8…`），集中掩码/移位/除法、`Vec`/切片/`Range`、`wordBv?*`、`u64_decide_zero_iff_bv`、`from_elem_ok`/clone 与通用 `sliceIterAllAux_unit_zero_generic`；旧试点 `ExtractBulkProof`、`FromBools`、`FromTernary`、`NotHelpers`、`FromNot`、`FromReplace`、`SetHelpers`、`FromSet`、`AssignHelpers`、`AssignAnd`、`AssignOr`、`FromAssign` 改为导入/`open ExtractBulkShared` 并删除重复定义与重复归纳，具体名相关 Option/Result/闭包包装保留本地。整理后全部旧试点与 query 试点在独立检查目录重新编译并通过 `#print axioms`，日志与归档哈希已同步更新（[共享整理里程碑](compiler-bulk-shared-cleanup-milestone.json)）；详见 4.14、A14。

| 检查 | 结果 | 证据 |
|---|---|---|
| `ExtractBulkShared.lean` 独立编译 | exit 0 | [compiler-bulk-shared-typecheck.log](compiler-bulk-shared-typecheck.log) |
| 原始模型 `ExtractBulkQuery.lean` 类型检查 | exit 0（8 条外部公理） | [compiler-bulk-query-raw-typecheck.log](compiler-bulk-query-raw-typecheck.log) |
| `ExtractBulkQueryConcrete.lean` 独立编译 | exit 0 | [compiler-bulk-query-concrete-typecheck.log](compiler-bulk-query-concrete-typecheck.log) |
| Query Helpers/Read/Word/Bool/Binary/FromQuery 独立编译 | 全部 exit 0 | [helpers](compiler-bulk-query-helpers-typecheck.log)、[read](compiler-bulk-query-read-typecheck.log)、[word](compiler-bulk-query-word-typecheck.log)、[bool](compiler-bulk-query-bool-typecheck.log)、[binary](compiler-bulk-query-binary-typecheck.log)、[from-query](compiler-bulk-from-query-typecheck.log) |
| Query 试点 `sorry`/`admit`/剩余 `axiom` 扫描 | 0 处 | `ExtractBulkQueryConcrete.lean` 与 5 个 query proof 模块 |
| Query 试点 `#print axioms` | 十个主/辅助定理均仅依赖 `propext`/`Classical.choice`/`Quot.sound` | [compiler-bulk-from-query-axioms.log](compiler-bulk-from-query-axioms.log) |
| Query 试点机器摘要 | 哈希、替换公理、定理列表、共享整理、边界 | [compiler-bulk-from-query-milestone.json](compiler-bulk-from-query-milestone.json) |
| 旧试点整理后独立检查目录重编译 + 审计 | 全部 exit 0（旧日志/里程碑哈希已更新） | [compiler-bulk-from-set-typecheck.log](compiler-bulk-from-set-typecheck.log)、[compiler-bulk-from-set-axioms.log](compiler-bulk-from-set-axioms.log) 及各 `final-*-check` 日志 |

## 2026-12-23 八续：单操作机械化试点 `replace_unknowns`（slice `Iter::all` 具体模型 + `HeapVec.replaceUnknownsHeap` 精化）

**本轮只新增 `replace_unknowns` 一个操作的独立机械化试点；不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增独立简化夹具 [compiler-bulk-replace-aeneas-probe.rs](compiler-bulk-replace-aeneas-probe.rs)（把 `bulk.rs` 私有辅助 `fn replace_unknowns` 提升为 `pub`，方法体不变）与原始提取 [compiler-bulk-replace-aeneas-probe.lean](compiler-bulk-replace-aeneas-probe.lean)（[提取日志](compiler-bulk-replace-aeneas-probe.log)；只声明 1 条外部公理 slice `Iter::all`）。原始模型类型检查 exit 0（[日志](compiler-bulk-replace-raw-typecheck.log)）。具体副本 [ExtractBulkReplaceConcrete.lean](compiler-aeneas-proof/ExtractBulkReplaceConcrete.lean)（SHA-256 `c321f1f2…`）以手写 `sliceIterAllAux`/`sliceIterAllModel` 替换该公理，无剩余 `axiom` 声明（[类型检查日志](compiler-bulk-replace-concrete-typecheck.log)，exit 0）；证明文件 [ExtractBulkFromReplace.lean](compiler-aeneas-proof/ExtractBulkFromReplace.lean)（SHA-256 `f4239cc5…`，无 `sorry`/`admit`，[类型检查日志](compiler-bulk-from-replace-typecheck.log)，exit 0）：

- **主精化定理**：定义 `convReplaceTriVec`，证明 `ExtractBulkFromReplace.replace_unknowns_refines`：对任意本地 `extract_bulk_replace.TriVec` 与 `planes`，存在 `self1` 使 `extract_bulk_replace.TriVec.replace_unknowns self planes = ok self1`、`self1.len = self.len`、`self1.ones = self.ones`，且 `convReplaceTriVec self1 = HeapVec.replaceUnknownsHeap (convReplaceTriVec self) (localWords planes.val)`（对上 `ExtractInvariants` 已有的全零折回 `none` 的纯函数模型）。
- **关键证明**：`replace_unknowns_closure_call_mut`/`u64_decide_zero_iff_bv` 归约 `|&w| w == 0` 闭包；`sliceIterAllAux_unit_zero` 证明手写遍历判定等于 `(localWords l).all (decide (w = 0#64))`；`replace_unknowns_model` 归约 `Vec.deref`/`Slice.iter`/slice `Iter::all`/`if b` 并把转换后的 `unknowns` 对上 `HeapVec.replaceUnknowns`（即 `replaceUnknownsHeap`）。既有 `replaceUnknownsHeap_*` 不变式/幂等定理可直接作用于结果。
- **明确边界**：只新增独立 `replace_unknowns`；夹具仅把私有方法提升为 `pub`；手写 `sliceIterAllAux`/`sliceIterAllModel` 及 Aeneas 具体 std 定义未证明与真实 Rust `core`/`alloc` 实现等价；无错误/panic 分支也无形状前置条件；`&mut self` 写回只由既有纯函数 `replaceUnknownsHeap` 模型表示，不新建 `MutOutcome` 原子操作，不建模 Rust 借用/别名/Stacked Borrows 或 `Vec` 容量/重分配；不覆盖其他 TriVec 操作或完整 crate 提取，不声称 Aeneas/Charon 翻译语义或完整编译链；包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.12、A12、B1–B5 与 [里程碑数据](compiler-bulk-from-replace-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 原始提取 `compiler-bulk-replace-aeneas-probe.lean` 类型检查 | exit 0（原始模型保留 1 条 slice `Iter::all` 公理） | [类型检查日志](compiler-bulk-replace-raw-typecheck.log) |
| 归档 `ExtractBulkReplaceConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-replace-concrete-typecheck.log) |
| 归档 `ExtractBulkFromReplace.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-from-replace-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 两个 `replace_unknowns` 试点文件 |
| `#print axioms` | `replace_unknowns_refines`、`replace_unknowns_model`、`sliceIterAllAux_unit_zero` 及 `replace_unknowns` 仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [公理审计](compiler-bulk-from-replace-axioms.log) |

## 上一阶段记录（2026-12-23 七续）：单操作机械化试点 `and_assign`/`or_assign`（4 条 std 公理处置 + `andAssign`/`orAssign`/`mutAndAssign`/`mutOrAssign` 精化）

**本轮只新增 `and_assign`/`or_assign` 一个操作对；不声称 Aeneas 翻译语义、真实标准库实现、夹具等价改写语义、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增含 `Algebra`/`ShapeError`/`check_shape`/`replace_unknowns`/`last_mask`/`mask_of` 及 `TriVec::and_assign`/`or_assign` 的简化夹具 [compiler-bulk-assign-aeneas-probe.rs](compiler-bulk-assign-aeneas-probe.rs) 与原始提取 [compiler-bulk-assign-aeneas-probe.lean](compiler-bulk-assign-aeneas-probe.lean)（[提取日志](compiler-bulk-assign-aeneas-probe.log)；原始模型声明 4 条外部公理：`Iterator.all.default`（未使用）、`Option.as_ref`、`Option.map_or`、slice `Iter::all`）。为通过 Aeneas 翻译，夹具把 `bulk.rs` 中返回 `(o,x)` 的 `let (o,x) = match alg` 改写为语义等价的逐分支赋值（在 `Bochvar`/`Kleene|Lukasiewicz` 分支内写回/push）；原始模型类型检查 exit 0（[日志](compiler-bulk-assign-raw-typecheck.log)）。具体副本 [ExtractBulkAssignConcrete.lean](compiler-aeneas-proof/ExtractBulkAssignConcrete.lean)（SHA-256 `5bb58b79…`）移除未使用 `Iterator.all.default` 声明，并以 `optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 替换其余三条公理，无剩余 `axiom` 声明（[类型检查日志](compiler-bulk-assign-concrete-typecheck.log)，exit 0）。证明拆分为 [ExtractBulkAssignHelpers.lean](compiler-aeneas-proof/ExtractBulkAssignHelpers.lean)（`6804bbd5…`）、[ExtractBulkAssignAnd.lean](compiler-aeneas-proof/ExtractBulkAssignAnd.lean)（`f3d256e4…`）、[ExtractBulkAssignOr.lean](compiler-aeneas-proof/ExtractBulkAssignOr.lean)（`a82defe8…`）与 [ExtractBulkFromAssign.lean](compiler-aeneas-proof/ExtractBulkFromAssign.lean)（`2ddc1144…`，无 `sorry`/`admit`；均 <800 行）：

- **主精化定理**：定义 `AssignLocalInv`（`ones` 字数公式 + `unknowns` 等长前提）、`convAssignTriVec`、`convAssignAlgebra`、`convAssignShapeError`。`and_assign_refines_eq`：对 `AssignLocalInv self`/`other` 及等长，存在 `self1` 使 `and_assign self other alg = ok (Ok (), self1)`、`convAssignTriVec self1 = HeapVec.andAssign ...`、`mutAndAssign ... = MutOutcome.ok (convAssignTriVec self1)`；`and_assign_shape_error`：不等长时 `ok (Err e, self)`、`convAssignShapeError e = {left,right}`、`mutAndAssign ... = MutOutcome.fail (convAssignTriVec self)`。`or_assign_refines_eq`/`or_assign_shape_error` 对上 `HeapVec.orAssign`/`mutOrAssign`，形状条件相同。
- **关键证明**：`assign_last_mask_refines`/`assign_mask_of_refines` 对上 `lastMask`/`maskOf`；`option_pair_cont`/`optionIndexWord_bv` 与四个闭包索引引理归约双 `unknowns` 的 `none`/`some` 分支；`vec_index_ok`/`vec_index_mut_eq`/`vec_push_ok`/`with_capacity_val`/`finish_step_none`/`finish_step_some` 处理 `Vec.index`/`index_mut`/`push` 与 `new_unknowns` 写回；`and_body_step`/`or_body_step` 对 `Kleene`/`Lukasiewicz`/`Bochvar` 三分支证明输出字 `.bv` 等于 `andOnesOut`/`andUnknownOut`（或 `or*`）；`AndOnesPrefix`/`AndUnknownPrefix`（及 `Or*`）与 `*_set_step`/`*_push_step` 维持前缀，`and_loop_correct_none`/`_some`（及 `or_*`）按剩余字数归纳循环；`replace_unknowns_model`/`sliceIterAllAux_unit_zero` 对上未知平面全零归一；`assign_both_binary_cont` 与 `HeapVec.andAssign_binary`/`orAssign_binary`、`andOnesOut_binary`/`orOnesOut_binary`、K3/Ł3/B3 分派引理及 `localWords_eq_ofFn_of_wordBv?` 完成顶层对应，最后按 `mutAndAssign_ok`/`_fail`、`mutOrAssign_ok`/`_fail` 对上写回封装。
- **明确边界**：只新增 `and_assign`/`or_assign`；夹具为可翻译性做了等价分支改写，**不是**对其保持 Aeneas 语义的证明；`optionAsRef`/`optionMapOr`/`sliceIterAllAux`/`sliceIterAllModel` 及 Aeneas 具体 std 定义（`Vec.with_capacity`/`push`/`index_mut`、`Range` 迭代、`Try` 分支/`from_residual` 等）未证明与真实 Rust `core`/`alloc` 实现等价；`Vec` 容量抽象为空向量，不建模堆分配/重分配、Rust 借用/别名/Stacked Borrows 或实际 panic；`replace_unknowns` 的独立公开入口及其他 TriVec 操作仍未机械化；不声称 Aeneas/Charon 翻译语义或完整 rustc/LLVM/硬件编译链；包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.11、A11、B1–B5 与 [里程碑数据](compiler-bulk-from-assign-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 原始提取 `compiler-bulk-assign-aeneas-probe.lean` 类型检查 | exit 0（原始模型保留 4 条外部公理） | [类型检查日志](compiler-bulk-assign-raw-typecheck.log) |
| 归档 `ExtractBulkAssignConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-assign-concrete-typecheck.log) |
| 归档 `ExtractBulkAssignHelpers.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-assign-helpers-typecheck.log) |
| 归档 `ExtractBulkAssignAnd.lean` / `ExtractBulkAssignOr.lean` 编译 | exit 0（仅有 linter 警告） | [and 日志](compiler-bulk-assign-and-typecheck.log)、[or 日志](compiler-bulk-assign-or-typecheck.log) |
| 归档 `ExtractBulkFromAssign.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-from-assign-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 五个 `and_assign`/`or_assign` 试点文件 |
| `#print axioms` | `and_assign_refines_eq`/`_shape_error`、`or_assign_refines_eq`/`_shape_error`、四个循环定理、循环体步骤、`replace_unknowns_model`、`option_pair_cont` 及辅助引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [公理审计](compiler-bulk-from-assign-axioms.log) |

## 上一阶段记录（2026-12-23 六续）：单操作机械化试点 `not`（2 条 std 公理 + 手写 `IterMut` 兼容适配器 + `HeapVec.not`/`mutNot` 精化）

**本轮只新增 `not` 一个操作；不声称原始 Aeneas 提取模型在当前 prelude 上直接类型检查通过，也不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增夹具 [compiler-bulk-not-aeneas-probe.rs](compiler-bulk-not-aeneas-probe.rs)（简化 `last_mask`/`mask_of`/`TriVec::not`）与原始提取 [compiler-bulk-not-aeneas-probe.lean](compiler-bulk-not-aeneas-probe.lean)（2 条外部公理：`Option.as_ref`、`Option.map_or`）。原始模型在当前 Aeneas Lean prelude 上类型检查 exit 1（[失败日志](compiler-bulk-not-raw-typecheck.log)）：生成的 `IteratorMut` impl 把返回三元组的 `IteratorIterMut.next` 装入只接受二元组的 prelude `Iterator.next`，循环体也从 `IteratorEnumerate.next` 解构三元组。具体化 + 兼容修复副本 [ExtractBulkNotConcrete.lean](compiler-aeneas-proof/ExtractBulkNotConcrete.lean)（SHA-256 `4ff9bbac…`）移除不合法 impl，加入手写 `enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack`，并以 `optionAsRef`/`optionMapOr` 替换 2 条公理，无剩余 `axiom` 声明（[类型检查日志](compiler-bulk-not-concrete-typecheck.log)，exit 0）。证明文件 [ExtractBulkNotHelpers.lean](compiler-aeneas-proof/ExtractBulkNotHelpers.lean)（`6a23bd41…`）与 [ExtractBulkFromNot.lean](compiler-aeneas-proof/ExtractBulkFromNot.lean)（`a6a9d239…`，无 `sorry`/`admit`）：

- **主精化定理**：定义 `convNotTriVec`、`NotLocalInv`（`ones` 字数公式 + `unknowns` 等长前提），证明 `ExtractBulkFromNot.not_refines`：对 `NotLocalInv self`，存在 `self1` 使 `extract_bulk_not.TriVec.not self = ok self1`、`convNotTriVec self1 = (convNotTriVec self).not`，且既有纯函数封装 `mutNot (convNotTriVec self) = MutOutcome.ok (convNotTriVec self1)`。`not` 恒返回 `ok`，无错误/panic 分支。
- **关键证明**：`not_last_mask_refines`、`mask_of_refines` 对上 `TriPlane.lastMask`/`maskOf`；`option_as_ref_eq`/`option_map_or_none`/`_some`/`not_closure_index` 归约 `unknowns.as_ref().map_or(...)`；`NotIterState` 与 `enumerateIterMutNext_some`/`_none` 证明兼容适配器推进；`NotBackSpec`/`_id`/`_step` 刻画写回函数只覆盖已处理前缀；`not_body_step_some`/`_none` 与 `not_loop_correct_aux` 按剩余字数归纳并证明新字 `ones1.bv = HeapVec.notWord ... idx`；`notIterState_zero`/`localWords_not_eq` 完成顶层 `HeapVec.not` 对应，最后按 `mutNot` 定义对上 `.ok` 写回。
- **明确边界**：只新增 `not`；`enumerateIterMutNext`/`enumerateIterMutStart`/`enumerateIterMutBack` 是显式兼容适配器，**不是**对原始 Aeneas 生成模型类型正确性、Aeneas/Charon 原语义或真实 Rust `core`/`alloc` 实现的证明；`optionAsRef`/`optionMapOr` 亦为手写具体模型。`&mut self` 一致性只针对既有纯函数 `MutOutcome`/`mutNot` 写回封装，不建模 Rust 借用/别名/Stacked Borrows 或 `Vec` 容量/重分配；不覆盖 `and_assign`/`or_assign`、`replace_unknowns` 或完整 crate 提取；包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.10、A10、B1–B5 与 [里程碑数据](compiler-bulk-from-not-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 原始提取 `compiler-bulk-not-aeneas-probe.lean` 类型检查（预期不兼容） | exit 1（`IteratorMut` impl 与循环解构对 prelude `Iterator.next` 二元组/三元组不兼容） | [失败日志](compiler-bulk-not-raw-typecheck.log) |
| 归档 `ExtractBulkNotConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-not-concrete-typecheck.log) |
| 归档 `ExtractBulkNotHelpers.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-not-helpers-typecheck.log) |
| 归档 `ExtractBulkFromNot.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-from-not-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 三个 `not` 试点文件 |
| `#print axioms` | `not_refines`、`not_loop_correct_aux`、循环体步骤、`NotBackSpec_step`、适配器/掩码/词引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [公理审计](compiler-bulk-from-not-axioms.log) |

## 上一阶段记录（2026-12-23 五续）：单操作机械化试点 `set`/`try_set`（3 条 std 公理具体模型 + `setAt`/`trySet`/`mut*` 写回精化）

**本轮只新增 `set`/`try_set` 一个操作的机械化试点；不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增夹具 [compiler-bulk-set-aeneas-probe.rs](compiler-bulk-set-aeneas-probe.rs) 与原始提取 [compiler-bulk-set-aeneas-probe.lean](compiler-bulk-set-aeneas-probe.lean)（3 条外部公理：`Option.get_or_insert_with`、`Result.unwrap_or_else`、slice `Iter::all`）；具体化副本 [ExtractBulkSetConcrete.lean](compiler-aeneas-proof/ExtractBulkSetConcrete.lean)（SHA-256 `fd2e714b…`，以手写 `optionGetOrInsertWith`/`resultUnwrapOrElse`/`sliceIterAllModel` 替换，无剩余 `axiom` 声明）与证明 [ExtractBulkSetHelpers.lean](compiler-aeneas-proof/ExtractBulkSetHelpers.lean)（`fc03e55c…`）、[ExtractBulkFromSet.lean](compiler-aeneas-proof/ExtractBulkFromSet.lean)（`0cb23416…`，无 `sorry`/`admit`）：

- **主精化定理**：
  - `ExtractBulkFromSet.try_set_refines`：对 `SetLocalInv self`（`ones` 字数公式、`unknowns` 等长），存在 `(r,self1)` 使 `try_set self i value = ok (r,self1)`；`.Ok ()` 时 `convSetTriVec self1 = setAt`、`HeapVec.trySet = some`、`mutTrySet = .ok`；`.Err e` 时原状态不变、`convSetError e = indexOutOfRange`、`trySet = none`、`mutTrySet = .fail`。
  - `set_refines_lt`：界内 `set` 返回 `ok self1`、`convSetTriVec self1 = setAt`、`mutSet = .ok (convSetTriVec self1)`。
  - `set_refines_ge`：越界 `set` 返回 `fail .panic`、`mutSet = .panicked (convSetTriVec self) (indexOutOfRange i.val self.len.val)`。
- **关键证明**：`False`/`True` 分支 `Vec.index_mut` 位写回与未知平面清零后 `sliceIterAllModel_closure`/`_closure1` 全零规范化（`clearUnknowns`/`normalizeUnknowns`）；`Unknown` 分支经 `get_or_insert_with` 惰性分配后由 `try_set_unknown_cont` 同时更新 `planes ||| mask` 与 `ones &&& ~~~mask`；`set` 通过 `resultUnwrapOrElse` 与 `set.closure` 的 `fail .panic` 归约与 `mutSet` 对齐。
- **明确边界**：只新增 `set`/`try_set`；`&mut self` 一致性仅对既有纯函数 `MutOutcome`/`mutTrySet`/`mutSet` 写回封装，不建模 Rust 借用/别名/Stacked Borrows 或 `Vec` 容量/重分配；`fail .panic`/`.panicked` 是抽象失败，不建模真实 panic 格式化、unwind/abort；`optionGetOrInsertWith`/`resultUnwrapOrElse`/`sliceIterAllModel` 及 Aeneas std 定义未证明与真实 Rust `core`/`alloc` 实现等价；没有证明 Aeneas/Charon 翻译语义或完整编译链；原始探测模型保留三条外部公理，包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.9、A9、B1–B5 与 [里程碑数据](compiler-bulk-from-set-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractBulkSetConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-set-concrete-typecheck.log) |
| 归档 `ExtractBulkSetHelpers.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-set-helpers-typecheck.log) |
| 归档 `ExtractBulkFromSet.lean` 编译 | exit 0（仅有 linter 警告） | [类型检查日志](compiler-bulk-from-set-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 三个 `set`/`try_set` 试点文件 |
| `#print axioms` | `try_set_refines`、`set_refines_lt`/`_ge`、`try_set_lt`、`try_set_unknown_cont`/`_clear_cont` 及局部更新引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [公理审计](compiler-bulk-from-set-axioms.log) |

## 上一阶段记录（2026-12-23 四续）：单操作机械化试点 `from_ternary`（`Option.get_or_insert_with` 具体模型与 `ones`/`unknowns` 写回精化）

**本轮只新增 `from_ternary` 一个操作的机械化试点；不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增含 `Ternary` 的夹具 [compiler-bulk-ternary-aeneas-probe.rs](compiler-bulk-ternary-aeneas-probe.rs) 与原始提取 [compiler-bulk-ternary-aeneas-probe.lean](compiler-bulk-ternary-aeneas-probe.lean)（唯一外部公理 `core.option.Option.get_or_insert_with`）；具体化副本 [ExtractBulkTernaryConcrete.lean](compiler-aeneas-proof/ExtractBulkTernaryConcrete.lean)（SHA-256 `bc51aa50…`，用手写 `optionGetOrInsertWith` 替换该公理，无剩余 `axiom` 声明）与证明 [ExtractBulkFromTernary.lean](compiler-aeneas-proof/ExtractBulkFromTernary.lean)（SHA-256 `f38c74b2…`，无 `sorry`/`admit`）：

- **主精化定理**：定义 `convTernary`、`convTernaryTriVec`，证明 `ExtractBulkFromTernary.from_ternary_refines`：对任意 `values : Slice Ternary`，存在 `v : extract_bulk_ternary.TriVec` 使 `extract_bulk_ternary.TriVec.from_ternary values = ok v` 且 `convTernaryTriVec v = heapFromTernary (values.val.map convTernary)`。`from_ternary` 恒返回 `ok v`（不可失败构造器，无错误/panic 分支，无 `&mut self`，不涉及 `MutOutcome`/`mut*` 封装）。
- **关键证明**：`closure_call_once_zeros`、`get_or_insert_with_none`/`_some`、`from_ternary_get_or_insert_none`/`_some`（`Option.get_or_insert_with` 具体模型）；`onesBits`/`unknownBits` 复用 `boolPrefixWord`/`boolPrefixVec`，`boolWord_onesBits_eq`/`boolWord_unknownBits_eq`、`localWords_ones_final`/`localWords_unknown_final` 对上 `heapFromTernary`；`hasUnknownPrefix` 与 `boolPrefixVec_eq_zero_of_any_false` 处理首次 `Unknown` 的零平面；`update_vec_cont`、`ternIterState`、Ternary 迭代器推进、`TernaryLoopInv`、`from_ternary_body_step_none`/`_false`/`_true`/`_unknown` 与 `from_ternary_loop_correct_aux` 完成 `ones`/`unknowns` 写回和循环归纳。
- **明确边界**：只新增 `from_ternary`；`set`/`not`/assign/`replace_unknowns` 等仍未机械化。`optionGetOrInsertWith` 是手写具体模型，未证明与真实 Rust `Option::get_or_insert_with` 等价；`from_elem_global`/`Slice.iter`/`enumerate`/`Vec.index_mut` 等只是 Aeneas 具体 std 模型，未证明与真实 Rust `core`/`alloc` 实现等价；没有证明 Aeneas/Charon 翻译语义、`Vec` 堆分配/容量/借用/别名/指针来源或 rustc/LLVM/硬件完整编译链；原始 `from_ternary` 探测模型保留其外部公理，包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.8、A8、B1–B5 与 [里程碑数据](compiler-bulk-from-ternary-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractBulkTernaryConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-from-ternary-concrete-typecheck.log) |
| 归档 `ExtractBulkFromTernary.lean` 编译 | exit 0（仅有 deprecation 警告） | [类型检查日志](compiler-bulk-from-ternary-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 两个 `from_ternary` 试点文件 |
| `#print axioms` | `from_ternary_refines`、循环归纳、循环体步骤、`update_vec_cont` 及最终对应引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [公理审计](compiler-bulk-from-ternary-axioms.log) |

## 上一阶段记录（2026-12-23 三续）：单操作机械化试点 `from_bools`（循环/迭代器/`Vec.index_mut` 写回与 `heapFromBools` 一致）

**本轮只新增 `from_bools` 一个操作的机械化试点；不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增 [ExtractBulkFromBools.lean](compiler-aeneas-proof/ExtractBulkFromBools.lean)（SHA-256 `b2fad8b2…`，无 `sorry`/`admit`，依赖归档 `ExtractBulkProof`/`ExtractBulkConcrete` 与 `ExtractInvariants`）：

- **主精化定理**：`ExtractBulkFromBools.from_bools_refines`：对任意 `bits : Slice Bool`，存在 `v : extract_bulk_test.TriVec` 使 `extract_bulk_test.TriVec.from_bools bits = ok v` 且 `convTriVec v = heapFromBools bits.val`。`from_bools` 路径不调用探测模型中的两条外部公理，而是使用 Aeneas 具体 std 定义；提取函数恒返回 `ok v`（不可失败构造器，无错误/panic 分支，无 `&mut self`，不涉及 `MutOutcome`/`mut*` 封装）。
- **循环与写回证明**：`from_elem_ok`（`from_elem_global`/`CloneU64` 列表克隆零向量）、`vec_index_mut_eq`（`Vec.index_mut` 界内读改写回）、`IteratorSliceIter_next_some_bool`/`_none_bool`、`enumerate_next_some_bool`/`_none_bool`、`enumerate_zero_bool`；定义 `boolPrefixWord`/`boolPrefixVec`，证明 `boolPrefixVec_set_step`（真值位 OR 掩码写回）、`boolPrefixVec_false_step`、`boolPrefixVec_zero`、`boolPrefixWord_length`/`localWords_boolPrefix_length`；`from_bools_body_step_none`/`_false`/`_true` 与 `from_bools_loop_correct_aux` 按剩余位数归纳 `from_bools_loop`。
- **明确边界**：只新增 `from_bools`；`from_ternary`/`set`/`not`/assign/`replace_unknowns` 等仍未机械化。`from_elem_global`、`Slice.iter`、`enumerate`、`Vec.index_mut` 等只是 Aeneas 具体 std 模型，未证明与真实 Rust `core`/`alloc` 实现等价；没有证明 Aeneas/Charon 翻译语义、`Vec` 堆分配/容量/借用/别名/指针来源或 rustc/LLVM/硬件完整编译链；原始探测模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 保留两条外部公理，包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.7、A7、B1–B5 与 [里程碑数据](compiler-bulk-from-bools-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractBulkFromBools.lean` 编译 | exit 0（仅有 deprecation 警告） | [类型检查日志](compiler-bulk-from-bools-typecheck.log) |
| `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | `compiler-aeneas-proof/ExtractBulkFromBools.lean` |
| `#print axioms` | `from_bools_refines`、`from_bools_loop_correct_aux`、循环体步骤及前缀字引理仅依赖 `propext` / `Classical.choice` / `Quot.sound`（部分引理仅 `propext`/`Quot.sound`） | [公理审计](compiler-bulk-from-bools-axioms.log) |

## 上一阶段记录（2026-12-23 再续）：单操作机械化试点 `try_from_binary`（仅替换两条 std 公理并证明提取模型与 HeapVec 一致）

**本轮只完成 `try_from_binary` 一个操作的机械化试点；不声称 Aeneas 翻译语义、真实标准库实现、其余 TriVec 操作、Vec 内存/借用或完整编译链已证。** 新增 [ExtractBulkConcrete.lean](compiler-aeneas-proof/ExtractBulkConcrete.lean)（SHA-256 `691b1454…`，在简化夹具生成模型的检查副本中把 `alloc.vec.Vec.truncate`、`core.slice.Slice.last_mut` 两条外部公理替换为手写具体定义 `vecTruncate`、`sliceLastMut`，无剩余 `axiom` 声明）与 [ExtractBulkProof.lean](compiler-aeneas-proof/ExtractBulkProof.lean)（SHA-256 `b3bb5327…`，无 `sorry`/`admit`）：

- **主精化定理**：定义 `convError`、`convTriVec`、`convResult`，证明 `ExtractBulkProof.try_from_binary_refines`：对任意 `ones : Vec U64`、`len : Usize`，存在 `out` 使 `extract_bulk_test.TriVec.try_from_binary ones len = ok out` 且 `convResult out = heapTryFromBinary (localWords ones.val) len.val`（同时覆盖 `.Ok` 成功与 `.Err PlaneTooSmall` 错误分支）。
- **panic 包装一致性**：`try_from_binary_construct_wrapper` 证明同一 `out` 下，`convResult out = .ok h` 时 `heapFromBinary ... = .returned h`，`convResult out = .error e` 时 `heapFromBinary ... = .panicked e`。`try_from_binary` 是构造器、无 `&mut self` 接收者，因此 `MutOutcome`/`mut*` 写回封装对它不适用。
- **支撑引理**：`last_mask_refines`（`last_mask len = ok z` 且 `z.bv = TriPlane.lastMask len.val`）、`div_ceil64_eq`（`div_ceil len 64 = ok need` 且 `need.val = wordCount len.val`）、`truncate_ok`、`last_mut_nil`、`last_mut_cons`、`truncateAndMask_eq_localWords_setLast`（末字掩码/写回与 `truncateAndMask` 的列表对应）。
- **明确边界**：只覆盖 `try_from_binary`；`vecTruncate`/`sliceLastMut` 是手写具体定义，未证明与真实 Rust `core`/`alloc` 实现等价；没有证明 Aeneas/Charon 翻译语义、`Vec` 堆分配/容量/借用/别名/指针来源、实际 panic unwind/abort 运行时或 rustc/LLVM/硬件完整编译链；`from_bools`/`from_ternary`/`set`/`not`/assign/`replace_unknowns` 等仍未机械化；原始探测模型 [compiler-bulk-aeneas-probe.lean](compiler-bulk-aeneas-probe.lean) 保留两条外部公理，包依赖版 `TriVec` 公理未处理。详见 [接口与假设清单](compiler-aeneas-refinement-interface.md) 4.6、A6、B1–B4 与 [里程碑数据](compiler-bulk-refinement-milestone.json)。

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractBulkConcrete.lean` 编译 | exit 0 | [类型检查日志](compiler-bulk-refinement-concrete-typecheck.log) |
| 归档 `ExtractBulkProof.lean` 编译 | exit 0（仅有 deprecation 警告） | [类型检查日志](compiler-bulk-refinement-typecheck.log) |
| 试点 `sorry`/`admit`/剩余 `axiom` 声明扫描 | 0 处 | 两个试点证明文件 |
| `#print axioms` | `try_from_binary_refines`、`try_from_binary_construct_wrapper` 及支撑引理仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [公理审计](compiler-bulk-refinement-axioms.log) |

## 上一阶段记录（2026-12-23 续）：TriVec 不变式、replace_unknowns、panic 包装与 `&mut self` 写回时序

**本轮完成纯函数 `HeapVec` 层的构造/修改不变式补证与显式接口整理；不声称 Rust 源码精化、Aeneas 翻译语义、Vec 内存/借用或完整编译链已证。** 新增 [ExtractInvariants.lean](compiler-aeneas-proof/ExtractInvariants.lean)（SHA-256 `c0d2bf3d…`，无 `sorry`/`admit`）：

- **逐位互斥 `Disjoint`**：在 `TriPlane.HeapVec` 定义 `Disjoint h := ∀ i, (h.onesBit i && h.unknownBit i) = false`；证明与 `Packed.WellFormed`/`TailZero` 的桥接 `toPacked_wellFormed_of_disjoint`、`disjoint_of_toPacked_wellFormed`。
- **构造器**（HeapVec 模型）：
  - `heapTryFromBinary`（对应 `try_from_binary`，`truncateAndMask` 截断到 `wordCount len` 并用 `lastMask` 清尾）：成功 `.ok h` 推出 `h.WellFormed`、`h.TailZero`、`h.Disjoint`（`heapTryFromBinary_wellFormed`、`_tailZero`、`_disjoint`、合取 `_invariants`）；错误分支返回 `planeTooSmall`。
  - `heapFromBools`：`heapFromBools_wellFormed`、`_tailZero`、`_disjoint`、`_invariants`。
  - `heapFromTernary`：`heapFromTernary_wellFormed`、`_tailZero`、`_disjoint`、`_invariants`；`Disjoint` 用 `heapFromTernary_onesBit_of_lt`/`_unknownBit_of_lt` 及 `Ternary` 分支互斥证明。
  - 辅助算术：`wordCount_mul_ge`、`wordCount_pred_mul_lt`、`lastWord_of_ge`、`last_word_maskWidth_eq`、`maskWidth_le_mod_of_ge`、`truncateAndMask_tailZero`。
- **修改操作**：
  - 已有 `setAt`/`trySet`/`not`/`andAssignK`/`andAssignB`/`andAssignBinary` 及 `orAssign*` 的 `WellFormed`/`TailZero` 证明；本轮补上分派层 `andAssign_wellFormed`、`andAssign_tailZero`、`orAssign_wellFormed`、`orAssign_tailZero`。
  - 新增互斥保持：`setAt_disjoint`、`trySet_disjoint`、`not_disjoint`，以及分支 `andAssignBinary_disjoint`、`orAssignBinary_disjoint`、`andAssignK_disjoint`、`andAssignB_disjoint`、`orAssignK_disjoint`、`orAssignB_disjoint` 和分派层 `andAssign_disjoint`、`orAssign_disjoint`（通过 `toPacked_setAt`/`not_toPacked`/`*_toPacked` 与 `Packed.wellFormed_*` 接上）。
  - 三项合取保持定理：`setAt_preserves_all`、`trySet_preserves_all`、`not_preserves_all`、`andAssign_preserves_all`、`orAssign_preserves_all`，均断言输出 `WellFormed ∧ TailZero ∧ Disjoint`。`setAt_preserves_all` 需要 `i < len`；`trySet_preserves_all` 仅对成功返回的 `some p` 结论。
- **`replace_unknowns` 独立定理**：`replaceUnknownsHeap` 及其 `replaceUnknownsHeap_unknownBit`、`_wellFormed`、`_tailZero`、`_disjoint`、`_preserves_all`、`_idempotent`（不依赖 assign 内部 `withNormUnknowns`）。
- **`from_binary` panic 包装**：`ConstructOutcome`（`returned`/`panicked`）与 `heapFromBinary`；`heapFromBinary_returned_iff`、`_panicked_iff`、`_returned_of_le`、`_panicked_of_lt`、`_invariants`。panic 为抽象结果，不建模 Rust unwind/abort 运行时。
- **`&mut self` 写回时序**：`MutOutcome`（`ok`/`fail`/`panicked`）、`HeapOp`、`InvHeap`、`SafeOp`；原子操作 `mutTrySet`/`mutSet`/`mutNot`/`mutAndAssign`/`mutOrAssign` 的成功写回/失败不写回等式（`mutTrySet_ok`/`_fail`、`mutSet_ok`/`_panicked`、`mutAndAssign_*`、`mutOrAssign_*`）；`seqOp`/`runOps` 仅在成功时继续并保留失败步状态（`seqOp_ok`/`_fail`/`_panicked`、`runOps_cons_*`）；保持定理 `mut*_safe`、`safeOp_seq`、`safeOp_runOps`、`runOps_preserves`。
- **显式精化接口**：
  - `localWords` / `localToHeapVec : extract_local.TriVec → HeapVec`。
  - `PackedTriVecInterface x`：字段 `words`（`ones.val.length = (len+63)/64`）、`unknownLen`、`disjoint`、`tailOnes`、`tailUnknowns`。
  - `interface_packed_correct`（组合 `packed_correct_logical`）、`interface_heap_wellFormed`、`interface_heap_tailZero`、`interface_heap_disjoint`、`interface_heap_invariants`；位读出桥 `sliceBit_eq_heapBitAt`、`unknownBit_eq_heapBitAt`、`heapBitAt_localWords`、`localToHeapVec_onesBit`、`localToHeapVec_unknownBit`。
  - 完整接口定义、操作覆盖表、假设和未证缺口清单见 [compiler-aeneas-refinement-interface.md](compiler-aeneas-refinement-interface.md)。

### 验证与明确边界

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractInvariants.lean` 编译（依赖归档 `ExtractLenProof`/`ExtractPackedProof`/`ExtractLocalProof`/`ExtractLocalConcrete` 及从 `trit-separation/lean` 源编译的 TritFormal olean） | exit 0（仅有 linter 警告） | [类型检查日志](compiler-aeneas-invariants-typecheck.log) |
| `sorry`/`admit` 扫描 | 0 处 | `compiler-aeneas-proof/ExtractInvariants.lean` |
| `#print axioms` | 新增构造/修改保持定理与接口定理仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [公理审计](compiler-aeneas-invariants-axioms.log) |
| 机器摘要 | 定理列表、文件哈希与边界 | [里程碑数据](compiler-aeneas-invariants-milestone.json) |

- **`disjoint` 状态**：`HeapVec.WellFormed` 本身仍只含字数公式（及未知平面长度）；逐位互斥现由单独的 `HeapVec.Disjoint` 谓词承担，并已证明由全部建模构造器/修改操作保持及与 `Packed.WellFormed`+`TailZero` 的桥接。对任意局部 `TriVec` 值，`PackedTriVecInterface.disjoint` 仍是接口前置条件，通过 `interface_heap_disjoint` 对应到 `HeapVec.Disjoint`。
- **模型对应缺口**：`bulk.rs` 到 `HeapVec` 的对应是人工功能模型；未做机械化源码精化。`replace_unknowns` 现有独立定理；`from_binary` panic 包装与 `&mut self` 写回时序现有抽象纯函数模型，但不是 Rust 借用/别名/Stacked Borrows、unwind/abort 运行时或 `Vec` 容量语义的证明。
- **仍完全未证**：Aeneas 的 Rust→Lean 翻译语义、`Vec` 分配/容量/借用/别名/指针来源、rustc/LLVM/硬件完整编译链；包依赖提取模型的 `TriVec` 公理未处理。此前仅有的特定 `carry_word` 叶产物证书不能外推到完整 `packed`/`TriVec`。

## 上一阶段记录（2026-12-23）：`len`/尾填充位与逻辑长度关系（以及其余三层未证边界）

**本轮只补上局部 Aeneas 模型内 `packed` 的 `len`/尾填充位关系；Aeneas 翻译语义、`Vec` 分配/借用/指针来源和 rustc/LLVM/硬件完整编译链仍未证明。** [ExtractLenProof.lean](compiler-aeneas-proof/ExtractLenProof.lean)（SHA-256 `9682f02b…`）在已归档的 [ExtractPackedProof.lean](compiler-aeneas-proof/ExtractPackedProof.lean) 之上增加以下定义与定理：

- `wordBit b p := (wordAt b (p / 64)).bv.getLsbD (p % 64)`，`sliceBit s p := wordBit (some s) p`，`unknownBit b p := wordBit b p`；`bitWeight s b p := (if sliceBit s p then 1 else 0) + 2 * (if unknownBit b p then 1 else 0)`；`logicalFold s b len := (List.range len).foldl (fun acc p => (acc + bitWeight s b p) % 3) 0`。
- `packedFold_eq_range_foldl`：把 `packedFold` 展开成按 `s.val.length - i` 的列表折叠，单项为 `(acc + popcount64 (wordAt (some s) (i+k)) + 2 * popcount64 (wordAt b (i+k))) % 3`。
- `packedFold_eq_logicalFold`：若 `len ≤ s.val.length * 64`，且 `p ∈ [len, s.val.length*64)` 上 `sliceBit` 与 `unknownBit` 都为 `false`，则 `packedFold s b 0 0 = logicalFold s b len`。证明用 `sum_map_range_mul_64`、`sum_map_range_eq_of_padded` 与 `foldl_mod3_eq` 把逐字 popcount 和展开到 64 位平面，再删掉尾部全零位。
- **主定理 `packed_correct_logical`**：对 `x : TriVec`，若
  1. `x.ones.val.length = (x.len.val + 63) / 64`；
  2. `unknownsSlice x = some bs` 时 `bs.val.length = x.ones.val.length`；
  3. 每个 `i < x.ones.val.length` 满足 `(x.ones.val[i] &&& wordAt (unknownsSlice x) i) = 0#u64`；
  4. 对每个 `p ∈ [x.len.val, (Vec.deref x.ones).val.length * 64)`，`sliceBit (Vec.deref x.ones) p = false` 且 `unknownBit (unknownsSlice x) p = false`；
  则存在 `r : Usize` 使 `extract_local.packed x = ok r` 且 `r.val = logicalFold (Vec.deref x.ones) (unknownsSlice x) x.len.val`。即整字 `packed` 累加等于前 `x.len.val` 个逻辑位权重 `(onesBit ? 1 : 0) + 2 * (unknownBit ? 1 : 0)` 的模三折叠。

### 验证与实际输出

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractLenProof.lean` 编译（依赖归档 concrete/packed 证明） | exit 0 | [类型检查日志](compiler-aeneas-len-proof-typecheck.log) |
| `sorry`/`admit` 扫描 | 0 处 | `ExtractLenProof.lean` |
| `#print axioms` 审计 | `packed_correct_logical`、`packedFold_eq_logicalFold`、`logicalFold_eq_sum`、`packedFold_eq_range_foldl` 仅依赖 `propext` / `Classical.choice` / `Quot.sound` | [审计日志](compiler-aeneas-len-proof-axioms.log) |
| 机器摘要 | 定义、定理、文件哈希、日志与边界 | [里程碑数据](compiler-aeneas-len-milestone.json) |

### 仍明确未证的三层

- **Aeneas Rust→Lean 翻译语义**：本轮没有证明 Charon/Aeneas 的翻译正确性或 Rust 语义；`ExtractLocalConcrete.lean` 只是对生成模型中的三条公理做了显式具体替代。
- **`Vec` 分配/借用/指针来源**：局部模型把 `Vec`/`Slice` 抽象为列表和结构，没有堆分配、容量/扩容、别名、借用栈或指针来源模型；本轮没有新增这部分证明。
- **完整编译链精化**：没有证明 rustc/LLVM 或硬件执行与 Lean 项的精化；此前只有特定 `carry_word` 汇编/COFF 叶产物证书，不等于完整 `packed`/`TriVec` 链。
- **TailZero 来源**：`packed_correct_logical` 把字数公式与两条位平面尾部清零当作显式前提，不证明 `TriVec` 的全部构造/修改操作都建立并保持该前提；包依赖版提取模型的 `TriVec` 公理未处理。

## 上一阶段记录（2026-12-22 证明续作）：局部 Aeneas 模型三公理具体化与 `carry_word`/`packed` 计算正确性

**本轮只证明局部提取模型（检查副本）内的函数计算性质，不把 Aeneas 翻译语义、`Vec` 分配/借用/指针来源或完整编译链说成已证。** 在隔离 E 盘临时目录用 Lean 4.36.0（commit `611c117b…`）和上一轮编译好的 Aeneas Lean 库进行验证，没有修改真实项目 Git 仓库、CI、全局配置或全局工具链。

### 一、具体化与定理

- **具体化后的局部模型**：[ExtractLocalConcrete.lean](compiler-aeneas-proof/ExtractLocalConcrete.lean)（SHA-256 `67ce69d4…`）是上一轮 [compiler-aeneas-local.lean](compiler-aeneas-local.lean) 的检查副本，原文保留不改。副本把三条外部公理替换为定义：
  - `core.num.U64.count_ones x := ok (U32.ofNatCore (popcount64 x) h)`，其中 `popcount64 x := (List.range 64).countP (fun i => x.bv.getLsbD i)`；
  - `core.option.Option.map_or`：`none => ok default`，`some value => inst.call_once f value`；
  - `core.option.Option.as_deref`：`none => ok none`，`some value => do let target ← inst.deref value; ok (some target)`。
- **`carry_word` 正确性**：[ExtractLocalProof.lean](compiler-aeneas-proof/ExtractLocalProof.lean)（SHA-256 `8760f87a…`）证明
  `ExtractLocalProof.carry_word_correct : ∀ a b, (a &&& b) = 0#u64 → ∃ q carry, carry_word a b = ok (q, carry) ∧ (popcount64 q + (if carry then 1 else 0) + 2) % 3 = (popcount64 a + 2 * popcount64 b) % 3`。
  证明通过 `encode_lhs_eq` / `encode_gen_eq` 把具体位运算收到 `rowOfBits`，用 `striped_eq_toNat` 把 `striped` 对应到 `BitVec.ofFn ... ^^^ ODD`，再用 `TritFormal.TritParity.Carry.word64`、溢出加法字符引理及 `total_rowOfBits_val3` 完成；`TritFormal.Trit / TritMod3 / TritParity` 从交付树源码在隔离临时目录用 Lean 4.36 编译，未改源文件。另证中间结论 `carry_word_components` 把 `overflowing_add` 的 `sum`/`carry` 精确接到 `transcript`/`last`。
- **`packed` 正确性**：[ExtractPackedProof.lean](compiler-aeneas-proof/ExtractPackedProof.lean)（SHA-256 `a6de8bad…`）证明
  `ExtractPackedProof.packed_correct`：对 `x : TriVec`，若 `unknownsSlice x = some bs` 时 `bs.val.length = (Vec.deref x.ones).val.length`，且对所有 `i < (Vec.deref x.ones).val.length` 有 `((Vec.deref x.ones).val[i] &&& wordAt (unknownsSlice x) i) = 0#u64`，则存在 `r : Usize` 使 `extract_local.packed x = ok r` 且 `r.val = packedFold (Vec.deref x.ones) (unknownsSlice x) 0 0`。
  其中 `packedFold` 对每个字累加 `(acc + popcount64 s.val[i] + 2 * popcount64 (wordAt b i)) % 3`；`wordAt none i = 0#u64`，`wordAt (some bs) i` 在范围内取 `bs.val[i]`。证明链包括具体 `unknowns`/`ones` getter、`Option.as_deref`、slice 索引、`IteratorEnumerate.next` 步进、`Usize` 加法/取模不溢出（每步累加器保持 `< 3`）、`packedAfterWordWith` 后继操作与 `carry_word_correct` 的接入，以及用 `Aeneas.Std.loop.eq_1` 对剩余元素个数作归纳。

### 二、实际执行验证

| 检查 | 结果 | 证据 |
|---|---|---|
| 归档 `ExtractLocalConcrete.lean` 编译 | exit 0 | [日志](compiler-aeneas-concrete-model-typecheck.log) |
| 归档 `ExtractLocalProof.lean` + `ExtractPackedProof.lean` 编译 | exit 0（仅有未使用 `change`/弃用别名 linter 警告） | [日志](compiler-aeneas-proof-typecheck.log) |
| 源文件 `sorry`/`admit` 扫描 | 0 处 | 同目录两个证明文件 |
| `#print axioms` 审计 | 三条替换定义及 `carry_word_correct`、`carry_word_components`、`packed_correct` 等仅依赖 `propext` / `Classical.choice` / `Quot.sound`；无 `sorryAx`、无自定义公理 | [审计日志](compiler-aeneas-proof-axioms.log) |
| 机器摘要 | Lean 版本、文件哈希、定理陈述、日志与边界 | [里程碑数据](compiler-aeneas-proof-milestone.json) |

### 三、明确边界

- 定理相对于 Aeneas 生成的 Lean 功能模型及上述具体替换成立；**没有证明 Aeneas 的 Rust→Lean 翻译语义本身**。
- `Vec`/`TriVec` 的堆分配、容量、借用、指针来源、机器内存，以及 rustc/LLVM/硬件完整编译链精化仍未证明。
- `packed_correct` 覆盖 `ones` 切片中的全部 64 位字平面；没有另证 `TriVec.len` 或尾部 padding 位与逻辑 trit 长度的关系（该性质若需要应作为额外输入不变量单独证明）。
- 未知平面与 `ones` 切片等长、逐字位平面不相交是 `packed_correct` 的显式前提；非法输入（重叠位、长度不一致、索引失败）不在定理覆盖范围。
- 包依赖提取模型里的 `TriVec` 公理未在本轮处理；[compiler-aeneas-local.lean](compiler-aeneas-local.lean) 仍保留原三条公理和原生成内容。

## 上一阶段记录（2026-12-22 继续开发）：Aeneas Lean 后端与提取模型类型检查

**本轮新增的是工具链可复现性进展，不是端到端编译器/内存证明完成。** 在隔离临时目录中完成 Aeneas Lean 后端编译，并对上一轮由实际源码提取的模型执行 Lean 4.36 类型检查；生成的模型仍含公理，Vec 分配/容量/借用/指针来源与 rustc/LLVM/硬件精化仍未证明。

- **Aeneas Lean 后端**：使用固定 tag `nightly-2026.12.22-6aaefc2` 的 `backends/lean` 源码，按依赖拓扑直接编译 272 个模块，**0 failed，727.6 秒**（[完整日志](compiler-aeneas-lean-backend-build.log)）。Mathlib 与 Batteries/Aesop/Qq 等依赖 olean 来自本机已有缓存（`.cache/mathlib`，LTR3 trace 标记 `git=mathlib4@fc4f59e577feb1a4956671bc04ac18aaaf8cd842`），用 `leantar 0.1.20` 提取后通过本地 LEAN_PATH 使用；没有依赖缓慢的源码下载。宿主机原 Lean 4.36 工具链副本有一个不可读目录与 3 个全零文件，复制到隔离 E 盘目录并从 WSL 工具链补齐损坏文件后使用，未修改全局工具链。
- **模型类型检查**：[提取一模型](compiler-aeneas-package.lean) 原样通过 `lean`（exit 0）；[提取二模型](compiler-aeneas-local.lean) 在检查副本中需要把 Aeneas 打印器生成的第 78 行 `core.ops.deref.DerefVec Std.U64` 改为 `@core.ops.deref.DerefVec Std.U64` 后 exit 0（[类型检查日志](compiler-aeneas-model-typecheck.log)）。这是生成器的隐式参数打印问题；原输出文件保留不改，检查副本与哈希记录在[里程碑数据](compiler-aeneas-lean-milestone.json)。
- **边界**：类型检查只说明两份 Lean 模型在 Lean 4.36/Aeneas 库中可 elaboration，**没有证明 `packed`/`carry_word` 的计算正确性或任何新定理**。模型仍有 `count_ones`、`Option.map_or`/`as_deref` 公理（包依赖版还有 `TriVec` 公理）；Aeneas 翻译语义、Vec 分配/借用/指针来源、rustc/LLVM/硬件精化均未完成。上一节的 n=5 曲线、n=4 两轮和工程验收记录保持不变。

## 上一阶段记录（2026-12-22 再续）：n=5 判定位完整命中数曲线；n=4 两轮查询精确最优代价 6

**本轮完成两个确定目标，未把开放问题冒充解决。** 判定位 n=5 完整命中数曲线与 n=4 两轮查询最优代价均已求出并接入 Rust 入口；一般判定位公式、随机查询下界常数匹配、一般轮数折中以及编译器/内存端到端证明仍未解。上一节的工具链/根对称/深度 6 结论保留。

### 一、n=5 判定位完整命中数曲线

- 结果（r=0，总输入 243）：`162,162,174,192,219,239,243`（深度 0..6）。前 5 项由 C++ 精确 DP 在六根轨道约简下计算（[深度 0..4 日志](research-classifier5-curve-depths0-4.log)）；深度 5 对六个保色根代表分别独立穷尽，命中数 `232/239/239/238/236/238`，耗时 35.8/50.8/112.5/99.5/48.5/97.1 秒、展开状态 3.13M/4.23M/9.20M/8.07M/4.08M/7.96M，最大值为 **239**（[六根轨道日志](research-classifier5-curve-roots-all.log)、[逐根日志](research-classifier5-curve-root-5.log)）。深度 6 达到 243；因此深度 5 不能全对（上一节已证明），完整曲线闭合。
- Rust 新 [mod3_curve.rs](../trit-separation/crates/trit-mdd/examples/mod3_curve.rs) 实现同一精确递推：n=5 用六根代表、快速开放寻址备忘录、深度 1 仅维护计数 (`ca/ya`，避免重复交集) 以及六线程并行求深度 5；n≤4 仍走通用精确路径并与原曲线逐项一致（n=4 `54,54,63,73,80,81`）。`mod3_research --classify 5 0` exit 0 输出完整曲线及每层证书（[Rust 输出](research-rust-classify5-curve.log)），新增单元测试 `five_trit_classifier_curve_is_exact` 通过（[聚焦测试](classifier5-curve-rounds-tests.log)：2 passed，44.76s）。完整四入口/门禁数字见下方本轮工程验收。
- 独立 Python 脚本 [research-classifier5-curve-verify.py](research-classifier5-curve-verify.py) 重放 7 层证书：全部 243 输入命中数与声明一致、树深度不超对应预算，并核对 C++ 六根最大值 239；[验证数据](research-classifier5-curve-verification.json)记录各层证书 SHA-256。C++ 完整导出器/优化版见[源码](research-classifier5-curve.cpp)和[快速版](research-classifier5-curve-fast.cpp)。
- **范围**：这里求出的是 n=5、r=0 的完整命中数曲线；其他余数由局部仿射余数平移对称等价，但本轮未另跑其完整曲线。一般判定位深度/命中数公式、随机界常数匹配、一般轮数折中仍未证。

### 二、n=4 两轮查询精确最优代价 6

- **上界证书**：配对协议第一轮固定掩码 `[5,80]`；第二轮按第一轮答案 `0/1/2/3` 分别使用 `[2,9,32,144]`、`[10,32,144]`、`[2,9,160]`、`[10,160]`。最坏总次数 `2+4=6`；所有同单元异余数输入对均被第二轮某掩码分开，独立脚本与 Rust 测试重放通过（[Rust 输出](research-rust-rounds4.log)、[独立验证](research-rounds4-verification.json)、[测试日志](classifier5-curve-rounds-tests.log)）。
- **下界（总代价 5 不可能）**：对第一轮 q1=1..4 与四个保色根代表 `1,5,21,85` 的 16 个组合，以及 q1=5 的 4 个组合，SAT 编码“第一轮掩码 + 每个答案单元的第二轮固定掩码分离全部异余数对”全部 UNSAT（[q1=1..4 日志](research-rounds4-cost5-sat.log)：16/16 exit 20；[q1=5 日志](research-rounds4-cost5-q1-5.log)：4/4 exit 20）。编码先经 n=3 对拍：代价 3 的 6 个组合 UNSAT、代价 4 有解并重放通过（[n=3 日志](research-rounds4-n3-check.log)）；q1=0 由固定查询秩下界 2n=8 排除；根约简由既有 `verify_root_reduction` 测试覆盖。SAT 生成器见 [research-rounds4-sat.py](research-rounds4-sat.py)。
- Rust 将两轮搜索拆入 [mod3_rounds.rs](../trit-separation/crates/trit-mdd/examples/mod3_rounds.rs)，`--rounds` 扩展到 1..=4；n=4 使用通用偶数 n 配对构造返回最优证书并逐差分核验，新增 `four_trits_two_rounds_cost_six` 测试通过。n≥5 的两轮精确最优式和更多轮数折中仍未解。

### 三、本轮工程验收

- 聚焦测试：`four_trits_two_rounds_cost_six` 与 `five_trit_classifier_curve_is_exact` 通过（[日志](classifier5-curve-rounds-tests.log)，2 passed，44.76s）。
- 四入口最终 release 测试（[日志](research-four-entries-final.log)）：`mod3_classifier` 6 passed、`mod3_parity` 5 passed、`mod3_research` 21 passed、`mod3_search` 0 passed（0 failed、0 ignored）；合计 32 项测试执行通过，含新增曲线与两轮测试。测试含共享断言重复，不与全仓数字相加。
- 全仓最终测试 `cargo test --offline --workspace --locked --no-fail-fast` exit 0（[日志](research-workspace-final.log)）：706 个 `test result` 行，5069 passed、0 failed、16 ignored；不与四入口数字相加。完整机器汇总见[验证汇总](classifier5-validation.json)。
- 静态门禁在临时 Git 校验克隆中执行（[日志](classifier5-static-gates-final.log)）：`module_budget` 2697 个文件全部有上限、debt 0；`docs_hygiene`、`sync_handoff_snapshot --check`、`mutant_anchors`（2631 条登记）、`lean_axioms`（229 文件、sorry/admit 0、axiom 0）、`lean_proof_triple`、`lean_scope --verify`（59 pattern、0 未证明）全部 exit 0；`frontier_design` 7 passed、`god_object_surface` 5 passed、1 既有 ignored；四入口 Clippy `-D warnings` 与 `rustfmt --check` 均 exit 0（[Clippy 日志](classifier5-clippy-final.log)）。
- [增量补丁](trit-parity-classifier5-expansion.patch)（10 文件，SHA-256 `df933426…`）从上一轮树 `ba7ec5fc14a5897fbb3dbf2dd296ecd299849541` 应用；[完整补丁](trit-parity-classifier5-complete.patch)（SHA-256 `3b22d1fd…`）从原基线 `b4039a2d` 正向及对新树反向检查通过；补丁展开树与校验克隆一致（忽略 Git 自动换行与运行缓存）。[源码对账](classifier5-final-source-match.json)记录 4655 个索引文件与最终树对象 `5a7efbfc45d0f7244dd638feef691818fa8dc207`，不是新提交；没有提交或推送项目代码。

## 上一阶段记录（2026-12-22 续）：n=5 判定位精确深度 6；隔离 Charon/Aeneas 提取实际 packed/TriVec（完整链仍未证）

**本轮用户明确授权**：选择“完整编译/内存证明”和“未解数学问题”两项后回复“都可以 12都要”。数学侧 n=5 判定位最优深度已精确求出；一般判定位公式、随机查询下界常数匹配、全部轮数折中仍未解。编译器侧安装并运行了固定版本 Charon/Aeneas，成功把实际 `packed` 循环与 `TriVec` getter 提取成 Lean 功能模型，但 **Vec 分配/容量/指针来源/借用及整个编译链的端到端精化证明仍未完成**。工具安装、编译与提取证据均保留；没有修改真实项目 Git 仓库、CI、全局配置，也没有把生成的含公理模型说成已证定理。

### 一、判定位：n=5 精确最优深度为 6（三个余数）

- 判定位禁用会改变目标余数的局部重标记，但**保持颜色集合 `[sum=r]`** 的局部仿射三值置换与坐标置换仍是合法对称。n=5 时满足“对全部 243 个输入保持 `[sum=r]`”的局部置换元组恰有 162 个（全体为 2·3^4 个形如 `d ↦ a·d + b_i (mod 3)`、`sum b_i≡0` 的置换）；连同坐标置换作用到 1023 个非零根二值掩码上，恰得到 6 个轨道，大小 `15,90,270,405,162,81`，覆盖全部非零掩码。r=0/2 代表为 `1,5,21,85,341,342`，r=1 最后代表为 `343`。
- 独立 C++ 穷举器（[源码](research-classifier5.cpp)、[编译记录](research-classifier5-compiler.log)，WSL g++ -O3 编译）对六个代表分别搜索深度 5，全部返回 `NONE` 且 `timeout=0`、`limit_hit=0`；后续层用坐标置换稳定子规范化查询掩码，深度 1 用 10 变量 F2 线性方程组判可分离性，失败状态按 `(state,depth)` 缓存。六个代表分别耗时 0.057/0.654/0.835/0.640/0.212/0.647 秒，失败状态 2419/18165/22246/16365/5813/16555，完整输出见[六根轨道日志](research-classifier5-roots-all.log)及逐根日志 `research-classifier5-root-*.log`。因此 n=5 不存在深度 5 的精确判定位树；已知协议给出深度 6，所以最优深度为 6。
- 同一 C++ 搜索器找到深度 6 证书（0.182 秒，visited=538073），[独立 Python 验证脚本](research-classifier5-verify.py) 在全部 243 个合法输入重放通过（深度 6、正确 243/243），并再次枚举验证 162 个局部置换、6 个掩码轨道及全部提取结果；[验证数据](research-classifier5-verification.json)记录证书 SHA-256 `ae7b9ebd…` 与各根返回值。[深度 6 证书日志](research-classifier5-depth6.log)保留完整证书。
- Rust 入口已接入保色根轨道和底层线性方程判定：[`mod3_classifier 5 r`](research-rust-classifier5-r0.log) 对 r=0、1、2 均 exit 0 输出 `exact_classifier_depth=6` 及证书（日志 `research-rust-classifier5-r1.log`、`research-rust-classifier5-r2.log` 同目录）；新增测试 `roots::tests::five_trit_classifier_requires_six_queries` 在 release 下通过（6 passed，13.23s）。**仍保留的边界**：`mod3_research --classify 5 r` 的完整命中数曲线仍使用 2,000,000 状态预算，未声称完成；一般判定位公式（n≥6 是否恒为 n+1）没有证明，不能用 n=4、5 的有限结果外推。
- 一般下界探索没有冒充定理：F2 多项式最小扩展次数对 n=1..5 只给出 n，不能排除深度 n；把特殊首问归约到布尔立方体对称函数后，n=4、5 的 n−1 层仍可解，尚缺一般 n≥4 下界证明。随机查询下界常数匹配和全部轮数最优折中本轮也未解决。有限探索的边界记录在[未解问题尝试数据](research-open-problems-attempt.json)（不把超时或有限 n 观察冒充定理）。

### 二、隔离安装的固定版本工具链与提取结果

| 工具 | 固定版本/commit | 安装与构建位置 | 证据 |
|---|---|---|---|
| opam | 2.6.1（SHA-256 `b533d393…`） | E 盘临时目录二进制；opamroot 在 WSL 原生 `/tmp/trit-parity-tools-20261222` | [工具哈希](compiler-tool-hashes.log) |
| OCaml / dune | 5.2.1 / 3.25.0 | 隔离 opam switch `aeneas` | [依赖日志](compiler-opam-aeneas-deps.log) |
| Rust nightly | nightly-2026-11-25，rustc 1.102.0-nightly | E 盘隔离 `RUSTUP_HOME`/`CARGO_HOME` | [工具哈希](compiler-tool-hashes.log) |
| Charon | 0.1.343，commit `bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9` | WSL 原生临时构建目录；`--release --no-default-features --features rustc,jemalloc` | [Charon 编译日志](compiler-charon-build.log)、[哈希](compiler-tool-hashes.log) |
| Aeneas | tag `nightly-2026.12.22-6aaefc2`，commit `6aaefc2be07fd1dc53a4074c383c29b33ff369fb` | WSL 原生临时构建目录，`dune build -j 6` | [Aeneas 提取日志](compiler-aeneas-package.log)、[构建日志](compiler-aeneas-build.log)、[哈希](compiler-tool-hashes.log) |

- **提取一（实际 `trit-core` 路径依赖）**：临时 crate 依赖真实 `trit-core`，`ODD`、`carry_word`、`packed` 函数体与源码逐字匹配（[源码夹具](compiler-extract-package.rs)、[源码核对数据](compiler-aeneas-extraction-acceptance.json)）；Charon 输出 566,420 字节 [LLBC](compiler-extract-package.llbc)，Aeneas 0.47 秒生成 [Lean 模型](compiler-aeneas-package.lean)。模型包含实际循环 `packed_loop.body`，但 `trit_core.bulk.TriVec` 及其 `ones`/`unknowns` 是**公理**，另有 `count_ones`、`Option.map_or` 公理。
- **提取二（精确字段/getter 本地夹具）**：把 `TriVec` 的三个字段类型和 `len`/`ones`/`unknowns` getter 函数体按源码逐字复制到临时实现（[夹具](compiler-extract-local.rs)，核对项 9/9 通过）。Charon 输出 613,958 字节 LLBC，Aeneas 生成 [Lean 模型](compiler-aeneas-local.lean)：`TriVec` 变为含 `alloc.vec.Vec Std.U64` 字段的 `structure`，getter 和 `packed_loop` 展开为函数；仍保留 `core.num.U64.count_ones`、`core.option.Option.map_or`、`Option.as_deref` 公理及 Aeneas 标准库的迭代器/slice/Vec 模型假设。
- **未覆盖项（不能算端到端证明）**：Aeneas 的 Rust→Lean 功能翻译语义本身未在本轮重证；标准库 `Vec` 分配、容量、指针来源、借用栈和返回的模型不等同于机器堆证明；生成的 Lean 文件含公理且未建立最终定理。Charon 在隔离工具链中因未安装 `miri` 组件提示 `cargo miri setup` 失败并回退默认 sysroot（未运行 Miri；提取仍 exit 0）。宿主机 Lean 4.36.0 的 Aeneas Lean 后端构建尝试在拉取 mathlib4 v4.36.0 时未完成 checkout 已停止，未执行 `lake exe cache get`/`lake build`；**生成的 Lean 模型未编译，更未变成已证定理**，详见[构建尝试日志](compiler-aeneas-lean-build-attempt.log)与[工具链验收](compiler-aeneas-acceptance.json)。

### 三、本轮工程验收

- 四入口最终 release 测试（[日志](research-four-entries-final.log)）：`mod3_classifier` 6 passed、`mod3_parity` 5 passed、`mod3_research` 19 passed、`mod3_search` 0 passed（0 failed、0 ignored）；合计 30 项测试执行通过，新增 `roots::tests::five_trit_classifier_requires_six_queries` 包含在内。测试重复包含共享 parity/search 断言，不与全仓数字相加。
- 全仓最终测试 `cargo test --offline --workspace --locked --no-fail-fast` exit 0（debug profile）（[日志](research-workspace-final.log)）：706 个 `test result` 行，5069 passed、0 failed、16 ignored；不与四入口 30 项相加。
- 静态门禁在临时 Git 校验克隆中执行（[日志](classifier5-static-gates-final.log)）：`module_budget` 2695 个文件全部有上限、debt 0；`docs_hygiene`、`sync_handoff_snapshot --check`、`mutant_anchors`（2631 条登记）、`lean_axioms`（229 文件、sorry/admit 0、axiom 0）、`lean_proof_triple`、`lean_scope --verify`（59 条 pattern、0 未证明）全部 exit 0；`frontier_design` 7 passed、`god_object_surface` 5 passed/1 既有 ignored。四入口 Clippy `-D warnings` 与 `rustfmt --check` 均 exit 0。为避免 `mod3_classifier_roots.rs` 被 Cargo 当作独立 example 自动编译，`crates/trit-mdd/Cargo.toml` 显式列出四个 example 入口并关闭 `autoexamples`；未修改库依赖或新增业务目录。
- [增量补丁](trit-parity-classifier5-expansion.patch)（6 文件，SHA-256 `7e9682a9…`）从上一轮树 `ba7ec5fc14a5897fbb3dbf2dd296ecd299849541` 应用，正反向检查通过；[完整补丁](trit-parity-classifier5-complete.patch)（SHA-256 `5229ac8b…`）从原基线 `b4039a2d` 正向及对新树反向检查通过。补丁展开后的上一轮树与校验克隆 4653 个索引文件逐字节一致（忽略 Git 自动换行差异与运行缓存）；[源码对账](classifier5-final-source-match.json)记录最终树对象 `6ce0c09310118612f9c1208cd415c5c1e081a1dd`，**不是新提交**；没有提交或推送项目代码。完整机器可读汇总见[验证汇总](classifier5-validation.json)。

## 编译产物与输出内存证明记录（安装授权前，2026-12-22）：carry_word 叶函数

**已完成本次 `carry_word` 特定编译产物的条件性验证，不是整个 Rust 编译器或完整内存链已证。** 未收到外部工具安装授权，本轮只使用现有 rustc、Lean 与 objdump，没有安装 Charon/Aeneas，也没有修改项目 Rust/Lean 源码、运行时依赖或 WSL 配置。Miri 仅确认已有版本，未运行 Miri 测试。

### 实际验证链

1. 从主例程读取 `carry_word`，与 [编译输入](CompiledCarry.rs) 的函数体逐字相同，`ODD` 常量一致；以安全 `#[repr(C)] Output` / `extern "C"` 包装，使用 `#[used] ENTRY` 保留代码，仍有 `forbid(unsafe_code)`。这是包装后的 C ABI 产物，不是整个原例程的 Rust ABI 编译证明。
2. 同次 rustc `opt-level=3`、`target-cpu=native`、Windows x64 GNU 编译输出 [汇编](CompiledCarry.s)、[COFF 对象](CompiledCarry.o)和 [链接库](libCompiledCarry.rlib)。叶函数 `.text` 为 38 字节，没有代码重定位，9 条内部指令加末尾 `ret`。
3. [Lean 证书](CompiledCarryProof.lean)直接嵌入原始汇编及对象的字节列表。内核验证汇编语法、COFF 机器类型/节边界/符号/重定位条件，以及受支持 x64 机器指令到同一指令列表的解码；不使用 `native_decide` 或 `Lean.ofReduceBool`。未知指令或不支持的对象布局不会伪装成已验证代码。
4. 对任意两个 64 位输入、任意调用方寄存器值、初始进位标志及字节堆，证明返回指针、结果字、进位字节、8 个结果字节和内存帧。`object_refines_output` / `object_writes_owned` 从实际对象解码接上这些结论。
5. [字节绑定检查](compiler-byte-binding.json)确认：链接库恰有一个与该对象逐字相同的成员；[原生程序](CompiledCarryRunner.exe)的代码节恰有一处完全相同的 38 字节；Lean 嵌入的汇编与对象字节都和文件一致。这是实际链接字节对账，不是 PE 加载器或链接器普遍正确性的证明。

### 本次真实验收

| 检查 | 结果 | 证据 |
|---|---|---|
| Lean 证书编译 | exit 0 | [完整输出](compiler-object-final.log) |
| 10 项定理公理审计 | 仅标准 `propext` / `Classical.choice` / `Quot.sound`，无 `Lean.ofReduceBool` 信任项 | [审计输出](compiler-object-axioms.log) |
| `leanchecker --fresh` | exit 0；相同内核重放，不是另一个独立信任根 | [完整输出](compiler-object-replay.log) |
| 三个错误原生对象 | 汇编和对象都成功解码后，未修改的功能/内存证明拒绝：漏写进位、在 XOR 后才取进位、把加法改成 XOR | [回执](compiler-negative-tests.json)、[漏写进位](CompiledCarryMissingCarry.log)、[晚取进位](CompiledCarryLateCarry.log)、[错误加法](CompiledCarryWrongAdd.log) |
| 原生调用及 C 布局 | 10008 例通过；Output 大小 16、对齐 8、word 偏移 0、carry 偏移 8 | [编译与运行输出](compiler-native-run.log)、[运行源码](CompiledCarryRunner.rs) |
| 源码与产物绑定 | 原始函数体/常量匹配；源码、汇编、对象、库、程序与证书哈希保留 | [验收数据](compiler-artifact-acceptance.json) |

编译器原生优化把 `a | ((!a) & (b ^ P))` 改成 `a | (b ^ P)`，且在 XOR 清除标志前先写进位；这里用位级代数证明，而非信任优化器。三个反例的解码器及 ISA 模型都与正例相同，没有通过修改规格来制造拒绝。

### 明确的可信假设和未覆盖项

- 采用证书中有限 x86-64 指令/操作码语义、Windows x64 C ABI 入参约定，并假设 CPU 支持本次 native 指令且执行无硬件异常；没有形式化 Intel 全 ISA 或处理器硬件。
- 调用方必须提供有效、可写、自己拥有的输出区域。`owned` 是逻辑前提；证明只说明该叶函数写入这 9 个字节并保留其他字节，不证明输出指针的实际分配、生命周期或硬件权限。
- 未证明调用/返回栈控制、OS 加载器、原 Rust ABI、`packed` 的编译循环、TriVec 的分配/借用/来源，以及整个 rustc/LLVM 正确性。
- 证书只适用于当前这份字节产物；源码、目标或编译器变动后必须重新生成和重新证明。它还没有接入常规 `lake build` 或 CI，本次显式用 `lake env lean` 与 `leanchecker` 验收，不冒充永久门禁。
- 本轮没有修改仓库生产源码，因此没有把历史全仓测试数字当作本轮新执行的结果；下文是此前的交付记录。

下一步要继续覆盖实际 `packed`/`Vec` 的源码提取与内存语义，需要确认是否授权隔离安装新的验证工具链；当前整体端到端缺口仍保留。

## 研究扩展记录（2026-12-22）：n=5、实现模型、随机与有限轮查询

三条线均已实施并交付可复核进展；**不声称全部开放问题已解决，也不声称 Rust 编译器/内存已获端到端证明。** 本轮工程验收收尾完成：全仓、四个入口测试、Lean、位级实例及默认完整预检均通过，没有单次放行参数。以下两节是先前交付的历史记录。

### 本轮结果与可信边界

| 方向 | 已得到的结果 | 真实证据 |
|---|---|---|
| n=5 精确搜索 | 243 合法输入；正确数 `81,97,121,149,187,226,243`，自适应 6、固定 10 | [实算](research-n5-final.log)、[独立证书重放](research-independent-results.json) |
| 判定位 | n=4、余数 0 的精确曲线 `54,54,63,73,80,81`，深度 5；一般不能声称总是 n | [n=4 输出](research-classifier4-final.log) |
| n=5 判定位 | 近似最优正确数搜索与仅判可行性的精确搜索均达到 2000000 状态预算；最终程序返回 exit 3，没有认证最优深度 | [最终状态](research-classifier5-status.json)、[原始输出](research-classifier5-final.log) |
| 随机完整余数 | n=5 的最小深度 4；每输入在 243 个均匀平移种子中成功 187 次；深度 3 最多 149/243，不足 2/3 | [随机实算](research-random5-final.log)、[独立执行汇总](research-independent-results.json) |
| 两轮查询 | n=3 精确最优 4，含按第一轮答案选择的第二轮固定掩码证书；27 输入独立重放通过 | [两轮掩码](research-rounds3-final.log)、[独立验证](research-independent-results.json) |
| 一般两轮构造 | Lean 证明偶数 n 的成对协议正确、查询数 ≤3n/2；它只是一般上界，不是一般最优等式 | [内核重放](research-lean-final-replay.log)、[公理审计](research-new-theorem-axioms.log) |
| 一般平移随机化 | Lean 证明查询深度不变，任意固定输入的均匀种子成功计数等于原树的均匀输入命中数 | [公理审计](research-new-theorem-axioms.log)、[模型源码](../trit-separation/lean/TritFormal/TritSketch.lean) |
| Rust/Lean 位级桥 | `rustWord_refines` 接上位运算、模 2^64 加法、溢出位、解条纹；`uintWord_refines` 接上 UInt64；`padded_total` / `packedMod_refines` 覆盖零尾位、可选未知平面和跨字归约 | [最终模型核验](research-lean-machine-final.log)、[13 项公理审计](research-new-theorem-axioms.log) |
| 实际 Rust 实例 | 最终二进制验证实际 TriVec 编码及尾块，输出 80 条 Lean 字级义务，全部用内核 `decide` 核验；源码、二进制、模型和义务哈希绑定 | [义务源码](RustCarryVectors.lean)、[最终回执](research-refinement-final.json)、[内核输出](research-rust-lean-vector-final.log) |

完整余数搜索改为 256 位状态集合和 1024 位差分集合；后续只合并保持历史响应的等价查询。全部旧搜索断言保留，n≤4 与未约简枚举对拍，n=5 全曲线与逐预算证书单独测试。判定位只用保持颜色的置换；达到预算必须返回“未完成”，不得当成无解。四个入口按同目录拆分，无新增依赖或目录，已有行数棘轮只收紧。

Rust 内核现在逐字做模三累加，Lean 证明每步加法输入 <70，消除任意长度下原始累加器增长的前提。**这改了基准内核**：下文和原 CSV 的性能是历史读数，不当成本轮加速证据。位向量/UInt64 与纯 `List` 块模型有证明，实际编码由 Rust 断言与实例核验接上；Rust 指针堆布局、rustc/LLVM 及硬件 popcount intrinsic 仍未精化。

### 入口与工程验收

```bash
cargo run --locked --release -p trit-mdd --example mod3_search -- --n 5
cargo run --locked --release -p trit-mdd --example mod3_research -- --classify 4 0
cargo run --locked --release -p trit-mdd --example mod3_classifier -- 5 0
cargo run --locked --release -p trit-mdd --example mod3_research -- --randomized 5
cargo run --locked --release -p trit-mdd --example mod3_research -- --rounds 3
cargo run --locked --release -p trit-mdd --example mod3_research -- --proof-vectors
cargo test --locked --release -p trit-mdd --example mod3_search --example mod3_research --example mod3_classifier --example mod3_parity
```

n=5 必须显式选择；无参数的原搜索器仍只跑 n≤4。判定位两个入口都限 n≤5，超出范围 exit 2；资源中止 exit 3，不提供伪结果。两轮精确枚举只支持 n≤3。

- [四入口最终测试](research-final-structure-tests.log)：28 passed、0 failed、0 ignored，其中含保留测试在共享模块中的重复执行，不与全仓数字相加。
- [全仓结果](research-workspace-summary.json)：706 个结果行，5069 passed、0 failed、16 个存量 ignored，exit 0；[全部门禁](research-validation.json)的 frontier、职责面、Lean 完整性/三件套/作用域、变异锚点与文档均通过。
- [最终 Clippy 与构建](research-structure-final-build.log)没有新增 lint 豁免；[四入口全工作区格式](research-final-format.json)为 57 包/752 入口、0 失败。旧 debug 试跑在源码拆分后终止，未计为通过；最终 release 测试已完整重跑，没有跳过断言。
- [交接快照](research-handoff-final.log)已撤回本会话 3 条认领并与正本一致；未修改其他会话或业务条目。
- [默认完整预检](research-default-preflight.log)及[回执](research-default-preflight.json)为 30 文件、`dry-run` exit 0，没有任何 `-Allow` 参数；实际测试由前述全仓与四入口命令执行。框架未初始化的可选 memory/stability 和历史到期说明保留，不将 dry-run 说成运行测试。最终成果与明确未解问题汇总在 [研究验收数据](research-acceptance.json)。
- [8 文件研究增量补丁](trit-parity-research-expansion.patch)从上一轮树 `b1657fd93a03a800d7065362714bb87d74a9681a` 应用；[30 文件完整补丁](trit-parity-research-complete.patch)直接从原 `b4039a2d` 应用；[正反向检查](research-patch-checks.json)均 exit 0。二选一，不叠加应用；没有提交或推送项目代码。
- [最终源码对账](research-final-tree.json)：4652 个索引文件逐字节一致；最终树对象 `ba7ec5fc14a5897fbb3dbf2dd296ecd299849541`，不是新提交。完整补丁 SHA-256 为 `3f776799ee58ae3a7c0f201decdf365c1a2ae38f4d107bd66677fcf6265954ef`。
- 最终快速判定位入口 `mod3_classifier 5 0` 的真实返回码为 3，运行约 64 秒后达到预算；这是[未完成状态](research-classifier5-status.json)，不是测试成功或数学无解。n≤4 的决策搜索与精确曲线有交叉测试。

**仍未解**：n=5 判定位最优深度；一般判定位的精确公式；随机查询一般下界常数的匹配上界；全部轮数的精确折中；Rust 编译器与内存端到端精化。这里的有限规模结果、构造上界和语义模型证明不能替代这些缺口。

## 2026-12-22 功能扩展：最优搜索与 API 重导出守卫

**本轮两项功能及完整验收已完成。** 全仓 5069 passed、0 failed、16 个存量 ignored；完整工具链 724 passed、0 failed、0 skipped；默认代理预检 exit 0，未使用任何 `-Allow` 参数。交付源码与临时 Git 检出的 4650 个索引文件逐字节一致。下面的工程复验是上一轮历史记录。

- 最优搜索扩展到 n=4（81 个合法输入）：完整正确数曲线为 `27, 35, 47, 61, 75, 81`；自适应精确深度 5、固定查询 8。搜索不预填最优值；根查询用逐点检查的仿射双射和余数平移约简，n≤3 与未约简枚举对拍；固定端用实际冲突差分空间的秩证书验证下界。
- 每个预算输出可重放决策树，Rust 内部逐输入验证，另由独立 Python 重放 6 份证书、81 个输入及 255 个非零冲突差分。[实算输出](search-n4-final.log)、[独立重放与 CLI 边界](search-independent-verification.json)。范围明确限制为 n=1..4，n≥5 不假装完成；`--help` 返回 0，无效规模/参数返回 2。
- 独立 CLI：`cargo run --offline --locked --release -p trit-mdd --example mod3_search -- --n 4`。原 `mod3_parity` 复用搜索模块，保留全部原测试和计数基准；没有新增依赖或源码目录。
- Rust API 守卫从真实 HEAD 与工作树解析模块、导入和重导出，比较公开路径、函数/类型/固有成员签名、可见性和条件；支持直接/分组/别名/glob/多级/inline/`#[path]` 重导出。真实删除、改签名、私有/破损/循环重导出、条件变窄、类型或方法改变、导入绑定改变继续阻断。不是完整 Rust 编译器或 semver 分析器：未知属性、trait 实现推导、宏成员、歧义条件成员、未知签名类型及非 ASCII 标识符不自动放行。
- [35 项迁移回归及保留的 17 项原断言](api-migration-final-selftest.log)全过；[真实源码默认检查](api-migration-real-tree-final.log)对原两处搬迁输出 `PRESERVED-API`，不使用单次放行。[两项守卫变异](api-migration-mutations.log)均被真实断言抓住，编译红假杀、存活、超时均 0，源码恢复检查通过。
- [本轮全仓与门禁](search-api-validation.json)：全工作区 5069 passed、0 failed、16 个存量 ignored；两个示例共 16 项测试单独通过，未混入全仓计数。Clippy `-D warnings`、frontier、职责面、模块预算、变异登记及术语均 exit 0；[57 包/750 个入口格式](search-api-format.json)全部通过。
- [完整工具链自测](search-api-tool-selftest.log)为 724/724、0 skipped；[默认完整预检](search-api-default-preflight.log)与[回执](search-api-default-preflight.json)均 exit 0，没有任何放行参数。预检是 dry-run，实际测试由全仓及示例命令执行；未初始化的可选 memory/stability 和存量到期提示仍按原语义保留。
- 最终源码树对象 `b1657fd93a03a800d7065362714bb87d74a9681a`，不是新增提交；[源码对账](search-api-final-tree.json)确认 4650 个文件一致。全量源码和本次证据仍通过包根 `SHA256SUMS` 校验；源码目录不含 Git 元数据，临时验收环境保留在包外。
- [8 文件增量补丁](search-api-expansion.patch)从上一轮源码树 `b6d7cd2c6ebc9bc6893066f7e14b40ace5e771a8` 应用；[28 文件完整补丁](trit-parity-search-api-2026-12-22.patch)直接应用到原始 `b4039a2d`。二选一，不重复叠加；[正反向应用检查](search-api-patch-checks.json)均 exit 0。

## 2026-12-22 工程复验

本轮范围是工程验收与交付收尾，不是攻克报告的未证研究项。保留 12 月 20 日已有的打包与位平面优化，未回退功能、删除测试或抬高任何已有上限；没有提交或推送项目代码，没有修改真实仓库的 Git 签名设置。

**状态：工程验证已按批准范围通过。完整工具自测 724 passed、0 failed、0 skipped；完整代理预检 exit 0，但包含已批准模块迁移的单次授权，不伪称默认无例外全绿。**

### 环境与修复

- 本机是 Windows 11 10.0.28000、Intel Core Ultra 7 270K Plus、Rust/Cargo 1.100.1 Windows GNU、Lean 4.37.1、Python 3.14.7；与原验收的 i7/MSVC 不同，读数不得混合。完整版本见 [环境记录](2026-12-22-environment.json)。
- 原源码快照不含 Git。按授权建立 E 盘本地共享克隆并检出原基线，只复制源码、暂存供索引门禁使用，不产生项目提交。交付源码与该检出的 **4648 个索引文件逐字节一致**，见 [源码对账](2026-12-22-source-match.json)。
- 预检原有 84 条误报已复现：只从 `main.rs` 遍历，遗漏 Cargo 自动发现的独立测试根及 `#[path]`。修复后按实际 Cargo 入口与模块目录遍历；真实孤儿、缺失模块及坏清单仍被拒绝。
- 将编码、解码拆进现有 `pack/` 目录，保留原测试名和行为；迁移 `Packed5` 的零上限职责面登记。模块预算仅收紧，新增两个模块登记实际行数。
- 签名自测的虚构作者触发了本机身份守卫，已改为继承用户现有身份；已有 `--allow-unsigned` 选项现在显式表达不签名，避免被 `tag.gpgsign=true` 覆盖。默认签名、缺密钥拒绝与超时要求不变，所有签名操作只在临时测试夹具发生。
- 迁移四条受影响变异的锚点，保留原故障含义与断言。本次不是 2630 条变异的全量执行。
- XLSX 自测依赖 `openpyxl 3.1.5` 仅安装在 E 盘临时 Python 环境，复用已有系统包但不修改系统 Python 或项目依赖清单；Go 的无效 `C:/gotmp` 只用本次进程环境覆盖为 `E:/tmp`，不修改全局 Go 设置。

### 已完成的真实核验

| 检查 | 本次结果 | 原始证据 |
|---|---|---|
| `lake build` | exit 0，447 jobs | [构建日志](2026-12-22-lean-build-final.log) |
| 两模块 `leanchecker --fresh` | 均 exit 0 | [Parity](2026-12-22-leanchecker-parity-final.log)、[Sketch](2026-12-22-leanchecker-sketch-final.log) |
| 14 项定理公理审计 | 仅标准 `propext` / `Classical.choice` / `Quot.sound` | [完整输出](2026-12-22-lean-axiom-audit-final.log) |
| Lean 完整性 / 三件套 / 作用域 | 均 exit 0 | [公理扫描](2026-12-22-lean-axioms.log)、[三件套](2026-12-22-lean-proof-triple.log)、[作用域](2026-12-22-lean-scope-final.log) |
| `cargo test --workspace --locked --no-fail-fast` | exit 0，706 个结果行；5069 passed、0 failed、16 个存量 ignored | [完整输出](2026-12-22-workspace-tests-corrected.log)、[计数](2026-12-22-workspace-final-summary.json) |
| MOD3 独立示例 | 5 测试通过，未加进全仓数字 | [示例测试](2026-12-22-example-tests-corrected.log) |
| core/ops Clippy `-D warnings` | exit 0 | [完整输出](2026-12-22-core-ops-clippy-corrected.log) |
| 示例 Clippy `-D warnings` | exit 0 | [完整输出](2026-12-22-example-clippy-final.log) |
| core 无 alloc / 仅 alloc 编译 | 均 exit 0 | [无 alloc](2026-12-22-core-noalloc-corrected.log)、[仅 alloc](2026-12-22-core-alloc-corrected.log) |
| frontier / 职责面棘轮 | 均 exit 0；职责上限未放宽 | [frontier](2026-12-22-frontier-final.log)、[职责面](2026-12-22-god-object-corrected.log) |
| 全工作区格式 | 57 个包、749 个入口全部 exit 0 | [完整分批输出](2026-12-22-fmt-batched.log)、[目标清单](2026-12-22-fmt-targets.json) |
| 新增预检回归 | 14/14 通过；修改前 11 项失败 | [修改前](2026-12-22-guard-tests-before.log)、[最终](2026-12-22-guard-tests-git-final.log) |
| 实际源码预检 | 87 个模块可达 | [输出](2026-12-22-preflight-final.log) |
| 模块预算 | 2691/2691，债务 0 | [最终输出](2026-12-22-module-budget-corrected.log) |
| 全仓变异登记体检 | 2630 条锚点存在且唯一 | [完整输出](2026-12-22-mutant-anchors-final.log) |
| 受影响变异执行 | 4 个均由断言抓住；编译红假杀、存活、超时均 0；源码逐文件恢复 | [编码/解码](2026-12-22-codec-mutants.log)、[取反](2026-12-22-not-mutant.log)、[默认签名](2026-12-22-signature-mutant.log) |
| 完整代理预检 | `dry-run` exit 0，24 文件；只对已批准模块迁移单次放行 | [完整输出](2026-12-22-agent-verify-approved.log)、[回执](2026-12-22-agent-verify-approved.json) |
| 完整工具自测 | exit 0；724 passed、0 failed、0 skipped | [完整输出](2026-12-22-tool-selftest-final.log)、[回执](2026-12-22-tool-selftest-final.json) |
| 签名工具自测 | 25/25 通过 | [输出](2026-12-22-release-selftest-final.log) |
| 真实代码任务基准 | 331/331 通过，Go 正负例均真实执行 | [输出](2026-12-22-agent-bench-final.log) |
| 脱敏交接快照 | 已收回本会话认领；快照与正本一致，未修改外部业务条目 | [生成与复核](2026-12-22-handoff-final.log) |
| 隐私门 / 文档卫生 / 术语 | 均 exit 0；隐私门没有新增违规 | [隐私](2026-12-22-privacy-final.log)、[文档](2026-12-22-docs-hygiene.log)、[术语](2026-12-22-terminology.log) |
| 完整补丁 | 原基线独立索引正向检查、最终树反向检查、暂存空白检查均 exit 0 | [核验记录](2026-12-22-final-patch-check.json) |
| 交付索引 | 汇总仅采用上表最终证据；全量源码与证据使用 LF 格式 SHA-256 清单，清单自身及最终校验输出不参与自校验 | [汇总](2026-12-22-acceptance.json)、[校验清单](../SHA256SUMS) |

Windows 单次 `cargo fmt --all` 会超过进程参数长度：本次完整目标路径合计 57638 字符，短路径也无法解决。保留 [原失败](2026-12-22-rustfmt-final.log)，改为对同一 Cargo 元数据中的全部 57 个本地包逐包 `cargo fmt --manifest-path ... -p ... -- --check`，没有跳过包、目标或放宽格式要求。

公开面守卫按删除行判断，无法识别子模块搬迁后的重导出，因此 [默认完整预检](2026-12-22-agent-verify-final.log) 在 `pack.rs` / `pack_alloc.rs` 拒绝。用户已明确批准必要的模块拆分；本次仅按 [该授权范围](2026-12-22-public-api-approval.json) 使用单次 `-Allow public-api-change`，不修改任何门禁配置，不放行测试删除、unsafe、预算增长或其他操作。已有公开路径和签名保留；相对原基线新增的 `unpack_into` 属于 12 月 20 日已有优化。单次授权的完整预检已返回 `dry-run`、exit 0，24 个文件的 preflight/security/checks/policy/constraints 均通过；实际 Rust 测试另由上表全仓命令执行，不把 dry-run 说成运行测试。默认拒绝日志保留，未初始化的 memory/stability 及到期说明按框架原语义记录，不伪称默认无例外全绿。

### 本次五组串行基准

最终本机指令集发布版重新构建后，连续运行 5 次；期间没有本会话其他构建或测试并行。每次均验证 265720 个合法输入与四个规模。保留原 2026-12-18 CSV，不覆盖历史读数。

| n | planes ns/trit | packed ns/trit | adaptive ns/trit | planes/packed 中位（最小–最大） |
|---:|---:|---:|---:|---:|
| 64 | 0.03202 | 0.03510 | 1.05848 | 0.913（0.907–0.916） |
| 4096 | 0.00315 | 0.00477 | 1.88627 | 0.663（0.648–0.666） |
| 65537 | 0.00297 | 0.00378 | 3.66073 | 0.771（0.759–0.791） |
| 1048576 | 0.00295 | 0.00405 | 3.91397 | 0.729（0.728–0.758） |

**负结果仍成立：20/20 个读数中 packed 慢于直接 planes。** 各列独立取五组中位数；未绑核、热输入，不推断其他硬件、冷缓存、能耗或一般 CPU 下界。见 [本次 CSV](benchmarks-2026-12-22.csv)、[汇总](2026-12-22-benchmark-summary.json)、原始日志 [1](2026-12-22-benchmark-1.log) / [2](2026-12-22-benchmark-2.log) / [3](2026-12-22-benchmark-3.log) / [4](2026-12-22-benchmark-4.log) / [5](2026-12-22-benchmark-5.log)。

### 交付与范围

- [完整工程补丁](trit-parity-engineering-2026-12-22.patch)：24 个文件，直接应用到 `b4039a2df19a9f297e69cdd2970dbbb61a4f570d`；**不要先应用原研究补丁再应用它**。原研究补丁仍保留并独立检查通过。
- 完整补丁 SHA-256：`d1f24446ae1dd4a961a8b85ef99bd582a839ece160bc94236c71075e9b8bb3fb`；最终源码树 Git 对象：`b6d7cd2c6ebc9bc6893066f7e14b40ace5e771a8`。这是树对象，不是新增提交。
- 不声称首创，不补写未证结论，不把查询次数分离解释为硬件普遍加速。原外层工作区的三个未登记条目不在本包，也未擅自清理。
- 仍有存量非阻断提示：依赖维护告警 `fxhash` / `rustls-pemfile`、交接标题疑似重叠以及到期的工具能力说明；未通过改白名单、跳钩子或关闭签名来消除它们。

## 2026-12-18 原验收记录

以下保留原研究验收全文，描述的是当时的环境与例外，不是本次最新成绩。

2026-12-18，本次研究独立工作树 `research/separation`。没有提交或推送。

**首要结果**：n>0，求完整余数。F₃ 线性查询的最优次数为 1，任意自适应局部布尔函数异或的最坏次数为 n+1，预先固定的 XOR 问题恰需 2n 个。若只求一个指定余数的判定位，自适应费用在 n 到 n+1 之间。结论不涉及任意二值 CPU 算法。
均匀合法输入、均匀有限随机种子下，完整余数成功率 ≥2/3 的深度 d 满足 `3^n ≤ (2^d−1)·2^(n+1)`；n=64 给出 d≥37。

- [研究说明与复现命令](../trit-separation/docs/research/TRIT-PARITY.md)
- [精确分离定理](../trit-separation/lean/TritFormal/TritSketch.lean#L182) · [最坏合法输入](../trit-separation/lean/TritFormal/TritParity.lean#L679) · [Rust 例程](../trit-separation/crates/trit-mdd/examples/mod3_parity.rs)
- [独立补丁](trit-parity-b4039a2d.patch)（10 个文件；已在干净主线运行 `git apply --check`，exit 0）
- 补丁 SHA-256：`FC9649DECBE71A2320B9872E8FE03E0D0EEEDE7941EF2DDF720E8547BD53947C`。

## 独立复现

现有工作树已包含补丁，不要二次应用。若需要从头复现，将补丁放在新 clone 的上级目录，然后在 bash 里运行：

```bash
git clone --branch main https://github.com/bfxh/trit.git trit-recheck
cd trit-recheck
git switch -c reproduce/parity b4039a2df19a9f297e69cdd2970dbbb61a4f570d
git apply --check ../trit-parity-b4039a2d.patch
git apply ../trit-parity-b4039a2d.patch
(cd lean && lake build && lake env leanchecker -v --fresh TritFormal.TritSketch)
cargo test --locked -p trit-mdd --example mod3_parity
cargo test --locked -p trit-mdd
RUSTFLAGS="-C target-cpu=native" cargo run --locked --release -p trit-mdd --example mod3_parity
cargo test --workspace --locked --no-fail-fast
```

工具：Windows 10.0.26300.10251，i7-13650HX，Rust 1.100.1 x86_64-pc-windows-msvc。
另需 Lean 4.37.1、可编译并链接标准 C 的编译器、Python。此机用下列临时便携工具，不更改系统 PATH。
归档哈希是本机读数；LLVM 另与发布元数据一致。将解包后的 bin 放到当前终端 PATH，C 测试要优先找到完整 clang，而非 Lean 附带的 clang。

|工具|SHA-256|
|---|---|
|[Lean Windows 4.37.1](https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-windows.zip)|`9D68C16E1B2C98CC7FFD6540FFAA1C4BC58CB0690263A7D7C892FE9D329DF463`|
|[LLVM MinGW UCRT 20261215](https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-x86_64.zip)|`3A8A99A53BA23F48E8F9C41214E3170A97AEB1B0B7D9DD2EB4E2C514669A2797`|

全仓验证用 `CARGO_PROFILE_TEST_DEBUG=0 CARGO_PROFILE_DEV_DEBUG=0 CARGO_INCREMENTAL=0 CARGO_BUILD_JOBS=4`，产物在临时目录；没有排除任何包或选择性跳过用例。首次克隆提交 `1b25e921`。随后主线快进 `b4039a2d`，差异为 CI 与工程说明，最终按后者验收。

## Lean 记录

`lake build`：447 jobs；新增两个模块，无新增不安全公理或 native_decide。`leanchecker` 是相同内核的重放，不是不同内核的独立信任根。普通与 --fresh 两种重放均为 exit 0。

```text
replaying TritFormal.TritSketch
replaying TritFormal.TritParity
replaying TritFormal.TritSketch with --fresh
'TritFormal.TritParity.Sketch.separation' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.Sketch.forced_injection' depends on axioms: [propext, Quot.sound]
'TritFormal.TritParity.adaptive_lower' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.dual_rail' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.bit_lower' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.bit_upper' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.single_rail' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.random_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.Carry.word64' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.hard_input' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.cost_le' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.affine_local' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.two_thirds' depends on axioms: [propext, Classical.choice, Quot.sound]
'TritFormal.TritParity.random64' depends on axioms: [propext, Classical.choice, Quot.sound]
```

## 测试与门禁

- 格式检查、`cargo clippy --locked -p trit-mdd --example mod3_parity --no-deps -- -D warnings`、debug/release 示例构建均 exit 0。
- 本次新增 5 测试，目标库原有 56 测试，frontier_design 7 测试，分别单独运行；不与全仓数字相加。
- 模块预算：2689/2689，债务 0；每种私有职责面新项上限 0，历史额度未放宽。
- 证明范围、三件套、完整性（229 文件，sorry/admit 0，axiom 0，native_decide 22/22 为存量）、WGSL / 真值表 / WSP / IR / prove 对齐、文档链接索引与证据门通过。
- 首轮全仓 2 失败：缺 C 编译器；三个新增私有类型/实现未登记。完整 LLVM 工具链与只增加三条零上限后，两项单测均通过。
- **最终全仓 `cargo test --workspace --locked --no-fail-fast` 已实际复跑，exit 0。** 汇总 706 个 `test result` 行：5068 passed，0 failed，16 ignored。独立示例的 5 项未计入此合计。
- 认领覆盖、`git diff --check`、独立临时索引的 `git diff --cached --check` 与干净主线应用检查均通过。
- `python scripts/test_surface.py`：209 单位、5394 静态测试条目、拦 0、警告 52；这不是执行用例的计数。

```text
test strong_xor_meet_join_identity_drops_and_or_tables ... ok
test surface_never_grows_past_ratchet ... ok
test tests::invalid_extension_counterexample ... ok
test tests::independently_optimal ... ok
test tests::every_response_matches_the_full_adder ... ok
test tests::padded_blocks_and_extremes ... ok
test tests::legal_domain ... ok
```

## 独立门禁例外（不可报告为全绿）

1. `python scripts/sync_handoff_snapshot.py --check`：SKIP，exit 0。本机没有外部交接账本正本，未验证快照新鲜度。
2. 额外 `python tools/agent_verify.py -Root . -Changed crates/trit-mdd/src/lib.rs -Lang rust -DryRun --brief` 在干净主线、实际十文件列表在工作树都 exit 1。标准输出逐字相同，84 个 preflight FAIL。其默认检查 trit-orch，从 main.rs 起遍历 mod 声明，未将独立的顶层测试当根。下面只给一个实际反例，不声称 84 条已逐条排除。未修改门禁。

```text
preflight: FAIL unreachable test file (never compiled): admission.rs
cargo test --workspace --locked --no-fail-fast: trit-orch / tests/admission.rs
running 5 tests
test admission_matches_explicit_binary_unknown_oracle_for_all_81_inputs ... ok
test dependency_truth_table_does_not_infer_unknown_requirement ... ok
test default_observation_is_unproven_not_false_or_authorized ... ok
test token_usage_counts_cached_tokens_and_detects_overflow ... ok
test evidence_requires_current_revision_and_nonzero_checks ... ok

test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

3. 外层默认工作区 `node tools/check-workspace.mjs` exit 1。未登记 `.sequence-current`、`.sequence-task-uw6DaP`、`undefined` 在本次克隆前已存在；未更改、删除或添加白名单。
4. 检索以仓内成果及公开讨论为主。外部论文全文获取受限，Context7 月度配额不足，不能据此确认全球首创；定理验证不依赖网络资料。

## 五组连续发布版原始输出

同机无其他本次构建并行。各次固定种子，计时本身不承诺逐次相同。

```text
n=1 optimal_hits_by_depth=[1, 2, 3] adaptive=2 fixed=2
n=2 optimal_hits_by_depth=[3, 5, 8, 9] adaptive=3 fixed=4
n=3 optimal_hits_by_depth=[9, 13, 19, 24, 27] adaptive=4 fixed=6
verified=265720 legal words (n=0..11)
n=64 residue=2 ns/trit planes=0.05444 packed=0.08117 adaptive=2.02837 planes/packed=0.671
n=4096 residue=2 ns/trit planes=0.00515 packed=0.00693 adaptive=4.01297 planes/packed=0.743
n=65537 residue=0 ns/trit planes=0.00459 packed=0.00676 adaptive=5.83467 planes/packed=0.679
n=1048576 residue=2 ns/trit planes=0.00439 packed=0.00631 adaptive=5.62534 planes/packed=0.696
n=1 optimal_hits_by_depth=[1, 2, 3] adaptive=2 fixed=2
n=2 optimal_hits_by_depth=[3, 5, 8, 9] adaptive=3 fixed=4
n=3 optimal_hits_by_depth=[9, 13, 19, 24, 27] adaptive=4 fixed=6
verified=265720 legal words (n=0..11)
n=64 residue=2 ns/trit planes=0.04923 packed=0.05429 adaptive=2.00443 planes/packed=0.907
n=4096 residue=2 ns/trit planes=0.00483 packed=0.00708 adaptive=3.36170 planes/packed=0.683
n=65537 residue=0 ns/trit planes=0.00427 packed=0.00582 adaptive=5.42116 planes/packed=0.734
n=1048576 residue=2 ns/trit planes=0.00456 packed=0.00665 adaptive=5.72615 planes/packed=0.685
n=1 optimal_hits_by_depth=[1, 2, 3] adaptive=2 fixed=2
n=2 optimal_hits_by_depth=[3, 5, 8, 9] adaptive=3 fixed=4
n=3 optimal_hits_by_depth=[9, 13, 19, 24, 27] adaptive=4 fixed=6
verified=265720 legal words (n=0..11)
n=64 residue=2 ns/trit planes=0.05082 packed=0.05371 adaptive=1.99423 planes/packed=0.946
n=4096 residue=2 ns/trit planes=0.00521 packed=0.00726 adaptive=3.90854 planes/packed=0.717
n=65537 residue=0 ns/trit planes=0.00431 packed=0.00654 adaptive=5.62898 planes/packed=0.658
n=1048576 residue=2 ns/trit planes=0.00460 packed=0.00617 adaptive=5.70402 planes/packed=0.745
n=1 optimal_hits_by_depth=[1, 2, 3] adaptive=2 fixed=2
n=2 optimal_hits_by_depth=[3, 5, 8, 9] adaptive=3 fixed=4
n=3 optimal_hits_by_depth=[9, 13, 19, 24, 27] adaptive=4 fixed=6
verified=265720 legal words (n=0..11)
n=64 residue=2 ns/trit planes=0.04899 packed=0.05269 adaptive=1.95894 planes/packed=0.930
n=4096 residue=2 ns/trit planes=0.00494 packed=0.00678 adaptive=4.12922 planes/packed=0.728
n=65537 residue=0 ns/trit planes=0.00448 packed=0.00557 adaptive=5.39909 planes/packed=0.805
n=1048576 residue=2 ns/trit planes=0.00439 packed=0.00590 adaptive=5.50914 planes/packed=0.745
n=1 optimal_hits_by_depth=[1, 2, 3] adaptive=2 fixed=2
n=2 optimal_hits_by_depth=[3, 5, 8, 9] adaptive=3 fixed=4
n=3 optimal_hits_by_depth=[9, 13, 19, 24, 27] adaptive=4 fixed=6
verified=265720 legal words (n=0..11)
n=64 residue=2 ns/trit planes=0.05228 packed=0.05937 adaptive=2.02293 planes/packed=0.880
n=4096 residue=2 ns/trit planes=0.00490 packed=0.00656 adaptive=3.61290 planes/packed=0.748
n=65537 residue=0 ns/trit planes=0.00532 packed=0.00608 adaptive=5.88858 planes/packed=0.875
n=1048576 residue=2 ns/trit planes=0.00461 packed=0.00621 adaptive=5.94134 planes/packed=0.743
```

## 验收时各文件的 Git 对象标识

```text
a1ccdb6d430ebe74369b9902ffc3ecf5e8f01694  lean/TritFormal/TritParity.lean
5eae1c5fddaa74b4fc6e6f1f660ddcfef2686425  lean/TritFormal/TritSketch.lean
f0dac7452d2c483f3b66d45e185a025d24c8c087  lean/TritFormal.lean
c61c27678831207adbfa83503d42b6bb37b2661a  lean/TritFormal/TritMod3.lean
6d39529f3d2b859031bad7368c606558d15a2b33  docs/research/TRIT-PARITY.md
69b303ab9860b96e3d88be3e33a4320bbbcf1bc4  docs/research/TRIT-MOD3-DEGREE.md
d926d343b353a86b2b7cfcf4252ea8c11cbb9263  crates/trit-mdd/examples/mod3_parity.rs
7f9cde7e727cdc3c21def1b4f85fbd593b505d88  scripts/module_budget_baseline.json
0d86485cb12c7a20622cc99785834783c153e1e0  docs/README.md
250b394feb1eff1ab207248b1f2fa0fd1614608e  scripts/god_object_surface.json
```
