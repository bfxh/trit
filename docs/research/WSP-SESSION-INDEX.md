# WSP 相关豆包会话索引（截至 2026-12-14）

只整理与 `bfxh/trit` 的 WSP 相关或容易混淆的会话。按“主线 / 相邻线 / 仅避免混淆”分类，不按时间排序。会话名重复的用主题括号区分。

## 1. 主线：WSP 形式化

### 1.1 权重空间编程用最新 lean 验证和主库（2026-12-07 ~ 12-13）

当前主线会话。目标是用 Lean 4.36.0 零依赖形式化 `crates/trit-wspace` 的语义、gauge 规则、`canonicalize` 搜索和逻辑编译。

关键节点：

- 初始三个模块 `WSP.lean` / `WSPGauge.lean` / `WSPVectorsGen.lean`，30 jobs 全绿；`wsp_lean_align.py` 对拍 36 条前向向量。
- 相邻单元换位 + 下一层列同步置换，`forward_swap_units` 任意深度前向不变；对合可回滚。
- Rust `GaugeRule` 落地 `fcd1dc97`：`nop` / `swap-adjacent` / `swap-adjacent-row` / `negate-row` / `set-scale`，事务式 `Patch`，7 条测试。
- L-C / L-D 逻辑编译线：`WSPLogic`、`WSPLogicXor`、`WSPLogicCellAny`；`runCellAccept_any_binary` 对任意 DFA 的二值输入成立。
- `WSPSkip` 残差跳连语义 + 9 条 `by decide` 向量；WSP2 v3 `flags` bit1 与 34 字节锚点。
- `WspCore` PR #1243 合入 `ba708772`：三值权重、`WLayer` 良构、`setTrit` / `setBias` 越界拒绝、写后良构保持、旧值写回逐位还原。
- Rust 6 行隐藏网规范搜索实测 `8cf26766`：全轨道 2,211,840，实际 visited 3,372–12,730（0.15%–0.58%），单网 0.43–0.65 s。
- 当前 Lean `canonicalize` 形式化：预算双向契约、`zipperKept` 实例化、`normalizeNet` 选中状态；`#10` / `#13` 仍 in_progress。
- 计数链接线（2026-12-13）：PR #1317 计数累加器 / 解释器、#1319 计数版预算 DFS、#1321 根计数契约、#1327 接到 zipper / `normalizeNet`、#1329 计数不超扫描；`main` 在 `e1fdf4b8`，Linux / Windows 均 288 jobs 全绿。
- 计数闭环 #19（2026-12-13，PR #1335，`06ff3b58`）：`searchBestBoundedCostCounts_some_statsCounts` 证预算成功返回的整条 `SearchStats`（含 `filtered` / `deduped`）等于无预算 `searchBestStatsCounts`；`..._some_countsWithin` 与 zipper 两条把计数上界提到根预算入口。默认入口尚未切换。
- 层下界早退 #20（2026-12-14，PR #1341，`347688a8`）：`WSPCanonicalBoundedSearch` 把 `canonical.rs:256–259` 的 `stats.bounded` 剪枝判定落到 `(pre, lb, best.1)` 三个列表——`incumbentLayer` 证 `best_layer` 就是整键在 `pre.length` 后的等长段，不必扩 incumbent 类型；`keyLt_of_layerLower` 证剪掉的子树全部叶子严格更大；`searchBestPrefixLayer_eq_mergeBest` 证两条早退合起来不改变结果，`layerLowerPruneExact_fires_not_prefix` 给非平凡见证。计数本身仍未进 `SearchStats`。
- `bounded` 计数 #21（2026-12-14，PR #1343，`8e8958e5`）：`WSPCanonicalBoundedStats` 给 `SearchStats` 加 `bounded`（默认 0），`searchBestLayerStats` 与 `searchBestPrefixLayer` 同形、层下界分支同时记 `pruned` 与 `bounded`；`searchBestLayerStats_best_eq` 证统计折叠仍选 `searchBest` 的网，`searchBestLayerStats_bounded_le_pruned` 证 `bounded ≤ pruned`，见证树上两者都为 1。两列表无预算版见下一条。
- `bounded` 两列表计数 #22（2026-12-14，PR #1348，`7b33846c`）：`WSPCanonicalCostBoundedStats` 把层下界早退接到 `all` / `mid` / `kept`：下界取 `(mid s).map (·.1)` 的 `keyMin?`、递归走 `kept`；`searchBestLayerKept_eq_mergeBest` 在 `hshapeMid` / `hkept` 下逐叶子证剪枝不改变结果，根调用落到 `searchBest kept`；`searchBestStatsCountsLayer` 在层下界分支同时记 `pruned` / `bounded`，`..._best_eq` 与五字段搜索逐节点一致，`bounded ≤ pruned` 保持。
- `bounded` 逐节点预算 #23（2026-12-14，PR #1351，合并 `1a7368f8`）：`searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer` 把层下界早退接进预算 DFS——层下界分支只扣 1 节点、不扣扫描，展开节点才扣 `(all s).length`；`..._some_stats` 证成功侧整记录统计等于无预算 `searchBestStatsCountsLayer`，`..._some_used` 证剩余预算 = 初始预算 + 已消耗统计。zipper 用 `ZipperInv` 不变量实例化带 `P` 的层下界精确性，`searchBestBoundedCostCountsLayer_zipper_some_state_eq_searchBest` 与原 `searchBest` 选中状态一致；Rust 加 `bounded_pruned_nodes_consume_node_budget` 对拍层下界早退节点的预算边界；逐节点 trace 由 #24 接。
- canonical 逐节点 trace #24（2026-12-14，PR #1360，合并 `84446254`）：`canonical/trace.rs` 记录 `Visit` / `PrefixPrune` / `LayerPrune` / `Leaf` / `Expand` / `Branch` / `Close`，生产构建全是空操作；`p5::trace_events_fold_to_search_stats` 逐节点核对树形闭合，并把事件折叠回 `nodes` / `pruned` / `bounded` / `filtered` / `deduped` / `scanned`，与 Lean `searchBestStatsCountsLayer` 的单节点折叠对应。为守模块与职责面棘轮，`signed_permutation_layer` 拆到 `canonical/perm.rs`，新类型以 0 面登记 `god_object_surface.json`。跨语言机械对拍由 #25 接。
- trace → Lean 机械对拍 #25（2026-12-14，PR #1364，合并 `e138c65e`）：`WSPCanonicalTrace` 定义 `Event` / `foldTrace` / `traceTreeOk`；`foldTrace` 复用模型自己的 `addStatsLayer` 把七类事件折成 `SearchStats Unit` 的七个计数，`traceTreeOk` 用 `(layer, expanded)` 栈校验节点进出、展开后才能分支、非去重分支后紧跟下一层 `visit`。Rust 生成器对固定 3×2 / 3×3 / 1×3 小网实跑 canonical 搜索，写出 `WSPCanonicalTraceData.lean`；7 条计数定理与树形定理均 `by decide`。`scripts/wsp_trace_align.py` 在 CI 逐字比对生成文件，`lean.yml` 常驻调用。
- 选中网写回 #26（2026-12-14，PR #1369，合并 `9dd946ff`）：`WSPCanonicalWriteback` 建固定 `ZState`，`step` / `ruleAt` / `run` / `PathValid` 把候选编号路径累计成 `candidateRules`；`run_spec` 证起点为 `applyRules rules base` 时执行后恰好得到 `pre ++ cur`，`writeback_layers` / `writeback_net` 落到 `normalizeNet`。`WSPCanonicalWritebackPath` 的 `ixStep` / `ixPathsFrom` 把 `layerZipperStep` 状态路径提升成索引路径；`mem_ixPaths_state` / `ixPaths_valid` / `exists_ix_of_mem_statePaths` 接上 `replay` 与合法性；`selected_writeback_rules` / `selected_writeback` / `selected_writeback_layers` 把 first-min 选中状态写成完整规则表或单条 `GaugeRule`。
- 规则表 `Safe` + 前向不变 #27（2026-12-14，PR #1370，合并 `e9cb3258`）：`step_stackShaped` 证一步候选规则后层栈仍 `StackShaped`；`run_safe` 沿合法索引路径逐项归纳，拼接每块 `candidateRules_safeL` 得整条 `RulesSafeL`；`run_forward_eq` 由 `rulesSafeL_forward_eq` 得整网前向逐位不变。`selected_writeback_rules_safe` 把两者接到 first-min 选中状态；`selected_writeback_rule_safe` 再用 `foldSeqRules` 折成 Rust `compose_rules` 同形左嵌套 `Seq`，给出单条规则 `Safe` 与前向等式。
- Rust 选中规则 fixture #28（2026-12-14，PR #1373，合并 `be724a4a`）：`WSPCanonicalRuleTrace` 把 `Canonicalization.rule` 的 `Seq` 树压平成 `RuleAtom`（`swapAdjacent` / `swapAdjacentRow` / `negateRow` / `setScaleOne`），生成 `fixtureSelectedRules`；`sameRule` 比较原树与原子表；#29 / #30 / #31 再把比较升级为 `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)` 与层表结构相等。`p6.rs` 留生成器锚点，变异条目覆盖规则渲染与三值渲染。
- `compose_rules` `Seq` 树 #29（2026-12-14，PR #1375，合并 `f3652830`）：Rust 生成器递归渲染 `Canonicalization.rule` 的左嵌套 `Seq`，Lean 生成 `fixtureComposedRule`；`fixture_composed_rule_matches_fold` 用 `sameRule` 比较原树与 `foldSeqRules (decodeRules fixtureSelectedRules)`。
- `sameRule` 可靠性 #30（2026-12-14，PR #1376，合并 `9531302d`）：`sameRule_eq_true : sameRule a b = true → a = b`，按 `GaugeRule` 构造子归纳；组合定理升级为 `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)`，先应用可靠性定理再 `native_decide`。
- `sameLayer` / `sameLayers` 可靠性 #31（2026-12-14，PR #1377，合并 `17099a1f`）：`sameLayer_eq_true` 用 `cases` + `simp_all` 关闭 `Layer` 无 `[ext]` 的缺口；`sameLayers_eq_true` 对列表归纳；`fixture_composed_rule_apply` 升级为 `(fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers`。
- 候选规则 `SafeChecked` #32（2026-12-14，PR #1378）：`bubbleToFront_swaps_succ_lt` / `permSwapsAux_swaps_succ_lt` / `candidateSwaps_succ_lt` 证换位下标满足 `i + 1 < rows`；`RulesCheckedL` 与 `swapRules_checkedL` / `negRules_checkedL` / `candidateRules_checkedL` 证 `candidateRules` 逐条通过 `SafeChecked`；`rulesCheckedL_safeL` 接到 `RulesSafeL`，`candidateRules_checked_forward_eq` 得前向不变。
- `AdjacentCols` 穿过 `step` / `run` #33（2026-12-14，PR #1381，合并 `8d4cc09d`）：`AdjacentColsFrom` / `AdjacentCols` 逐层要求 `l.cols = prev.rows`，`adjacentCols_split` / `adjacentCols_step` 让它穿过 zipper 的每一步；`RowsPositive`（对应 Rust `Layer::with_scales` 的 `Error::EmptyLayer`）加 `adjacentCols_of_stackShaped` 从 `StackShaped` 起出不变量，`stackShaped_not_imp_adjacentCols` 给出两层反例说明这条前提不能省；`adjacentCols_start` 落到 `normalizeNet` 起点；`run_checked` 沿合法索引路径逐项归纳出整条 `RulesCheckedL`；`selected_writeback_rules_checked` 把它提到 first-min 选中状态，`selected_writeback_rules_checked_safe` 说明它蕴含既有 `RulesSafeL` 版本。
- `compose_rules` 通用模型 #34（2026-12-14，PR #1383，合并 `d16c8926`）：`composeFrom` 用 `Option` 累加器把 Rust 的“空表 → `Nop`、否则 `remove(0)` 作种子 + 左折叠 `Seq`”照搬，`composeRules := composeFrom none`；`composeFrom_some` 证一旦有种子就是 `List.foldl seq`，`composeRules_cons_eq_foldl` 给出非空表形式；`composeRules_eq_foldSeqRules` 证对任意规则表两写法结构相等，`composeRules_apply` 给出与逐条执行一致的语义；`composeRules_concat` / `composeRules_concat_of_ne_nil` 证表尾追加一个原子等于外层再套 `seq`；`atomCount` + `composeRules_atomCount` / `composeRules_atomCount_of_atoms` / `decodeRules_atomCount` 证原子表折出的树叶子数等于原子数；`rulesSafeL_composeRules_safe` 把整段 `RulesSafeL` 传到折出的单条规则；`composeRules_decodeRules` 是任意原子表上的实例，于是 `fixture_composed_rule_matches_fold` 降为特例（生成物文件本身未改写）。
- f32 判定位模式层 #35（2026-12-14，PR #1389，合并 `ba42bd1a`）：`WSPF32Bits` 用 `UInt32` 位模式建模 `SetScale` / `bias_f32` 的判定——`expField` / `mantField` / `negative` / `isNaNb` / `isInfb` / `isFiniteb`，`checkScale` 对应 `edit/ops.rs` 的 `!to.is_finite() || to <= 0.0` 取反，`checkScale_iff` 化成“有限 ∧ 符号位 0 ∧ 非 `+0.0`”，`allFinite` / `allFinite_iff` 对应 `Layer::with_bias_f32`；12 条具体位模式引理覆盖 `1.0` / `0.5` / 最小正 subnormal / 最大有限值与 `±0.0` / 负 subnormal / `±∞` / NaN。Rust 侧 `tests/f32_scale_bits.rs` 用同一张表核对，并额外用 1024 条指数域样本与约 1.5k 条正负样本核 `is_finite ⇔ exp ≠ 0xFF` 与 `> 0.0 ⇔ 符号位 0 ∧ bits ≠ 0`。`resid` 纠正为 `Layer::resid: bool`，不属于 f32 层。
- 残差跳连下的 gauge 反例 #36（2026-12-15，PR #1391，合并 `2567ab4f`）：`WSPSkip` 追加 `addSign_neg_self`（`sign(a + (-a)) = 0`）、`layer1` / `twoLayer`（2 层 1×1 最小网，可开关跳连）、`skip_single_row_abstains`、`plain_negate_row_left/_right/_invariant`（无跳连时整行取反是 gauge 的）、`skip_negate_row_left/_right/_breaks`（开跳连后同一变换把输出从 `0` 变成 `-1`）。Rust 侧 `tests/residual_gauge.rs` 用同一组数字复算并断言 `normalize_rules` 对残差层报 `Error::Wire`，说明拒绝是必要的而不是实现偷懒。
- `NegateRow` 与 `bias_f32` 同号 #37（2026-12-15，PR #1393，合并 `b20ebb9a`）：新模块 `WSPNegateBias` 把一行写成三值权重 + 三值偏置 + scale + `biasF32 : Option Int`，`Coherent` 要求录了幅度时三值偏置等于其符号；`negate` 三者一起翻，`negate_coherent` 证保同号，`negate_negate` 证对合（`Undo::NegateRow` 撤销的前提），`negateTritOnly` 复刻修复前形状并证它必破 `Coherent`（具体行 + 任意非零幅度两版）。Rust `Layer::negate_row` 让 `bias_f32[row]` 一起取反（`set_bias` 清空、`swap_rows` 换位早已对齐），`tests/negate_bias.rs` 6 条覆盖取反、同号、二次取反位模式、逐字段等于手工负号网、`SetBias` 仍清空、`SwapRows` 仍对齐。
- `Patch::diff` 的幅度盲区 #38（2026-12-15，PR #1397，合并 `c75cf994`）：`diff` 只看 trits / bias / scale，于是只差 `bias_f32` 的两网给空补丁、带幅度又改 bias 时 `SetBias` 把幅度清空。新模块 `WSPDiffExact` 用 `stepF32` / `runF32` 把“编辑只能保留或清空幅度”写成 `runF32_eq`，`feasible` + `no_patch_reaches` 证不可行目标任何补丁都到不了，`unreachable_of_sign_flip` / `setBias_clears` 是两个反例。Rust 侧新增 `Patch::diff_exact`（`edit/exact.rs`）：`diff` 行为不动，逐层加 `resid` / `bias_f32` 两道门，bias 要变而目标带幅度时保守拒绝；`tests/diff_exact.rs` 6 条覆盖两个盲区与放行情形。
- 幅度按位模式比 #39（2026-12-15，PR #1398，合并 `9f701beb`）：`diff_exact` 第一版用 `!=` 比 `bias_f32`，而 `-0.0 == 0.0`，于是只差符号位的两网被判“已到位”，可规范键存的是 `to_bits()`。`edit/exact.rs` 加 `same_bits` 逐位比较；`WSPF32Bits` 末节把幅度写成 `Mag := Option Bits`、`writeBias`（当时的形状是“同位模式保留 / 否则清空”，#46 已改成“点名即清空”）、`unreachable_of_ne`，`isZero_posZero` / `isZero_negZero` / `posZero_ne_negZero_bits` / `negZero_mag_unreachable` 钉住 ±0；`tests/bits_exact.rs` 5 条，含 `NegateRow` 把 `+0.0` 翻成 `-0.0` 后拒绝、撤销回到原位模式。
- `diff_exact` 的幅度清空可达性 #40（2026-12-15，PR #1405，合并 `0f77b180`）：`WSPDiffExact` 原来只证“目标幅度非原值也非空 ⇒ 不可达”，但 `set_bias` 本身就清空整层，所以“空”是可达的，而 Rust 侧连“目标为空”也一起拒了。补 `clearMag` / `runF32_clear` 与 `feasible_iff_exists`（可行 ⇔ 存在补丁）后，`edit/exact/mag.rs::reconcile` 改成三档：位模式相同不动、目标为空补一条把现值写回去的 `SetBias`（三值不变）、目标非空且不同才拒绝；`tests/mag_clear.rs` 6 条覆盖可达、撤销逐位回到原样、改 bias 顺手清空与两种拒绝。原来那条 `diff_exact_rejects_bias_edit_when_f32_present` 编码的正是旧行为，已改为断言可达。
- `NegateRow` 的 `bias_f32` 符号位写回 #41（2026-12-15，PR #1408，合并 `417a9f1bc016418d9a5508517dc89eda6aa5f23f`）：`WspJournal.applyWF` 原先把 `NegateRow` 当“只改基础层、`biasF32` 不动”，而 Rust `Layer::negate_row` 做 `*value = -*value`（对 f32 就是翻符号位），模型比实现弱了一档。新模块 `WspF32Negate` 的 `flipBias` 只翻第 `r` 行符号位、越界不动，`flipBias_revert` 走 `xor` 自反证二阶，`WF32Layer.negate` 合基础层取反与符号位翻转，`negate_revert` 给 `Undo::NegateRow` 的“重放即撤销”提供前提；`WspJournal` 加 `WF32Back.negateRow` 并接 `applyWF` / `undoOfWF` / `applyBackWF`，plain 引理补 `e ≠ negateRow`；`journal_negateRow_f32_vector` 钉住 `0x00000000 → 0x80000000` 与逆序撤销回原层。登记 `WSP-ISSUE-0017`。
- `diff_exact` 的充分方向 #42（2026-12-15，PR #1411，合并 `4ca89e2a9ff5745a8986ada84a89166f16557fba`）：`diff_exact` 承诺“说可达就施加后逐位等于目标”，但源层 `bias_f32 = [1.5]`、偏置 `Zero → Pos`、目标幅度仍 `[1.5]` 时，`diff` 发的 `SetBias` 会清空整层幅度，目标保留幅度不可达，旧 `reconcile` 只看“位模式相同”就放行。反例由 2 层小网随机对拍第 12 轮抓到。`reconcile` 首档加条件（位模式相同、目标非空、且补丁已有同层 `SetBias` ⇒ 报错），`same_bits` / `clears` / `ensure_clear` 拆到 `edit/exact/mag/bits.rs`，`mag.rs` 42 → 31 行；`tests/diff_exact_bias_clear.rs` 3 条。Lean 补 `runF32_nil_of_mem_setBias`（含 `setBias` ⇒ 幅度恒空）与 `runF32_ne_self_of_setBias`（非空原幅度回不来），把模型里本来就排除的那条写成定理。
- 幅度模型的逐层版 #43（2026-12-15，PR #1417，合并 `195f2697adbad621b55fcf2ae8bf668c4fd0dda6`）：`WSPDiffExact` 是单层模型（`Edit` 无层号），把“补丁里出现 `setBias`”当成整网幅度清空；Rust 的 `reconcile` 逐层调用、`bits::clears` 只问同层 `SetBias`，这层口径差原先只有注释。新模块 `WSPDiffExactLayer` 给六个构造子加层号（`EditL`），`Mags := List (List Int)` 承载整网幅度，`stepM` 只清第 `l` 层，`runM` 顺序折叠，`BiasAt p l` 判点名；`stepM_of_not_biasAt` / `stepM_of_biasAt` 给单步两情形，`runM_untouched` 证层独立，`cleared_iff` 收成“最终为空 ⇔ 原本为空 ∨ 点名过”，`two_layers_demo` 用 `decide` 钉住只清点名层。`lake build` 318 → 320 jobs，`lean_axioms` 165 → 166 文件。
- `diff_exact` 的随机对拍 #44（2026-12-15，PR #1416，合并 `bbdba7713983c3f1b08ac302afe5e407e414e143`）：`tests/diff_exact_soundness.rs` 用确定性 LCG 造 800 张同形状小网（1–2 层、1–3 列；trits / bias ∈ {-1,0,1}，scale ∈ {0.5,1.0,2.0,`MIN_POSITIVE`}，`bias_f32` ∈ {0.0,-0.0,1.5,-1.5,3.0} 或整层留空），只对 `Ok` 分支断言 `apply` 后 trits / bias / resid / scale 位模式 / `bias_f32` 位模式全同（`Ok` 样本 ≥150）；另两条钉住“三值编辑不动幅度”与 `±0` 位模式。`#1411` 之后未再抓到反例。顺带把 `Lcg` 登记进 `scripts/god_object_surface.json`。
- 两层幅度模型的投影定理 #45（2026-12-15，PR #1421，合并 `47eaa20a236de7d158a23395244b7d30f168662e`）：#43 的逐层模型和 `WSPDiffExact` 的单层模型此前各证各的，`reconcile` 的逐层判定缺一条“两模型同语义”的连接。新增 `stripEdit l e`（同层去掉层号、别层 `none`）、`layerEdits := filterMap`、`stepOpt`（`none` 不动），证 `stepM_getElem?`（单步：`(stepM m e)[l]? = (m[l]?).map (stepOpt · (stripEdit l e))`，只靠 `List.getElem?_set` 的三分支）与 `runM_getElem?`（整条补丁：第 `l` 层读数 = `runF32` 跑投影补丁），再得 `runM_getElem?_none`（越界层不会被创建，`List.set` 不长表）与 `runM_ne_of_biasAt`（把 `runF32_ne_self_of_setBias` 搬到逐层）。`lake build` 仍 320 jobs，`lean_axioms` 166 文件 / 0 axiom。
- `writeBias` 模型修正 #46（2026-12-15，PR #1423，合并 `7706167e6ae09d58a5207cb9ac2af164fd22d86b`）：旧定义 `writeBias (m) (b) := if m = some b then m else none` 说“同位模式保留”，但 `crates/trit-wspace/src/net.rs:270` 的 `set_bias` 是无条件 `bias_f32.clear()`——模型保留了 #1411 修掉的错误分支。参数改成 `touched : Bool`（这一层有没有同层 `SetBias`，即 `mag/bits.rs::clears` 那一位），`writeBias true m = none`、`writeBias false m = m`；新增 `writeBias_clears_same_bits`（位模式相同也照清）作为 `reconcile` 首档拒绝的模型依据，`unreachable_of_ne` / `negZero_mag_unreachable` 按新签名调整。纯模型修正，不动 Rust。
- 可达性定理的逐点范围 #47（2026-12-15，PR #1428，合并 `09c9b4a6e082c0b5359e094db53fbdc7222e73d2`）：`runF32_eq` 原来声称“任意编辑序列只保留或清空幅度”，`no_patch_reaches` 跟着说“任何补丁都到不了”，但 `SwapRows` 会交换 `bias_f32` 行、`NegateRow` 会翻符号位——`[3]` 能被一条 `NegateRow` 送到 `[-3]`。新增 `Pointwise` / `PointwisePatch`（只认 `SetTrit` / `SetBias` / `SetScale`），`runF32_eq` / `no_patch_reaches` / `feasible_iff_exists` 都带这条前提；Rust 侧锚点是新测 `crates/trit-wspace/tests/diff_pointwise.rs`：200 张随机 1–3 层小网，`Patch::diff` 与 `diff_exact` 的每条编辑都必须是三类逐点编辑。`cargo test -p trit-wspace` 全绿，`lake build` 仍 320 jobs。
- `diff_exact` 幅度门双向对齐 #48（2026-12-15，PR #1430，合并 `4ab66322cb977a5afd2638d113b7411ccd4f0007`）：#47 把 Lean 侧的可达性定理收成逐点范围，但“`reconcile` 看起来按同一张表分派”不等于证据。新测 `crates/trit-wspace/tests/diff_exact_feasible.rs` 把 `feasible` 的判据（目标幅度为空，或位模式与源相同且补丁里没有同层 `SetBias`）搬进 Rust，300 张确定性随机单层网断言 `Patch::diff_exact` 返回 `Ok` ⇔ 每一层都可行：`Ok` 却不可行是 #1411 那类“说可达、施加后到不了”，`Err` 却全可行是过度拒绝，两侧都钉住；拒绝分支校验错误确实来自幅度门，并要求接受 / 拒绝样本各 ≥40 防止随机退化。`module_budget` 登记该文件 108 行。
- `Journal` 架构守卫 #49（2026-12-15，PR #1434，合并 `518cf34b08685322118f07d23902c82b5ce7b6a4`）：`Journal::undo` 是回滚路径，却对目标网不做形状检查——层号越界 `self.layers[index]` 直接 panic，层号对得上而行列对不上则 `set_trit(row, col)` 静默写到错位置。改法是把 `apply` 时的 `net.arch()` 记进日志，新增 `arch()` 与 `try_undo`：架构不一致返回 `Error::ArchMismatch`，且拒绝时不动目标网；`undo` 保留原签名（22 处调用点不变），内部改成 `try_undo(...).expect(...)`。`Journal` 的实现顺手从 `edit.rs` 拆到 `edit/journal.rs`（`edit.rs` 275 → 265 行，台账收紧），新测 `crates/trit-wspace/tests/journal_arch.rs` 四条：记架构、同架构整网还原、三种异架构拒绝且不留半改、`undo` 的 panic 文案；变异条目「撤销不比对架构（写到错位置）」已登记并 caught。
- `Journal` 内容守卫 #50（2026-12-15，PR #1436，合并 `264be2befd524c6bd40e4f2cb73a29efe05893b0`）：#49 只比架构，同架构的网——甚至同一张网被别的补丁改过——照样放行，撤销把旧值写回，别人的编辑静默消失。`Journal` 新增 `after`（`apply` 之后的 `codec::checksum`）与 `after()`，`Patch::apply` 经 `Journal::capture` 一次记下架构（前）与校验和（后）；`try_undo` 先比架构、再比校验和，不一致返回 `Error::Audit`（消息带两端校验和）且不动目标网。嵌套用法不受影响：apply A → apply B → 撤 B → 撤 A 仍回到最初。撤销入口拆成 `edit/journal/checked.rs`（`journal.rs` 41 行 / `checked.rs` 51 行），新测 `crates/trit-wspace/tests/journal_drift.rs` 四条（漂移被拒且不改网、同架构孪生网被拒、嵌套撤销、`undo` panic），两条变异条目 caught。
- 行级编辑的幅度语义 #51（2026-12-15，PR #1439，合并 `e61e6e8056a7412797b66b2c0dcc4138e15515a5`）：`WSPDiffExact` 把 `swapRows` / `negateRow` 投影成“幅度不动”，因为 `Patch::diff` 不产出它们；但 Rust 的 `net.rs::swap_rows`（`bias_f32` 非空时 `swap`）与 `negate_row`（`get_mut(row)` 取负）确实改幅度。新模块 `lean/TritFormal/WSPDiffExactRow.lean` 给出真实动作：`stepMag` 里 `setBias` 清空、`negateRow` 做 `f.set i (-(f.getD i 0))`、`swapRows` 两次 `set`、其余不动，`runMag` 顺序折叠。`runMag_ne_nil`（无 `setBias` ⇒ 非空保持非空）与 `runMag_nil_imp_mem_setBias`（跑成空 ⇒ 补丁里必有 `setBias`）合起来给 `reconcile` 首档“目标为空、源不为空 ⇒ 必须清空”提供依据；四条并排示例把边界摊开（`[3] → [-3]`、`[1,2] → [2,1]` 对 `runF32` 报原值）。Lean 的 `List.set` 越界是原样返回，所以非空结论要显式前提，这也与 `net.rs::swap_rows` 的空幅度早退口径一致。`lake build` 322 jobs，`lean_axioms` 167 文件 0 sorry / 0 axiom。
- 行级编辑的逐层语义 #52（2026-12-15，PR #1442，合并 `3927909a2071a0cd06cb4e8cdbf2ed5511a50744`）：`WSPDiffExactRow` 给了行级动作，`WSPDiffExactLayer` 给了层，但层模型里 `swapRows` / `negateRow` 仍被当成不动；Rust 的 `reconcile` 逐层调用，`net.rs::swap_rows` / `negate_row` 只改自己那层。新模块 `WSPDiffExactRowLayer` 用 `layerOf` / `editOf` / `stepRL` / `runRL` 把行级动作落到点名层，投影定理 `runRL_getElem?` 把第 `l` 层读数折成“筛出同层编辑后跑单层 `runMag`”；`runRL_nil_imp_mem_setBias`（非空跑成空 ⇒ 必有该层 `setBias`）与 `runRL_ne_nil`（无该层 `setBias` ⇒ 非空保持非空）对任意 `EditL` 序列成立，`reconcile` 首档判定不再依赖 `Pointwise` 前提。`lake build` 324 jobs，`lean_axioms` 168 文件 0 sorry / 0 axiom。
- `diff_exact` 的行级 gauge 搜索 #53（2026-12-15，PR #1451，合并 `56c6816d66fb36640d193df4902b68f0bd015e2f`）：Lean 侧 #1439 / #1442 只证了“行级编辑不清空幅度、不改写别层”，Rust 的 `Patch::diff_exact` 仍只会逐点，行序 / 整行符号的差异一律保守拒绝。新增 `crates/trit-wspace/src/edit/exact/rows.rs`：`row_matches` 逐行比对三值、偏置、`scale` 位模式与 `bias_f32` 位模式（取反时三值与幅度一起翻、`scale` 不动，`-0.0` 与 `0.0` 因比位模式而可区分）；`gauge_ops` 逐位置贪心，需要时先 `NegateRow` 再 `SwapRows`，任何位置找不到就整体 `None`；`align` 把成功的编辑作用到 `work` 并写入补丁。`exact.rs` 收成 35 行门面：arch → 逐层 resid + align → 追加残余逐点 → `mag::reconcile`。连带行为变化：`diff_exact` 不再只发逐点编辑，±0 差异可由一条 `NegateRow` 达成（`bits_exact` 断言随之改写，`diff_pointwise` 对 `diff_exact` 改为 apply-equals）。测试两条：`diff_exact_rows`（可达性 / scale-only / 5×8 置换取反往返）与 `diff_exact_rows_mag`（纯幅度换位必须发 `SwapRows`；单点幅度改写仍拒绝），两条变异均 caught。
- `setScale` 的位模式门接上 `SafeChecked` #54（2026-12-15，PR #1459，合并 `c518f30bb952c675e03e7d8f82c5bb374cee0617`）：`WSPGaugeRuleCheck` 管层 / 行界，`WSPF32Bits.checkScale` 管位模式，两半各自成立但没接起来；`SafeChecked` 写的是 `0 < value : Rat`，Rust 手里的 `value` 是 f32，能出现 `NaN` / `±∞` / `-0.0`。新增 `lean/TritFormal/WSPGaugeScaleCheck.lean`：`ScaleGate n k row b` 把三条前提并起来；`scaleGate_bits_iff` 把 `checkScale` 化成符号位 0 / 指数域非全 1 / 位模式非零；`scaleGate_safeChecked` 在给定 `toRat : Bits → Rat` 且把通过的位模式解成正数时推出 `SafeChecked`，`safeChecked_scaleGate` 反向必须带 `∃ b, v = toRat b`——`Rat` 的 `1/3` 没有 f32 位模式；12 条 `decide` 表与 `2×2` 单层上的行 / 层越界、NaN 反例。Rust 锚点 `tests/gauge_scale_check.rs`。`lake build` 326 jobs，`lean_axioms` 169 文件 0 sorry / 0 axiom。
- 结构 gauge 规则拒绝残差层 #55（2026-12-15，PR #1463，合并 `611c99310da25c2124107b2faa5e12b657f6198b`）：跳连层输出是 `sign(act(x) + x)`，`NegateRow` / `SwapAdjacent` 只翻 `act` 不动 `x`，规则级入口原本不设防（`normalize_rules` 已拒绝，`GaugeRule::check` / `patch` 没有）。新增 `crates/trit-wspace/src/gauge/resid.rs`：`plain_layer` 同时检查目标层与下一层的 `resid`，由 `next_layer` 统一调用，三条结构规则出口共用；`SetScale` 不参与三值前向，继续放行。新测 `tests/resid_gauge.rs`：2×2 网手工写出取反后的网断言前向不同（锚定 Lean `TritFormal.WSP.SkipConn.skip_negate_row_breaks`），并钉住目标层 / 下游层两种拒绝、失败 `apply` 不改网络、残差层改 `scale` 仍合法。变异 `wspace: 结构规则不查残差层` caught；无 Lean 改动，`lake build` 仍 326 jobs。
- 2×2 残差层的 gauge 反例 #56（2026-12-15，PR #1467，合并 `4040f41f8949f1bfdebc3934a3bd0a18efd2d88f`）：`WSPSkip` 原本只有 2 层 1×1 的 `skip_negate_row_breaks`，现在补上 2×2 同形反例，数值与 `tests/resid_gauge.rs` 完全一致。新增 `resid2x2` / `resid2x2Neg` / `plain2x2` / `plain2x2Neg` / `twoLayer2x2`，以及 `resid2x2_forward`（原网 `(1,0)`）、`resid2x2_negated_forward`（取反后 `(1,-1)`）、`resid2x2_negate_breaks`（两者不等）三条 `decide` 定理。无新模块，`lake build` 仍 326 jobs。
- 跳连长度检查进模型 #57（2026-12-15，PR #1470，合并 `d024ae1a421abff7250abd32af528fe74772ea5e`）：`WSPSkip` 原来明确把 `residual::skip` 的 `Error::Shape` 分支排除在外（`List.zipWith` 会截断）。新增 `skipChecked next prev`：长度相等返回 `some (zipWith addSign next prev)`，否则 `none`；`skipChecked_none_iff` 钉住“只有长度不等才报错”，`skipChecked_some_iff` 给出成功路径的充要条件，`skipChecked_length` 证成功时输出长度等于激活长度。`SkipLayer.actChecked` 把检查接到层上：关跳连恒 `some (l.act x)`，开跳连走 `skipChecked`；`actChecked_skip_on_none_iff` / `actChecked_skip_on_some_iff` 分别对齐报错条件与良构返回。无新模块，`lake build` 仍 326 jobs。
- `setScale` 位模式解码到有理数并证明正性 #58（2026-12-15，PR #1474，合并 `de35f32d6840dd7b0661d196358cc391377b4ca9`）：`WSPGaugeScaleCheck` 原先只能把 `toRat` 的正性当显式假设（`scaleGate_safeChecked` 带 `hpos`）。新增 `expNat` / `mantNat` 与 `decode`：按 IEEE-754 binary32 把位模式解成精确有理数值（subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`；非有限位模式置 0 进行域外补全）；`decode_pos` 证 `checkScale b = true → 0 < decode b`：subnormal 非零由 `WSPF32Bits.mantField_ne_zero_of_zero` 提供，normal 由 `2^23 + m > 0` 提供。`scaleGate_safeChecked` / `safeChecked_scaleGate` 改用 `decode`，去掉 `toRat` 正性假设；另补 `decode_one` / `decode_half` / `decode_minSubnormal` / `decode_maxFinite` / `decode_posZero` / `decode_nan` 六条与 `gate_*` 同表的具体值锚点。无新模块，`lake build` 仍 326 jobs。
- `decode` 补上符号位并证明 `decode_pos_iff` 闭合 `setScale` 门 #59（2026-12-16，PR #1480，合并 `af34deab35b684359ea802cbfa68bf7993cec1c9`）：上一版 `decode` 只看指数域与尾数域，负有限位模式会被解成正数。拆出 `magnitude`（绝对值；subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`、非有限补 0）与 `decode`（按 `F32Bits.negative` 取正负），新增 `magnitude_nonneg` / `magnitude_pos_of_checkScale` / `decode_pos_iff`（`0 < decode b ↔ checkScale b = true`）：负号位使 `decode b ≤ 0`，指数域全 1 或零位模式使 `decode b = 0`。`safeChecked_scaleGate` 对固定 `decode b` 不再需要额外假设，和 `scaleGate_safeChecked` 合成 `scaleGate_iff_safeChecked`；任意 `Rat` 值的反向由 `safeChecked_scaleGate_value` 给出（只需 `∃ b, v = decode b`）。补 `decode_negZero` / `decode_negNan` / `decode_negOne` / `decode_negHalf` 四条负号位锚点。无新模块，`lake build` 仍 326 jobs。
- 权重空间编辑计划 #60（2026-12-16，PR #1487，合并 `c458296e8d3e052fb81a3e91e0f068f91b6d2f71`）：在 `crates/trit-wspace/src/plan/` 新增 `gauge.rs`（`SignedPerm` / `GaugeAlignment` / `align_gauge`：普通隐藏层有符号置换对齐，残差层强制 `Q_l = Q_{l-1}` 并逐字段验证，输出层固定 `Q = I`；输出层带残差时要求前层 `Q = I`）、`row.rs`（`RowConstraint` / `solve_row`：把普通 / 残差层行 margin 约束化为 pre-activation 整数线性不等式，迭代加深最小三值改动，冲突驱动分支、预算剪枝与状态去重，返回 `Solved` / `Infeasible` / `BudgetExhausted` 与 `RowCheck`）、`lift.rs` 与 `mod.rs`（`plan_edits` 先求解输出层，不可行时在预算内回推隐藏行；`EditPlan` 带 `PlanStep` 与事务性 `Patch`，`verify_plan` 只用整数算术复核架构、步骤一致性、`RowCheck` 与最终 `oracle.exact`）。实现边界：隐藏层回推是预算受限启发式（默认 `max_hidden_edits = 1`、`max_row_changes = 6`、`max_branch = 64`），找不到返回 `None`；深层残差架构的计划生成未作专门测试；该模块暂无 Lean 模型，已登记 `.github/lean-pending.txt`。新测 `tests/plan_edit.rs` 8 条，4 条变异均 caught；模块预算与职责面台账已登记。
- 编辑计划失败诊断与小网穷举对拍 #61（2026-12-16，PR #1492，合并 `75b0d96a813a4c52d5ad5d649abd6d61fcaa75fd`）：修复 `plan::row::target_clauses` 残差层不可达 `(skip, target)` 组合（`skip = Neg, target = Pos` / `skip = Pos, target = Neg`）改为矛盾约束，使 `solve_row` 返回 `Infeasible` 而不是非法解；新增 `plan_edits_detailed` / `PlanOutcome` / `PlanFailure` / `PlanFailureReason`（失败分类：空网、行在 `max_changes` 内无解、行预算耗尽、总预算耗尽、无隐藏候选、隐藏候选耗尽、复核失败；带 `nodes` 与 `mismatches`），`plan_edits` 保持返回 `Option<EditPlan>`。拆出 `plan/types.rs`（公共类型）与 `plan/candidates.rs`（激活与候选生成）以收紧 `mod.rs` / `lift.rs` 行数。新测 `tests/plan_diagnostics.rs` 5 条：普通 / 残差行求解与单层计划穷举对拍、随机两层网健全性与诊断一致性、失败分类显式断言；3 条新增变异均 caught。无 Lean 改动，`plan/**` 仍在 `.github/lean-pending.txt`。
- 编辑计划验证器的 Lean 小内核 #62（2026-12-16，PR #1494，合并 `eebbd94eec4c7c3cdbf662990e0b4cd9f8b10559`）：新增 `lean/TritFormal/WSPPlanVerify.lean`，把 `verify_plan` 的布尔检查建模为 `verifyPlan`：残差三值前向、`oracleExact`、`RowCheck` / `verifyRowChecks`、`PlanStep` / `PlanEdit` / `PlanPatch`、`compileStep` / `compilePatch`、事务性 `applyEdit` / `applyPatch`、`stepOk` / `stepsOk`。证 `verifyRowChecks_sound`、`stepOk_sound`、`verifyPlan_sound`（接受 ⇒ 补丁一致可应用、步骤行唯一、每步一致、最终 oracle 命中）、`verifyPlan_oracle_exact` 与 `verifyPlan_row_checks_sound`；四条 `by decide` 夹具钉住正确恒等步骤接受以及篡改改动数 / 行见证 / 补丁被拒。根 `TritFormal.lean` 补导入与模块地图；`lake build` 330 jobs，`lean_axioms` 170 个文件 0 sorry / 0 axiom、`native_decide` 22/22。边界：不建模搜索预算、隐藏层回推、`check_arch` 维度错误与 `apply` 溢出，不声称 Rust refinement；`plan/**` 因尚未接入 `scripts/wsp_lean_align.py` 向量对拍继续留在 `.github/lean-pending.txt`。
- 编辑计划验证器的 Rust↔Lean 向量对拍 #63（2026-12-16，PR #1499，合并 `3255b8c3842f697f2f8f02c9b3cffdb45de7bbd6`）：新增 `crates/trit-wspace/examples/lean_vectors/plan.rs`，用真实 `Net::new`、`Oracle::new`、`EditPlan`、`Patch::new`、`verify_plan` 生成并断言 17 个 `PlanCase`（9 接受 / 8 拒绝），覆盖空计划、权重 / 偏置编辑、残差层权重 / 偏置与跳连抵消、两层输出 / 隐藏层传播、2×2 行编辑，以及补丁不一致、改动数 / 行见证目标与 preactivation 篡改、重复步骤、before 不一致、层 / 行越界与 oracle 不匹配。`WspVectors.lean` 新增 `PlanLayerCase` / `PlanSampleCase` / `PlanCheckCase` / `PlanStepCase` / `PlanEditCase` / `PlanCase`、转换函数、`planCases` 与 `plan_verify_agree`，由 Lean `WSPPlanVerify.verifyPlan` 逐例 `decide`。`.github/lean-scope.txt` 纳入 `plan/mod.rs`（仅 `compile_patch` / `verify_plan`），`.github/lean-pending.txt` 把原 `plan/**` 收窄为 `plan/{candidates,gauge,lift,row,types}.rs`。`lake build` 330 jobs，`lean_axioms` 171 个文件 0 sorry / 0 axiom、`native_decide` 22/22；`module_budget` / `god_object_surface` / `fmt` / `clippy` / `wsp_lean_align.py` / `lean_scope.py --verify` 全绿；新增 `changelog.d/1499-wsp-plan-vectors.md`。边界：仅覆盖 `verify_plan` 布尔内核与 17 个向量的逐例一致；`gauge` 对齐、行求解、隐藏层回推与计划生成仍在 pending，不声称完整 refinement。

