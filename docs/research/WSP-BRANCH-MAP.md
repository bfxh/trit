# WSP 相关分支整理记录（2026-12-13）

范围：`<path>` 与 `<path>` 两个克隆里，名字含 `wsp` / `wspace` / `lean` / `gauge` / `canonical` 的本地分支，以及它们对应的 worktree。

原则：

- 只处理 **PR 已 MERGED** 的分支；closed / 无 PR / 有独有提交的分支一律保留。
- 删除前先把分支 tip 写进 `refs/archive/wsp/<branch>`，删除后可用一条命令恢复。
- 不删除远端分支，不改 `main`，不 push。
- 只删除干净的 worktree；有未提交改动的 worktree 不动。

## 结果概览

| 项目 | 数量 |
|---|---:|
| 当前克隆归档并删除的本地分支 | 30 |
| `<path>` 归档并删除的本地分支 | 4 |
| 删除的干净 worktree | 6 |
| 当前克隆保留的 WSP 相关分支 | 3（含主线） |
| `<path>` 保留的 WSP 分支 | 4 |

## 恢复方式

```powershell
# 当前克隆 / D 克隆都适用
git branch <branch> refs/archive/wsp/<branch>

# 查看全部归档
git for-each-ref refs/archive/wsp --format='%(refname:short) %(objectname:short)'
```

归档 ref 只在本地，不会 push；删远端分支是另一件事，本次没做。

## 当前克隆：已归档并删除

| 分支 | PR | tip | 说明 |
|---|---|---|---|
| `feat/lean-artifacts` | #822 | `aa2d52b4` | 旧 Lean 产物线 |
| `feat/lean-edit-coverage` | #1255 | `8142a446` | 编辑面覆盖台账 |
| `feat/lean-integrity-gate` | #1234 | `0126f5c6` | 证明完整性闸 |
| `feat/lean-pending-audit` | #1248 | `b45b9903` | 未证明面清单进闸 |
| `feat/lean-update-gate` | #1229 | `2d63428d` | 更新机制 Lean 门 |
| `feat/wsp-batch-forward` | #1254 | `45d2263f` | 批量前向 |
| `feat/wsp-journal-bias-f32` | #1277 | `0f945ed6` | SetBias 撤销写回 bias_f32 |
| `feat/wsp-journal-undo` | #1249 | `7e91a8cb` | Journal 逆序还原 |
| `feat/wsp-lean-core` | #1243 | `29cca96e` | WSP 权重工件进证明域 |
| `feat/wsp-net-checked` | #1272 | `d1743ebe` | tile checked apply |
| `feat/wsp-net-edit` | #1267 | `9fed7fc1` | 带层号编辑 |
| `feat/wsp-net-journal` | #1253 | `5d141c0a` | 多层整网撤销 |
| `feat/wsp-patch-all` | #1264 | `00b8b6b2` | 七种编辑单条校验 |
| `feat/wsp-patch-batch` | #1266 | `679f6a2f` | 整批编辑预校验 |
| `feat/wsp-patch-lean` | #1246 | `bfe4b1e2` | 补丁事务与前向 |
| `feat/wsp-row-negate` | #1258 | `0fc8cd93` | 行取反 |
| `feat/wsp-scale` | #1262 | `0772bf32` | SetScale |
| `feat/wsp-scope-split` | #1263 | `b3ecc34e` | 拆文件子模块归属 |
| `feat/wsp-swap-rows` | #1259 | `535a0d0f` | SwapRows |
| `feat/wsp-tile-lean` | #1261 | `6d0b7e78` | SetTile / FillTile |
| `feat/wsp-tile-loop` | #1273 | `96548c16` | tile 撤销循环 |
| `feat/wsp-usize` | #1269 | `8719f262` | usize checked 溢出 |
| `fix/724-quant-scale` | #894 | `9bd2d964` | quantize scale 校验 |
| `fix/805-wsp-arch-bounds` | #841 | `95d9adff` | WSP1 arch 维度 |
| `fix/855-immune-journal-symlink` | #921 | `73016a0c` | journal 符号链接 |
| `fix/861-864-876-wspace-out-symlink` | #929 | `73d1b3c8` | 产物输出符号链接 |
| `fix/896-901-parts-net-splat-out-symlink` | #930 | `84401627` | CLI 输出路径符号链接 |
| `test/lean-exactness` | #824 | `e04e12a8` | --no-csv 逐字节同源 |
| `wsp-f32-journal` | #1281 | `6a5f91e5` | 完整层批量日志 |
| `wsp-f32-net-journal` | #1295 | `a3808556` | 多层整网撤销 |