落点：`lean/TritFormal/WSP*.lean`、`docs/research/WSP-INTERNAL-LOGIC*.md`、`WSP-HANDOFF.md`。

## 2. 相邻线：WSP 工程 / 量化 / 水印 / MCP

### 2.1 游戏真实感制作需求清单（2026-11-25）

不是 `trit-wspace` 形式化，而是 3DGS 权重空间的调试方案。提出五层：稳定 `Gid` 与血统、不变量断言、逐像素归因、反事实探针、诊断分数。核心公式 `∂C_p/∂c_k = T_k·α_k`。给出 `probe` / `explain` / `diff` 三个命令和“先有区域，再有编辑”的语义桥。

价值：WSP 调试方法论的通用模板；不要把它和 `trit-wspace` 的 gauge 规则混为一条线。

### 2.2 继续开发（2026-11-25，3DGS `wsdebug`）

3DGS 权重空间工具落地：修 `insert_k` 排序、`diagnose` 的 `mean_share` 量纲；新增 8 条权重空间契约；`gate` / `edit` / `tree` 命令；200 颗敏感度扫描。产物在 `new-chat-8/depth-contract`，与 `trit` 仓库无直接代码关系。

### 2.3 继续开发（2026-11-24 ~ 11-27，WSP 量化实验 M1.x）