对应删除的 6 个干净 worktree：

- `<path>` → `feat/wsp-patch-lean`
- `<path>` → `feat/wsp-scale`
- `<path>` → `feat/wsp-scope-split`
- `<path>` → `feat/wsp-tile-lean`
- `<path>` → `feat/lean-pending-audit`
- `<path>` → `feat/lean-update-gate`

## 当前克隆：WSP 形式化增量（PR #1311，已合并）

`feat/wsp-formalization`，Windows 工作树 `trit-wsp-rebase`，Linux 侧使用独立克隆验证。

- 起点为 WSP 主线 `9ebd3761`，先合并 PR #1198 的 `001dc09e`；PR #1198 随后以 squash `c5c52632` 合入 `main`，PR #1311 的 base 自动切到 `main`。
- 在 Linux 上合并 `b75fac7c` 与 `origin/main`，保留两套模块：base 的 `WspPatch` / `WspVectors` 与 WSP 线的 `WSPPatchTx` / `WSPVectorsGen`，避免大小写折叠。
- 冲突只涉及 `docs/README.md`（保留 WSP 索引）与 `scripts/test_surface_baseline.json`（取并集 186 单元 / 4974 测试）。
- 门禁修复：`WSP-HANDOFF.md` 去本机路径、`trit-wspace/src/lib.rs` 降到 172 行、`Net::state_hash` 拆到 `net/state.rs`、同步 module budget / god object / test surface 基线。
- 合并前 head `e154842b`；`lake build` 在 Windows 与 Linux 均 274 任务全过，`sorry`/`admit` 为 0。
- PR #1311 已 squash 合入 `main`（`6e62b101`）；合并前 40 项检查通过、2 项跳过、0 失败。
- 归并策略：squash 合入；CI 40 项通过、2 项跳过、0 失败。

## 当前克隆：WSP 增量（PR #1313–#1519，均已合并）

| 分支 | PR | 合并提交 | 内容 |
|---|---|---:|---|
| `docs/wsp-post-merge` | #1313 | `d378d998` | 记录 #1311 合并状态 |
| `feat/wsp-stats-counts` | #1315 | `e8a2952b` | `SearchStats` 加 `filtered` / `deduped` 初版 |
| `feat/wsp-leaf-counts` | #1316 | `0c4576e2` | 根导入补 5 个 canonical 模块；公共 `addStats` 回退五字段 |
| `feat/wsp-count-accumulator` | #1317 | `d03fddd5` | `mkStatsCounts` / `addStatsCounts` / `eraseCounts` 与计数解释器 |
| `feat/wsp-count-budgeted` | #1319 | `aa1cde49` | 计数版逐节点预算 DFS 与擦除契约 |
| `docs/wsp-guardrails-counts` | #1320 | `a3bff419` | 守卫文档补计数与合并门禁坑 |
| `feat/wsp-count-root-contract` | #1321 | `84cb93fc` | 根计数搜索的统计 / 最优状态契约 |
| `feat/wsp-count-zipper-bridge` | #1327 | `7b955b38` | 计数版根搜索接到 zipper 与 `normalizeNet` |
| `feat/wsp-count-invariant` | #1329 | `e1fdf4b8` | `filtered` / `deduped` 不超过 `scanned` |
| `docs/wsp-handoff-latest` | #1331 | `4023fba2` | 交接、README 定理表、会话索引同步到计数栈 |
| `docs/wsp-branch-map-counts` | #1332 | `a68c1b6f` | 分支地图补 #1313–#1331 计数链 |
| `docs/wsp-handoff-baseline` | #1333 | `332a0a36` | 交接顶部改“代码基线”，避免 main 哈希立刻过期 |
| `feat/wsp-counts-record-eq` | #1335 | `06ff3b58` | 预算计数整记录等于 `searchBestStatsCounts`；`CountsWithinScanned` 提到根预算入口 |
| `docs/wsp-handoff-1335` | #1336 | `52408b81` | 交接、分支地图、会话索引记录 #1335 合并 |
| `feat/wsp-bounded-prune` | #1341 | `347688a8` | 层下界早退（`stats.bounded`）嵌回逐层递归：判定、互斥、精确性（`WSPCanonicalBoundedSearch`） |
| `docs/wsp-record-1341` | #1342 | `860c31ed` | 记录 #1341 合并（handoff、分支地图、会话索引） |
| `feat/wsp-bounded-stats` | #1343 | `8e8958e5` | `stats.bounded` 单列表计数（`WSPCanonicalBoundedStats`） |
| `docs/wsp-record-1343` | #1346 | `56e1244d` | 记录 #1343 合并（handoff、分支地图、会话索引） |
| `feat/wsp-cost-bounded-stats` | #1348 | `7b33846c` | `bounded` 两列表无预算计数（`WSPCanonicalCostBoundedStats`） |
| `feat/wsp-cost-bounded-budget` | #1351 | `1a7368f8` | `bounded` 逐节点预算计数、zipper 实例与 Rust 预算边界对拍；测试拆到 `p4.rs` |
| `feat/wsp-canonical-trace` | #1360 | `84446254` | canonical 搜索逐节点统计 trace；`perm.rs` / `trace.rs` / `p5.rs` 拆分，事件折叠对拍 |
| `feat/wsp-trace-lean-align` | #1364 | `e138c65e` | Rust trace → Lean 机械对拍；`WSPCanonicalTrace` + 生成数据 + `wsp_trace_align.py` |
| `docs/wsp-trace-align-merge` | #1368 | `21546113` | 记录 #25 / #1364 合并，替换文档中的 `MERGEHASH` |
| `feat/wsp-canonical-writeback` | #1369 | `9dd946ff` | 选中 zipper 状态写回完整 `GaugeRule` 列表：`WSPCanonicalWriteback` / `WSPCanonicalWritebackPath` |
| `feat/wsp-writeback-safe` | #1370 | `e9cb3258` | 整条规则表 `Safe` + 前向不变；单条规则折成 Rust `compose_rules` 同形 `Seq` |
| `feat/wsp-rule-fixture` | #1373 | `be724a4a` | Rust 选中规则 fixture：`WSPCanonicalRuleTrace`、`RuleAtom` / `decodeRules` / `sameRule`；`p6.rs` 变异锚点 |
| `feat/wsp-compose-tree` | #1375 | `f3652830` | `compose_rules` 的 `Seq` 树送进 Lean：`fixtureComposedRule` 与 `sameRule` Bool 比较 |
| `feat/wsp-samerule-sound` | #1376 | `9531302d` | `sameRule_eq_true`；组合规则定理升级为 `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)` |
| `feat/wsp-samelayers-sound` | #1377 | `17099a1f` | `sameLayer_eq_true` / `sameLayers_eq_true`；规则作用定理升级为层表结构相等 |
| `feat/wsp-candidate-checked` | #1378 | `4f31fed3` | 候选规则序列逐条通过 `SafeChecked`：换位下标上界减一、`RulesCheckedL`、`candidateRules_checkedL` |
| `feat/wsp-adjacent-cols` | #1381 | `8d4cc09d` | `AdjacentCols` 穿过 `step` / `run`：`RowsPositive` + `adjacentCols_of_stackShaped`、`run_checked`、`selected_writeback_rules_checked` |
| `feat/wsp-compose-rules` | #1383 | `d16c8926` | Rust `compose_rules` 的通用模型：`composeRules_eq_foldSeqRules` 任意规则表相等、`composeRules_concat` 左嵌套、`atomCount` 叶子数、`rulesSafeL_composeRules_safe` |
| `feat/wsp-f32-bits` | #1389 | `ba42bd1a` | `SetScale` / `bias_f32` 的 f32 判定按位模式建模：`isFiniteb` / `checkScale` / `allFinite` + Rust 同表测试 |
| `feat/wsp-residual-gauge` | #1391 | `2567ab4f` | 残差跳连下的 gauge 反例：2 层 1×1 最小网 + Rust `tests/residual_gauge.rs` |
| `fix/wsp-negate-bias-f32` | #1393 | `b20ebb9a` | `NegateRow` 与 `bias_f32` 同号：`WSPNegateBias` + `Layer::negate_row` 一起翻 + `tests/negate_bias.rs` |
| `feat/wsp-patch-undo-multilayer` | #1397 | `c75cf994` | `Patch::diff` 的幅度盲区：`WSPDiffExact` + `Patch::diff_exact`（`resid` / `bias_f32` 两道门）+ `tests/diff_exact.rs` |
| `feat/wsp-bias-f32-bits` | #1398 | `9f701beb` | 幅度按位模式比：`WSPF32Bits` 末节（`writeBias` / `unreachable_of_ne`）+ `same_bits` + `tests/bits_exact.rs` |
| `feat/wsp-mag-clear` | #1405 | `0f77b180` | `diff_exact` 认「目标幅度为空」可达：`mag::reconcile` + `tests/mag_clear.rs`；Lean `feasible_iff_exists` |
| `feat/wsp-undo-exact` | #1408 | `417a9f1bc016418d9a5508517dc89eda6aa5f23f` | `NegateRow` 翻 `bias_f32` 符号位：`WspF32Negate` 的 `flipBias` / `negate_revert`，`WspJournal` 接 `WF32Back.negateRow` |
| `feat/wsp-diff-exact-bias-clear` | #1411 | `4ca89e2a9ff5745a8986ada84a89166f16557fba` | `diff_exact` 的充分方向：`reconcile` 拒绝“已有同层 `SetBias` 却要保住幅度”，拆出 `edit/exact/mag/bits.rs`，Lean 补 `runF32_nil_of_mem_setBias` / `runF32_ne_self_of_setBias` |
| `feat/wsp-diff-exact-soundness` | #1416 | `bbdba7713983c3f1b08ac302afe5e407e414e143` | `diff_exact` 随机对拍：`tests/diff_exact_soundness.rs`（LCG 800 轮，8 字段检查），`scripts/god_object_surface.json` 登记 `Lcg` |
| `feat/wsp-mags-layer` | #1417 | `195f2697adbad621b55fcf2ae8bf668c4fd0dda6` | 幅度的逐层版：`WSPDiffExactLayer`（`EditL` / `Mags` / `stepM` / `runM` / `BiasAt`）与 `runM_untouched` / `cleared_iff` |
| `feat/wsp-layer-projection` | #1421 | `47eaa20a236de7d158a23395244b7d30f168662e` | 两层幅度模型对齐：`stripEdit` / `layerEdits` / `stepM_getElem?` / `runM_getElem?` / `runM_ne_of_biasAt` |
| `feat/wsp-setbias-mag-clear` | #1423 | `7706167e6ae09d58a5207cb9ac2af164fd22d86b` | `writeBias` 模型修正：`set_bias` 无条件清空，参数换成“有没有同层 `SetBias`”，补 `writeBias_clears_same_bits` |
| `feat/wsp-diff-pointwise` | #1428 | `09c9b4a6e082c0b5359e094db53fbdc7222e73d2` | 可达性定理限定到逐点补丁：`Pointwise` / `PointwisePatch`，Rust 锚点 `tests/diff_pointwise.rs` |
| `feat/wsp-diff-feasible` | #1430 | `4ab66322cb977a5afd2638d113b7411ccd4f0007` | `diff_exact` 幅度门双向对齐 `feasible`：`tests/diff_exact_feasible.rs`（300 张随机单层网，Ok ⇔ 每层可行） |
| `feat/wsp-journal-arch` | #1434 | `518cf34b08685322118f07d23902c82b5ce7b6a4` | `Journal` 记 `apply` 架构：`try_undo` 拒绝异架构且不留半改，实现拆到 `edit/journal.rs`，新测 `tests/journal_arch.rs` |
| `feat/wsp-journal-drift` | #1436 | `264be2befd524c6bd40e4f2cb73a29efe05893b0` | `Journal` 记内容校验和：`try_undo` 拒绝漂移（`Error::Audit` + 两端校验和），撤销入口拆到 `edit/journal/checked.rs`，新测 `tests/journal_drift.rs` |
| `feat/wsp-diff-row` | #1439 | `e61e6e8056a7412797b66b2c0dcc4138e15515a5` | 行级编辑的幅度语义：`WSPDiffExactRow`（`stepMag` / `runMag` / `runMag_ne_nil` / `runMag_nil_imp_mem_setBias` 与四条可达性对拍），`lake build` 322 jobs |
| `feat/wsp-diff-row-layer` | #1442 | `3927909a2071a0cd06cb4e8cdbf2ed5511a50744` | 行级编辑的逐层语义：`WSPDiffExactRowLayer`（`stepRL` / `runRL` / `runRL_getElem?` / `runRL_nil_imp_mem_setBias` / `runRL_ne_nil`），`lake build` 324 jobs |
| `feat/wsp-diff-row-search` | #1451 | `56c6816d66fb36640d193df4902b68f0bd015e2f` | `diff_exact` 行级 gauge 搜索：`edit/exact/rows.rs`（`row_matches` / `gauge_ops` / `align`），新测 `tests/diff_exact_rows.rs` / `tests/diff_exact_rows_mag.rs` |
| `feat/wsp-gauge-scale-check` | #1459 | `c518f30bb952c675e03e7d8f82c5bb374cee0617` | `setScale` 位模式门接上 `SafeChecked`：`WSPGaugeScaleCheck`（`ScaleGate` / `scaleGate_bits_iff` / `scaleGate_safeChecked` / `safeChecked_scaleGate`），Rust 锚点 `tests/gauge_scale_check.rs`，`lake build` 326 jobs |
| `feat/wsp-resid-gauge-guard` | #1463 | `611c99310da25c2124107b2faa5e12b657f6198b` | 结构 gauge 规则拒绝残差层：`gauge/resid.rs`（`plain_layer`，由 `next_layer` 统一调用），新测 `tests/resid_gauge.rs`（2×2 反例 + 两种拒绝 + scale 放行），无 Lean 改动 |
| `feat/wsp-skip-2x2` | #1467 | `4040f41f8949f1bfdebc3934a3bd0a18efd2d88f` | 2×2 残差层 gauge 反例：`WSPSkip` 新增 `resid2x2` / `resid2x2Neg` / `plain2x2` / `plain2x2Neg` / `twoLayer2x2` 与三条 `decide` 定理，数值对齐 `tests/resid_gauge.rs` |
| `feat/wsp-skip-checked` | #1470 | `d024ae1a421abff7250abd32af528fe74772ea5e` | 跳连长度检查进 Lean：`skipChecked` / `skipChecked_none_iff` / `skipChecked_some_iff` / `skipChecked_length` 与 `SkipLayer.actChecked`，对齐 `residual::skip` 的 `Error::Shape` 分支 |
| `feat/wsp-decode-scale-pos` | #1474 | `de35f32d6840dd7b0661d196358cc391377b4ca9` | `setScale` 位模式解码到有理数：`WSPGaugeScaleCheck` 新增 `decode` / `decode_pos` 与 `expNat` / `mantNat`，`WSPF32Bits.mantField_ne_zero_of_zero`，去掉 `scaleGate_safeChecked` 的 `toRat` 正性假设，补 `decode_*` 具体值锚点 |
| `fix/wsp-decode-sign` | #1480 | `af34deab35b684359ea802cbfa68bf7993cec1c9` | `decode` 补上符号位：拆出 `magnitude` 并按 `F32Bits.negative` 取正负，新增 `magnitude_nonneg` / `magnitude_pos_of_checkScale` / `decode_pos_iff`；`safeChecked_scaleGate` 去掉额外假设并合成 `scaleGate_iff_safeChecked`，值层反向改为 `safeChecked_scaleGate_value`，补 `decode_negZero` / `decode_negNan` / `decode_negOne` / `decode_negHalf` |
| `feat/wsp-edit-plan` | #1487 | `c458296e8d3e052fb81a3e91e0f068f91b6d2f71` | 权重空间编辑计划：新模块 `trit-wspace/src/plan/`（`gauge` 有符号置换对齐、`row` 行级 margin 求解、`lift` 隐藏层回推、`mod` 计划与证书复核），新测 `tests/plan_edit.rs`；无 Lean 改动 |
| `feat/wsp-plan-diagnostics` | #1492 | `75b0d96a813a4c52d5ad5d649abd6d61fcaa75fd` | 编辑计划失败诊断与小网穷举对拍：修复残差 `target_clauses` 不可达组合、新增 `plan_edits_detailed` / `PlanOutcome` / `PlanFailure` / `PlanFailureReason`、拆出 `plan/types.rs` 与 `plan/candidates.rs`，新测 `tests/plan_diagnostics.rs`；无 Lean 改动 |
| `feat/wsp-plan-verify` | #1494 | `eebbd94eec4c7c3cdbf662990e0b4cd9f8b10559` | 编辑计划验证器的 Lean 小内核 `WSPPlanVerify`：建模残差前向、行见证、步骤 / 事务补丁与 `verifyPlan`；证 `verifyPlan_sound` / `verifyPlan_oracle_exact` / `verifyPlan_row_checks_sound` 等；四条 `by decide` 夹具；未改 Rust，`plan/**` 仍在 pending |
| `feat/wsp-plan-vectors` | #1499 | `3255b8c3842f697f2f8f02c9b3cffdb45de7bbd6` | 编辑计划验证器 `verify_plan` 的 Rust↔Lean 向量对拍：`lean_vectors/plan.rs` 生成 17 个 `PlanCase`（9 接受 / 8 拒绝），`WspVectors` 的 `plan_verify_agree` 逐例 `decide`；`plan/mod.rs` 进证明域，`plan/{candidates,gauge,lift,row,types}.rs` 留 pending |
| `feat/wsp-plan-gauge` | #1504 | `34d19901791b1418c4ce0b8b9ba957dca858949a` | 编辑计划 gauge 对齐的 Lean 模型与向量对拍：`WSPPlanGauge` 建模 `SPerm` / `transformLayer` / `rowMatches` / 贪心 `matchRows` / 残差耦合与输出层约束的 `alignGauge` 并证 `alignGauge_sound`；`lean_vectors/gauge.rs` 生成 10 个 `GaugeCase`（5 接受 / 5 拒绝），`gauge_align_agree` 逐例 `decide`；`plan/gauge.rs` 进证明域，`plan/{candidates,lift,row,types}.rs` 留 pending |
| `feat/wsp-plan-row` | #1513 | `34154ed4380633cc4d259f70d2aa6667432c1404` | 编辑计划行约束与求解器参照：`WSPPlanRow` 建模 `targetClauses` / `clausesHold` / `rowResult` / `maxGain` / `feasibleWithin` / `minimalChanges`，证 `targetClauses_iff` / `maxGain_ge_gain` / `feasibleWithin_empty`；`lean_vectors/row.rs` 生成 4 个探针与 7 个求解用例，`row_probe_agree` / `row_solve_agree` 逐例 `decide`；`plan/row.rs` 进证明域，`plan/{candidates,lift,types}.rs` 留 pending |
| `feat/wsp-plan-lift` | #1519 | `92f10e8032b7dbf4b488a59b5d4c5b806c83c35d` | 编辑计划 `plan::lift` 部分模型：`WSPPlanLift` 建模 `makeStep` / `finishPlan` / `planEditsResult` / `outputConstraints`，证 `makeStep_some_sound` / `makeStep_checks_length` / `finishPlan_solved_verify` / `planEditsResult_verify` / `outputConstraints_hit`；`lean_vectors/lift.rs` 生成 4 个成功与 1 个失败用例并提取 `makeStep` 对拍，`lift_*_agree` 逐例 `decide`；`plan/lift.rs` 因隐藏搜索语义继续留在 pending |