`trit-wspace` 量化/预算研究线，不是 Lean 形式化。关键结论：

- 先修 bias/scale 比先加位宽便宜；BIAS 单刀误差降 37%–39%，同字节优于 MXQ 3/4/5。
- SST-2 L12 的 int4 正向最终被判定为 **ternary→4-bit 恢复**，不是 int4 超过 f32；真 f32→int4 为 `−0.001503`。
- L6 是 `all-MiniLM-L6-v2`，不是 L12 截断。
- 跨模型“相对深度 + 块类型”规则不对称：L12→L6 只是点估计略高，L6→L12 的 Pearson CI 整段为负；不能当跨模型默认。
- 运行时默认仍是 I10 / K10K11 / R12 in-domain。

### 2.4 trit-agent-kernel 扩展与论文查看方法（2026-12-03）

`trit-wspace` 水印线。PR1–PR6：

- `scale` 载体：正 scale 不影响三值行为，抗隐藏单元置换、抗全局缩放；scale 全重算成 1.0 会失效。
- `dead` 载体：出边全零死单元，精确惰性；复活死单元或剪掉 dead 行会失效。
- `inert` 载体：精确惰性 + 重复码；单点载体编辑从 0/8 提升到 8/8，两份同一位错误仍 0/8。
- `perm` 载体：只作负对照，不是可部署水印。
- 提交：`5ae27066`（CLI/MCP + 审计）、`81527cc6`（攻击矩阵）、`77f1b86e`（inert 重复码）。