进行中：`feat/wsp-plan-lift-search`（基于 `2222181f`，本轮完成 `plan::row` 内部搜索状态机 / 节点计数 / `BudgetExhausted` 与 `plan::lift` 完整搜索语义、隐藏候选生成 / 排序 / 截断、失败分类，`plan/` 目录全部移出 `.github/lean-pending.txt`；待建 PR）。

这些分支的远端 ref 已随 PR 合并删除；本地工作树不再保留同名分支，合并提交可直接从 `main` 追溯。

## 当前克隆：保留

| 分支 | 原因 |
|---|---|
| `feat/direct-v0-deref` | PR #1198 已 squash 合并为 `c5c52632`，远端分支已删；本地保留仅作历史 |
| `feat/wsp-formalization` | PR #1311 已合并（`6e62b101`），head `e154842b`，见上节 |
| `agent/10-hmac-canonical` | PR #804 CLOSED，未合并，有 10 个独有提交；不是 WSP 主线，保留待人工判断 |
| `chore/backend-build-clean` | PR #1024 MERGED，但不是 WSP 线，且有 worktree；本次不动 |

## `<path>`：已归档并删除

| 分支 | PR | tip | 说明 |
|---|---|---|---|
| `docs/wsp4-rans-negative` | #444 | `e000ab57` | rANS 负结果 |
| `feat/trit-wspace-m2` | #322 | `ec415089` | 已对齐旧 main，0 独有提交 |
| `feat/wsp-model-pack` | #485 | `c189bc27` | WSPM 容器 |
| `feat/wspace-ties-trim` | #463 | `0291ba34` | task-merge --trim |