### 2.5 修复问题（2026-12-11 ~ 12-12）

`WspCore` PR #1243 合入 `ba708772`；`feat/wsp-net-checked` 分支与 PR 创建。重点是 `trit-wspace` 从“pending 缺口”进入“已有证明 + Rust 运行向量”的状态。

### 2.6 优化 MCP（2026-12-09）

`trit-wspace` MCP 硬化：32 MiB 行上限、有界队列、`TRIT_MCP_CACHE_BYTES` 64 MiB 字节预算、64 worker 硬上限、`minItems` / `maxItems` / `uniqueItems` 校验；写并发 8 worker 47,983 req/s，8.4 MB 工件 p95 288.5 ms，RSS 峰值 97.7 MB。提交 `d6b88ba9`、`3ce353f7`。

### 2.7 检查老项目更新（2026-12-06 ~ 12-08）

不是 WSP 形式化，是仓库/工作树治理。结论：62 个 trit 工作树里 46 个落后 main 超过 300 个提交；`D 克隆` 主克隆停在旧分支且有 9 个未提交改动；清理了 9 条幽灵工作树记录；合并 #1180 `94e00d77`、#1181 `24d99275`、#1174 `4a633f7a`。价值：解释为什么本地有大量未提交改动，新会话不要 `git add -A`。