## `<path>`：保留

| 分支 | ahead / behind | 原因 |
|---|---|---|
| `bak/trit-wspace-m2-20261206` | 14 / 646 | 备份分支，保留 |
| `feat/trit-wspace-m3` | 13 / 646 | 无 PR，有 13 个独有提交，保留 |
| `feat/wspace-dim-sweep` | 139 / 506 | PR #483 CLOSED，未合并，保留 |
| `fix/wspace-dim-sweep-ci` | 109 / 506 | 无 PR，有独有提交，保留 |

## 远端分支

`git remote prune origin` 只清掉了已不存在的 `origin/ci/miri-pool`。WSP 增量 #1313–#1393 的远端分支已随 PR 合并删除。以下远端 WSP 分支仍在，本次没有删除：

- `origin/agent/10-hmac-canonical`
- `origin/feat/trit-wspace-m3`
- `origin/feat/wspace-dim-sweep`
- `origin/fix/wspace-dim-sweep-ci`

如果要删远端，建议先确认这些分支没有其他协作者或 PR 依赖，再单独执行；不要和本地清理混在一起。

## 以后怎么处理

1. PR MERGED 后：先 `git update-ref refs/archive/wsp/<branch> <tip>`，再删本地分支。
2. 合并前先看 worktree：`git worktree list`，有脏文件就不动。
3. squash merge 的分支不能用 `git branch -d` 判断，必须看 PR 状态；`git branch -D` 前先写 archive ref。
4. 无 PR / CLOSED / 有独有提交的分支默认保留；要归档就移到 `refs/archive/wsp/`，不要直接删。
5. 远端分支单独决策，不跟本地清理一起做。