### 2.8 rua-lang 等项目测试与多进制优化（2026-12-08）

盘点了当时未并入的 WSP 形式化：11 个 `WSP*.lean`、约 2800 行、`wsp_lean_align.py`、`repair/exhaustive.rs`。指出 `feat/direct-v0-deref` 落后 main 177 个提交。现在这批已在当前分支上继续演进，但仍有大量未提交改动。

## 3. 仅避免混淆：同仓库其他线

| 会话 | 主题 | 与 WSP 的关系 |
|---|---|---|
| trit 音乐库问题 | 仓库没有音频/音乐库 | 无关；`trit-wspace` 是权重空间，不是音频 |
| Trit 性能优化问题 | “记忆在权重里”的架构评论 | 无关；讨论的是学习架构，不是 WSP 编辑 |
| GPU 相关问题讨论 | int4 权重、kv4 Ledger、带宽 | 同仓库 GPU 线；与 WSP 形式化无直接关系 |
| 秩的理解 | Rank-Bridge Adapter、LoRA 动态秩 | 概念相邻；不是 `trit-wspace` |
| 突破 STP 语义管… | 磁盘清理、`ck.pt` LoRA 权重 | 无关；只涉及存储与训练权重 |

## 4. 不要重复踩的结论

1. 3DGS 的 `Gid` / 归因 / 探针，不是 `trit-wspace` 的 gauge 规则；两者都叫“权重空间”，但对象不同。
2. `trit-wspace` 量化实验（M1.x）和 Lean 形式化是两条线；量化结论不能直接当形式化前提。
3. SST-2 L12 的 int4 正向是 ternary→4-bit 恢复，不是 int4 超过 f32；不要再把这个当新发现。
4. L6 不是 L12 截断，是 `all-MiniLM-L6-v2`。
5. 跨模型相对深度规则不对称，不能当默认策略。
6. `perm` 水印载体是负对照，不是可部署方案。
7. `normalize` 前后最小键相同是假命题；只证选中状态 / 选中网。
8. `searchBestStatsCost` 与 `searchBestStats` 整记录不相等，只证 `best` 投影。
9. 给 `SearchStats` 填真实 `filtered` / `deduped` 会撞 12+ 处 witness；先处理 `WSP-ISSUE-0007`。
10. `bounded` 不能硬塞进 `pruneNow`：要单独看 `(pre, lb, best.1)`，`lb` 取 `mid` 的 `keyMin?`；单列表 / 两列表无预算计数、逐节点预算版与 zipper 实例均已接（#22 / #23），Rust trace 到 Lean 的机械对拍由 #25 闭合。

## 5. 新会话怎么用这份索引

- 要做 Lean 形式化：只看第 1 节 + `WSP-HANDOFF.md`。
- 要做 WSP 工程 / 水印 / MCP：看 2.4–2.6，不要去翻 3DGS 的 2.1–2.2。
- 要做量化 / 预算：看 2.3，并记住第 4 节的 3–5 条，避免重复得出旧结论。
- 要清理仓库：看 2.7–2.8，先确认工作树和未提交改动，不要 `git add -A`。
