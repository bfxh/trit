# WSP 形式化交接（2026-12-13）

给下一个会话用的总入口。先读这一份，再按需跳到 `docs/research/WSP-INTERNAL-LOGIC.md`、`WSP-INTERNAL-LOGIC-RESULTS.md` 和 `WSP-FORMALIZATION-GUARDRAILS.md`。

## 0. 一分钟交接

- 代码基线：`953feb75`（PR #1605，`repair` softplus 去 libm、`net/**` / `repair/**` 全路径 Lean 覆盖与第六轮红队 R29）；更早 `92f10e80`（PR #1519，编辑计划 `plan::lift` 的部分 Lean 模型与向量对拍）；此前 `34154ed4`（PR #1513，`plan::row` 的约束 / 剪枝界 / 穷举参照模型与向量对拍）；此前 `34d19901`（PR #1504，编辑计划 gauge 对齐的 Lean 模型与 Rust↔Lean 向量对拍）；此前 `3255b8c3`（PR #1499，编辑计划验证器 `verify_plan` 的 Rust↔Lean 向量对拍）；此前 `eebbd94e`（PR #1494，编辑计划验证器的 Lean 小内核 `WSPPlanVerify`）；此前 `75b0d96a`（PR #1492，编辑计划失败诊断 + 小网穷举对拍 + 残差层不可达目标约束修复）；此前 `c458296e`（PR #1487，proof-carrying edit plan：`trit_wspace::plan` 的 gauge 对齐、行级 margin 求解、隐藏层回推与证书复核）；此前 `ba42bd1a`（PR #1389，`SetScale` / `bias_f32` 的 f32 判定按位模式建模）、`d16c8926`（PR #1383，`compose_rules` 通用模型：与 `foldSeqRules` 在任意规则表上相等、左嵌套、叶子数）；再前 `8d4cc09d`（PR #1381，`AdjacentCols` 穿过 zipper 的 `step` / `run`，选中规则表逐条 `SafeChecked`）；再前 `4f31fed3`（PR #1378，候选规则序列逐条通过 `SafeChecked`）；再前 `17099a1f`（PR #1377，`sameLayer` / `sameLayers` 可靠性 + 规则作用层表结构相等）；`9531302d`（PR #1376，`sameRule` 可靠性 + 组合规则结构相等）；`f3652830`（PR #1375，`compose_rules` `Seq` 树 fixture）；`be724a4a`（PR #1373，Rust 选中规则 fixture）；`e9cb3258`（PR #1370，`#27` 选中写回规则表整体 `Safe` + 单条 `Seq` 前向不变）；更早 `9dd946ff`（PR #1369，`#26` 选中状态写回完整 `GaugeRule` 列表）；再前 `21546113`（PR #1368，docs，记录 `#25`）；`e138c65e`（PR #1364，`#25` canonical trace → Lean 机械对拍）；`259c5f75`（PR #1365，帧认证换 RustCrypto，非 WSP）；`84446254`（PR #1360，`#24` canonical 搜索逐节点统计 trace）；`1a7368f8`（PR #1351，`#23` `bounded` 逐节点预算计数 + zipper 实例 / `WSPCanonicalCostBoundedStats`）；`7b33846c`（PR #1348，`#22` 两列表无预算计数）。文档同步 #1331 / #1332 / #1333 / #1335 收尾 / #1336 / #1342 / #1346 / #1349 / #1368 已合入；后续 WSP 开发从最新 `main` 起分支。
- 已合并的相关增量：PR #1311（形式化栈，`6e62b101`）、#1313（文档状态）、#1315（`SearchStats` 计数初版）、#1316（根导入补齐 + 回退公共 `addStats`，`0c4576e2`）、#1317（计数累加器 / 解释器，`d03fddd5`）、#1319（计数版预算 DFS，`aa1cde49`）、#1320（守卫文档）、#1321（根计数契约，`84cb93fc`）、#1327（计数版接到 zipper / `normalizeNet`，`7b955b38`）、#1329（计数不超扫描，`e1fdf4b8`）、#1331（交接 / README 同步，`4023fba2`）、#1332（分支地图补计数线，`a68c1b6f`）、#1333（交接顶部改为代码基线，`332a0a36`）、#1334（`trit-pool` 锁外收尾，`f2ce946c`，非 WSP）、#1335（计数整记录等式 + 根 `CountsWithinScanned`，`06ff3b58`）、#1336（交接 / 分支地图 / 会话索引收尾，`52408b81`）、#1341（层下界早退 `WSPCanonicalBoundedSearch`，`347688a8`）、#1342（记录 #1341 合并，`860c31ed`）、#1343（`bounded` 单列表计数，`8e8958e5`）、#1346（记录 #1343 合并，`56e1244d`）、#1348（`bounded` 两列表无预算计数，`WSPCanonicalCostBoundedStats`，`7b33846c`）、#1351（`bounded` 逐节点预算计数 + zipper 实例，`1a7368f8`）、#1360（canonical 搜索逐节点统计 trace，`84446254`）、#1364（trace → Lean 机械对拍，`e138c65e`）、#1365（帧认证换 RustCrypto / PSK 下限，非 WSP）、#1368（docs，记录 #25，`21546113`）、#1369（选中状态写回完整 `GaugeRule` 列表，`9dd946ff`）、#1370（整条规则表 / 单条 `Seq` 的 `Safe` 与前向不变，`e9cb3258`）、#1373（Rust 选中规则 fixture + 变异锚点，`be724a4a`）、#1375（`compose_rules` 的 `Seq` 树送进 Lean，`f3652830`）、#1376（`sameRule` 可靠性 + 组合规则结构相等，`9531302d`）、#1377（`sameLayer` / `sameLayers` 可靠性 + 规则作用层表相等，`17099a1f`）、#1378（候选规则序列逐条通过 `SafeChecked`，`4f31fed3`）、#1381（`AdjacentCols` 穿过 `step` / `run` + 选中规则表逐条 `SafeChecked`，`8d4cc09d`）、#1379（PSK 可轮换，非 WSP）、#1383（`compose_rules` 通用模型，`d16c8926`）、#1384（guardrails 去掉盘符路径，`24eb1916`）、#1387 / #1388（慢哈希审计、KeyRing 供应链，均非 WSP）、#1389（f32 判定按位模式建模，`ba42bd1a`）、#1494（编辑计划验证器 Lean 小内核 `WSPPlanVerify`，`eebbd94e`）、#1499（编辑计划验证器 `verify_plan` 向量对拍，`3255b8c3`）、#1504（编辑计划 gauge 对齐的 Lean 模型与向量对拍，`34d19901`）、#1513（`plan::row` 约束与参照求解模型 / 向量对拍，`34154ed4`）、#1519（`plan::lift` 部分模型与向量对拍，`92f10e80`）。
- 主线任务 `#10`：预算成功 ⇒ `normalizeNet` first-min 选中网已接；计数版也接到同一选中状态；`GaugeRule` 列表写回、整条 `RulesSafeL`、折成 Rust `compose_rules` 同形单条 `Seq` 的 `Safe` 与前向不变均已证（PR #1369 / #1370）。跨语言侧已把 Rust 实际选中的规则表、`compose_rules` 的 `Seq` 树与层表写进 fixture，并证 `sameRule` / `sameLayers` 的 Bool 比较可靠、候选规则序列逐条通过 `SafeChecked`、这条 `SafeChecked` 已沿整条 zipper 路径提升到 first-min 选中状态（PR #1373 / #1375 / #1376 / #1377 / #1378 / #1381）；`compose_rules` 的“空表 → `Nop`、否则首元素作种子左折叠 `Seq`”已在 Lean 里建成 `composeFrom` / `composeRules`，并证与 `foldSeqRules` 在任意规则表上结构相等、表尾追加即外层套 `seq`、原子表叶子数等于原子数（PR #1383）；`setScale` 与 `bias_f32` 的 f32 判定已按 `UInt32` 位模式建模（`isFiniteb` / `checkScale` / `allFinite`），与 Rust 判定用同一张位模式表对齐，另有 1024 条指数域样本与约 1.5k 条正负样本的 Rust 抽样核对（PR #1389）。上述历史边界已由后续 PR 闭合：`SetScale` / `bias_f32` 位模式（#35/#39）、`Patch` 事务（`WspJournal`）、`net.rs` f32 读写层（#78）与 `net/**` / `repair/**` 剩余路径（#82）、softplus 去 libm 多项式（#85）均已落地；当前 `.github/lean-pending.txt` 为空清单，`.github/lean-scope.txt` 覆盖全部 WSP 路径。
- 子任务 `#13` / `#14`–`#66` / `#70`：预算双向契约、计数累加器、计数版预算 DFS、根计数契约、zipper 桥接、计数不超扫描、预算计数整记录等式、层下界早退精确性、`bounded` 单列表 / 两列表计数、`bounded` 逐节点预算计数与 zipper 实例、canonical 逐节点统计 trace、trace → Lean 机械对拍、选中规则表写回、整条 / 单条规则 `Safe` 与前向不变、Rust 选中规则 fixture、`compose_rules` `Seq` 树、`sameRule` / `sameLayers` 可靠性、候选规则 `SafeChecked`、`AdjacentCols` 与整条路径的 `RulesCheckedL`、`compose_rules` 通用等价、f32 判定位模式层、残差跳连的 gauge 反例、`NegateRow` 与 `bias_f32` 同号、`Patch::diff` 的幅度盲区、`bias_f32` 位模式比较、`diff_exact` 的幅度清空可达性、`NegateRow` 的 `bias_f32` 符号位写回（`WspF32Negate`）、`diff_exact` 对“已带 `SetBias` 却要保住幅度”的拒绝、幅度的逐层模型（`WSPDiffExactLayer`）、`diff_exact` 的随机对拍、两层幅度模型之间的投影定理、`writeBias` 的无条件清空修正、可达性定理的逐点范围、`diff_exact` 幅度门的双向对齐与行级编辑的幅度语义（`WSPDiffExactRow`）与行级编辑的逐层语义（`WSPDiffExactRowLayer`）与 `diff_exact` 的行级 gauge 搜索（Rust 锚点）与 `setScale` 位模式门（`WSPGaugeScaleCheck`）与残差层的结构 gauge 守卫（Rust 锚点）、2×2 残差层 gauge 反例（`WSPSkip`）、跳连长度检查（`skipChecked`）、`setScale` 位模式解码正性（`decode` / `decode_pos`）、`setScale` 位模式解码补符号位与双向等价（`decode` / `decode_pos_iff`）、权重空间编辑计划（`trit_wspace::plan`，Rust 锚点）、编辑计划失败诊断与小网穷举对拍、残差层不可达目标约束修复（Rust 锚点）、编辑计划验证器 Lean 小内核（`WSPPlanVerify`）、编辑计划验证器的 Rust↔Lean 向量对拍（17 个 `PlanCase`）、编辑计划 gauge 对齐的 Lean 模型与向量对拍（`WSPPlanGauge` / 10 个 `GaugeCase`）、编辑计划 `plan::row` 的约束转换 / `max_gain` 界 / 穷举参照模型与向量对拍（`WSPPlanRow` / `RowProbe` + `RowSolve`）、编辑计划 `plan::lift` 的部分模型与向量对拍（`WSPPlanLift`：`make_step` / 独立复核门 / 输出层约束装配）、`search` 循环体语句级顺序与 `SafeChecked` 局部形状 / 残差掩码（`WSPCanonicalSearchLoop` / `SafeCheckedPlain`，#70）均已闭合；编辑计划 `plan/{candidates,lift,types}.rs` 的隐藏搜索 / 类型模型与 `net/**`、`repair/**` 全路径后续也已补齐（#78–#85），`lean-pending.txt` 现为空；默认 `searchBestBoundedCost` 仍返回计数 0，真实计数走 `searchBestBoundedCostCounts` / `searchBestBoundedCostCountsLayer`（`WSP-ISSUE-0007` 已 mitigated）。
- `bounded`：剪枝判定（`WSPCanonicalBoundedSearch`，`347688a8`）与单列表计数（`WSPCanonicalBoundedStats`，PR #1343，`8e8958e5`）已闭合，`bounded` 字段进 `SearchStats`、`bounded ≤ pruned` 已证；两列表无预算版（PR #1348）与逐节点预算版 / zipper 实例（PR #1351，`1a7368f8`）已接；Rust 侧逐节点 trace（PR #1360，`84446254`）把 Visit / 两类早退 / Leaf / Expand / Branch / Close 折叠回 `nodes` / `pruned` / `bounded` / `filtered` / `deduped` / `scanned`；跨语言机械对拍由 `WSPCanonicalTrace` 接上（PR #1364，`e138c65e`），`scripts/wsp_trace_align.py` 在 CI 逐字比对生成文件。
- 全量 `lake build`：Windows 通过（含 `SyncMerge`、`WSPPlanVerify`、`WSPPlanGauge`、`WSPPlanRow`、`WSPPlanLift`、`PlanCase` / `GaugeCase` / `PlanRow` / `PlanLift` 向量与根导入），`sorry` / `admit` 为 0；Linux 由 PR CI 复核。`lean_axioms` 0 sorry / 0 axiom、`native_decide` 22/22。
- `feat/wsp-formalization` 保留为历史分支；本地工作树干净。

## 1. WSP 是什么

WSP（weight-space programming）在 `bfxh/trit` 里指 `crates/trit-wspace`：不训练、直接改三值网络权重，并保证改动有语义契约。形式化分两条线：

1. **结构规则 / 规范化线**：gauge 自由度（隐藏单元置换、行取反、正 scale）、`Patch` 事务、`canonicalize` 逐层过滤 + `seen` 去重 + first-min 选中。当前 `#10` / `#13` 在这条线上。
2. **逻辑编译线**：三值前馈网与 DFA 的 L-C / L-D 对应，`compileCell` / `runCellAccept` / 任意 DFA 的二值输入桥。这条线已有独立成果，不是当前预算搜索的阻塞点。

## 2. 仓库入口

| 路径 | 作用 |
|---|---|
| `lean/TritFormal/WSP*.lean` | 60+ 个 WSP Lean 模块，根导入在 `lean/TritFormal.lean` |
| `crates/trit-wspace/src/gauge/canonical.rs` | Rust `canonicalize` 真实控制流与 `SearchStats` |
| `crates/trit-wspace/src/gauge.rs` | `GaugeRule` 解析 / 检查 / 应用 |
| `crates/trit-wspace/src/plan/` | 权重空间编辑计划：`gauge.rs` 有符号置换对齐、`row.rs` 行级 margin 求解、`lift.rs` 隐藏层回推、`mod.rs` 计划与证书复核；`mod.rs`、`gauge.rs`、`row.rs`、`lift.rs`、`candidates.rs`、`types.rs` 均已建模并接入 `PlanCase` / `GaugeCase` / `RowProbe` / `RowSolve` / `Lift` 等向量对拍，全部纳入 `.github/lean-scope.txt`，不再登记 pending |
| `docs/research/WSP-INTERNAL-LOGIC.md` | 内部逻辑与形式化设计 |
| `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md` | 逐轮结果、边界、负结果 |
| `docs/research/WSP-FORMALIZATION-GUARDRAILS.md` | 问题登记、已知坑、绕过模式 |
| `docs/research/wsp-issues.jsonl` | 追加式机器日志 |
| `lean/README.md` | 定理表、公理面、未证栏 |

常用命令（Windows 客户端，PowerShell 7）：

```powershell
cd <repo>\lean
lake build
lake env lean ProbeX.lean   # 临时 #print axioms 探针
cd <repo>
cargo test -p trit-wspace gauge::canonical
git status --short
```

## 3. 形式化分层地图

### 3.1 语义与编辑底座

- `WSP.lean`：带符号三值、`sign_of`、`Layer.act`、`scale` 不进行为路径、XOR 夹具。
- `WSPGauge.lean`：相邻隐藏单元换位、下一层列同步置换、前向逐位不变、对合。
- `WSPSkip.lean` / `WSPSkipVectors.lean`：残差跳连语义与 9 条 `by decide` 向量。
- `WSPPatchTx.lean` / `WSPPatchDsl.lean` / `WSPDiff.lean` / `WSPAudit.lean` / `WSPChecksum.lean`：事务、补丁、差分、审计链、校验和。
- `WSPWire.lean` / `WSPPack.lean`：WSP1/WSP2 线格式与打包。

### 3.2 Gauge 规则与规范形

- `WSPGaugeRule*.lean`：`GaugeRule` 的 `Safe`、`seq`、前向保持、应用算法。
- `WSPGaugeRow*.lean` / `WSPGaugePerm.lean` / `WSPGaugeNeg.lean` / `WSPGaugeDsl.lean`：行排序、置换、取反、规则 DSL。
- `WSPGaugeIndex.lean` / `WSPGaugeScan.lean` / `WSPGaugePrefilter.lean` / `WSPGaugeFilterScan.lean` / `WSPGaugeInlineScan.lean`：候选生成、过滤、扫描。
- `WSPGaugeFullKey*.lean` / `WSPGaugeRowTable.lean` / `WSPGaugeCandidate.lean` / `WSPGaugeChoice.lean`：全键、行表、候选与选择。

### 3.3 Canonical 搜索（当前主线）

按依赖从下到上：

| 模块 | 作用 |
|---|---|
| `WSPCanonicalKey.lean` / `WSPCanonicalPrefix.lean` | 键拼接、前缀比较、精确前缀剪枝 |
| `WSPCanonicalBestSearch.lean` / `WSPCanonicalPrunedSearch.lean` | first-min `best` 折叠、`SearchStats`、精确前缀剪枝 DFS |
| `WSPCanonicalStatePath.lean` / `WSPCanonicalStateSearch.lean` | 状态路径、层内计数、`scannedTotal_eq_sum`、过滤去重全树模型 |
| `WSPCanonicalSearch.lean` / `WSPCanonicalLayerSearch.lean` | 层表搜索与全局最小路径 |
| `WSPCanonicalNetKey.lean` / `WSPCanonicalNetZipper.lean` | 整网键与 zipper 状态 |
| `WSPCanonicalNormalizeSearch.lean` | `normalizeNet`、栈形输入、`searchBest_normalizeNet_state_eq_selected` |
| `WSPCanonicalDedupSearch.lean` | `dedupStatePathsFrom`、`seen` 去重、`zipperKept` 前身 |
| `WSPCanonicalFuelSearch.lean` | 单列表 fuel 搜索、预算与失败侧契约 |
| `WSPCanonicalBudgetPair.lean` / `WSPCanonicalCostTree.lean` | 双预算 `CostTree`、`walk` 成功 / 失败契约 |
| `WSPCanonicalCostSearch.lean` | 两列表逐节点预算解释器：`all` 扣扫描、`kept` 递归 |
| `WSPCanonicalCostZipper.lean` | 实例化到真实 zipper：`zipperKept`、`normalizeNet` 选中状态 |

### 3.4 逻辑编译线

- `WSPLogic.lean` / `WSPLogicXor.lean`：两层夹具、XOR / parity、hidden→state、干预。
- `WSPLogicCell*.lean` / `WSPLogicCompile*.lean`：单元编译、任意 DFA 接受桥、读回 / 抽取。
- `WSPLogicCellAny.lean`：`runCellAccept_any_binary` 等任意 DFA 二值输入结果。

### 3.5 修复 / 重构 / 验证

- `WSPRepair.lean` / `WSPRefactor.lean` / `WSPVerify.lean`：修复、合并 / 分片重构、固定宽度验证。

### 3.6 权重空间编辑计划（Rust 锚点）

- `crates/trit-wspace/src/plan/gauge.rs`：`SignedPerm` / `GaugeAlignment` / `align_gauge`，普通层有符号置换匹配、残差层 `Q_l = Q_{l-1}` 耦合、输出层 `Q = I`；Lean 模型见 §4.11。
- `crates/trit-wspace/src/plan/row.rs`：`RowConstraint` / `solve_row`，普通与残差层的行 margin 约束化为整数线性不等式，迭代加深最小三值改动并返回 `RowCheck`；Lean 模型见 §4.12。
- `crates/trit-wspace/src/plan/lift.rs` / `mod.rs`：`plan_edits` 输出层求解失败时在预算内回推隐藏行；`EditPlan` 带事务性 `Patch`，`verify_plan` 只用整数算术复核证书；`plan_edits_detailed` 在失败时返回 `PlanOutcome::Failed(PlanFailure)` 诊断；`lift.rs` 的部分 Lean 模型见 §4.13。
- `crates/trit-wspace/src/plan/types.rs` / `candidates.rs`：公共计划 / 诊断类型与隐藏候选生成拆出，保持模块预算；`tests/plan_diagnostics.rs` 做小网穷举对拍与失败分类回归。
- 验证器小内核见 `lean/TritFormal/WSPPlanVerify.lean`（§4.9，PR #1494）；PR #1499 已把 `plan/mod.rs`（仅 `compile_patch` / `verify_plan`）接入 `scripts/wsp_lean_align.py` 的 17 个 `PlanCase` 向量对拍（§4.10），并移出 `.github/lean-pending.txt`；PR #1504 把 `plan/gauge.rs` 的 `align_gauge` 建模为 `WSPPlanGauge.alignGauge` 并接入 10 个 `GaugeCase` 向量对拍（§4.11），`gauge.rs` 移出 pending；PR #1513 把 `plan/row.rs` 的约束转换 / `max_gain` 界 / 穷举参照建模为 `WSPPlanRow` 并接入 `RowProbe` / `RowSolve` 向量对拍（§4.12），`row.rs` 移出 pending；PR #1519 给 `plan/lift.rs` 补上 `WSPPlanLift` 部分模型与 `Lift` 向量对拍（§4.13）；后续 PR 已把 `plan/{candidates,lift,types}.rs` 的剩余搜索与类型语义补齐并移出 pending，现全部纳入 `.github/lean-scope.txt`。

## 4. 当前已闭合的关键结果

### 4.1 预算搜索双向契约

`WSPCanonicalCostSearch.lean`：

- `searchBestCost_some_stats`：成功时统计量与 `searchBestStatsCost` 完全相同。
- `searchBestCost_some_used` / `some_stats_used`：成功时剩余预算 = 初始预算 + 已消耗统计。
- `searchBestCost_mono`：两条 cap 只增不减时成功结果与剩余预算不变。
- `searchBestCost_some_of_within`：预算覆盖统计量 ⇒ 必成功。
- `searchBestCost_some_le_caps`：成功 ⇒ 已用预算不超上限。
- `searchBestBoundedCost_some_iff_within`：根调用成功 ⇔ `stats.nodes ≤ nodes ∧ stats.scanned ≤ scans`。
- `searchBestBoundedCost_none_iff_not_within`：失败 ⇔ 至少一条预算不足。
- `searchBestBoundedCost_some_best`：根成功时 `st.best = searchBest kept finish n s`。

### 4.2 落到真实 zipper 与 `normalizeNet`

`WSPCanonicalCostZipper.lean`：

- `zipperKept s = dedupBranches zipperFullKey (minBranches layerZipperStep s)`。
- `statePathsFrom_zipperKept_eq_dedupStatePathsFrom`：去重树路径表逐项相等。
- `searchBest_zipperKept_state_eq_searchBest`：去重树选中状态 = 原始搜索选中状态。
- `searchBest_zipperKept_some_of_live`：从 `Live layerZipperStep` 推出搜索成功，不需要显式存在性前提。
- `searchBestBoundedCost_zipper_some_state_eq_searchBest`：预算成功返回的状态等于原始 `searchBest` 选中状态。
- `searchBestBoundedCost_normalizeNet_some_state_eq_selected`：预算成功返回的 `best` 具体 `(pre, cur)` 落到 `normalizeNet L` 的 first-min 选中网。
- `searchBestBoundedCostCountsLayer_zipper_some_stats`：层下界预算计数版在 zipper 根上成功时，整条 `SearchStats`（含 `bounded`）等于无预算层下界折叠。
- `searchBestBoundedCostCountsLayer_zipper_some_state_eq_searchBest`：层下界预算计数版成功时，选中状态等于原 `searchBest layerZipperStep`；证明经 `searchBestStatsCountsLayer_best_eq` 与带 `ZipperInv` 不变量的 `searchBestLayerKept_nil_eq_searchBest_of_inv`。
- `searchBestBoundedCostCountsLayer_normalizeNet_some_state_eq_selected`：在栈形输入上落到 `normalizeNet L` 的 first-min 选中网。

公理面：上述 `normalizeNet` 端到端定理为 `[propext, Classical.choice, Quot.sound]`；`Classical.choice` 来自存在性结论，属于允许的覆盖性证明。其余关键定理通常只含 `[propext, Quot.sound]`。

### 4.3 计数层已铺好的底座

- `SearchStats` 已加入 `filtered` / `deduped` 字段，默认 0。
- 公共 `mkStats` / `addStats` 保持五字段，旧证明不用逐点改；计数走 `mkStatsCounts` / `addStatsCounts` / `eraseCounts`。
- `searchBestStatsCounts`：计数感知解释器，展开节点填 `filtered = |all| - |mid|`、`deduped = |mid| - |kept|`。
- `eraseCounts_searchBestStatsCounts`：擦掉计数后与原 `searchBestStatsCost` 完全一致。
- `searchBestCostCounts` / `searchBestBoundedCostCounts`：计数版逐节点预算 DFS 与根调用；`eraseResult_searchBestCostCounts` 证明擦掉计数后统计量、剩余预算、成功/失败行为与原 `searchBestCost` 一致。
- `searchBestBoundedCostCounts_some_stats` / `_some_best`：根计数成功的统计投影与选中状态契约。
- `searchBestCostCounts_some_stats`：预算成功返回的整条 `SearchStats`（含 `filtered` / `deduped`）等于无预算 `searchBestStatsCounts`，不再只是擦除计数后相等。
- `searchBestBoundedCostCounts_some_statsCounts`：根计数搜索成功时整记录相等；`searchBestBoundedCostCounts_some_countsWithin` 把 `CountsWithinScanned` 从无预算解释器提到根预算入口。
- `searchBestBoundedCostCounts_zipper_some_statsCounts` / `..._zipper_some_countsWithin`：上述两条在 `layerZipperStep` / `minBranches` / `zipperKept` 实例上的版本。
- `searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer`：`bounded` 层下界分支接进两列表逐节点预算 DFS；层下界早退只扣 1 个节点、不扣扫描，展开节点才扣 `(all s).length`。
- `searchBestCostCountsLayer_some_stats`：预算成功返回的整条统计（含 `bounded`）等于无预算 `searchBestStatsCountsLayer`。
- `searchBestCostCountsLayer_some_used`：成功时剩余节点/扫描预算 = 初始预算 + 已消耗统计；层下界早退贡献 `nodes = 1`、`scanned = 0`。
- `searchBestBoundedCostCountsLayer_some_stats`：根预算入口成功时整记录统计等于无预算层下界折叠。
- `searchBestLayerKept_eq_mergeBest_of_inv` / `..._nil_eq_searchBest_of_inv`：带状态不变式 `P` 的层下界精确性，zipper 用 `P = ZipperInv` 实例化。
- `searchBestBoundedCostCounts_zipper_some_state_eq_searchBest` / `..._normalizeNet_some_state_eq_selected`：计数版接到真实 zipper 与 `normalizeNet` 选中网。
- `CountsWithinScanned` / `searchBestStatsCounts_countsWithin` / `searchBestStatsCounts_zipper_countsWithin`：`filtered ≤ scanned` 且 `deduped ≤ scanned`，并在 zipper 实例上成立。
- `scannedTotal_eq_sum`：整棵过滤搜索树 `扫描 = 过滤 + 去重 + 展开`。
- `filtered_add_deduped_le_scannedTotal`：`过滤 + 去重 ≤ 扫描`。

### 4.4 层下界早退（`stats.bounded`）的底座

`WSPCanonicalBoundedSearch.lean`（新文件，只依赖 `WSPCanonicalPrunedSearch`；已随 PR #1341 合入 `347688a8`）：

- `incumbentLayer pre len best = (best.drop pre.length).take len`：incumbent 整键在当前深度的等长段。Rust 从 `best_net` 单独取 `best_layer`，形状一致时两者相同——**不需要扩 incumbent 的类型**。
- `layerLowerPruneExact` / `layerLowerPruneExact_eq_true_iff`：`prefix == best[..len]` 且 `lb.length ≤ (best.drop pre.length).length`（保守长度门槛）时比较层键；布尔为真恰好拆成三个条件。
- `keyLt_of_layerLower`：层下界剪枝的单叶子精确性（`KeyLt.trichotomy` + 等长拼后缀）。
- `prefixPruneExact_false_of_layerLowerPruneExact`：两条早退互斥，`pruned` 不重复计。
- `pruneWithLayer`：用本层候选键的 `keyMin?` 作下界；空层不剪。
- `searchBestBoundedLayer` / `searchBestPrefixLayer`：层下界剪枝单独、以及与前缀剪枝合起来的 DFS；`..._eq_mergeBest` 证结果等于 `mergeBest best (searchBestPre …)`，`..._nil_eq_searchBest` 落到根调用。
- `layerLowerPruneExact_fires_not_prefix`：具体见证（`pre=[]`、`lb=[2]`、`best=[1,9]`、候选 `[[2],[3]]`），说明剪枝不是空条件。
- 公理面：全部为 `[propext]` 或 `[propext, Quot.sound]`，无 `Classical.choice`。

### 4.5 `bounded` 计数进 `SearchStats`（单列表）

`WSPCanonicalBoundedStats.lean`（只依赖 `WSPCanonicalBoundedSearch`）：

- `SearchStats` 加 `bounded : Nat := 0`：默认值让旧构造 / 旧 `rfl` / 7 字段字面量原样编译；`eraseCounts` 一并清零。
- `addStatsLayer`：在 `addStatsCounts` 之上把 `bounded` 逐项相加；`foldl_addStatsLayer_best` 证左折只取 `best` 与普通折叠一致；`foldl_addStatsLayer_bounded_le_pruned` 证“初值 + 每步满足 ⇒ 整条折叠满足”。
- `searchBestLayerStats` 与 `searchBestPrefixLayer` 同形：前缀早退 `pruned=1, bounded=0`，层下界早退两者各加 1，展开节点用 `addStatsLayer` 折叠；`..._succ_of_prefix` / `..._succ_of_layer` / `..._succ_of_fold` 是三条单步展开等式。
- `searchBestLayerStats_best_eq`：`best` 分量与 `searchBestPrefixLayer` 逐节点一致；`..._nil_best_eq_searchBest` 落到 `searchBest`。
- `searchBestLayerStats_bounded_le_pruned`：任意节点 `bounded ≤ pruned`；根调用特例 `..._nil_bounded_le_pruned`。
- `searchBestLayerStats_layerPrune_counts`：见证树（incumbent `[2,9]`、候选层键 `[3]`、`pre=[]`）上 `bounded = pruned = 1`。
- 公理面：`[propext]` 或 `[propext, Quot.sound]`。

边界：只覆盖单列表 `step` 世界；`all` / `mid` / `kept` 两列表无预算版见 §4.6，逐节点预算与 zipper 实例未接。

### 4.6 `bounded` 两列表无预算计数

`WSPCanonicalCostBoundedStats.lean`（依赖 `WSPCanonicalBoundedStats` 与 `WSPCanonicalCostSearch`，PR #1348）：

- `searchBestLayerKept mid kept finish`：两列表层下界早退的五字段搜索。下界取 `(mid s).map (·.1)` 的 `keyMin?`，递归走 `kept`；前缀剪枝仍用 `pruneNow`。
- `searchBestLayerKept_eq_mergeBest`：在 `hshapeMid`（`mid` 内层键等长）与 `hkept`（`kept` 的层键成员于 `mid`）下，剪枝分支用 `keyLt_of_layerLower` 逐叶子证整棵子树严格大于 incumbent，结果仍等于 `mergeBest best (searchBestPre kept …)`；`..._nil_eq_searchBest` 落到 `searchBest kept`。
- `searchBestStatsCountsLayer`：与 `searchBestStatsCounts` 同形的统计折叠；层下界分支 `{ mkStats best 1 0 1 0 with bounded := 1 }`（同时 `pruned = 1`），展开节点按 `all` / `mid` / `kept` 记 `scanned` / `filtered` / `deduped`，再用 `addStatsLayer` 折叠。
- `searchBestStatsCountsLayer_best_eq`：与五字段搜索的 `best` 逐节点一致（`foldl_best_congr` 提升到整条 `kept` 左折）；`..._nil_best_eq_searchBest` 落到根 `searchBest kept`。
- `searchBestStatsCountsLayer_bounded_le_pruned` / `..._nil_bounded_le_pruned`：`bounded ≤ pruned`。
- 见证：`..._midLayerPrune_counts`（`all` 两候选、`mid` / `kept` 各一个，层下界命中，`bounded = pruned = 1`）；`..._split_counts`（`kept = []`，`filtered = 1`、`deduped = 1`、`scanned = 2`、`bounded = 0`）。
- 公理面：`[propext]` 或 `[propext, Quot.sound]`。

边界：逐节点预算版与 zipper 实例未接。

### 4.7 权重空间编辑计划（Rust 锚点，无 Lean 改动）

`crates/trit-wspace/src/plan/`（PR #1487，合并 `c458296e8d3e052fb81a3e91e0f068f91b6d2f71`）：

- **Gauge 对齐**：`SignedPerm` 校验排列与取反，`GaugeAlignment::apply` / `verify` 对齐整网；`align_gauge` 在普通隐藏层按变换后的输入逐行匹配直接 / 取反，残差层强制 `Q_l = Q_{l-1}` 并逐字段验证，输出层固定 `Q = I`（输出层带残差时要求前层 `Q = I`），任一字段不一致返回 `None`。
- **行级 margin 求解**：`RowConstraint { input, target }` 转成对 pre-activation 的整数线性不等式；普通层 Pos / Neg / Zero 分别转 `pre >= 1` / `-pre >= 1` / `pre = 0`，残差层按 `sign(act + skip)` 的跳连语义精确转换；`solve_row` 迭代加深最小改动数，冲突约束驱动分支、预算剪枝与状态去重，返回 `Solved` / `Infeasible` / `BudgetExhausted`。
- **编辑计划与证书**：`plan_edits` 先逐行求解输出层；不可行且 `max_hidden_edits > 0` 时从近到远回推隐藏行候选，用 `solve_row` 求解后递归重试上层，最终编成事务性 `Patch`。`verify_plan` 只做整数复核：架构、由步骤重编译的补丁一致、补丁可事务应用、步骤行唯一、前后值一致、每条 `RowCheck` 的 pre-activation 与最终网络一致、最终 `oracle.exact`。
- **实现边界**：隐藏层回推是预算受限启发式（默认 `max_hidden_edits = 1`、`max_row_changes = 6`、`max_row_nodes = 200_000`、`max_total_nodes = 2_000_000`、`max_branch = 64`）；找不到完整计划返回 `None`，不返回不完整计划。残差层的行求解与 gauge 对齐已支持，但深层残差架构的计划生成未作专门测试。PR #1487 当时无 Lean 模型；验证器小内核见 §4.9（PR #1494），`plan/mod.rs` 的向量对拍见 §4.10（PR #1499），`plan/gauge.rs` 的模型与向量对拍见 §4.11（PR #1504），`plan/row.rs` 见 §4.12（PR #1513），`plan/lift.rs` 的部分模型见 §4.13（PR #1519）；`plan/{candidates,lift,types}.rs` 的剩余语义后续已补齐并移出 pending，现全部纳入 `.github/lean-scope.txt`。
- **门禁与测试**：`crates/trit-wspace/tests/plan_edit.rs` 8 条测试；4 条新增变异均 caught；`scripts/module_budget_baseline.json` 与 `scripts/god_object_surface.json` 已登记新文件 / 类型；changelog 片段 `changelog.d/1487-wsp-edit-plan.md`。

### 4.8 编辑计划失败诊断与小网穷举对拍（Rust 锚点）

`crates/trit-wspace/src/plan/`（PR #1492，合并 `75b0d96a813a4c52d5ad5d649abd6d61fcaa75fd`）：

- **残差不可达目标修复**：`plan::row::target_clauses` 在跳连值与目标组合不可达时（`skip = Neg, target = Pos`；`skip = Pos, target = Neg`）改为输出一对矛盾约束，使 `solve_row` 正确返回 `Infeasible`，不再产出非法解后由 `make_step` 的见证复核报错。由 `tests/plan_diagnostics.rs` 的小网穷举对拍捕获并回归。
- **失败诊断**：新增 `plan_edits_detailed` 返回 `PlanOutcome`（`Solved(EditPlan)` / `Failed(PlanFailure)`）；`PlanFailure` 带 `reason`、`nodes`、`mismatches`，`PlanFailureReason` 区分 `EmptyNetwork`、`RowInfeasible { layer,row,max_changes }`、`RowBudgetExhausted { layer,row }`、`TotalBudgetExhausted`、`NoHiddenCandidates`、`HiddenCandidatesExhausted { tried,budget_hits }` 与 `VerificationFailed`。`plan_edits` 保持返回 `Option<EditPlan>` 不变。
- **模块拆分**：公共类型移到 `plan/types.rs`，前向激活与隐藏候选生成移到 `plan/candidates.rs`，`plan/mod.rs` 与 `plan/lift.rs` 收紧行数上限；职责面台账与模块预算台账同步更新。
- **测试与变异**：`crates/trit-wspace/tests/plan_diagnostics.rs` 5 条测试：120 例普通 / 残差层 `solve_row` 穷举最小改动对拍、100 例单层 `plan_edits` 穷举对拍、80 例随机两层网（含残差）健全性与诊断一致性检查，以及失败分类 / 预算耗尽 / 隐藏候选缺口的显式断言。3 条新增变异（残差不可达 target、行无解误报、无隐藏候选误报）均 caught。
- **边界**：诊断只区分顶层失败类别并定位到行；隐藏层回推仍是预算受限启发式，`None` / `Failed` 不证明全局无解，深层残差架构仍未专门覆盖；验证器已有 Lean 小内核 `WSPPlanVerify`（§4.9，PR #1494），`plan/mod.rs` 已接入 `wsp_lean_align.py` 向量对拍（§4.10，PR #1499），`plan/gauge.rs` 已接入 `WSPPlanGauge` 模型与 `GaugeCase` 向量对拍（§4.11，PR #1504），`plan/row.rs` 已接入 `WSPPlanRow` 与 `RowProbe` / `RowSolve` 向量对拍（§4.12，PR #1513），`plan/lift.rs` 已接入 `WSPPlanLift` 部分模型与 `Lift` 向量对拍（§4.13，PR #1519）；`plan/{candidates,lift,types}.rs` 的剩余语义后续已补齐并移出 pending，全部纳入 `.github/lean-scope.txt`。

### 4.9 编辑计划验证器的 Lean 小内核（PR #1494）

`lean/TritFormal/WSPPlanVerify.lean`（PR #1494，合并 `eebbd94eec4c7c3cdbf662990e0b4cd9f8b10559`）：

- **模型**：`PlanLayer` / `PlanNet` 的残差三值前向；`Sample` / `oracleExact`；`RowCheck` / `verifyRowChecks`；`PlanStep` / `PlanEdit` / `PlanPatch`、`compileStep` / `compilePatch`、事务性 `applyEdit` / `applyPatch`、`stepOk` / `stepsOk` 与 `verifyPlan`。`verifyPlan` 对应 Rust `verify_plan` 的布尔检查：补丁与步骤重编译一致、补丁可应用、步骤行唯一、原值 / 最终值 / 改动数一致、每条 `RowCheck` 成立、最终 `oracleExact`。
- **定理**：`verifyRowChecks_sound`（每条行见证的 pre-activation 与目标成立）；`stepOk_sound`（单步字段展开）；`verifyPlan_sound`（接受 ⇒ 补丁一致、存在 `trial` 使 `applyPatch` 成功、步骤行唯一、每步 `stepOk`、`oracleExact oracle trial`）；`verifyPlan_oracle_exact`（接受 ⇒ 应用补丁后的网络在每个验证样本上逐位命中）；`verifyPlan_row_checks_sound`（接受 ⇒ 每个步骤的每条 `RowCheck` 在最终层上成立）。
- **夹具**：最小 1×1 网用四条 `by decide` 定理钉住：正确恒等步骤被接受；篡改改动数 / 行见证目标 / 补丁与步骤不一致时被拒绝。
- **边界**：仅把验证器当布尔函数建模，搜索器仍是不可信前端；未建模 `PlanOptions` 搜索预算、隐藏层回推搜索、`oracle.check_arch` 维度错误与 `Patch::apply` 溢出细节；不声称 Rust 实现 refinement。PR #1499 已给 `plan/mod.rs` 接上 `WspVectors` 的 `PlanCase` 向量对拍并移出 pending，PR #1504 又给 `plan/gauge.rs` 接上 `WSPPlanGauge` / `GaugeCase` 向量对拍并移出 pending，PR #1513 给 `plan/row.rs` 接上 `WSPPlanRow` / `RowProbe` + `RowSolve` 向量对拍并移出 pending，PR #1519 给 `plan/lift.rs` 接上 `WSPPlanLift` 部分模型与 `Lift` 向量对拍；后续 PR 已补齐 `plan/{candidates,lift,types}.rs` 的剩余语义并移出 pending，现全部纳入 `.github/lean-scope.txt`。
- **门禁**：`lake build` 330 jobs；`#print axioms` 仅 `propext` / `Quot.sound`；`lean_axioms` 171 个文件、0 sorry / 0 axiom、`native_decide` 22/22；根 `TritFormal.lean` 已补导入与模块地图。

### 4.10 编辑计划验证器的 Rust↔Lean 向量对拍（PR #1499）

`lean/TritFormal/WspVectors.lean` 的 `PlanCase` 段 + `crates/trit-wspace/examples/lean_vectors/plan.rs`（PR #1499，合并 `3255b8c3842f697f2f8f02c9b3cffdb45de7bbd6`）：

- **向量生成**：用真实 `Net::new`、`Oracle::new`、`EditPlan`、`Patch::new`、`verify_plan` 生成并断言 17 个 `PlanCase`（9 接受 / 8 拒绝）：空计划精确命中、权重 / 偏置编辑、残差层权重 / 偏置与跳连抵消、两层输出层与隐藏层传播编辑、2×2 行编辑，以及补丁不一致、改动数篡改、行见证目标 / preactivation 篡改、重复步骤、before 不一致、层越界、行越界与 oracle 不匹配。
- **逐例对齐**：`WspVectors.lean` 定义 `PlanLayerCase` / `PlanSampleCase` / `PlanCheckCase` / `PlanStepCase` / `PlanEditCase` / `PlanCase` 与转换函数，`planCases` 渲染同一批向量，定理 `plan_verify_agree : planCases.all PlanCase.agree = true := by decide` 由 Lean `WSPPlanVerify.verifyPlan` 逐例复算；`scripts/wsp_lean_align.py` 核对已接入。
- **清单拆分**：`.github/lean-scope.txt` 把 `plan/mod.rs` 纳入证明域（仅覆盖 `compile_patch` / `verify_plan`）；`.github/lean-pending.txt` 把原 `plan/**` 收窄为 `plan/{candidates,gauge,lift,row,types}.rs` 五个未建模文件（后续 PR #1504 纳入 `gauge.rs`、PR #1513 纳入 `row.rs`、PR #1519 给 `lift.rs` 补部分模型，再后续补齐 `plan/{candidates,lift,types}.rs`，现全部纳入 `.github/lean-scope.txt`）。
- **门禁**：`lake build` 330 jobs；`lean_axioms` 171 个文件、0 sorry / 0 axiom、`native_decide` 22/22；`module_budget` / `god_object_surface` / `cargo fmt` / `cargo clippy -p trit-wspace --examples -- -D warnings` / `wsp_lean_align.py` / `lean_scope.py --verify` 全绿；新增 `changelog.d/1499-wsp-plan-vectors.md`。
- **边界**：仅覆盖 `verify_plan` 布尔内核与 17 个向量的逐例一致；`gauge` 对齐的后续模型与向量对拍见 §4.11（PR #1504），`row` 见 §4.12（PR #1513），`lift` 的部分模型见 §4.13（PR #1519）；行 margin 求解、隐藏层回推搜索与计划生成的后续完整模型已于后续 PR 补齐，不声称 Rust 逐位 refinement。

### 4.11 编辑计划 gauge 对齐的 Lean 模型与向量对拍（PR #1504）

`lean/TritFormal/WSPPlanGauge.lean` + `lean/TritFormal/WspVectors.lean` 的 `GaugeCase` 段 + `crates/trit-wspace/examples/lean_vectors/gauge.rs`（PR #1504，合并 `34d19901791b1418c4ce0b8b9ba957dca858949a`）：

- **模型**：`SPerm` 的有符号置换合法性（长度、下标范围、`Nodup`）；逐层 `GLayer` / `GNet`、`transformLayer`、`rowMatches`；按 Rust 贪心顺序先 `false` 后 `true` 选行的 `matchRows`；残差层强制 `qout = prev`、输出层 `qout = identity` 且残差末层要求 `prev.isIdentity` 的 `alignGauge`；并建模 `constraintsFrom` / `constraintsOK` 与 `applyAlignment` / `verifyAlignment`。
- **定理**：`alignGauge_sound`（良构源 / 目标网络上 `alignGauge a b = some qs` ⇒ 约束成立且 `applyAlignment a qs = some b`）；另有 `matchRows_validB` / `matchRows_transform` 等逐层关键引理。
- **向量对拍**：`examples/lean_vectors/gauge.rs` 用真实 `Net` / `Layer::with_scales` / `with_bias_f32` / `align_gauge` 生成并断言 10 个 `GaugeCase`（5 接受 / 5 拒绝），覆盖恒等单层、普通层符号置换、残差层恒等与耦合、残差单独置换拒绝、scale / `bias_f32` / bias 不匹配、输出层非恒等拒绝；Some 用例同时断言 `GaugeAlignment::verify` 与 `apply == 目标网络`。`WspVectors.lean` 定义 `GaugeLayerCase` / `GaugeNetCase` / `GaugeCase` 与 `gaugeCases`，定理 `gauge_align_agree : gaugeCases.all GaugeCase.agree = true := by decide` 逐例复算。
- **清单与门禁**：当时 `.github/lean-scope.txt` 纳入 `plan/gauge.rs`、`.github/lean-pending.txt` 收窄为 `plan/{candidates,lift,row,types}.rs`（现 `plan/**` 已全部移出 pending）；`module_budget_baseline.json` 登记 `gauge.rs`；`lake build` 334 jobs，`lean_axioms` 173 个文件、0 sorry / 0 axiom、`native_decide` 22/22；`module_budget` / `god_object_surface` / `fmt` / `clippy` / `wsp_lean_align.py` / `lean_scope.py --verify` / `ratchet_guard` 全绿；新增 `changelog.d/wsp-plan-gauge.md`。
- **边界**：`WSPPlanGauge` 覆盖 `align_gauge` 的贪心匹配与结构约束，不声称 Rust 逐位 refinement；`plan/row.rs` 的约束 / 剪枝界 / 参照模型见 §4.12，`plan/lift.rs` 的部分模型见 §4.13；候选生成、隐藏回推剩余搜索语义与计划类型的后续模型已补齐并移出 pending。

### 4.12 编辑计划行约束与求解器参照的 Lean 模型与向量对拍（PR #1513）

`lean/TritFormal/WSPPlanRow.lean` + `lean/TritFormal/WspVectors.lean` 的 `PlanRow` 段 + `crates/trit-wspace/examples/lean_vectors/row.rs`（PR #1513，合并 `34154ed4380633cc4d259f70d2aa6667432c1404`）：

- **模型**：`Clause` / `targetClauses` / `clauseHolds` / `clausesHold` / `rowResult`，覆盖普通层与残差层 9 种 `(skip, target)` 组合；`maxGain` 建模单变量贡献增量上界；`feasibleWithin` / `minimalChanges` 穷举参照模型按三值行向量与最小改动数给出可行解。
- **定理**：`targetClauses_iff`（约束表成立 ⇔ 行最终输出等于目标）；`maxGain_ge_gain`（系数为 `±1/0` 时单变量增量不超过剪枝界）；`feasibleWithin_empty`（空约束在改动 0 即可满足）；signOf 三值分解辅助引理。
- **向量对拍**：`examples/lean_vectors/row.rs` 真跑 `row_preactivation` / `row_output` / `verify_row_checks` 生成 4 个探针用例（普通层、残差跳连、篡改 preactivation、错误目标），并真跑 `solve_row` 生成 7 个求解用例（权重翻转、无解冲突、零改动、仅偏置、残差零输出、残差不可达目标、空约束）；`WspVectors.lean` 新增 `PlanRow` 段与 `row_probe_agree` / `row_solve_agree`，对同一组向量逐例 `decide`。
- **清单与门禁**：当时 `.github/lean-scope.txt` 纳入 `plan/row.rs`、`.github/lean-pending.txt` 收窄为 `plan/{candidates,lift,types}.rs`（现 `plan/**` 已全部移出 pending）；`module_budget_baseline.json` 登记 `row.rs`，`plan.rs` 压缩回上限；新增 `changelog.d/wsp-plan-row.md`。
- **边界**：不逐行复刻 `solve_row` 的 `seen` 去重、分支排序、`nodes` 计数与 `BudgetExhausted` 具体节点数；搜索器仍是不可信前端，`targetClauses_iff` / `maxGain_ge_gain` 给出约束与剪枝判据的语义锚点，向量负责结果对拍。

### 4.13 编辑计划 `plan::lift` 的部分 Lean 模型与向量对拍（PR #1519）

`lean/TritFormal/WSPPlanLift.lean` + `lean/TritFormal/WspVectors.lean` 的 `PlanLift` 段 + `crates/trit-wspace/examples/lean_vectors/lift.rs`（PR #1519，合并 `92f10e8032b7dbf4b488a59b5d4c5b806c83c35d`）：

- **模型**：`buildChecks` / `makeStep` 对应 `make_step`（行号界检查 + 见证构造 + `verifyRowChecks`）；`finishPlan` / `planEditsResult` 对应 `plan_edits_detailed` 与 `plan_edits` 末尾的独立 `verifyPlan` 复核门；`outputConstraints` 对应 `solve_output_layer` 的行约束装配。
- **定理**：`makeStep_some_sound` / `makeStep_checks_length`（步骤字段、见证与长度成立）；`finishPlan_solved_verify` / `planEditsResult_verify`（成功结果必过独立 `verifyPlan`）；`outputConstraints_hit`（约束逐条命中 ⇒ 带该行 oracle 输出的样本输出等于目标）。
- **向量对拍**：`examples/lean_vectors/lift.rs` 真跑 `plan_edits_detailed` / `verify_plan` / `plan_edits` 生成 4 个成功用例（单层输出行编辑、空改动精确命中、两层输出层编辑、隐藏层回推）与 1 个输出行无解失败用例；从成功计划每步提取 `makeStep` 对拍用例，并断言失败诊断为 `RowInfeasible { layer: 0, row: 0, max_changes: 1 }`；`WspVectors.lean` 新增 `PlanLift` 段与 `lift_solved_agree` / `lift_step_agree` / `lift_row_infeasible_agree` 逐例 `decide`。
- **清单与门禁**：当时 `.github/lean-pending.txt` 中 `plan/lift.rs` 保留（诚实部分模型）、`plan/{candidates,types}.rs` 继续 pending（后续均已补齐并移出 pending）；`module_budget_baseline.json` 登记 `lift.rs`，`scripts/god_object_surface.json` 登记 `LiftSolvedCase` / `LiftStepCase` / `LiftRowInfeasibleCase`；新增 `changelog.d/wsp-plan-lift.md`。
- **边界**：不建模 `search_plan` 的隐藏候选排序、递归回推、`nodes` / `max_total_nodes` 预算路径、`solve_row` 内部搜索状态机与 `PlanFailureReason` 的具体分类；这些由 Rust 测试与 `plan_edits_detailed` 实跑向量覆盖，不声称完整 refinement。

### 4.14 程序与脚本控制流 Lean 模型与向量对拍（PR #1544）

`lean/TritFormal/WSPProgram.lean` + `lean/TritFormal/WspVectors.lean` 的 `ProgramVectors` 段 + `crates/trit-wspace/examples/lean_vectors/program.rs`（PR #1544）：

- **模型**：`ReportModel` / `ProgramFacts` / `ProgramRun` / `runProgram` 对应 `Program::run`（行为读取、前置条件、`Patch::apply`、后置条件、回滚报告）；`ScriptModel` / `ScriptReportModel` / `ScriptRun` / `runScript` / `runSequenceLoop` 对应 `Script::run`（单步、原子/非原子序列、`when` 分支、错误传播与 `report.failed`）。
- **定理**：`runProgram_read_error` / `runProgram_before_blocked` / `runProgram_apply_error` / `runProgram_after_failed_rolls_back` / `runProgram_success_commits` 及报告 `failed` 语义；`runScript_sequence_atomic_error_rolls_back`（原子序列遇子步骤 `Err` 恢复入口快照）、`runScript_sequence_non_atomic_error_keeps`（非原子原样传出）、`runScript_sequence_atomic_rolls_back`、`runScript_sequence_non_atomic_keeps_state`、`runScript_sequence_success`、`runScript_when_*` 与 `scriptReport_*_failed`。
- **向量对拍**：`examples/lean_vectors/program.rs` 实跑 `Program::run` / `Script::run` 生成 7 条 `ProgramRunCase` 与 10 条 `ScriptRunCase`（含前置阻断、后置回滚、应用/读取错误、成功提交、原子/非原子序列、嵌套序列、`when` 匹配/未匹配/无分支/分支错误、原子序列中步骤出错回滚到入口状态）；`program_run_agree` / `script_run_agree` 逐例 `decide`。
- **清单与门禁**：`.github/lean-scope.txt` 纳入 `program.rs`，`.github/lean-pending.txt` 移除对应条目；`module_budget_baseline.json` 登记 `program.rs`；新增 `changelog.d/wsp-program-script.md`。
- **边界**：`ProgramFacts` 把行为读取与补丁事务结果作为输入事实，不计算 FNV-1a 行为指纹；`Script` 的名字不进入模型。当时剩余未建模面 `net.rs` 的 f32 算术与 `repair.rs` 后续已由 #78–#85 补齐，`lean-pending.txt` 现为空。

### 4.15 WSP2 块索引区间几何 Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSP2Geom.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2GeomVectors` 段 + `crates/trit-wspace/examples/lean_vectors/geom.rs`：

- **模型**：`GeomBlock` / `GeomLayer` / `GeomIndex` 对应 `RowBlock` / `LayerIndex` / `BlockIndex` 的几何字段；`mulChecked` / `addChecked` 对应 64-bit `usize` 的 `checked_mul` / `checked_add`（溢出条件为 `≥ 2^64`）；`blocksOk` 对应 `check_layer` 的行块循环；`checkLayer` 对应 `scales → [bias_f32] → trits → bias → end` 的段长度/相接/终点界与行块覆盖校验；`check` 对应 `geom::check` 的逐层校验加相邻层 `prev.end_offset ≤ next.layer_offset`。
- **定理**：`blocksOk_sound`（行块链从 `expected` 起、首尾相接、`row_end ≤ rows`、每块 trits 区间在界且加法成功、末尾覆盖 `rows`）；`blocksChain_mem_bounds`；`blocksOk_first_start`；`blocksOk_nonempty_of_rows_pos`；`checkLayer_sound`（所有乘法/加法成功值、各段相接、`end_offset ≤ source_bytes`、行块校验通过）；`checkLayer_end_le_source` / `checkLayer_blocks_sound`；`layersOk_sound`；`noOverlap_sound`；`check_sound`；`check_consecutive_nonoverlap`；`check_end_le_source`；`check_blocks_sound`；`check_false_of_overlap`。
- **向量对拍**：`examples/lean_vectors/geom.rs` 用真实 `to_wsp2` + `BlockIndex::scan` 构造两层索引（首层 70 行带 `bias_f32`、切成 2 个行块；次层无 `bias_f32`），再对字段定向篡改生成 15 个 `GeomCase`；`expected` 由 `BlockIndex::from_json` 实跑取得，覆盖合法索引、层间重叠、`scales` / `bias_f32` / `trits` / `bias` / `end` 各段错位、层终点越 `source_bytes`、行块起点缺口 / 越过 rows / 缺尾块 / 越出 trits 区 / 单块合并、`rows*4` 与 `rows*cols` 溢出。`WspVectors.lean` 新增 `GeomCase` 与 `geomCases`，定理 `geom_accept_agree` 逐例 `decide`。
- **清单与门禁**：`.github/lean-scope.txt` 纳入 `crates/trit-wspace/src/wsp2/geom.rs`；`.github/lean-pending.txt` 将 `wsp2/**` 通配收窄为显式 `bytes.rs` / `index.rs` / `index_io.rs` / `write.rs` 并保留 `wsp2.rs`，不再把已建模的 `geom.rs` 列在未证明面；`module_budget_baseline.json` 登记 `examples/lean_vectors/geom.rs` 并保持 `scaffold.rs` 在上限内；`scripts/wsp_lean_align.py` 文档串补 `geom_accept_agree`；新增 `changelog.d/wsp2-geom.md`。
- **边界**：`GeomIndex` 只含几何字段（`sourceBytes` / `layers`），不建模 `source_checksum` / `block_rows` 与 JSON 解析；`BlockIndex::from_json` 在调用 `geom::check` 前的字段检查（层号连续、偏移顺序、行块 trits 公式等）不在 Lean 内核中，向量以 `from_json` 的最终接受结果与 Lean `check` 对拍；错误信息文案不建模。

### 4.16 WSP2 块索引扫描 Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSP2Scan.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2ScanVectors` 段 + `crates/trit-wspace/examples/lean_vectors/scan.rs`：

- **模型**：`ScanIndex` 对应 `BlockIndex` 的扫描结果（`sourceBytes` / `sourceChecksum` / `blockRows` / `layers`，层结构复用 `WSP2Geom.GeomLayer`）；`scan` 建模 `BlockIndex::scan` 的完整布局校验顺序（15 字节下限、magic、版本 1/2、尾部 FNV-1a、层数 `1..=4096`、每层 `rows/cols` 非零与分配护栏、v1 无 flags / v2 flags 只许 `0/1`、scales / `[bias_f32]` / trits / bias 段推进、尾部无多余字节）；`scanLayer` / `scanLayers` 建模逐层扫描与偏移计算；`buildBlocksFrom` / `buildBlocks` 建模固定 64 行切块与 `first = start*cols/4`、`last = ceil(stop*cols/4)`、`len = last - first`。
- **定理**：`buildBlocksFrom_bounds`（每块行区间非空且不越 `rows`）；`buildBlocksFrom_chain` / `buildBlocks_chain`（行块链从 0 连续覆盖到 `rows`）；`scanLayers_length`（扫描成功时返回层数等于请求层数）；`scan_none_short`（不足 15 字节一律拒绝）。
- **向量对拍**：`examples/lean_vectors/scan.rs` 用真实 `to_wsp2` 构造合法两层 / 带 `bias_f32` / 65 行多块字节流，并手工构造 v1 字节流与截断、坏校验和、坏 magic、坏版本、0 层、4097 层、0 行/0 列、未知 flags、分配护栏 rows、trits 截断、尾部垃圾、bias flags 缺字节、v1 带 flags、scales 截断等负例；共 20 条 `ScanCase`，`expected` 由 `BlockIndex::scan` 实跑取得，逐字段对拍完整 `ScanIndex`。`WspVectors.lean` 新增 `ScanCase` 与 `scanCases`，定理 `scan_agree` 逐例 `decide`。
- **清单与门禁**：当时 `wsp2/index.rs` 仍保留在 `.github/lean-pending.txt`（本次只覆盖 `BlockIndex::scan` / `build_blocks`，`read_layer` / `read_rows` / JSON 解析后续 #70/#71 补齐并移出）；`module_budget_baseline.json` 登记 `examples/lean_vectors/scan.rs` 并收紧 `scaffold.rs` 行数；`scripts/wsp_lean_align.py` 文档串补 `scan_agree`；新增 `changelog.d/wsp2-scan.md`。
- **边界**：`scan` 不解析 scales 数值、不重建 `Layer`、不检查跨层形状；输入字节流以 `List Nat` 表示（向量保证每项 `< 256`）；`usize` 乘加在 64-bit 下对 `u32` 行/列输入不会溢出，因此模型直接使用 `Nat` 算术；错误类型塌缩为 `Option`。

### 4.17 WSP2 索引随机读取 Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSP2IndexRead.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2IndexReadVectors` 段 + `crates/trit-wspace/examples/lean_vectors/index_read.rs`：

- **模型**：`ScanIndex` 复用 `WSP2Scan.ScanIndex`；`checkSource` 建模长度 + 尾部 8 字节小端校验和；`readLayer` 走 `readRowsRaw(0, info.rows)`；`readRows` 建模行范围 checked add、整层等价 `read_layer` 分支与 `readRowsLoop` 逐块 `findBlock` / `readBlockRaw` 拼接；`sliceBytes` / `readF32s` / `unpackSlice` 保留 64-bit 偏移与长度检查；`buildLayer` 重建 `ReadLayer` 并校验 `Layer::with_scales` 与 `Layer::with_bias_f32` 的行列非零、长度、`F32Bits.checkScale` 与有限性。
- **定理**：`buildLayer_fields`（成功重建的层保留请求行数、索引列数与 `hasBiasF`）；`readRows_full_eq_readLayer`（整层行读取与 `read_layer` 同路径）。
- **向量对拍**：`examples/lean_vectors/index_read.rs` 用真实 `to_wsp2` / `BlockIndex::scan` 构造两层夹具（含 `bias_f32` 层）与 66 行多块夹具；共 20 条 `ReadCase`，覆盖整层读取、整层行读取、块内/跨块/第二块/前缀读取、越界层/行范围/0 行，以及坏源长度、坏尾部校验和、坏 trit 代码（3）、NaN scale、非有限 `bias_f32` 等拒绝路径；`expected` 由 `BlockIndex::read_layer` / `read_rows` 实跑取得，`WspVectors.lean` 的 `index_read_agree` 逐例 `decide`。
- **清单与门禁**：当时 `wsp2/index.rs` 仍保留在 `.github/lean-pending.txt`（JSON 解析后续 #71 补齐并移出）；`module_budget_baseline.json` 登记 `examples/lean_vectors/index_read.rs` 并把 `scaffold.rs` 上限更新为 11；`scripts/wsp_lean_align.py` 文档串补 `index_read_agree`；新增 `changelog.d/wsp2-index-read.md`。
- **边界**：错误类型塌缩为 `Option`；f32 只按位模式做合法性与有限性判定，不建模算术；JSON 序列化/反序列化不在本模块内。

### 4.18 WSP2 索引 JSON Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSP2IndexJson.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2IndexJsonVectors` 段 + `crates/trit-wspace/examples/lean_vectors/index_json.rs`：

- **模型**：`JsonVal` 表示已解析 JSON 值（null/bool/非负整数/字符串/数组/对象）；`usizeField` / `boolField` / `strField` / `arrayField` 对应 `Value` 取字段；`rowBlockFromJson` / `parseBlocks` / `blocksFormulaOk` 建模 `RowBlock::from_json` 与连续行块覆盖及 trits 偏移/长度公式；`layerFromJson` 建模 `LayerIndex::from_json` 的 rows/cols 非零、`has_bias_f32` 与 `bias_f32_offset` 一致、偏移严格递增、行块非空/连续/公式；`parseLayers` / `indexFromJson` 建模顶层 magic/version/source_bytes/source_checksum/block_rows/layers 检查、层号连续与最终 `Wsp2Geom.check`；`blockToJson` / `layerToJson` / `toJson` 按 `serde_json::Map` 字典序重建对象；`renderVal` / `renderList` / `renderFields` 做紧凑序列化。
- **定理**：`rowBlockFromJson_range`（成功解析的行块行区间非空且 `trits_len ≠ 0`）；`toJson_get_magic` / `toJson_get_version` / `toJson_get_block_rows` / `toJson_get_source_bytes` / `toJson_get_source_checksum`；`layerToJson_get_fields`（含 `bias_f32_offset` 的 null / 数字编码投影）。
- **向量对拍**：`examples/lean_vectors/index_json.rs` 用真实 `to_wsp2` / `BlockIndex::scan` / `BlockIndex::to_json` 构造两层小索引并对 JSON 值字段级篡改，生成 36 条 `JsonParseCase`（合法、额外字段、`bias_f32_offset` 类型/add/缺字段、缺失/错误 magic/version、空 layers、层号不连续、rows/cols 为 0、`has_bias_f32` 不匹配、偏移顺序、row_blocks 缺失/空/类型错/字段缺失/范围空/`trits_len=0`/缺口/覆盖不足/公式偏移/长度错、cols 乘法溢出、几何重叠、scales 偏移错位）与 1 条 `JsonRenderCase`；`Wsp2IndexJsonVectors` 的 `index_json_parse_agree` / `index_json_render_agree` 逐例 `decide`。
- **清单与门禁**：`wsp2/index.rs` 的 JSON 路径完成建模，与 `WSP2Scan` / `WSP2IndexRead` 合并将该文件移出 `.github/lean-pending.txt` 并纳入 `.github/lean-scope.txt`；`module_budget_baseline.json` 登记 `examples/lean_vectors/index_json.rs`（439）与 `index_io.rs`（400），并把 `scaffold.rs` 的三个模块声明合并到一行以保持 11 行上限；`scripts/wsp_lean_align.py` 文档串补 `index_json_parse_agree` / `index_json_render_agree`；新增 `changelog.d/wsp2-index-json.md`。
- **边界**：输入是已解析的 `JsonVal`，不建模 `serde_json` 文本词法、浮点/负数语法、转义与重复键保留策略；`usize::try_from(u64)` 在 64-bit 下恒成功，模型以 `Nat < 2^64` 表示；`trits_offset + first` 按 `Nat` 加法，不建模 64-bit 溢出回绕/panic；错误类型塌缩为 `Option`。

### 4.19 WSP2 索引流式读取 Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSP2IndexIO.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2IndexIOVectors` 段 + `crates/trit-wspace/examples/lean_vectors/index_io.rs`：

- **模型**：`checkSourceIO` 对应 `check_source_io`（`seek(End(0))` 取长度 + `seek(End(-8))` 读尾部校验和）；`readAt` 对应 `read_at` 的 `sliceBytes`；`withScalesLayer` / `withBiasF` 对应 `Layer::with_scales` / `with_bias_f32`（空 `bias_f32` 清空并成功）；`readLayerIO` 对应 `read_layer_io` 的字段读取顺序与按 `bias_f32_offset` 附加幅度；`readBlockIO` / `readRowsIOLoop` / `readRowsIO` 对应 `read_rows_io` 的 checked 行范围、整层走 `read_layer_io`、其余逐块 `findBlock` 拼接并按 `has_bias_f32` 决定是否调用 `with_bias_f32`。
- **定理**：`checkSourceIO_eq_checkSource`；`readRowsIO_full_eq_readLayerIO`（覆盖整层且行数合法、源检查通过时走整层分支）。
- **向量对拍**：`examples/lean_vectors/index_io.rs` 用 `std::io::Cursor` 实跑 `BlockIndex::read_layer_io` / `read_rows_io` 生成 24 条 `IOCase`，覆盖整层、整层行、块内、跨块、第二块、前缀、越界层/行范围/0 行、坏源长度/坏尾部校验和/坏 trit/非法 scale/非有限 `bias_f32`，以及 `has_bias_f32` 与 `bias_f32_offset` 不一致的四个边角用例（整层按 offset 附加、局部行按 flag 忽略）；`Wsp2IndexIOVectors` 的 `index_io_agree` 逐例 `decide`。
- **清单与门禁**：`wsp2/index_io.rs` 完成建模并移出 `.github/lean-pending.txt`、纳入 `.github/lean-scope.txt`；`module_budget_baseline.json` 登记 `examples/lean_vectors/index_io.rs`；`scripts/wsp_lean_align.py` 文档串补 `index_io_agree`；新增 `changelog.d/wsp2-index-io.md`。
- **边界**：读取器抽象为固定字节流 `List Nat`，不建模 `Read` / `Seek` 的 I/O 错误、分配失败与 64-bit `usize -> u64` 转换；错误类型塌缩为 `Option`。

### 4.20 WSP2 编解码全链路 Lean 模型与向量对拍（PR #1544 续）

`lean/TritFormal/WSPWire.lean` + `lean/TritFormal/WspVectors.lean` 的 `Wsp2WireVectors` 段 + `crates/trit-wspace/examples/lean_vectors/wsp2_wire.rs`：

- **模型**：`WLayer` 字段为 `rows cols scales biasF trits bias`（无 `hasBiasF` / `resid`）；`flagByte` 只产生 0/1（bit0 对应 `bias_f32`）；`encLayerParts` / `encLayer` 按 `to_wsp2` 顺序写 `rows/cols`、flags、scales、非空 `bias_f32`、packed trits、packed bias；`readFlags` 对 v2 消费 1 字节且只允许 `0/1`、对 v1 不消费且返回 `false`；`decLayer` 逐字段检查非零、分配护栏、flags、`F32Bits.checkScale`、`F32Bits.isFiniteb`、trit/bias 解包与非法 code 3；`decFile` 依次检查长度下限 15、尾部 FNV、magic、版本 1/2、层数 `1..=4096`、逐层解析、尾部无剩余与 `chainOK` 跨层形状；`encFileBody` / `encFile` 固定写 v2 并追加 FNV-1a；`toWsp2` 建模编码前置检查（层数 `< 65536`、u32 行列、`biasF` 长度）。
- **定理**：`decLayer_encLayer`、`decLayers_flatMap`、`decFile_encFile`、`toWsp2_encFile`、`toWsp2_biasFFile`、`decFile_biasFFile`；`encFile_xorFile` 的 49 字节 v2 锚点仍逐字节 `decide`；负结果 `decFile_bad_checksum` / `decFile_bad_magic` / `decFile_bad_version` / `decFile_illShaped` 与 `encLayerCheck_ok`。
- **向量对拍**：`examples/lean_vectors/wsp2_wire.rs` 使用真实 `to_wsp2` / `from_wsp2` 生成 4 条 `WireEncCase`（单层无 bias、两层带 `bias_f32`、5 行补齐、5 行 `bias_f32`）与 30 条 `WireDecCase`（合法 v2/v1、坏 magic/版本 0 与 3、坏校验和、0 层、4097 层、0 行/列、分配护栏、未知 flags 2/3、flag 与 `bias_f32` 不一致、非法 scale（0/-0/NaN/负数/inf）、非有限 `bias_f32`、trit/bias code 3、截断、尾部多余字节、跨层形状不匹配）；`WspVectors.lean` 新增 `WireEncCase` / `WireDecCase` / `wireEncCases` / `wireDecCases` 与 `wire_encode_agree` / `wire_decode_agree`。
- **清单与门禁**：`wsp2.rs`、`wsp2/bytes.rs`、`wsp2/write.rs` 移出 `.github/lean-pending.txt` 并纳入 `.github/lean-scope.txt`（当时 pending 只剩 `net.rs` 与 `repair.rs`，后续 #78/#79/#82 已全部闭合）；`module_budget_baseline.json` 登记 `examples/lean_vectors/wsp2_wire.rs`；`god_object_surface.json` 登记新生成器类型并补齐分支前序条目；`scripts/wsp_lean_align.py` 文档串补 `wire_encode_agree` / `wire_decode_agree`；新增 `changelog.d/wsp2-wire.md`。
- **边界**：错误类型塌缩为 `Option`；f32 只用位模式判定合法性（`checkScale` / `isFiniteb`），不建模乘加与舍入；`decFile` 在模型内先去掉 8 字节校验和再解析 payload，`rest = []` 才接受（与 Rust 剩余字节计数仅在失败路径相差校验和长度，接受/拒绝等价）；v2 解码在 Rust 先读版本后读校验和，模型先校验和，接受/拒绝等价；打包/解包以 `List Nat` 表示字节，`from_wsp2` 的 `Read`/`Seek` I/O 错误与内存分配失败不建模。

### 4.21 控制流锚点：choices 逐分支向量与 plan 深层残差 / 错误门

`lean/TritFormal/WSPGaugeChoiceFast.lean` + `lean/TritFormal/WSPPlanErrors.lean` + `lean/TritFormal/WspVectors.lean` 的 `GaugeChoices` / `PlanSearchDeep` / `PlanLiftDeep` / `PlanErrors` 段 + `examples/lean_vectors/{choices,plan_deep,plan_errors}.rs`：

- **choices 逐分支对拍**：Rust `canonical/choices_probe.rs` 抽出 `probe_choices` 并导出 `lean_choices_probe`（保留 `row_keys` / `allowed` / `kept` / `skipped`）；Lean `WSPGaugeChoiceFast` 用结构递归 `unrankFuel` / `candidateLayerFast` / `rowAllowedFast` / `choicesAtMinLayerKeyFast` 绕开 `unrank` 的 well-founded 递归，证 `choicesAtMinLayerKeyFast_eq` 与原定义逐位一致；`GaugeChoices` 7 个夹具逐分支对拍行表、预筛表与 `(kept, skipped)`，含零行 tie、重复行与全零全保留。
- **plan 深层残差**：`plan_deep.rs` 真跑 3 层（2 层残差恒等 + 输出层）的成功用例（四角输入，输出层 bias 编辑）与隐藏候选耗尽失败用例（`HiddenCandidatesExhausted{tried:1,budget_hits:0}`、`nodes=2`、`mismatches=1`），并逐步对拍 `makeStep`；`WspVectors` 新增 `PlanSearchDeep` / `PlanLiftDeep` 两段。
- **plan 错误门**：`WSPPlanErrors.lean` 建模 `PlanError`、`checkArch`、`lastRows`、`rowError`（行号越界 → 残差非方阵 → 约束输入宽度）与 `planGate`（`check_arch` 优先，其次首个残差坏层），证 `rowError_outOfBounds_first` / `rowError_residual_before_constraint` / `planGate_of_checkArch` / `planGate_residual` 与 `verifyPlan_false_of_applyPatch_none`；`PlanErrors` 12 个用例逐例对拍 `check_arch` / `solve_row` / `plan_edits_detailed` 的错误分类与优先级。
- **清单与门禁**：`.github/lean-scope.txt` 纳入 `gauge/canonical/choices_probe.rs`；根 `TritFormal.lean` 补模块导入与地图行；`module_budget_baseline.json` 登记 3 个新 Rust 文件并收紧 `canonical.rs` / `lean_vectors.rs`；`scripts/god_object_surface.json` 登记新生成器类型；`lake build`、`wsp_lean_align`、`lean_axioms`、`lean_proof_triple` 均通过；新增 `changelog.d/wsp-control-anchors.md`。

### 4.22 `canonicalize_impl` 返回值状态机接线

`lean/TritFormal/WSPCanonicalEntry.lean`：

- `CanonicalRecord` 与 Rust `Canonicalization` 同字段：`net`、`rule`、`candidates`、`expanded`、`visited`、`pruned`、`deduped`、`bounded`、`filtered`、`scanned`；
- `prePath L`（`normalize_rules` 为空 → `[]`，否则 `[foldSeqRules ...]`）与 `canonicalRules L ixs = prePath L ++ (run ixs (start L)).1`，对应 Rust `path` 的初始化与叶子累计规则；
- `canonicalRecord L st ixs` 按 `best.expect` 后的字段顺序装配记录，`candidates` 用 `candidateTotal`（隐藏层逐层 `candidateCount` 乘积）；
- `applyRules_prePath_eq_normalizeNet` 证前缀规则作用在原网上的结果就是 `normalizeNet`；
- `canonicalRecord_rule_apply_eq_net` 证 `best` 为索引路径终点时 `record.rule.apply ⟨L⟩ = record.net`；
- `canonicalRecord_selected_wiring` 把层下界预算计数搜索成功结果落到 first-min 状态 `q`，取提升后的索引路径 `qx`，逐字段给出返回值接线、`record.net = ⟨q.2.1 ++ q.2.2⟩` 与 `rule.apply` 原网等式（七个计数均为定义展开的 `rfl`）。

边界：这是返回值与规则语义接线，不声称搜索树逐指令 refinement；跨语言规则树/最终网的具体小网对拍由 `WSPCanonicalTraceData` 覆盖。

## 5. 未闭合边界（按优先级）

### 5.1 `filtered` / `deduped` 真实计数（已接旁路，剩逐分支对拍）

现状：公共 `mkStats` 仍是五参数、计数恒为 0；真实计数走独立计数 API，不再动 36 处旧 witness。

已落地：

```text
filtered = (all s).length - (mid s).length
deduped  = (mid s).length - (kept s).length
```

- `searchBestStatsCounts` 在展开节点填上述两项，`eraseCounts_searchBestStatsCounts` 证明擦掉计数后与原统计折叠一致。
- `searchBestCostCounts` / `searchBestBoundedCostCounts` 把计数接进预算 DFS 与根调用；`eraseResult_searchBestCostCounts` 证明擦除后统计、剩余预算、失败行为完全一致。
- 计数版已接到 `layerZipperStep` / `minBranches` / `zipperKept`，成功返回的网与 `normalizeNet` 的 `chooseFirstMinState?` 选中网一致。
- `CountsWithinScanned` 证明 `filtered` / `deduped` 各自不超过 `scanned`。
- `searchBestCostCounts_some_stats` / `searchBestBoundedCostCounts_some_statsCounts` 把预算成功的**整条** `SearchStats`（含两项计数）对到无预算 `searchBestStatsCounts`；`searchBestBoundedCostCounts_some_countsWithin` 与 zipper 版把计数上界提到根预算入口。

已接 Rust 侧逐节点 trace（`canonical/trace.rs` + `p5::trace_events_fold_to_search_stats`，PR #1360，`84446254`）：每节点的 `Visit` / `PrefixPrune` / `LayerPrune` / `Leaf` / `Expand` / `Branch` / `Close` 都闭合，展开节点的 `filtered = all - kept`、去重分支数与 `stats.deduped` 逐项相等。跨语言机械对拍由 `WSPCanonicalTrace` 接上（PR #1364，`e138c65e`）：生成器把一次真实小网搜索写成 `WSPCanonicalTraceData.lean`，`foldTrace` 复用 Lean 模型自己的 `addStatsLayer` 折回七个计数，`traceTreeOk` 校验节点进出栈与分支后继层；`scripts/wsp_trace_align.py` 在 CI 逐字比对生成文件。该对拍覆盖事件语言、计数折叠与树形约束，不声称 Lean 用 Rust 网逐节点重算整棵搜索树。默认 `searchBestBoundedCost` 仍返回计数 0，要切到 `searchBestBoundedCostCounts` 只差换入口（整记录等式已就绪）。登记为 `WSP-ISSUE-0007`（mitigated）。

### 5.2 `bounded` 计数

Rust `stats.bounded` 是 `pruned` 的子集，触发点在 `canonical.rs:256–259`：当前层所有有符号置换的最小键仍大于 incumbent 对应层键时，整棵子树剪掉。

已落地（`WSPCanonicalBoundedSearch`）：剪枝判定与精确性。关键发现是**不必扩 incumbent 的类型**——incumbent 整键在 `pre.length` 之后的等长段就是 `best_layer`，所以 `layerLowerPruneExact (pre, lb, best.1)` 三个列表就能复刻 Rust 的条件；`searchBestPrefixLayer_eq_mergeBest` 证两层早退合起来不改变结果，`layerLowerPruneExact_fires_not_prefix` 给非平凡见证。

已落地（`WSPCanonicalBoundedStats`，PR #1343）：单列表计数。`SearchStats` 已有 `bounded` 字段，`searchBestLayerStats` 在层下界分支同时给 `pruned` / `bounded` 各记 1，`searchBestLayerStats_bounded_le_pruned` 证 `bounded ≤ pruned`，`searchBestLayerStats_best_eq` 证统计折叠仍选 `searchBest` 的网。两列表无预算版也在 `WSPCanonicalCostBoundedStats`（PR #1348）：下界取 `mid` 的 `keyMin?`、递归走 `kept`，`searchBestStatsCountsLayer` 在层下界分支同时记 `pruned` / `bounded`，`..._best_eq` 与五字段搜索逐节点一致，根调用落到 `searchBest kept`；`bounded ≤ pruned` 同样逐节点保持。

已接（PR #1351，`1a7368f8`）：两列表预算 DFS（`searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer`）与 zipper 实例；层下界早退只扣节点、不扣扫描，成功侧整记录统计与预算守恒已证。Rust 侧逐节点 trace（PR #1360）在 `p5::trace_events_fold_to_search_stats` 把 `LayerPrune` 数折回 `stats.bounded`，并核对早退节点没有 `Expand`。

已完成：Rust trace 逐事件喂给 Lean 的机械对拍（PR #1364，`e138c65e`）。`WSPCanonicalTrace` 定义 `Event`、`foldTrace` 与 `traceTreeOk`；生成器把固定小网的真实搜索事件写成 `WSPCanonicalTraceData.lean`，7 条计数定理与 1 条树形定理均为 `by decide`；`scripts/wsp_trace_align.py` 在 CI 逐字比对生成文件。覆盖事件语言、七个计数与树形约束，不声称整棵搜索树由 Rust 网在 Lean 内逐节点重算。

登记为 `WSP-ISSUE-0003`（mitigated：数学核心在 `347688a8` 建模，单列表计数在 PR #1343，两列表预算与 trace 在 PR #1351 / #1360，跨语言机械对拍在 PR #1364）。

### 5.3 Rust 控制流锚点

已闭合：

- `search` 循环体语句级顺序：`WSPCanonicalSearchLoop` 的 `applySeq` / `loop` 按 `path.extend` → 规则顺序应用 → 可选 `seen.insert` → `branch` → 递归 → `path.truncate` 建模；`loop_apply_fail` 证规则失败时路径已扩展，`loop_dedup_hit` / `loop_dedup_miss_ok` / `loop_dedup_miss_err` 对拍去重命中、未命中与递归错误分支，`loop_no_dedup_*` 对拍 1024 门槛关闭去重，`loop_ok_path` 证成功返回时路径恢复，`loop_ok_events_close` 证成功结束以 `close layer` 收尾；
- `SafeChecked` 与 Rust `GaugeRule::check` 的两处结构差：`SafeChecked` 只要求目标相邻两层局部 `Shape`（不再要求整栈 `StackShaped`），`WSPGaugeRuleCheck.safeChecked_nonStackShaped_swap` 钉住非栈形网络仍可检查；残差层守卫由 `SafeCheckedPlain` 的 `PlainRule` / `PlainPair` 掩码表达，Rust 锚点为 `gauge_check_construction::non_stacked_net_is_rejected_at_construction` 与 `resid_gauge`；
- `choices_at_min_layer_key` 的 `(kept, skipped)` 逐分支对拍：Rust `choices_probe.rs` + `GaugeChoices` 向量 + Lean `WSPGaugeChoiceFast`（行表、预筛表、kept/skipped 逐例 `decide`，含零行 tie 与重复行）；`choicesAtMinLayerKeyFast_eq` 把结构递归可执行版接回原 `choicesAtMinLayerKey`；
- `canonicalize_impl` 返回值状态机：`WSPCanonicalEntry.canonicalRecord_selected_wiring` 覆盖 `prePath`、first-min 状态对应的选中索引路径、`net` / `rule` / 七个计数与 `candidates` 接线，并证 `canonicalRecord_rule_apply_eq_net`（`rule` 含前缀作用在原网上等于记录 `net`）；
- 候选两两不同性：已确认不是必要前提，且在重复行时是伪命题（两行相同/取反后同层）；由 `netKey_inj_of_state_shaped` 与去重 search 的 `hcong` 抵消，不再列为缺口；
- `stats` 与预算截断在搜索层的集成：`WSPCanonicalCostSearch` / `WSPCanonicalCostBoundedStats` / `WSPCanonicalFuelSearch` / `WSPCanonicalTrace` 与 `WSPCanonicalTraceData` 已有逐节点 trace、统计折叠与预算/去重契约；跨语言具体小网的 `rule` / 最终网对拍由 `WSPCanonicalTraceData` 覆盖。

边界：不声称对整个 Rust 函数做逐指令 refinement；事件层 trace 与逐分支向量是可执行的机械对拍锚点。

### 5.4 完整端到端 refinement

`#10` 的 Lean 侧已闭：预算成功 ⇒ 选中状态等于 `normalizeNet` 的 first-min 选中网，计数版也落到同一状态；zipper 索引路径已提升成完整 `GaugeRule` 列表，整条 `RulesSafeL`、任意输入前向逐位不变、折成 Rust `compose_rules` 同形单条 `Seq` 的 `Safe` 与前向不变都已证（PR #1369 / #1370）。跨语言侧已把 Rust 实际选中规则、`compose_rules` 的 `Seq` 树、原网与最终层表写进 fixture，证 `sameRule` / `sameLayers` 的 Bool 比较可靠，并把候选规则序列逐条提升到 `SafeChecked`（PR #1373 / #1375 / #1376 / #1377 / #1378）；通用 `compose_rules` 等价由 PR #1383 闭合。`setScale` 的位模式判定与 `SafeChecked` 已双向闭合（PR #1474 / #1480：`scaleGate_iff_safeChecked`，`0 < decode b ↔ checkScale b = true`）。`SafeChecked` 相对 Rust `GaugeRule::check` 的两处结构差已闭：`SafeChecked` 只要求局部 `Shape`，不要求整栈 `StackShaped`；残差层守卫由 `SafeCheckedPlain` 的外部掩码 `PlainRule` 表达（结构规则拒绝第 `k` / `k+1` 层为残差，`SetScale` 放行），Rust 锚点为 `gauge_check_construction::non_stacked_net_is_rejected_at_construction` 与 `resid_gauge`。§5.3 的控制流锚点已闭合（`search` 循环体由 `WSPCanonicalSearchLoop` 建模，`choices` 逐分支由 `WSPGaugeChoiceFast` + `GaugeChoices` 对拍，返回值状态机由 `WSPCanonicalEntry` 接线）；剩余边界只是不声称对整个 Rust 函数逐指令 refinement。

### 5.5 已证伪 / 不再作为目标

- “`normalize` 前后最小键相同”是假命题（`normalizeNet_single_layer_searchMin_ne`）。
- `searchBestStatsCost` 与 `searchBestStats` 整记录不相等，只能证 `best` 投影（扫描初值不同）。
- 三值输入含 `Unknown` 时，`False` 非自环的一般 DFA 不满足 `runCellAccept` 等式（`nonSelfFalseDfa_unknown_ne`），`hstep` / `_selfFalse` 是真实边界。

## 6. 任务板

| 编号 | 状态 | 内容 |
|---|---|---|
| #1–#9 | completed | 补丁事务、编码、工程门禁、DFA 编译、冒泡、规则安全、bias/残差、端到端骨架 |
| #10 | completed | 端到端 `canonicalize` refinement；预算 → `normalizeNet`、`GaugeRule` 列表写回、整条 `RulesSafeL`、单条 `Seq` 前向不变已接；Rust 选中规则 / `Seq` 树 / `sameRule` / `sameLayers` fixture 与候选规则 `SafeChecked` 已接，`AdjacentCols` 已穿过 `step` / `run` 把整条 `RulesCheckedL` 提到 first-min 选中状态；通用 `compose_rules` 等价与 `setScale` 位模式 / `SafeChecked` 双向等价已闭；`SafeChecked` 局部形状与 `SafeCheckedPlain` 残差守卫、`search` 循环体语句级顺序（`WSPCanonicalSearchLoop`）、`choices_at_min_layer_key` 逐分支向量（`WSPGaugeChoiceFast`）、`canonicalize_impl` 返回值状态机（`WSPCanonicalEntry`）均已闭合；边界是不声称逐指令 refinement |
| #11 | completed | **隐性推理最小实验（三位数加法）**：`benchmarks/wsp-internal-logic` 新增 `addition.rs` / `--addition`，手写 5 层三值网 `[73,75,75,66,56,28]`（21,614 trits）；`D_out` 全部 1,000,000 对输出 `diff=0`；`D_carry` 4096 对隐藏进位 `c1@L0.38 / c2@L1.74 / c3@L2.65` 读数 `read_diff=0`、24,576 次强制进位干预 `intervention_diff=0`；单点故障行内 `repair` 恢复 `D_out` / `D_carry` 行为但绕过进位机制（`intervention_diff=1024`），负结果与复算见 `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md` §16；Lean 锚点 `lean/TritFormal/WSPLogicAddition.lean` 已补（模型级：行族 / 逐列进位语义，`addition_net_eq_ref` / `addition_carries_eq_ref` / `addition_forced_eq_ref` / `forced_carry_changes_output`；不逐位复刻 21,614 个权重） |
| #12 | completed | 分支盘点与归档（30 + 4 个已合并分支，见分支地图） |
| #13 | completed | 预算解释器与根契约；计数 / `bounded` 留在 §5 |
| #14 | completed | 计数感知统计累加器与解释器（PR #1317） |
| #15 | completed | 计数感知预算 DFS 与擦除契约（PR #1319） |
| #16 | completed | 根计数搜索的统计与最优状态契约（PR #1321） |
| #17 | completed | 计数版根搜索接到 zipper 与 `normalizeNet`（PR #1327） |
| #18 | completed | 计数不超扫描不变式（PR #1329） |
| #19 | completed | 预算版计数结果与无预算 `searchBestStatsCounts` 的整记录相等 |
| #20 | completed | 层下界早退（`stats.bounded`）的剪枝判定与精确性（`WSPCanonicalBoundedSearch`，PR #1341，合并 `347688a8`） |
| #21 | completed | `stats.bounded` 单列表计数：`SearchStats` 加 `bounded` 字段、`bounded ≤ pruned`、统计折叠仍选 `searchBest`（`WSPCanonicalBoundedStats`，PR #1343，合并 `8e8958e5`） |
| #22 | completed | `bounded` 两列表无预算计数：`searchBestLayerKept` / `searchBestStatsCountsLayer`，下界取 `mid` 的 `keyMin?`、递归走 `kept`，根调用仍选 `searchBest kept`（`WSPCanonicalCostBoundedStats`，PR #1348，合并 `7b33846c`） |
| #23 | completed | `bounded` 接两列表逐节点预算 DFS：`searchBestCostCountsLayer` / `searchBestBoundedCostCountsLayer`，层下界早退只扣节点、不扣扫描，成功侧整记录统计与预算守恒已证；zipper 实例用 `ZipperInv` 不变量接到 `searchBestBoundedCostCountsLayer_zipper_some_stats` / `..._some_state_eq_searchBest` / `..._normalizeNet_some_state_eq_selected`；Rust 侧 `bounded_pruned_nodes_consume_node_budget` 对拍预算边界（PR #1351，合并 `1a7368f8`） |
| #24 | completed | canonical 搜索逐节点统计 trace：`Visit` / `PrefixPrune` / `LayerPrune` / `Leaf` / `Expand` / `Branch` / `Close`，`p5::trace_events_fold_to_search_stats` 核对树形闭合与 `nodes` / `pruned` / `bounded` / `filtered` / `deduped` / `scanned`；`signed_permutation_layer` 拆到 `canonical/perm.rs`，trace 状态在 `canonical/trace.rs`（PR #1360，合并 `84446254`） |
| #25 | completed | Rust trace → Lean 机械对拍：`WSPCanonicalTrace` 的 `Event` / `foldTrace`（复用 `addStatsLayer`）/ `traceTreeOk`，生成器把一次真实小网搜索写成 `WSPCanonicalTraceData.lean`，7 条计数定理与树形定理 `by decide`；`scripts/wsp_trace_align.py` 与 `lean.yml` 常驻逐字比对（PR #1364，合并 `e138c65e`） |
| #26 | completed | 选中状态写回完整 `GaugeRule` 列表：`WSPCanonicalWriteback` 的 `step` / `run` / `PathValid` / `run_spec` / `writeback_layers` / `writeback_net`，`WSPCanonicalWritebackPath` 的 `ixStep` / `ixPathsFrom` / `exists_ix_of_mem_statePaths` / `selected_writeback_rules` / `selected_writeback` / `selected_writeback_layers`（PR #1369，合并 `9dd946ff`） |
| #27 | completed | 写回规则表整体 `Safe` 且前向不变：`step_stackShaped` / `run_safe` / `run_forward_eq`，选中路径的 `selected_writeback_rules_safe` / `selected_writeback_rule_safe`；单条规则用 `foldSeqRules` 折成 Rust `compose_rules` 同形左嵌套 `Seq`（PR #1370，合并 `e9cb3258`） |
| #28 | completed | Rust 选中规则 fixture：`WSPCanonicalRuleTrace` 的 `RuleAtom` / `decodeRules` / `sameRule`，生成 `fixtureSelectedRules` 并重放 (PR #1373，合并 `be724a4a`) |
| #29 | completed | `compose_rules` 的 `Seq` 树送进 Lean：`fixtureComposedRule` 递归渲染左嵌套 `Seq`，`sameRule` 比较原树与 `foldSeqRules` 原子表 (PR #1375，合并 `f3652830`) |
| #30 | completed | `sameRule` 可靠性 + 组合规则结构相等：`sameRule_eq_true`，生成定理改为 `fixtureComposedRule = foldSeqRules (decodeRules fixtureSelectedRules)` (PR #1376，合并 `9531302d`) |
| #31 | completed | `sameLayer` / `sameLayers` 可靠性 + 规则作用层表相等：`sameLayer_eq_true` / `sameLayers_eq_true`，`fixture_composed_rule_apply` 升级为 `(fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers` (PR #1377，合并 `17099a1f`) |
| #32 | completed | 候选规则序列逐条通过 `SafeChecked`：`candidateSwaps_succ_lt`、`RulesCheckedL`、`swapRules_checkedL` / `negRules_checkedL`、`candidateRules_checkedL`，并接到 `RulesSafeL` / 前向不变 (PR #1378，合并 `4f31fed3`) |
| #33 | completed | `AdjacentCols` 穿过 zipper 的 `step` / `run`：`AdjacentColsFrom` / `AdjacentCols`、`adjacentCols_split` / `adjacentCols_step`、`RowsPositive` + `adjacentCols_of_stackShaped`（含 `stackShaped_not_imp_adjacentCols` 反例）、`run_checked`、`selected_writeback_rules_checked` (PR #1381，合并 `8d4cc09d`) |
| #34 | completed | `compose_rules` 通用模型：`composeFrom`（`Option` 累加器对应 `is_empty` 分支）/ `composeRules`、`composeFrom_some`、`composeRules_cons_eq_foldl`、`composeRules_eq_foldSeqRules`（任意规则表）、`composeRules_apply`、`composeRules_concat` / `_of_ne_nil`（左嵌套）、`atomCount` + `composeRules_atomCount` / `decodeRules_atomCount`（叶子数 = 原子数）、`rulesSafeL_composeRules_safe`、`composeRules_decodeRules` (PR #1383，合并 `d16c8926`) |
| #35 | completed | `SetScale` / `bias_f32` 的 f32 判定按位模式建模：`WSPF32Bits` 的 `expField` / `mantField` / `negative` / `isNaNb` / `isInfb` / `isFiniteb` / `checkScale` / `allFinite`，`isFiniteb_iff_not_nan_inf`、`checkScale_iff`、`allFinite_iff` 与 12 条具体位模式引理；Rust 同表测试 `crates/trit-wspace/tests/f32_scale_bits.rs`（12 条表 + 1024 条指数域 + 约 1.5k 条正负样本）(PR #1389，合并 `ba42bd1a`) |
| #36 | completed | 残差跳连下的 gauge 反例：`WSPSkip` 追加 `addSign_neg_self`、`layer1` / `twoLayer`、`skip_single_row_abstains`、`plain_negate_row_left/_right/_invariant`、`skip_negate_row_left/_right/_breaks`；Rust 同数值测试 `crates/trit-wspace/tests/residual_gauge.rs`（4 条），钉住 `normalize_rules` 对残差层报 `Error::Wire` 是**必要**的 (PR #1391，合并 `2567ab4f`) |
| #37 | completed | `NegateRow` 与 `bias_f32` 的同号约束：新模块 `WSPNegateBias`（`Row` / `Coherent` / `negate` / `negateTritOnly`、`signOf_neg_int`、`negate_coherent`、`negate_negate`、`negateTritOnly_breaks(_generic)`）；Rust `Layer::negate_row` 让 `bias_f32` 一起翻，测试 `crates/trit-wspace/tests/negate_bias.rs`（6 条）(PR #1393，合并 `b20ebb9a`) |
| #38 | completed | `Patch::diff` 的幅度盲区：新模块 `WSPDiffExact`（`Edit` / `stepF32` / `runF32`、`stepF32_eq` / `runF32_eq`、`feasible` / `no_patch_reaches`、`unreachable_of_sign_flip` / `setBias_clears`）证"任何编辑只能保留或清空 `bias_f32`"；Rust 新增 `Patch::diff_exact`（`diff` 行为不动，`resid` / `bias_f32` 两道门 + 保守拒绝），测试 `crates/trit-wspace/tests/diff_exact.rs`（6 条）(PR #1397，合并 `c75cf994`) |
| #39 | completed | `bias_f32` 按位模式比：`WSPF32Bits` 末节 `Mag` / `writeBias` / `writeBias_eq_or_none` / `unreachable_of_ne` / `posZero_ne_negZero_bits` / `negZero_mag_unreachable` 钉住"±0 数值同零、位模式不同"；Rust `edit/exact.rs` 的 `same_bits` 改用 `to_bits()`，测试 `crates/trit-wspace/tests/bits_exact.rs`（5 条，含 `NegateRow` 造 `-0.0`）(PR #1398，合并 `9f701beb`) |
| #40 | completed | `diff_exact` 认「目标幅度为空」可达：`WSPDiffExact` 补 `clearMag` / `runF32_clear` / `feasible_iff_exists`（可行 ⇔ 存在补丁）；Rust 把幅度门拆到 `edit/exact/mag.rs::reconcile`，目标为空时补一条不改三值的 `SetBias`，测试 `crates/trit-wspace/tests/mag_clear.rs`（6 条）(PR #1405，合并 `0f77b180`) |
| #41 | completed | `NegateRow` 的 `bias_f32` 写回：新模块 `WspF32Negate` 的 `flipBias` / `flipBias_revert` / `negate` / `negate_revert`（取反翻符号位、翻两次回原样），`WspJournal` 加 `WF32Back.negateRow` 并接 `applyWF` / `undoOfWF` / `applyBackWF`，`journal_negateRow_f32_vector` 钉住 `0x00000000 → 0x80000000` 与撤销回原 (PR #1408，合并 `417a9f1bc016418d9a5508517dc89eda6aa5f23f`) |
| #42 | completed | `diff_exact` 的充分方向：位模式相同、目标幅度非空、但补丁里已有同层 `SetBias` 时目标不可达（`set_bias` 清空整层），旧实现直接放行会返回“施加后幅度变空”的补丁；`mag::reconcile` 首档加这条拒绝，`same_bits` / `clears` / `ensure_clear` 拆到 `edit/exact/mag/bits.rs`（`mag.rs` 42→31 行），测试 `crates/trit-wspace/tests/diff_exact_bias_clear.rs`（3 条）；Lean 补 `runF32_nil_of_mem_setBias` / `runF32_ne_self_of_setBias` (PR #1411，合并 `4ca89e2a9ff5745a8986ada84a89166f16557fba`) |
| #43 | completed | 幅度模型的**逐层版**：`WSPDiffExact` 是单层模型（`Edit` 没有层号），Rust `reconcile` 却逐层调用、`bits::clears` 只问同层 `SetBias`；新模块 `WSPDiffExactLayer` 把层号补进编辑语言（`EditL` / `Mags` / `stepM` / `runM` / `BiasAt`），证 `stepM_of_not_biasAt` / `stepM_of_biasAt` / `runM_untouched` / `runM_nil_preserved` / `runM_cleared` / `cleared_iff`，`two_layers_demo` 用 `decide` 钉住“只清点名那层” (PR #1417，合并 `195f2697adbad621b55fcf2ae8bf668c4fd0dda6`) |
| #44 | completed | `diff_exact` 的随机对拍：`crates/trit-wspace/tests/diff_exact_soundness.rs` 用确定性 LCG 造 800 张同形状小网（1–2 层、1–3 列，`bias_f32` 含 `±0.0` 与整层留空），只检查 `Ok` 分支——`apply` 后 trits / bias / resid / scale 位模式 / `bias_f32` 位模式必须全同，另两条钉住“三值编辑不动幅度”与 `±0` 位模式，`#1411` 之后未再抓到反例 (PR #1416，合并 `bbdba7713983c3f1b08ac302afe5e407e414e143`) |
| #45 | completed | 两层幅度模型之间的**投影定理**：`stripEdit` / `layerEdits` 把补丁筛成“只含第 `l` 层、去掉层号”，`stepM_getElem?` / `runM_getElem?` 证第 `l` 层读数等于 `runF32` 跑投影补丁，`runM_getElem?_none` 说越界层不会被创建，`runM_ne_of_biasAt` 把 `runF32_ne_self_of_setBias` 搬到逐层 (PR #1421，合并 `47eaa20a236de7d158a23395244b7d30f168662e`) |
| #46 | completed | `writeBias` 模型修正：旧定义 `if m = some b then m else none` 保留了“位模式相同就保幅度”的分支，而 `net.rs:270` 的 `set_bias` 是**无条件** `bias_f32.clear()`（#1411 修的就是这种误判）。参数改成“这一层有没有同层 `SetBias`”（`Bool`），新增 `writeBias_true` / `writeBias_false` / `writeBias_clears_same_bits`，`unreachable_of_ne` / `negZero_mag_unreachable` 按新签名调整 (PR #1423，合并 `7706167e6ae09d58a5207cb9ac2af164fd22d86b`) |
| #47 | completed | 幅度可达性定理的**范围修正**：`runF32_eq` / `no_patch_reaches` 原先声称“任意补丁”，但 `SwapRows` / `NegateRow` 在 Rust 里会置换 / 取反 `bias_f32`（`[3]` 能被送到 `[-3]`）。新增 `Pointwise` / `PointwisePatch`（只认 `SetTrit` / `SetBias` / `SetScale`），三条定理都带这条前提；Rust 锚点 `tests/diff_pointwise.rs` 用 200 张随机小网钉住 `diff` / `diff_exact` 只产逐点编辑 (PR #1428，合并 `09c9b4a6e082c0b5359e094db53fbdc7222e73d2`) |
| #48 | completed | `diff_exact` 幅度门的**双向对齐**：新测 `tests/diff_exact_feasible.rs` 把 `feasible` 的判据（目标幅度为空，或位模式与源相同且补丁里无同层 `SetBias`）搬进 Rust，300 张随机单层网断言 `Ok` ⇔ 每层都可行；`Ok` 却不可行是 #1411 那类“说可达、施加后到不了”，`Err` 却全可行是过度拒绝，两侧都钉住，另加接受 / 拒绝各 ≥40 的样本量门槛 (PR #1430，合并 `4ab66322cb977a5afd2638d113b7411ccd4f0007`) |
| #49 | completed | `Journal` 的**架构守卫**：`undo` 原先直接 `layer_mut` + `set_trit`，层号越界 panic、行列对不上则静默写错位置。`Journal` 记 `apply` 时的 `arch`，新增 `arch()` / `try_undo`（不一致返回 `ArchMismatch` 且不动目标网），`undo` 保留签名改成 `expect`；实现拆到 `edit/journal.rs`（`edit.rs` 275 → 265），新测 `tests/journal_arch.rs` 钉住同架构还原、三种异架构拒绝且不留半改、`undo` panic 文案，变异条目 caught (PR #1434，合并 `518cf34b08685322118f07d23902c82b5ce7b6a4`) |
| #50 | completed | `Journal` 的**内容守卫**：架构守卫挡不住“形状对、内容变了”——`apply` 之后被别的补丁改过，`undo` 照样把旧值写回，别人的编辑静默消失。`Journal` 新增 `after`（`apply` 之后的 `codec::checksum`）与 `after()`，`try_undo` 先比架构再比校验和，不一致返回 `Error::Audit`（消息带两端校验和）且不动网；嵌套 apply/undo 仍成立。撤销入口拆到 `edit/journal/checked.rs`，新测 `tests/journal_drift.rs` 四条，两条变异条目均 caught (PR #1436，合并 `264be2befd524c6bd40e4f2cb73a29efe05893b0`) |
| #51 | completed | **行级编辑的幅度语义**：`WSPDiffExact` 把 `swapRows` / `negateRow` 投影成“不动”，但 Rust 的 `net.rs::swap_rows` / `negate_row` 确实改 `bias_f32`（前者在非空时 `swap`，后者 `get_mut` 取负）。新增 `lean/TritFormal/WSPDiffExactRow.lean`：`stepMag` / `runMag` 给出真实动作；`runMag_ne_nil` 与 `runMag_nil_imp_mem_setBias` 合成“`[]` 只能由 `setBias` 造出来”，正是 `reconcile` 首档“目标为空、源不为空 ⇒ 必须清空”的依据；四条并排示例（`[3] → [-3]`、`[1,2] → [2,1]` 对 `runF32` 报原值）钉住 `Pointwise` 前提的必要性。顺带修正模块头“`List.set` 越界补零”的错误说法——Lean 是原样返回。`lake build` 322 jobs，`lean_axioms` 167 文件 0 sorry / 0 axiom (PR #1439，合并 `e61e6e8056a7412797b66b2c0dcc4138e15515a5`) |
| #52 | completed | **行级编辑的逐层语义**：`WSPDiffExactRow` 给了行级动作、`WSPDiffExactLayer` 给了层，但层模型里 `swapRows` / `negateRow` 仍被当成不动，而 Rust 的 `reconcile` 逐层调用、`net.rs::swap_rows` / `negate_row` 只改自己那层。新增 `lean/TritFormal/WSPDiffExactRowLayer.lean`：`layerOf` / `editOf` / `stepRL` / `runRL` 把行级动作落到点名层；投影定理 `runRL_getElem?` 证第 `l` 层读数 = 筛出同层编辑后跑单层 `runMag`；`runRL_nil_imp_mem_setBias`（非空跑成空 ⇒ 必有该层 `setBias`）与 `runRL_ne_nil`（无该层 `setBias` ⇒ 非空保持非空）对任意 `EditL` 序列成立，`reconcile` 首档判定不再依赖 `Pointwise` 前提。`lake build` 324 jobs，`lean_axioms` 168 文件 0 sorry / 0 axiom (PR #1442，合并 `3927909a2071a0cd06cb4e8cdbf2ed5511a50744`) |
| #53 | completed | **`diff_exact` 的行级 gauge 搜索**：Lean 侧 #1439 / #1442 只证了“行级编辑不清空幅度、不改写别层”，Rust 的 `Patch::diff_exact` 仍只会逐点，行序 / 整行符号的差异一律保守拒绝。新增 `crates/trit-wspace/src/edit/exact/rows.rs`：`row_matches` 逐行比对三值、偏置、`scale` 位模式与 `bias_f32` 位模式（取反时三值与幅度一起翻、`scale` 不动，`-0.0` 与 `0.0` 因比位模式而可区分）；`gauge_ops` 逐位置贪心找可对上（或取反后对上）的行，需要时先 `NegateRow` 再 `SwapRows`，任何位置找不到就整体 `None`；`align` 把成功的编辑作用到 `work` 并写入补丁。`exact.rs` 收成 35 行门面：arch → 逐层 resid + `rows::align` → 追加残余逐点 → `mag::reconcile`，`mag.rs` 语义未改。连带行为变化：`diff_exact` 不再只发逐点编辑，±0 差异可由一条 `NegateRow` 达成（`bits_exact` 断言随之改写，`diff_pointwise` 对 `diff_exact` 改为 apply-equals）。新测 `tests/diff_exact_rows.rs`（可达性 / scale-only / 5×8 置换取反往返）与 `tests/diff_exact_rows_mag.rs`（纯幅度换位必须发 `SwapRows`；单点幅度改写仍拒绝）；两条变异条目均 caught (PR #1451，合并 `56c6816d66fb36640d193df4902b68f0bd015e2f`) |
| #54 | completed | **`setScale` 的位模式门接上 `SafeChecked`**：`WSPGaugeRuleCheck` 管层 / 行界，`WSPF32Bits.checkScale` 管位模式，两半各自成立但没接起来；`SafeChecked` 写的是 `0 < value : Rat`，Rust 手里的 `value` 是 f32，能出现 `NaN` / `±∞` / `-0.0`。新增 `lean/TritFormal/WSPGaugeScaleCheck.lean`：`ScaleGate n k row b` 把三条前提并起来（层存在、`row < rows`、`checkScale b = true`）；`scaleGate_bits_iff` 把 `checkScale` 化成符号位 0 / 指数域非全 1 / 位模式非零；`scaleGate_safeChecked` 在给定 `toRat : Bits → Rat` 且把通过的位模式解成正数时推出 `SafeChecked`，`safeChecked_scaleGate` 反向带 `∃ b, v = toRat b`（`Rat` 的 `1/3` 没有 f32 位模式）；`2×2` 单层上的行 / 层越界与 NaN 反例钉住两侧独立。Rust 新测 `tests/gauge_scale_check.rs` 走同一张 12 项位模式表。`lake build` 326 jobs，`lean_axioms` 169 文件 0 sorry / 0 axiom (PR #1459，合并 `c518f30bb952c675e03e7d8f82c5bb374cee0617`) |
| #55 | completed | **残差层的结构 gauge 守卫**：跳连层输出是 `sign(act(x) + x)`，`NegateRow` / `SwapAdjacent` 只翻 `act` 不动 `x`，规则级入口原本不设防（`normalize_rules` 已拒绝，`GaugeRule::check` / `patch` 没有）。新增 `crates/trit-wspace/src/gauge/resid.rs`：`plain_layer` 同时检查目标层与下一层的 `resid`，由 `next_layer` 统一调用，三条结构规则出口共用；`SetScale` 不参与三值前向，继续放行。新测 `tests/resid_gauge.rs`：2×2 网手工写出取反后的网断言前向不同（锚定 Lean `TritFormal.WSP.SkipConn.skip_negate_row_breaks`），并钉住目标层 / 下游层两种拒绝、失败 `apply` 不改网络、残差层改 `scale` 仍合法。Rust 侧无 Lean 改动，`lake build` 仍 326 jobs。变异 `wspace: 结构规则不查残差层` caught (PR #1463，合并 `611c99310da25c2124107b2faa5e12b657f6198b`) |
| #56 | completed | **2×2 残差层的 gauge 反例**：`WSPSkip` 原本只有 2 层 1×1 的 `skip_negate_row_breaks`，现在补上 2×2 同形反例，数值与 `tests/resid_gauge.rs` 完全一致。新增 `resid2x2` / `resid2x2Neg` / `plain2x2` / `plain2x2Neg` / `twoLayer2x2`，以及 `resid2x2_forward`（原网 `(1,0)`）、`resid2x2_negated_forward`（取反后 `(1,-1)`）、`resid2x2_negate_breaks`（两者不等）三条 `decide` 定理。无新模块，`lake build` 仍 326 jobs，168→169 文件不变 (PR #1467，合并 `4040f41f8949f1bfdebc3934a3bd0a18efd2d88f`) |
| #57 | completed | **跳连长度检查进模型**：`WSPSkip` 原来明确把 `residual::skip` 的 `Error::Shape` 分支排除在外（`List.zipWith` 会截断）。新增 `skipChecked next prev`：长度相等返回 `some (zipWith addSign next prev)`，否则 `none`；`skipChecked_none_iff` 钉住“只有长度不等才报错”，`skipChecked_some_iff` 给出成功路径的充要条件，`skipChecked_length` 证成功时输出长度等于激活长度。`SkipLayer.actChecked` 把检查接到层上：关跳连恒 `some (l.act x)`，开跳连走 `skipChecked`；`actChecked_skip_on_none_iff` / `actChecked_skip_on_some_iff` 分别对齐报错条件与良构返回。无新模块，`lake build` 仍 326 jobs (PR #1470，合并 `d024ae1a421abff7250abd32af528fe74772ea5e`) |
| #58 | completed | **`setScale` 位模式解码到有理数并证明正性**：`WSPGaugeScaleCheck` 原先只能把 `toRat` 的正性当显式假设（`scaleGate_safeChecked` 带 `hpos`）。新增 `expNat` / `mantNat` 与 `decode`：按 IEEE-754 binary32 把位模式解成精确有理数值（subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`；非有限位模式置 0 进行域外补全）；`decode_pos` 证 `checkScale b = true → 0 < decode b`：subnormal 非零由 `WSPF32Bits.mantField_ne_zero_of_zero` 提供，normal 由 `2^23 + m > 0` 提供。`scaleGate_safeChecked` / `safeChecked_scaleGate` 改用 `decode`，去掉 `toRat` 正性假设；另补 `decode_one` / `decode_half` / `decode_minSubnormal` / `decode_maxFinite` / `decode_posZero` / `decode_nan` 六条与 `gate_*` 同表的具体值锚点。无新模块，`lake build` 仍 326 jobs (PR #1474，合并 `de35f32d6840dd7b0661d196358cc391377b4ca9`) |
| #59 | completed | **`decode` 补上符号位并证明 `decode_pos_iff` 闭合 `setScale` 门**：上一版 `decode` 只看指数与尾数，负有限位模式会被解成正数。拆出绝对值 `magnitude`（subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`、非有限补 0），`decode` 按 `F32Bits.negative` 取正负；新增 `magnitude_nonneg`、`magnitude_pos_of_checkScale` 与 `decode_pos_iff`（`0 < decode b ↔ checkScale b = true`）。`safeChecked_scaleGate` 对固定 `decode b` 不再需要额外假设，和 `scaleGate_safeChecked` 合成 `scaleGate_iff_safeChecked`；任意 `Rat` 值的反向由 `safeChecked_scaleGate_value` 给出（只需 `∃ b, v = decode b`）。补 `decode_negZero` / `decode_negNan` / `decode_negOne` / `decode_negHalf` 四条负号位锚点。无新模块，`lake build` 仍 326 jobs (PR #1480，合并 `af34deab35b684359ea802cbfa68bf7993cec1c9`) |
| #60 | completed | **权重空间编辑计划（proof-carrying edit plan）**：新模块 `trit_wspace::plan`。`gauge.rs` 的 `SignedPerm` / `GaugeAlignment` / `align_gauge` 做普通层有符号置换对齐、残差层 `Q_l = Q_{l-1}` 耦合与输出层 `Q = I`；`row.rs` 的 `RowConstraint` / `solve_row` 把普通 / 残差层行 margin 约束化为整数线性不等式，迭代加深最小三值改动并返回 `RowCheck`；`lift.rs` / `mod.rs` 的 `plan_edits` 先在输出层求解，失败时在预算内回推隐藏行，编译为事务性 `Patch`，`verify_plan` 只做整数复核。新测 `tests/plan_edit.rs`（8 条），4 条变异均 caught；登记模块预算与职责面台账，并写入 `.github/lean-pending.txt`。无 Lean 改动 (PR #1487，合并 `c458296e8d3e052fb81a3e91e0f068f91b6d2f71`) |
| #61 | completed | **编辑计划失败诊断与小网穷举对拍**：修复 `plan::row::target_clauses` 残差层不可达 `(skip, target)` 组合误给可行约束的问题（改为矛盾约束 ⇒ `Infeasible`）；新增 `plan_edits_detailed` / `PlanOutcome` / `PlanFailure` / `PlanFailureReason` 区分行无解、行 / 总预算耗尽、无隐藏候选、隐藏候选耗尽与复核失败，`plan_edits` 签名不变；拆出 `plan/types.rs` 与 `plan/candidates.rs` 守住模块预算；新增 `tests/plan_diagnostics.rs`（5 条）做普通 / 残差行求解与单层计划穷举对拍、随机两层网健全性与诊断一致性、失败分类断言。3 条新增变异均 caught；无 Lean 改动 (PR #1492，合并 `75b0d96a813a4c52d5ad5d649abd6d61fcaa75fd`) |
| #62 | completed | **编辑计划验证器的 Lean 小内核**：新增 `lean/TritFormal/WSPPlanVerify.lean`，建模残差三值前向、`oracleExact`、`RowCheck` / `verifyRowChecks`、`PlanStep` / 补丁编译与事务应用、`stepOk` / `stepsOk` 与 `verifyPlan`；证 `verifyRowChecks_sound`、`stepOk_sound`、`verifyPlan_sound`、`verifyPlan_oracle_exact`、`verifyPlan_row_checks_sound`；四条 `by decide` 夹具钉住接受与三类篡改拒绝；根导入 / 模块地图各补一行。`lake build` 330 jobs，公理仅 `propext` / `Quot.sound`；未改 Rust，`plan/**` 仍在 `.github/lean-pending.txt` (PR #1494，合并 `eebbd94eec4c7c3cdbf662990e0b4cd9f8b10559`) |
| #63 | completed | **编辑计划验证器的 Rust↔Lean 向量对拍**：新增 `crates/trit-wspace/examples/lean_vectors/plan.rs`，用真实 `Net::new` / `Oracle::new` / `EditPlan` / `verify_plan` 生成 17 个 `PlanCase`（9 接受 / 8 拒绝）；`WspVectors.lean` 新增 `PlanCase` 转换函数、`planCases` 与 `plan_verify_agree`，由 Lean `WSPPlanVerify.verifyPlan` 逐例 `decide`；`.github/lean-scope.txt` 纳入 `plan/mod.rs`（仅 `compile_patch` / `verify_plan`），`.github/lean-pending.txt` 收窄为 `plan/{candidates,gauge,lift,row,types}.rs`。`lake build` 330 jobs，`lean_axioms` 171 文件 0 sorry / 0 axiom、`native_decide` 22/22；`module_budget` / `god_object_surface` / `fmt` / `clippy` / `wsp_lean_align` / `lean_scope` 全绿 (PR #1499，合并 `3255b8c3842f697f2f8f02c9b3cffdb45de7bbd6`) |
| #64 | completed | **编辑计划 gauge 对齐的 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSPPlanGauge.lean`，建模 `SPerm` / `transformLayer` / `rowMatches` / 贪心 `matchRows` / 残差耦合与输出层约束下的 `alignGauge` 并证 `alignGauge_sound`；新增 `examples/lean_vectors/gauge.rs` 生成 10 个 `GaugeCase`（5 接受 / 5 拒绝），`WspVectors.lean` 的 `gauge_align_agree` 逐例 `decide`；`.github/lean-scope.txt` 纳入 `plan/gauge.rs`，`.github/lean-pending.txt` 收窄为 `plan/{candidates,lift,row,types}.rs`。`lake build` 334 jobs，`lean_axioms` 173 文件 0 sorry / 0 axiom、`native_decide` 22/22；`module_budget` / `god_object_surface` / `fmt` / `clippy` / `wsp_lean_align` / `lean_scope` / `ratchet_guard` 全绿 (PR #1504，合并 `34d19901791b1418c4ce0b8b9ba957dca858949a`) |
| #65 | completed | **编辑计划行约束与求解器参照的 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSPPlanRow.lean`，建模 `targetClauses` / `clausesHold` / `rowResult` 并证 `targetClauses_iff`，建模 `maxGain` 并证 `maxGain_ge_gain`，提供穷举参照 `feasibleWithin` / `minimalChanges` 与 `feasibleWithin_empty`；新增 `examples/lean_vectors/row.rs` 生成 4 个探针用例与 7 个求解用例，`WspVectors.lean` 新增 `PlanRow` 段与 `row_probe_agree` / `row_solve_agree`；`.github/lean-scope.txt` 纳入 `plan/row.rs`，pending 收窄为 `plan/{candidates,lift,types}.rs` (PR #1513，合并 `34154ed4380633cc4d259f70d2aa6667432c1404`) |
| #66 | completed | **编辑计划 `plan::lift` 的部分 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSPPlanLift.lean`，建模 `makeStep` / `finishPlan` / `planEditsResult` / `outputConstraints`，证 `makeStep_some_sound`、`makeStep_checks_length`、`finishPlan_solved_verify`、`planEditsResult_verify`、`outputConstraints_hit`；新增 `examples/lean_vectors/lift.rs` 生成 4 个成功用例与 1 个输出行无解失败用例并提取 `makeStep` 对拍，`WspVectors.lean` 新增 `PlanLift` 段与 `lift_solved_agree` / `lift_step_agree` / `lift_row_infeasible_agree`；`plan/lift.rs` 当时因隐藏搜索语义继续留在 pending，`plan/{candidates,types}.rs` 也留 pending（后续均已补齐并移出 pending）(PR #1519，合并 `92f10e8032b7dbf4b488a59b5d4c5b806c83c35d`) |
| #67 | completed | **程序与脚本控制流 Lean 模型与向量对拍**：新增 `WSPProgram.lean`，建模 `Program::run` 的前置/补丁/后置/回滚报告与 `Script::run` 的 step / 原子与非原子序列 / when 分支 / 错误传播，证单步四路径、原子回滚/非原子保留、分支路径与报告 `failed` 语义等定理（#85 后原子错误路径也恢复入口快照）；新增 `examples/lean_vectors/program.rs` 生成 7 条 `ProgramRunCase` + 10 条 `ScriptRunCase`，`WspVectors.lean` 新增 `ProgramVectors` 段与 `program_run_agree` / `script_run_agree` 逐例 `decide`；`program.rs` 移入 `.github/lean-scope.txt` 并移出 `.github/lean-pending.txt` (PR #1544) |
| #68 | completed | **WSP2 块索引区间几何 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSP2Geom.lean`，建模 `geom::check_layer` / `geom::check` 的段长度与相接、行块连续覆盖、层终点界与相邻层不重叠，证 `blocksOk_sound`、`checkLayer_sound`、`layersOk_sound`、`noOverlap_sound`、`check_sound`、`check_consecutive_nonoverlap`、`check_false_of_overlap` 等；新增 `examples/lean_vectors/geom.rs` 用真实 `to_wsp2` / `BlockIndex::scan` 生成 15 个 `GeomCase`，`WspVectors.lean` 新增 `Wsp2GeomVectors` 段与 `geom_accept_agree` 逐例 `decide`；`wsp2/geom.rs` 移入 `.github/lean-scope.txt`，`.github/lean-pending.txt` 的 `wsp2/**` 通配收窄为显式未证明子文件 (PR #1544 续) |
| #69 | completed | **WSP2 块索引扫描 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSP2Scan.lean`，建模 `BlockIndex::scan` / `scanLayer` / `scanLayers` 的 header、版本、校验和、层数与每层段长度校验，以及 `build_blocks` / `buildBlocksFrom` 的 64 行切块；证明 `buildBlocksFrom_bounds`、`buildBlocksFrom_chain`、`buildBlocks_chain`、`scanLayers_length`、`scan_none_short`；新增 `examples/lean_vectors/scan.rs` 生成 20 条 `ScanCase`（4 合法 + 16 拒绝），`WspVectors.lean` 新增 `Wsp2ScanVectors` 段与 `scan_agree` 逐例 `decide`；`wsp2/index.rs` 当时继续留 pending 但已覆盖扫描路径（后续 #70/#71 补齐并移出） (PR #1544 续) |
| #70 | completed | **WSP2 索引随机读取 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSP2IndexRead.lean`，建模 `BlockIndex::read_layer` / `read_rows` / `read_block_raw` / `read_rows_raw` / `check_source` / `into_layer` 与 `with_scales` / `with_bias_f32` 重建校验，证 `buildLayer_fields`、`readRows_full_eq_readLayer`；新增 `examples/lean_vectors/index_read.rs` 生成 20 条 `ReadCase`（整层/整层行/块内/跨块/前缀/带 bias_f32 与坏源/坏 trit/非法 scale/非有限 bias_f32），`WspVectors.lean` 新增 `Wsp2IndexReadVectors` 段与 `index_read_agree` 逐例 `decide`；`wsp2/index.rs` 当时继续留 pending（仅 JSON 解析未建模，后续 #71 移出）(PR #1544 续) |
| #71 | completed | **WSP2 索引 JSON Lean 模型与向量对拍**：新增 `lean/TritFormal/WSP2IndexJson.lean`，建模 `BlockIndex::to_json` / `from_json`、`LayerIndex::from_json`、`RowBlock::from_json` 的字段/顺序/层号/行块公式与 `geom::check` 接线，证 `rowBlockFromJson_range` 与 `toJson`/`layerToJson` 字段投影；新增 `examples/lean_vectors/index_json.rs` 生成 36 条 `JsonParseCase` + 1 条 `JsonRenderCase`，`WspVectors.lean` 新增 `Wsp2IndexJsonVectors` 段与 `index_json_parse_agree` / `index_json_render_agree`；`wsp2/index.rs` 移出 pending 并纳入 lean-scope；`scaffold.rs` 合并模块声明保持预算 11 行 (PR #1544 续) |
| #72 | completed | **WSP2 索引流式读取 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSP2IndexIO.lean`，建模 `BlockIndex::read_layer_io` / `read_rows_io` / `check_source_io` / `read_at` / `read_f32s_at` 与 `with_scales` / `with_bias_f32` 重建，证 `checkSourceIO_eq_checkSource`、`readRowsIO_full_eq_readLayerIO`；新增 `examples/lean_vectors/index_io.rs` 用 `Cursor` 实跑生成 24 条 `IOCase`（含偏移/标志不一致四个边角），`WspVectors.lean` 新增 `Wsp2IndexIOVectors` 段与 `index_io_agree`；`wsp2/index_io.rs` 移出 pending 并纳入 lean-scope (PR #1544 续) |
| #73 | completed | **WSP2 编解码全链路 Lean 模型与向量对拍**：重写 `lean/TritFormal/WSPWire.lean` 为真实 WSP2 v2/v1 布局（无 `resid`，flags 仅 bit0 `bias_f32`，`to_wsp2` 固定写 v2），建模 `encLayer` / `decLayer` / `readFlags` / `decFile` / `toWsp2` / 分配护栏 / 尾部与跨层形状，证 `decLayer_encLayer`、`decLayers_flatMap`、`decFile_encFile`、`toWsp2_encFile`、`toWsp2_biasFFile` 与负结果 `decFile_bad_version` 等；新增 `examples/lean_vectors/wsp2_wire.rs` 生成 4 条编码 + 30 条解码用例，`WspVectors.lean` 新增 `Wsp2WireVectors` 段与 `wire_encode_agree` / `wire_decode_agree`；`wsp2.rs` / `wsp2/bytes.rs` / `wsp2/write.rs` 移出 pending 并纳入 lean-scope，当时 pending 仅余 `net.rs` / `repair.rs`，后续 #78/#79/#82 已全部闭合 (PR #1544 续) |
| #74 | completed | **容器解析器第二轮红队（R7–R12）**：修 WSP4 码长 32 移位溢出、WSP2 索引 JSON 偏移溢出裸加、分片 count 分配炸弹、分片 oracle_parent 溢出、CLI/MCP task-scale block_size=0 除零、JSON 三值 i64→i8 截断；`tests/redteam.rs` + `tests/redteam_round2.rs` 共 15 条全部通过，`docs/security/WSP-REDTEAM-STACK.md` 记录 R7–R12 |
| #75 | completed | **容器解析器第三轮红队（R13–R18）**：修分类混淆矩阵平方分配放大（类别上限 1024）、采样数无上限分配（上限 65_536）、manifest 条数合计溢出（checked_add）、MCP `wsp_shard` 的 `start+limit` 溢出、检查点计数溢出（一致性校验 + checked_add）、MCP 检查点越过分片数仍返回 valid（前缀校验）；`tests/redteam_round3.rs` 6 条通过，红队测试总数 21 条，`docs/security/WSP-REDTEAM-STACK.md` 记录 R13–R18 |
| #76 | completed | **容器栈第四轮红队（R19–R25）**：修检查点工件/oracle/计数与分片前缀未绑定（`shard::verify_checkpoint` 统一 MCP/CLI）、domain oracle 先分配 2^vars 再校验表长度、`GaugeRule::parse` 递归无深度上限、`normalize_rule` 左深 Seq 与规则表无上限（平衡折叠 + 65_536 上限 + 无 Journal 内部应用）、GPTQ bits 断言 panic、CLI 非 UTF-8 参数 panic、`Weights::to_layer_with_bias` 未校验形状切片 panic；`tests/redteam_round4.rs` 7 条通过，红队测试总数 28 条，`docs/security/WSP-REDTEAM-STACK.md` 记录 R19–R25 |
| #77 | completed | **`SafeChecked` 与 Rust `GaugeRule::check` 局部形状 / 残差掩码对齐 + `search` 循环体语句级模型**：`WSPGaugeRuleCheck` 的 `SafeChecked` 改为只要求目标相邻两层局部 `Shape`（不再要求整栈 `StackShaped`）；外部 `ResidMask` / `PlainPair` / `PlainRule` / `SafeCheckedPlain` 表达 Rust `resid::plain_layer` 对目标层与下一层残差的双拒绝（`SetScale` 放行）；新增 `WSPCanonicalSearchLoop` 按 `search` 循环体顺序建模 `path.extend` / 规则逐条 `apply` / `seen.insert` / `branch` / 递归 / `path.truncate`，证 `loop_apply_fail`、`loop_dedup_hit`、`loop_dedup_miss_ok`、`loop_no_dedup_ok`、`loop_ok_path`、`loop_ok_events_close` 等；Rust 新增 `gauge_check_construction::non_stacked_net_is_rejected_at_construction`（构造期保证整栈形状），残差拒绝 / `setScale` 放行由 `tests/resid_gauge.rs` 锚定；`WSP-HANDOFF.md` §5.3 / §5.4 / `#10` 边界同步（分支 `feat/wsp-net-repair-checks`） |
| #78 | completed | **`net.rs` f32 读数层 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSPNetF32.lean`：`Dyad` 精确二进有理数与 `decodeDyad`，`f32Mul` / `f32Add` 按 round-to-nearest-ties-to-even 逐位建模 NaN 规范化 / `∞*0` / `∞-∞` / 零符号 / 溢出 / subnormal，`signF32`、`withScalesF`、`withBiasF32F`、`rawRow` / `rawTritRow` / `readoutF`（严格顺序累加，多层与 Rust 同实现地忽略 residual 跳连）、`permuteRowsF` 与 `stateHash`（FNV-1a 64）；新增 `examples/lean_vectors/net_f32.rs` 生成 `NetF32Vectors`（21 scales、12 bias_f32、18 sign、约 26 readout、10 permute、7 分块 state_hash），`WspVectors` 全部 `decide`；`net.rs` 从 `.github/lean-pending.txt` 移入 `.github/lean-scope.txt`（`net/**` access/residual 后续 #82 已补齐）；`scripts/wsp_lean_align.py --write` 已重生成 |
| #79 | completed | **`repair.rs` 搜索控制流 Lean 模型与向量对拍**：新增 `lean/TritFormal/WSPRepairSearch.lean`：`REdit` / `sameCoord` / `patchSameCoord` / `applyEdit`、`candidates`（`Neg→Zero→Pos` 与逐行 trit→bias→行级原语顺序）、`scopedCandidates`（scope 顺序 + `BTreeSet<(layer,row)>` 升序追加 `NegateRow` / `SwapRows`）、`ROpts` / `RProbe` 探针表（Oracle loss 与 Rust 真跑 energy 的 f32 位模式；`softplus` 的 `exp`/`ln_1p` 作为外部读数边界）、`totalCmpKey` 复现 `f32::total_cmp`、稳定插入 `sortR`、`keepOk`、BFS / 半径 1、2 / 束搜索 `repairModel`；`bfsLoop` / `beamLoop` 用显式 fuel 保持内核可归约；新增 `examples/lean_vectors/repair_search.rs` 生成 18 条 `RepairSearchVectors` 用例（BFS 距离 1/2、阈值 27/26、半径 1/2、skip pairs、束宽 1、深度 3、scope 顺序、`row_ops` 的 `NegateRow` / `SwapRows`、空 scope、初态精确 keep 正反、`max_edits=0`），`repair_search_agree` `decide` 通过；`repair.rs` 移入 `.github/lean-scope.txt`（`repair/**` 后续 #82/#85 已补齐，softplus 改为无 libm 多项式）；`scripts/module_budget.py --update` 登记两个新 example |
| #80 | completed | **权重程序协议第五轮红队（R26–R28）**：修 `LowRankGate` 重复 rows/cols 的 Edit 向量分配放大（HashSet 去重 + 直接 `set_trit`，不再构造 rows×cols `Patch`，重复索引保持幂等语义）、`Layer::with_scales`/`Layer::zeros` 面积裸乘溢出（`checked_mul`）、手工深 `Seq` 绕过解析深度上限（`GaugeRule::patch` 迭代深度守卫 + `hash_rule` 改显式栈迭代）；`tests/redteam_round5.rs` 3 条通过，红队测试总数 31 条，`docs/security/WSP-REDTEAM-STACK.md` 记录 R26–R28 |


| #81 | completed | **PR #1605 CI 绿灯修复**：`repair/softplus.rs` 与 `lean_vectors/repair_search.rs` 改用 `libm::log1pf(libm::expf(v))`，消除平台 libm 造成的 `RepairSearchVectors.energy` ±1 ulp 漂移；重新生成 `scripts/god_object_surface.json` 登记 `net_f32.rs` / `repair_search.rs` 类型与 `semantic/gate.rs::LowRankGate`；本地 `C053` 三 crate 测试通过 |

| #82 | completed | **net/ 与 repair/ 剩余模块补齐**：新增 `WSPNetRest.lean`（`bias_f32` / `scales` / `restore_bias_f32` / `residual` / `checked_area` / `Net::forward` 残差 `skipChecked`，正反 `decide` 向量 `NetRestVectors`）与 `WSPRepairCore.lean`（`defaultROpts`、`softplus >20` 直通与多项式/softArg/`energy` 顺序累加与 `10.0 × keep.loss`，`RepairCoreVectors` 逐例对拍；#85 将 libm 表替换为无外部依赖的分段多项式）；`net/**`、`repair/**` 全部移入 `.github/lean-scope.txt`，`lean-pending.txt` 清空为空清单；`lake build` 437 jobs 通过 |
| #83 | completed | **控制流锚点：choices 逐分支向量、plan 深层残差与错误门**：`choices_probe.rs` 导出 `lean_choices_probe`，`WSPGaugeChoiceFast` 用结构递归建可执行版并证 `choicesAtMinLayerKeyFast_eq`，`GaugeChoices` 7 个夹具逐分支对拍行表/预筛/`(kept, skipped)`；`PlanSearchDeep` / `PlanLiftDeep` 补 3 层残差成功与隐藏候选耗尽失败并逐步对拍 `makeStep`；`WSPPlanErrors` 建模 `checkArch` / `rowError` / `planGate` 及优先级，`PlanErrors` 12 个用例逐例对拍 |
| #84 | completed | **`canonicalize_impl` 返回值状态机接线**：新增 `WSPCanonicalEntry.lean`，`CanonicalRecord` 按 Rust `Canonicalization` 同字段装配，`prePath` + 选中索引路径规则；证 `canonicalRecord_rule_apply_eq_net` 与 `canonicalRecord_selected_wiring`（first-min 状态、`net`、`rule`、七个计数与 `candidates` 接线）；三个新 Lean 模块补证明三件套并更新全部门禁 |
| #85 | completed | **消除 repair softplus 的 libm 黑盒 + 工程债收尾 + 第六轮红队 R29**：`repair/softplus.rs` 从 `libm::log1pf(libm::expf(v))` 改为纯 f32 三段 Horner 多项式（`>20` 直通、NaN 规范 quiet NaN、`<-20` 取 0，误差 < 6e-5），移除 `libm` 依赖；`WSPRepairCore.lean` 改为 `isLtNegTwenty` / `horner` / `softplusBits` 并更新 `RepairCoreVectors`；`WSPProgram.lean` 同步原子脚本错误回滚语义（`runScript_sequence_atomic_error_rolls_back` / `runScript_sequence_non_atomic_error_keeps`）与 `script_sequence_atomic_error_rolls_back` 向量；`.github/workflows/lean.yml` 空 pending 改为显式 notice 分支并压缩 `.github/lean-pending.txt`；R29 修复 `Script::run` 原子序列子步骤 `Err` 不回滚（`tests/redteam_round6.rs`，红队总数 32）；`docs/security/WSP-REDTEAM-STACK.md` 记录 R29 |
| #86 | completed | **第七轮红队 R30–R31：深树 trait / 线格式栈安全 + `WSP-HANDOFF.md` 单一口径收口**：`GaugeRule` 的 `Display` / `Debug` / `Clone` / `PartialEq` / `Drop` 改显式栈迭代（`gauge/rule_traits.rs`）；`Script` 的 `Clone` / `PartialEq` / `Drop` 迭代化、`Debug` 限深截断并加 `MAX_SCRIPT_DEPTH = 128` 运行守卫（`program/traits.rs`）；`wire/compose/script.rs` 拆出脚本线格式，序列化改迭代构造、`script_from_value` 加同深度守卫；新增 `tests/redteam_round7.rs`（红队测试 32 → 34）；`WSP-HANDOFF.md` 清理 pending / softplus / `plan/**` 陈旧陈述并同步当前 `lean-scope.txt` / `lean-pending.txt` 状态；PR #1609 已合并（`e3ea46cc`） |
| #87 | completed | **第八轮红队 R32–R34：索引读取守卫、多块二分与计划复核去重**：`BlockIndex::layer` 委托 `wsp2/read_guard.rs` 在取层前重跑本层 `geom::check_layer`，堵住手工构造 `BlockIndex` 绕过 `from_json` 几何校验导致读路径容量溢出 panic（R32）；`plan/verify.rs` 拆出 `compile_patch` / `verify_plan`，重复步骤检查由 `Vec::contains` 改为 `HashSet`，消除 O(n²) CPU 放大（R33）；`read_rows` / `read_rows_io` 用 `partition_point` 二分定位行块，消除多块索引 O(B²) 扫描（R34）；新增 `tests/redteam_round8.rs`（红队测试 34 → 37），`docs/security/WSP-REDTEAM-STACK.md` 记录 R32–R34，`.github/lean-scope.txt` 补入两个新模块 |
| #88 | completed | **第九轮红队 R35–R39：公共构造入口的面积溢出与分配护栏**：`LowRankResidual::build`（R35）、`safetensors::write_tensors`（R36）、`Layer::from_f32`（R37）改用 `checked_area` 杜绝 `rows * cols` 裸乘的 debug panic / release 回绕校验绕过；`Layer::new` 改按 `bias.len()` 预置默认 scale，避免 `usize::MAX × 1` 在形状校验前按 rows 分配；新增 `net/alloc.rs::checked_alloc_area`（`1 << 24` 元素上限）约束 `Layer::zeros` / `Net::zeros` / `Net::random`（R38–R39）；新增 `tests/redteam_round9.rs`（红队测试 37 → 42），`docs/security/WSP-REDTEAM-STACK.md` 记录 R35–R39，`module_budget_baseline.json` 登记 `net/alloc.rs` 并收紧 `residual.rs` / `safetensors.rs` |
| #89 | completed | **第十轮红队 R40–R43：残差跳连标志的语义盲区**：`Net::permute_rows` 拒绝目标层 / 下一层带 `resid` 的行置换（R40，同步 Lean `WSPNetF32.residBlocksPermute` / `permuteRowsF` 与 `NetF32Vectors` 3 条拒绝向量）；`Net::pre_activations` 在层间应用 `residual::skip` 后再传给下一层（R41）；`merge_vote` 拒绝 `resid` 不一致并保留一致时的跳连标志（R42）；`artifact_shard::split` 拒绝单层残差网以免静默丢标志（R43）；新增 `tests/redteam_round10.rs`（红队测试 42 → 46），`docs/security/WSP-REDTEAM-STACK.md` 记录 R40–R43 |
| #90 | completed | **第十一轮红队 R44–R47：残差拓扑的线格式 / 校验和 / 差集 / JSON 索引盲区**：WSP1 层头支持 `layer N resid` 并在 `from_wsp` 恢复跳连，`checksum` 覆盖 `resid` 使证书和任务基准绑定拓扑（R44）；`to_wsp2` 拒绝残差层（R45，同步 Lean `WSPWire.WLayer.resid` / `toWsp2_residualFile`）；`Patch::diff` 拒绝 `resid` 不一致（R46）；`BlockIndex::from_json` 在预分配前执行 `MAX_LAYERS = 4096` 上限（R47，同步 `WSP2IndexJson.indexFromJson`）；新增 `tests/redteam_round11.rs`（红队测试 46 → 50） |
| #91 | completed | **第十二轮红队 R48–R50：残差层在导出与分片合并中的静默丢失**：`export-safetensors` / `export-safetensors-dir` 在写出张量前拒绝残差层（R48）；GGUF 导出与 `gguf-audit` 共用的 `read_source` 拒绝残差单层 WSP1（R49）；`artifact_shard::join` 拒绝含 `resid` 的分片而不重建普通层（R50）；新增 `tests/redteam_round12.rs`（红队测试 50 → 53），`docs/security/WSP-REDTEAM-STACK.md` 记录 R48–R50 |
| #92 | completed | **第十三轮红队 R51–R54：WSPM 条目契约、元数据与二次方去重**：`wspm/check.rs` 新增单层与 blob 格式校验（R51/R53），`wspm::pack` 拒绝多层网络与自引用 bias（R51/R52），`wspm::unpack` 拒绝多层 blob 与伪造 `method`（R51/R53）；`wspm::pack` / `unpack` 与 `cli_wspm::pack` 的名称查重 / bias 解析改用 `HashMap` / `HashSet`（R54）；新增 `tests/redteam_round13.rs` 与 `tests/redteam_round13_cli.rs`（红队测试 53 → 57），`docs/security/WSP-REDTEAM-STACK.md` 记录 R51–R54 |
| #93 | completed | **第十四轮红队 R55–R58：WSPM 条目表下界、safetensors 重名与日志验证集存储**：`wspm::unpack` 的 `intervals::check` 新增 `entries_end` 下界，拒绝 blob 偏移指向 header / 条目表（R55）；`safetensors::write_tensors` 在写入前拒绝重名张量，避免 header 静默覆盖（R56）；新增 `audit/limits.rs::check_logged_oracle`，让 `AuditLog::from_jsonl` 与 `parse_shard` 复用 `MAX_LOGGED_ORACLE` 上限（R57）；`LogEntry.oracle` 改为 `Option<Arc<Value>>`，`oracle_ref` / 同片 `oracle_index` 共享同一份验证集存储（R58）；新增 `tests/redteam_round14.rs`（红队测试 57 → 61），`docs/security/WSP-REDTEAM-STACK.md` 记录 R55–R58 |
| #94 | completed | **第十五轮红队 R59–R62：WSPM 载荷覆盖、权重分片清单与验证集共享存储 / 去重**：`wspm/layout.rs` 要求 blob 区间严格铺满 `entries_end..payload_end`，拒绝尾部未覆盖字节（R59）；`WeightManifest::from_json` / `join` 拒绝 `shard_rows=0`、零行或单行超限分片，整数改 `usize::try_from` 并限制 shards 预分配（R60）；`ShardHeader.oracles` 改为 `Vec<Arc<Value>>`，跨片与条目共享 `Arc`，`shard/oracles.rs` 用内容键 `HashSet` / `HashMap` 替代 `Vec::contains` 与 `position` 的二次方查找并加单表 / 累计引用上限，`from_texts` 借用上一片表（R61）；`AuditLog` 增加 `oracle_cache`，`record_with_oracle` 复用已有 `Arc` 与根序号，`from_jsonl` 同步填充缓存并共享重复内嵌验证集（R62）；新增 `tests/redteam_round15.rs`（红队测试 61 → 65），`docs/security/WSP-REDTEAM-STACK.md` 记录 R59–R62 |
| #95 | completed | **第十六轮红队 R63–R66：验证集上限预检、检查点 oracle 上限、分片单表上限与成本溢出**：新增 `audit/limits/preflight.rs` 在构造 Oracle 前按 JSON 声明估算样本数并提前拒绝超限（R63），`oracle_from_value` 先计 chars 长度再收集；`wire/compose/checkpoint.rs` 先检 `MAX_SHARD_ORACLES` 项数上限并逐项调用 `check_logged_oracle`（R64）；`shard/into.rs` 的 `into_shards` 检查单分片 `inherited + local <= MAX_SHARD_ORACLES`，不再产出自己拒绝的分片（R65）；`Patch::cost` 全部计数与 `touched` 改饱和累加（R66）；新增 `tests/redteam_round16.rs`（红队测试 65 → 69），`docs/security/WSP-REDTEAM-STACK.md` 记录 R63–R66 |
| #96 | completed | **第十七轮红队 R67–R70：WSP2 索引锚定、WSP4 分配上限与位流尾随、分片清单逐片元数据**：新增 `wsp2/anchor.rs` 要求索引首层偏移、层头长度、层间连续与末层对齐校验和，并核对内存/流式源文件头（R67）；`wsp4/huffman.rs` 拒绝 `raw_len > MAX_RAW_BYTES`（R68），并要求位流无尾随字节与非零填充、空码表仅接受 256 字节最小容器（R69）；`manifest/verify.rs` 逐片核对 `shard` / `first_seq` / `count` / `head` 与文本头 JSON（R70）；同步 Lean `WSP2IndexRead` / `WSP2IndexIO` 的 `checkLayout` / `layerAccess` / `checkSourceHeader` 模型并重生成 `WspVectors`；新增 `tests/redteam_round17.rs`（红队测试 69 → 73），`docs/security/WSP-REDTEAM-STACK.md` 记录 R67–R70 |
| #97 | completed | **第十八轮红队 R71–R74：分片 oracle 内存放大、人工索引行块公式、WSPM vector 形状契约与 safetensors 数据区覆盖**：`parse_shard` 先 `take()` 移出 `oracles` 数组、再查 `MAX_SHARD_ORACLES` 上限并逐项校验（R71）；`wsp2/geom_blocks.rs` 新增手工 `BlockIndex` 的 `row_start < row_end` 与写侧 trits 偏移/长度公式校验，同步 Lean `Wsp2Geom.blockFormulaOk` / `blocksOk` / `BlocksChain` 与两条新向量（R72）；`wspm/guard.rs` 对 `vector=true` 强制 `rows == 1`，`pack`/`unpack` 双端接线并加固 entry rows/cols 转换（R73）；`safetensors/layout.rs` 拒绝重叠 / 间隙 / 尾部隐藏字节并改用 `usize::try_from`（R74）；新增 `tests/redteam_round18.rs`（红队测试 73 → 77），`docs/security/WSP-REDTEAM-STACK.md` 记录 R71–R74 |
| #98 | completed | **第十九轮红队 R75–R78：ScriptReport 深树 trait、显式 oracle 样本上限、WSPM bias_ref 形状契约与 learned 分析输入校验**：`program/report_traits.rs` 为 `ScriptReport` 实现迭代 `Clone` / `PartialEq` / `Drop` 与深度截断 `Debug`（R75）；`Oracle::new` 拒绝显式样本数超过 `MAX_SAMPLES`（R76）；`wspm/bias.rs` 要求 `bias_ref` 目标为 `vector=true` 且 `cols == 源 rows`，`pack`/`unpack` 双端校验（R77）；`learned/samples.rs` 在构样本前 `Patch::validate` 每条候选并把损失分母改 `saturating_add`（R78）；新增 `tests/redteam_round19.rs`（红队测试 77 → 81），`docs/security/WSP-REDTEAM-STACK.md` 记录 R75–R78 |
| #99 | completed | **第二十轮红队 R79–R83：patch_facts tile 边界、激活有界读取、Evaluation 公开字段、LowRankResidual 行号与 scale dims 边界**：`certify/facts.rs` 抽出 `checked_tile` 供 `tile_is_noop`/`for_each_target` 共用，拒绝越界/溢出 tile 展开（R79）；新增 `activations/bounded.rs`，`read_matrix_with_limit`/`read_mask` 先 16 字节头 + metadata 长度早拒，再 `take(payload+1)` 有界读取（R80）；`Evaluation::mismatches_value` 改 `get(index)?` 过滤伪造公开下标（R81）；新增 `residual/row.rs` 以 checked 乘加 + `get` 让 `LowRankResidual::correction` 越界行返回 0（R82）；新增 `scale/dims.rs` 全 checked 索引映射与 `need_lambda` 饱和 expected（R83）；新增 `tests/redteam_round20.rs`（红队测试 81 → 86）与 1 条 lib 单元回归，`docs/security/WSP-REDTEAM-STACK.md` 记录 R79–R83 |
| #100 | completed | **第二十一轮红队 R84–R88：算法层残差拓扑、DARE 重标度、合并中点与 GPTQ 非有限输入**：新增 `net/topology.rs::check_same_topology`（形状 + 逐层 `resid`），`merge::align`、`transplant_units`、`rebase`、`dare_drop_impl` 统一接线（R84–R86）；新增 `dare/scale.rs::rescale` 拒绝 `scale * factor` 溢出成非有限 scale（R86）；新增 `merge/mid.rs::midpoint`，`merge_vote` 的 scale / `bias_f32` 与 `task_merge` 等权 / 加权中位数统一改无溢出中点（R87）；新增 `gptq/check.rs` 的 `finite` / `scale`，`absmean`、`quantize_grouped`、`quantize_grouped_bits` 拒绝 NaN/Inf 输入和非有限/非正 scale（R88）；新增 `tests/redteam_round21.rs`（红队测试 86 → 91），更新 5 条旧变异锚点并新增 14 条逐条 caught；`docs/security/WSP-REDTEAM-STACK.md` 记录 R84–R88 |
| #101 | completed | **第二十二轮红队 R89–R93：gauge 对齐带符号零与残差耦合、局部化残差输入、readout 调权架构与空行记录校验**：`plan/gauge/row_match.rs` 的 `bias_f32` 比较改为与 `Layer::PartialEq` 同口径，修复符号翻转后 `+0.0` / `-0.0` 合法对齐被误拒绝（R89）；`GaugeAlignment::apply` 对目标网络补残差层方阵 / `Q_l = Q_{l-1}` 与输出层恒等校验（R90）；新增 `localize/input.rs`，按真实前向逐步重放前层并叠加残差跳连后再取符号（R91）；`tune::readout_loss` 补 `oracle.check_arch(net)`（R92）；新增 `plan/row/verify.rs`，`verify_row_checks` 在空 `checks` 时也先校验行号与权重长度（R93）；新增 `tests/redteam_round22.rs`（红队测试 91 → 96），新增 7 条变异逐条 caught，`.github/lean-scope.txt` 补 `plan/gauge/**` / `plan/row/**`，`wsp_lean_align.py` 重跑一致；`docs/security/WSP-REDTEAM-STACK.md` 记录 R89–R93 |
| #102 | completed | **第二十三轮红队 R94–R98：差分重要性溢出、残差层移植拒绝、rebase `bias_f32` 分类与 MCP 工件状态校验**：新增 `delta/importance.rs`，`diff_weights` 用 f64 计算权重 / 偏置幅度并删除非有限跳过，修复有限极值差分溢出后静默丢编辑与统计少报（R94）；`transplant_units` 拒绝源 / 目标残差层（R95）；拆出 `rebase/classify/rows.rs`，`row_eq` / `row_eq_negated` / `row_fingerprint` 与 `SetBias` 分类纳入 `bias_f32`（R96）；`mcp/verify.rs` 的往返 / 变化 / 回滚检查改用 `codec::checksum`，`wire::net_summary.state` 同步为完整校验和并新增 `behavior_state`（R97）；`check_expect` 改用 `checksum`，与 `wsp_read` 的 `summary.state` 同口径，拒绝只改 `scale` / `bias_f32` 的过期工件（R98）；新增 `tests/redteam_round23.rs`（红队测试 96 → 101），新增 9 条变异逐条 caught，`tests/wire.rs` 同步 `state` 断言；`docs/security/WSP-REDTEAM-STACK.md` 记录 R94–R98 |
| #103 | completed | **第二十四轮红队 R99–R103：analyze 同坐标组合预算、DARE scale 差分与层丢弃顺序、单位 λ 长度与 trim 空票 panic**：新增 `analyze/budget.rs`，`analyze_pairs` / `analyze_triples` 按坐标分组扣除同坐标候选互斥组合，修复 1×1 网络合法点对与 2×1 网络合法三元组被原始 `C(C-1)/2` / `C(C-1)(C-2)/6` 误判超限（R99）；新增 `dare/plan.rs`，`rate=0` 返回完整 `Patch::diff`（`kept` 排除 `SetScale`），`rate>0` 无保留差分行原样保留 tuned scale，层 DARE 先判 `keep` 再做逐行重标度，修复 scale-only 差分丢失与整层丢弃却因重标度溢出报错（R100）；新增 `scale/expected.rs::expected_len`，`scale_task_units` 对空 / 稀疏 `TaskVector` 也精确校验 `lambdas.len()` 并返回 `Shape { what: "unit_lambdas" }`（R101）；`TrimOptions::keep(0)` 的 `Fraction` 分支在 `available=0` 时返回 0，修复 `clamp(1, 0)` panic（R102）；`task_merge::merge_weighted` 在 `trim_and_sum` 裁空票集（如 `TrimTop::Count(0)`）时按丢弃坐标处理，修复 `targets[0]` 越界 panic（R103）；新增 `tests/redteam_round24.rs`（红队测试 101 → 106），新增 8 条变异逐条 caught 并更新 `wspace-dare-layer: 整层跳过` 锚点；`docs/security/WSP-REDTEAM-STACK.md` 记录 R99–R103 |
| #104 | completed | **第二十五轮红队 R104–R108：ops 无 oracle 门禁、learned 残差前向/反向、LowRankResidual trit 校验、ShardCursor 失败事务性**：`ops::apply_patch` 在 `oracle.is_none()` 且带 `require_before` / `require_after` 时返回 `Error::Audit`，堵住 MCP `wsp_rebase` / `wsp_transplant` / `wsp_dare_drop` 与 CLI 对应子命令静默绕过门禁（R104）；`learned/features.rs::FeatureTable::new` 在残差层叠加跳连输入并校验宽度（R105）；`learned/gradient.rs::gradient_scores` 输出层 raw 与反向传播均计入残差 skip 恒等项（R106）；`LowRankResidual::build` 校验 trit 范围并返回 `Error::InvalidTrit`（R107）；`ShardCursor::push` 先以局部 `prev` / `seq` 执行 `verify_shard`，失败不推进游标状态（R108）；新增 `tests/redteam_round25.rs`（红队测试 106 → 111），新增 6 条变异逐条 caught 并更新 `wspace-shard: 流式游标不验链` 锚点；`docs/security/WSP-REDTEAM-STACK.md` 记录 R104–R108 |
| #105 | completed | **第二十六轮红队 R109–R113：Empirical 策略严格改善、清单形状与空链头、对齐比较放大、偏置合并索引、分片游标计数溢出**：`policy::effective_rule` 对 Empirical 程序强制 `Improvement`，`Certificate::verify` 要求 Empirical 探针失配数严格下降（R109）；新增 `manifest/shape.rs` 统一校验版本、`first_seq` 连续性、条数合计、最后一片 head 与空清单创世头（R110）；新增 `merge/guard.rs` 以 `MAX_ALIGN_WORK` 拒绝大形状贪心对齐放大（R111）；`merge_bias_f32` 按任务预建 `(layer,row)` HashMap 索引消除二次方扫描（R112）；`ShardCursor::push` 分片计数与 `verify_shard` 条目序号改 `checked_add` 防溢出回绕（R113）；新增 `tests/redteam_round26.rs`（红队测试 111 → 116），新增 8 条变异逐条 caught 并更新 `wspace-shard: 流式游标不推进分片号` 锚点；同步 Lean `WSPWeightProgram` / `WspVectors` 并通过 `lake build` 与 Lean 门禁；`docs/security/WSP-REDTEAM-STACK.md` 记录 R109–R113 |
| #106 | completed | **第二十七轮红队 R114–R118：残差与 GPTQ 立方计算量护栏、证书拓扑与完整状态哈希、分析与解释全候选筛选护栏**：新增 `residual/guard.rs`，`LowRankResidual::build` 在分配前按 `SWEEPS·min³ + area·min + area·rank` 拒绝超过 20 亿估计工作的大形状 Jacobi 分解（R114）；`gptq/inverse/guard.rs::check_work` 按 `2·cols³ + rows·cols²` 为 `quantize_grouped` / `quantize_grouped_bits` 统一拦截大列数求逆与补偿（R115）；`certify_nets` 改调 `check_same_topology` 拒绝 residual 标志不一致的工件（R116）；`Certificate` 的 `base_state` / `edited_state` 改用 `codec::checksum` 覆盖 `scale` / `bias_f32`（R117）；`analyze/work.rs::check_candidate_work`（经 `prepare`）在 `repair::candidates` 前为四个 analyze 入口与 `explain_sample` 拦截全候选筛选放大（R118）；新增 `tests/redteam_round27.rs`（红队测试 116 → 121），新增 7 条变异逐条 caught，`docs/security/WSP-REDTEAM-STACK.md` 记录 R114–R118 |
| #107 | completed | **第二十八轮红队 R119–R122：验证集构造预检、WSPM 非规范标志与流式重放事务**：`Oracle::boolean` / `boolean_trit` 经 `check_boolean_samples` 在分配前拒绝 `1 << n > MAX_SAMPLES` 的 17–20 变量域（R119）；`wire::oracle_from_value` 显式行 / domain 表在解析或展开前预检 `MAX_SAMPLES`（保留先核表长度），堵住直接入口的先分配后拒绝（R120）；`wspm/entry.rs::read_entry` 的 `vector` 字节精确匹配 `0` / `1`，拒绝 `2..=255` 非规范容器（R121）；`ShardReplay::push` 在游标与 `ReplayState` 副本上重放，全部成功后才提交，失败保持分片数 / 条数 / 链头 / 工件 / 计数不变（R122）；新增 `tests/redteam_round28.rs`（红队测试 121 → 125，target 126 → 130），新增 8 条变异逐条 caught 并更新 `wspace-shard: 流式重放不应用记录` 锚点；`docs/security/WSP-REDTEAM-STACK.md` 记录 R119–R122 |
| #108 | completed | **第二十九轮红队 R123–R126：学习式特征 / 整验证集复核 / 探针定位 / gauge 行排序计算量护栏**：`learned::FeatureTable::new` 经 `analyze::work::prepare_learning` 按 `4·样本数·参数量 + 2·候选数·样本数` 拦截 `propose` / `gradient_scores` / `samples_from_analysis` 的超限特征工作（R123）；`explain_sample` 在整验证集复核前按 `top 候选数 × 样本数 × 参数量` 预检（R124）；`probe_rows` / `probe_rows_adaptive` 与 `localize_row` 在基线前按前向次数 × 样本 × 参数量拦截超大探针 / 全位置定位（R125）；`gauge::normalize_rules` 对隐藏层 `rows² × (cols + 1)` 冒泡比较量设 `MAX_WORK` 护栏（R126）；`analyze/work.rs` 拆为薄入口 + `analyze/work/guard.rs`，新增 `tests/redteam_round29.rs`（红队测试 125 → 129，target 130 → 134），新增 6 条变异逐条 caught 并迁移旧 R118 护栏变异锚点；`docs/security/WSP-REDTEAM-STACK.md` 记录 R123–R126 |
| #109 | completed | **第三十轮红队 R127–R130：`bias_f32` 的补丁事实 / 任务向量 / 合并 / 移植语义边界**：`certify::patch_facts` 的 noop 判定补齐 `SetBias` 清空整层 `bias_f32`、`NegateRow` 翻转符号与 `SwapRows` 位模式比较（R127）；`TaskVector::apply` 在差量编辑后先恢复基准 `bias_f32` 再套稀疏差分，修复 base→tuned 往返丢幅度（R128）；`merge_tasks` / `merge_tasks_weighted` 同样先恢复基准 `bias_f32` 再应用合并差分（R129）；`transplant_units` 拒绝源或目标当前层带 `bias_f32`，避免静默清空幅度（R130）；新增 `tests/redteam_round30.rs`（红队测试 129 → 133，target 134 → 138），新增 7 条变异逐条 caught 并迁移 2 条旧锚点；`docs/security/WSP-REDTEAM-STACK.md` 记录 R127–R130 |
| #110 | completed | **第三十一轮红队 R131–R134：修补作用域行号溢出、低秩残差输入契约与 TIES 裁剪参数**：`repair/scope.rs` 用 `checked_add(1)` 判断相邻行，`scope` 中 `row = usize::MAX` 的 `SetTrit` 不再触发 `row + 1` 溢出 panic，越界编辑由应用阶段返回 `Error::OutOfBounds`（R131）；`residual/input.rs::check` 在构造前拒绝含 `NaN` / `±∞` 的 `weight`，返回含“非有限值”的 `Error::Wire`（R132）；同一入口校验 `scales` 有限且为正，返回带行号的 `Error::InvalidScale`（R133）；`task_merge/trim/trim_check.rs::validate` 拒绝负数 / 非有限的 `margin` 与 `TrimTop::Fraction`，返回含字段名的 `Error::Wire`（R134）；新增 `tests/redteam_round31.rs`（红队测试 133 → 137，target 138 → 142），新增 5 条变异逐条 caught；`docs/security/WSP-REDTEAM-STACK.md` 记录 R131–R134 |
| #111 | completed | **第三十二轮红队 R135–R138：学习提议行扫描护栏、MCP 引用 UTF-8 安全、审计标志矛盾与打分器元数据校验**：`analyze/work/guard.rs::prepare_learning` 把 `FeatureTable::extract` 每候选整行扫描计入估算 `2·候选数·(样本数 + 最大列数)`，拦截 `[1,3000,1]` 小样本大列网络的 CPU 放大（R135）；`mcp/cache.rs::is_reference` 改为纯字节检查，22 字节非 ASCII `artifact` 不再在 `raw[2..]` 字符中间切片 panic（R136）；新增 `audit/flags.rs`，记录与 JSONL 解析都拒绝 `applied=false, rolled_back=true`，并同步修正 `tests/tile_edit.rs` 夹具为 `true, true`（R137）；新增 `learned/model_check.rs`，`Scorer::from_json` 校验 `feature_names` 顺序、`samples` / `epochs` 非负整数与 `lr` 有限数值（R138）；新增 `tests/redteam_round32.rs`（红队测试 137 → 141，target 142 → 146），新增 5 条变异逐条 caught；`audit/flags.rs`、`learned/model_check.rs`、`tests/redteam_round32.rs` 登记预算（2813 文件），`docs/security/WSP-REDTEAM-STACK.md` 记录 R135–R138 |
| #112 | completed | **第三十三轮红队 R139–R142：失配限流语义、safetensors 保留名、delta trim 校验与 MCP 选择器互斥**：`Evaluation::mismatches_value` 与 `wire::mismatches_value` 将 `limit=0` 解释为全量失配见证，修复 `wsp_verify` 传 `limit=0` 返回空 `items` 且 `truncated=true` 的语义冲突（R139）；`safetensors::write_tensors` 与重名检查一并拒绝保留元数据键 `__metadata__`，返回含张量名的 `Error::External` 且不写出文件（R140）；`delta::diff_weights` 将 `trim` 的 `NaN` / `±∞` / 越界静默回落改为返回含 `trim` 的 `Error::Wire`，合法 `[0, 1]` 值保持原语义（R141）；MCP `wsp_task_scale` 按原始参数统计全部九项缩放选择器，任意两项同时出现即返回“只能给一个”，与 CLI 校验对齐（R142）；新增 `tests/redteam_round33.rs`（红队测试 141 → 145，target 146 → 150），新增 5 条变异逐条 caught 并更新旧 safetensors 重名变异锚点；`tests/redteam_round33.rs` 登记预算（2816 文件），`delta.rs`（131 → 130）与 `mcp/mcp_task.rs`（639 → 634）收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R139–R142 |
| #113 | completed | **第三十四轮红队 R143–R146：WSP3 RLE 绝对长度上限、稀疏缩放偏置判定、group=0 校验与 WSP1 arch 层数预检**：`wsp3/rle/guard.rs::output` 在预分配前拒绝 `expected > MAX_RAW_BYTES`（256 MiB），直接 `rle_decode` 与容器入口口径一致（R143）；新增 `scale/keep.rs`，六类任务缩放入口只按 `edits` / `scales` / `bias_f32` 中实际命中条目判定 f32 偏置保留，未命中稀疏向量的 `λ<=0` 规则不再清空偏置（R144）；新增 `gptq/group.rs::checked_group`，`quantize_grouped`、`quantize_grouped_bits` 与 `LowRankResidual::build` 对 `group=0` 返回 `InvalidBlock { block: 0 }`，`group > cols` 保持夹到 `cols`（R145）；新增 `codec/guard.rs::layers`，`from_wsp` 在按 `arch` 层数预分配前校验剩余行数至少为 `4·层数+2`，伪造超长 `arch` 行返回 `Error::Parse`（R146）；新增 `tests/redteam_round34.rs`（红队测试 145 → 149，target 150 → 154），新增 7 条变异逐条 caught；`tests/redteam_round34.rs` 与 4 个新 helper 登记预算（2821 文件），`wsp3/rle.rs`（73 → 72）收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R143–R146 |
| #114 | completed | **第三十五轮红队 R147–R150：MCP HTTP 请求读取总期限、任务缩放模式匹配与单位索引工作量护栏、行为采样规模护栏**：`http/request/deadline.rs` 以 `Deadline::after(budget)` 为整个请求读取设置剩余预算，`read_request_within` 统一头部与请求体循环，慢速滴流在预算耗尽后返回 `408 Request Timeout`（R147）；新增 `scale/guard.rs`，`scale_task_rows_patterns` / `scale_task_blocks_patterns` 按 `3 × 条目数 × 模式成本`、`scale_task_units` 按 `2 × 条目数 × dims 长度` 设 `MAX_SCALE_WORK = 5_000_000` 护栏（R148、R149）；新增 `oracle/sampling_guard.rs::check`，`certify::behavior_set` 与 `Oracle::sampled_behavior` 按 `样本数 × (输入宽度 + 输出宽度 + 参数量)` 设 `MAX_SAMPLING_WORK = 5_000_000` 护栏（R150）；新增 `tests/redteam_round35.rs` 与 R147 单元测试（红队目标测试 149 → 152，target 154 → 157），新增 8 条变异逐条 caught（557 → 565）；`http/request/deadline.rs`、`http/request/read.rs`、`scale/guard.rs`、`oracle/sampling_guard.rs`、`tests/redteam_round35.rs` 登记预算（2826 文件），`docs/security/WSP-REDTEAM-STACK.md` 记录 R147–R150 |
| #115 | completed | **第三十六轮红队 R151–R154：MCP HTTP 响应写出总期限、隐藏层对齐累计工作量护栏、模式集合排序预处理护栏、检查点分片状态自洽校验**：`http/respond.rs` 为整份响应共享 `Instant` 截止时间，每次写前按剩余预算设置写超时，预算耗尽返回 `TimedOut`（R151）；新增 `merge/guard/total.rs::check`，`merge::align` 在逐层对齐前按 `隐藏层数 × 总权重面积 + Σ rows²×(cols+1)` 拦截累计工作量超 `MAX_ALIGN_WORK`（R152）；新增 `scale/guard/setup.rs::check`，`validate_patterns` 在排序克隆前按 `分段总数 × (2×排序层数 + 1)` 拦截模式集合预处理超 `MAX_SCALE_WORK`（R153）；新增 `wire/compose/checkpoint/check_state.rs::check`，要求 `shard=0` 为空起点且 `shard>0` 时 `entries >= shard`，并同步调整 round16 oracle 上限测试夹具（R154）；新增 `tests/redteam_round36.rs` 与 `respond.rs` 单元测试（红队目标测试 152 → 155，target 157 → 160），新增 4 条变异逐条 caught（565 → 569）；`http/respond.rs`、`merge/guard/total.rs`、`scale/guard/setup.rs`、`wire/compose/checkpoint/check_state.rs`、`tests/redteam_round36.rs` 登记预算（2835 文件），`http.rs`（293 → 273）同步收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R151–R154 |
| #116 | completed | **第三十七轮红队 R155–R158：检查点可选计数类型、模式段数、任务缩放选择器重复坐标、safetensors 有限大权重三值化**：新增 `wire/compose/checkpoint/counts.rs`，可选计数缺失 / `null` 仍按 0，但出现字符串 / 负数 / 布尔 / 小数时返回含字段名与“非负整数”的 `Error::Wire`（R155）；新增 `scale/guard/arity.rs`，`validate_patterns` 按行 2 段 / 块 3 段拒绝错段数 `UnitPattern`，保留 `setup::check` 先执行（R156）；新增 `scale/selectors.rs` 统一 MCP 与 CLI 的行 / 块 map 与模式解析，归约坐标或 parts 重复直接拒绝（R157）；新增 `safetensors/quant.rs`，先拒绝非有限权重 / 偏置，再以 f32 快路径与 f64 溢出兜底实现有限大权重三值化（R158）；新增 `tests/redteam_round37.rs`（红队目标测试 160 → 164），新增 4 条变异逐条 caught（569 → 573），5 条旧变异随解析 / 量化逻辑迁移并重新 caught；`counts.rs`、`arity.rs`、`selectors.rs`、`quant.rs`、`tests/redteam_round37.rs` 登记预算（2840 文件），`wire/compose/checkpoint.rs`（65 → 60）、`scale/guard.rs`（74 → 73）、`mcp/mcp_task.rs`（634 → 530）、`cli/cli_task.rs`（674 → 588）、`safetensors.rs`（473 → 453）同步收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R155–R158 |
| #117 | completed | **第三十八轮红队 R159–R161：Layer::from_f32 有限大权重与非有限值、ShardReplay 直接检查点状态自洽、GPTQ absmean 空形状校验**：`Layer::from_f32` 复用 `safetensors/quant.rs` 的 `layer_parts`，拒绝非有限权重 / 偏置并带行列下标，有限大权重走 f64 溢出兜底（R159）；新增 `shard/resume.rs`，`ShardReplay::push` 在消费下一分片前校验 `shard=0` 创世空起点、`shard>0` 分片数、检查点计数和与 `entries` / `behavior_checked` 自洽及 oracle 表上限 / 合法性（R160）；`gptq::absmean` 拒绝零行或零列形状并返回 `EmptyLayer`（R161）；新增 `tests/redteam_round38.rs`（红队目标测试 164 → 167），新增 3 条变异逐条 caught（573 → 576），2 条旧 `ShardReplay::push` 变异随行布局迁移并重新 caught；`shard/resume.rs` 与 `tests/redteam_round38.rs` 登记预算（2842 文件），`net.rs`（665 → 648）同步收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R159–R161 |
| #118 | completed | **第三十九轮红队 R162–R164：验证集评估工作量护栏、MCP initialize 通知会话表耗尽、ShardCursor 继承 oracle 校验**：`Oracle::outputs_of` 接入 `sampling_guard::check`（“验证集评估”，上限 5,000,000），`Behavior::of`、`eval::evaluate`、`loss` 等派生入口统一受限（R162）；`is_initialize` 要求带 `id`，通知式 `initialize` 返回 400 且不创建会话，合法握手继续返回 200 与 `Mcp-Session-Id`（R163）；新增 `shard/resume.rs::check_cursor`，`ShardCursor::push` 在解析前校验继承 oracle 表逐项合法性与 `shard=0` / `entries >= shard` 不变量，R113 夹具同步改为合法状态（R164）；新增 `tests/redteam_round39.rs`、`cli/cli_mcp/http_round39_tests.rs`（红队目标测试 167 → 169），新增 3 条变异逐条 caught（576 → 579），R124 夹具改为 `top=100`、1000 样本以命中复核护栏；新文件登记预算（2844 文件），`http.rs`（273 → 272）与 `shard/resume.rs`（51 → 45）收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R162–R164 |
| #119 | completed | **第四十轮红队 R165–R167：双/三编辑组合枚举工作量、repair 全候选筛选与 BFS/半径 2/束搜索预算护栏**：`analyze_pairs` / `analyze_triples` 新增 `analyze/work/combination.rs::check_combination_work`，按组合数 × 样本数 × 参数量拒绝超限调用（R165）；新增 `repair/guard.rs::check_candidates`，`repair` 在全候选筛选与半径 1 种子物化前按候选数 × 参数量 × 样本数估算并拒绝大网络（R166）；`repair` 增加 BFS、半径 2 与束搜索工作量护栏，覆盖 `exhaustive_states` / `exhaustive_pairs` / `beam_width` / `max_edits` 放大（R167）；新增 `tests/redteam_round40.rs`（红队目标测试 169 → 172），新增 4 条变异逐条 caught（579 → 583），新文件登记预算（2847 文件），`analyze.rs`、`analyze/work.rs`、`repair.rs` 维持原上限，`docs/security/WSP-REDTEAM-STACK.md` 记录 R165–R167 |
| #120 | completed | **第四十一轮红队 R168–R170：调权评估、三方重放分类与多任务偏置合并工作量护栏**：新增 `tune/guard.rs::check`，按最大评估次数 ×（合并 + 验证）估算并拦截超大 `rounds` 或任务 × 网格调权（R168）；新增 `rebase/guard.rs::check`，按编辑类型 × 层行 / 列 / tile 规模估算逐编辑分类成本并拦截大层重复偏置补丁（R169）；新增 `task_merge/bias/guard.rs::check`，按行数 × 参与任务 + 偏置条目拦截多任务 `bias_f32` 合并放大，`merge_tasks` 与加权入口共用（R170）；新增 `tests/redteam_round41.rs`（红队目标测试 172 → 175），新增 3 条变异逐条 caught（583 → 586），新文件登记预算（2851 文件），`tune.rs`、`rebase.rs`、`task_merge/bias.rs` 维持原上限，`docs/security/WSP-REDTEAM-STACK.md` 记录 R168–R170 |
| #121 | completed | **第四十二轮红队 R171–R173：单元移植输出规模、每任务 DARE 零权重计数与加权 DARE rate 校验顺序**：新增 `transplant/guard.rs::check`，按 `行集 ×（本层列 + 下一层行 + 2）` 估算输出规模并拦截大行集移植放大（R171）；新增 `task_merge/dare/guard.rs::sparse_task`，零权重任务直接返回空向量且不计入 `dropped`（R172）；新增共享 `validate_rate`，`merge_tasks_weighted_dare_report` 在合并前先校验 weights 与 rate，非法 rate 统一返回 `Error::InvalidRate`（R173）；新增 `tests/redteam_round42.rs`（红队目标测试 175 → 178），新增 3 条变异逐条 caught（586 → 589），3 条旧每任务 DARE 变异迁移锚点并重新 caught，新文件登记预算（2854 文件），`transplant.rs`（88 → 82）与 `task_merge/dare.rs`（164 → 151）同步收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R171–R173 |
| #122 | completed | **第四十三轮红队 R174–R176：权重差分候选规模、行内定位批量累计工作量与学习式输出候选上限**：新增 `delta/guard.rs::check`，在 `diff_weights` 构造层前按 `rows × cols + rows`（上限 1,000,000）拒绝大形状候选放大（R174）；新增 `localize/guard.rs::check`，`localize` 在行探针前按选中行上界 × 单行成本（上限 100,000,000）拒绝批量行内定位累计放大（R175）；新增 `learned/guard.rs::check_output`，`propose` 与 `gradient_scores` 在构造特征表前按 `2 × 参数量`（上限 1,000,000）拒绝输出候选内存放大（R176）；新增 `tests/redteam_round43.rs`（3 条回归，红队 `--list` 共 182 条），新增 3 条变异逐条 caught（589 → 592），新文件登记预算（2858 文件），`delta.rs` / `localize.rs` / `learned.rs` / `learned/gradient.rs` 保持原上限，`docs/security/WSP-REDTEAM-STACK.md` 记录 R174–R176 |
| #123 | completed | **第四十四轮红队 R177–R179：精确差集行级对齐、权重补丁候选编辑与 MCP HTTP 批次上限**：新增 `edit/guard.rs::check_exact`，`Patch::diff_exact` 在克隆与行对齐前按各层 `rows² × (cols + 4)`（上限 100,000,000）拒绝二次方对齐放大（R177）；新增 `edit/guard.rs::check_diff`，`Patch::diff` 在分配编辑向量前按各层 `rows × cols + 2 × rows`（上限 1,000,000）拒绝百万级候选编辑放大（R178）；新增 `cli/cli_mcp/http/batch.rs`，`POST /mcp` 批次条目超过 `MAX_BATCH = 64` 时返回 HTTP 413 JSON-RPC 错误体（R179）；新增 `tests/redteam_round44.rs`（2 条回归）与 `cli/cli_mcp/http_round44_tests.rs`（1 条 lib 单元回归，红队 `--list` 共 184 条），新增 3 条变异逐条 caught（592 → 595），同步收紧 `tests/diff_exact.rs` 残差断言使既有 `diff_exact 不看 resid` 变异复跑 caught，新文件登记预算（2862 文件），`edit/exact.rs`（35 → 34）与 `http.rs`（272 → 271）收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R177–R179 |
| #124 | completed | **第四十五轮红队 R180–R183：MCP HTTP 请求头条目上限、非 POST 跳过请求体、在途请求体预算与 LowRankGate 外积写入上限**：新增 `cli/cli_mcp/http/request/head.rs`，`MAX_HEADERS = 128`，超限返回 HTTP 431 与“请求头数量超过上限 128”（R180）；新增 `read_head.rs` 并让非 POST 请求在长度检查后直接返回空 body，`GET` / `HEAD` / `DELETE` 不再等待请求体（R181）；新增 `cli/cli_mcp/http/request/body.rs`，`BodyBudget` 以共享原子计数限制并发在途请求体为 `MAX_INFLIGHT_BODY = MAX_BODY`，超限返回 HTTP 503，`BodyPermit` 随 `Request` 生命周期释放（R182）；新增 `weight_program/semantic/gate/guard.rs`，`LowRankGate` 外积写入超过 `MAX_GATE_WRITES = 1_000_000` 返回含“LowRankGate 外积写入”与“超过上限”的 `Error::Wire`（R183）；新增 `tests/redteam_round45.rs`（1 条回归）与 `cli/cli_mcp/http_round45_tests.rs`（3 条 lib 单元回归，红队 `--list` 共 185 条，lib 116 条），新增 4 条变异逐条 caught（595 → 599），新文件登记预算（2866 → 2872 文件），`request.rs`（156 → 101）、`read.rs`（63 → 51）与 `gate.rs`（73 → 48）同步收紧，R147 超时测试改为直接调用 `read_request_within_budget`，`docs/security/WSP-REDTEAM-STACK.md` 记录 R180–R183 |
| #125 | completed | **第四十六轮红队 R184–R188：GPTQ 有限大权重三值化、编辑计划采样与隐藏候选工作量、gauge 行匹配护栏**：新增 `safetensors/quant/mean.rs::absmean_scale`，f32 快路径 + f64 溢出兜底，`quant.rs::row_quantized` 提升 `pub(crate)` 并复用；`gptq::absmean` 改走共享 `row_quantized`、`quantize_grouped` 分组均值改调 `absmean_scale`，修复 `[f32::MAX, f32::MAX]` 等合法有限大权重被 `InvalidScale` 拒绝（R184、R185）；新增 `plan/guard.rs::check_sampling`，`plan_edits_detailed` 与 `lean_hidden_candidates` 在收集激活前复用 `sampling_guard::check(..., "编辑计划搜索")`（R186）；新增 `plan/guard.rs::check_candidates`，按隐藏行 × `(2×失配+2)` × 样本 × 参数量估算并拒绝隐藏候选全量评分超过 100,000,000 的调用（R187）；新增 `plan/gauge/guard.rs::check`，按隐藏非残差层 `rows² × (cols+5)` 估算并拒绝 `align_gauge` 二次方行匹配超过 100,000,000 的调用（R188）；新增 `tests/redteam_round46.rs`（5 条回归，红队 `--list` 185 → 190 条），新增 5 条变异逐条 caught（599 → 604），2 条旧变异锚点迁移并重新 caught，R88 有限大权重夹具同步改为成功断言；新文件登记预算（2878 → 2882 文件），`gptq.rs`（115 → 108）、`quant.rs`（73 → 67）与 `redteam_round21.rs`（169 → 167）收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R184–R188 |
| #126 | completed | **第四十七轮红队 R189–R193：差分统计饱和、WSP4 未知格式与原样长度上限、补丁应用与脚本执行工作量护栏**：`delta::DiffStats::changed/kept` 改 `saturating_add`（R189）；`wsp4::encode` 显式匹配 `"wsp2"` / `"wsp3"` / `"wsp4"`，未知格式返回 `Error::Wire`（R190）；`from_wsp4` method 0 先查 `MAX_RAW_BYTES`（256 MiB）再直接 `from_wsp2(body)`（R191）；新增 `edit/apply_guard.rs::check_apply`，`Patch::validate` 与 `apply_edits_only` 共用 100,000,000 估算上限（R192）；新增 `program/work.rs::check_work`，`Script::run` 在深度守卫后拦截平铺步骤与累计评估放大（R193）；新增 `tests/redteam_round47.rs`（5 条回归，红队 `--list` 190 → 195 条），新增 5 条变异逐条 caught（604 → 609），2 条新变异锚点迁到拆出的 guard 文件，新文件登记预算（2882 → 2886 文件），`wsp4.rs`（236 → 224）收紧，`.github/lean-scope.txt` 增补 `program/work.rs`，`docs/security/WSP-REDTEAM-STACK.md` 记录 R189–R193 |
| #127 | completed | **第四十八轮红队 R194–R196：补丁事实位图去重、检查点恢复自洽校验与行探针惰性选行**：新增 `certify/facts/seen.rs::Seen`，合法层内重复目标改用按层延迟分配位图，层外 / 越界坐标走稀疏 `HashSet`（R194）；`ShardReplay::resume` 改为 `Result<Self>`，新增 `shard/replay_resume.rs::replay` 先走 `resume::check` 自洽校验，CLI / MCP 调用点同步传播错误（R195）；新增 `probe/rows.rs` 提供 `count` / `all` / 按层前缀偏移跳跃的 `uniform`，均匀抽样不再预物化全行坐标（R196）；新增 `tests/redteam_round48.rs`（3 条回归，红队 `--list` 195 → 198 条），新增 6 条变异逐条 caught（609 → 615），2 条旧变异锚点迁移并重新 caught，新文件登记预算（2886 → 2890 文件），`probe.rs`、`shard.rs` 与 `tests/shard.rs` 收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R194–R196 |
| #128 | completed | **第四十九轮红队 R197–R199：标量 λ 批处理护栏、模式解析数量与哈希去重、仅含 f32 偏置层缩放缺失 λ 校验**：新增 `scale/guard/scan.rs::check_scan_batch`，MCP `wsp_task_scale` 与 CLI `task-scale` 标量 λ 批处理限制 256 个 λ 且估算工作量 `λ 数 × (网络格数 + 1) ≤ 1,000,000`（R197）；模式解析移入 `scale/selectors/patterns.rs`，解析前限制 4096 个模式并改用规范化键 `HashSet` 判重替代 O(n²) 线性比较（R198）；`scale/keep/checked.rs` 的 `units` / `layers` 返回 `Result<bool>`，对仅含 `bias_f32` 的越界层缺失 λ 返回 `Shape`，堵住 `scale_task_layers` 与 `scale_task_units(..., Layer)` 漏检（R199）；新增 `tests/redteam_round49.rs`（3 条回归，红队 `--list` 198 → 201 条），新增 6 条变异逐条 caught（615 → 621），3 条旧模式段解析变异锚点迁移并重新 caught，新文件登记预算（2895 → 2899 文件），`keep.rs` 与 `selectors.rs` 收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R197–R199 |
| #129 | completed | **第五十轮红队 R200–R202：MCP HTTP 头级预检先于请求体读取、行/块映射选择器键数上限、权重程序步骤与累计工作量护栏**：新增 `cli/cli_mcp/http/request/checked.rs::read_request_checked` 与 `cli/cli_mcp/http/precheck.rs::check`，在读 POST body、占 `BodyBudget` 与解析 JSON 前统一拒绝无效 Origin / 路径 / Content-Type / 协议版本 / 未知会话（R200）；行/块映射解析移入 `scale/selectors/maps.rs`，`MAX_SELECTOR_ENTRIES = 4096`，分别在构造 `BTreeMap` 前检查键数（R201）；新增 `weight_program/guard.rs::check`，`MAX_PROGRAM_STEPS = 4096`、`MAX_PROGRAM_WORK = 100_000_000`，在克隆网络前累计事务基数、探针评估与各 Gauge / ReadoutEdit / LowRankGate 步骤成本并拒绝超限（R202）；新增 `cli/cli_mcp/http_round50_tests.rs`（1 条 lib 单元回归）与 `tests/redteam_round50.rs`（2 条回归，红队 `--list` 201 → 203 条，lib 116 → 117 条），新增 9 条变异逐条 caught（621 → 630），4 条旧变异锚点随实现迁移并重新 caught，新文件登记预算（2899 → 2905 文件），`http.rs` / `request.rs` / `read.rs` / `selectors.rs` / `weight_program.rs` 收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R200–R202 |
| #130 | completed | **第五十一轮红队 R203–R207：模式范围段预处理护栏与解析总数上限、align 预检置于网络克隆前、MCP HTTP 错误响应 Content-Type 与 204 分帧**：`scale/guard/setup.rs` 统计 `UnitPattern` 的 `Ranges` 条目并纳入排序预处理工作量（R203）；`parse_unit_patterns` 新增 `MAX_PATTERN_RANGES = 65_536` 解析期范围段总数上限，`pattern_key` 拆到 `selectors/patterns/key.rs`（R204）；`merge::align` 将 `guard::total::check` 移到 `other.clone()` 前，旧变异锚点迁移并重新 caught（R205）；`http/respond.rs` 拆分 JSON / 纯文本 Content-Type 并让错误预检与 503 使用正确类型（R206），204 响应省略 `Content-Length`（R207）；新增 `http_round51_tests.rs`（2 条 lib 单元回归）与 `tests/redteam_round51.rs`（2 条回归，红队 `--list` 203 → 205 条，lib 117 → 119 条），新增 6 条变异逐条 caught（630 → 636），新文件登记预算（2905 → 2909 文件）并同步 `god_object_surface.json`（`SlowSocket` / `Reply` 条目随测试迁移），`respond.rs` 与 `patterns.rs` 收紧，`docs/security/WSP-REDTEAM-STACK.md` 记录 R203–R207 |



## 7. 工作方式与门禁

- Windows 与 Linux 双端：Windows 用 PowerShell 7，Linux 用 Bash；两端各有仓库克隆。
- Windows 主机 Bash 禁用；`&&` / `||` 只在 PowerShell 7 可用。
- 提交只 `git add --` 指定路径，禁止 `git add -A`；提交前先 `git status --short`。
- 大改前先小步构建目标模块；失败就 `git checkout --` 回滚，不把半成品留在工作树。
- 临时探针 `Probe*.lean` 用完删除，不提交。
- 关键定理跑 `#print axioms`；可执行路径尽量 choice-free，覆盖性存在证明允许 `Classical.choice`。
- 预算不足必须显式 `none` / 报错，不允许静默回退。
- 全量门禁：`lake build`、关键定理公理检查、`cargo test -p trit-wspace gauge::canonical`。
- 出问题先登记 `docs/research/wsp-issues.jsonl`，再改代码；失败尝试记 `reverted`，不必删历史。

## 8. 新会话起手建议

1. 先读 `docs/research/WSP-FORMALIZATION-GUARDRAILS.md` 与 `.github/lean-scope.txt` / `.github/lean-pending.txt`：当前 `lean-pending.txt` 为空清单，WSP 的全部模型路径（含 `plan/**`、`net/**`、`repair/**`、`wsp2/**`、`program/**`）都已纳入证明域；新增子模块若挂在已覆盖模块下，必须同步补齐 `lean-scope.txt`。
2. 数值与搜索语义已闭合：`net.rs` f32 读数层与 `net/**`（#78/#82）、`repair.rs` 搜索与 `repair/**`（#79/#82）、softplus 无 libm 多项式（#85）均已有 Lean 模型与 Rust↔Lean 向量对拍；`plan/**` 的 gauge / row / lift / candidates / types 与 `WSPProgram` / `WSP2` 全链路均已纳入。
3. 默认入口与计数契约：`searchBestBoundedCostCounts` 是真实计数路径，`searchBestBoundedCost` 仍保留旧计数口径（`WSP-ISSUE-0007` mitigated）；若要做默认入口切换，先单独开题评估门禁与兼容性。
4. 红队基线：`tests/redteam.rs` + `redteam_round2.rs` … `redteam_round50.rs` + `redteam_round51.rs` 共 205 条，覆盖容器解析、分片、MCP、权重程序协议、Seq / Script / GaugeRule 深树、脚本事务回滚、手工索引几何绕过、计划/多块读取二次方放大、公共构造入口面积溢出/分配护栏、残差跳连语义盲区与 WSPM 条目契约/元数据/去重、条目表下界 / safetensors 重名 / 日志验证集解析上限与共享存储、WSPM 载荷覆盖 / 权重分片清单形状与截断 / 分片累积 oracle 表共享与二次方扫描 / 审计日志重复验证集缓存、WSP2 索引源布局与层头锚定 / WSP4 原始长度绝对上限与尾随位流 / 分片清单逐片元数据核对、验证集预检 / 检查点 oracle 上限 / 分片单表上限 / 成本饱和 / 分片 oracle 移出与上限顺序 / 人工索引行块公式与零行块 / WSPM vector 与 bias_ref 形状契约 / safetensors 数据区覆盖 / ScriptReport 深树 trait / 显式 oracle 样本上限 / learned 候选校验与饱和（置换 / 前激活 / 投票合并 / 分片 / WSP1 与校验和 / WSP2 写出 / diff / JSON 索引上限 / safetensors 与 GGUF 导出 / 分片合并 / WSPM 单层与 method / 自引用 bias / 二次方查重 / blob 偏移下界 / 重名 header / oracle 上限与 Arc 共享 / 载荷间隙 / shard_rows 与行数校验 / 累积表 Arc 共享 / 日志 oracle 缓存 / checkpoint oracles 预检 / into_shards 单表上限 / Patch::cost 饱和 / WSP2 索引锚定 / WSP4 尾随与填充 / 分片清单元数据 / 行块公式 / vector 与 bias 契约 / safetensors 区间覆盖 / ScriptReport 深树 / 显式 oracle 上限 / learned 输入校验与饱和 / patch_facts tile 边界 / 激活读取有界长度 / Evaluation 公开字段过滤 / LowRankResidual 行号边界 / scale dims checked / align 与 transplant·rebase·DARE 残差拓扑一致 / DARE 重标度有限性 / merge 中点溢出 / GPTQ 非有限输入与非法 scale / gauge 带符号零与残差耦合 apply / 局部化残差输入 / readout 调权架构 / 空行记录校验 / 差分重要性溢出 / 残差层移植拒绝 / rebase bias_f32 分类 / MCP 工件校验和与 expect_state / analyze 同坐标组合预算 / DARE scale 差分与层丢弃顺序 / scale 单位 λ 精确长度 / trim Fraction(0) 与 Count(0) 空票集 / ops 无 oracle 的 require 门禁 / learned 特征表与梯度残差跳连 / LowRankResidual trit 校验 / ShardCursor 失败事务性 / Empirical 策略严格改善 / 清单形状与空链头 / 对齐比较量护栏 / 偏置合并索引 / 分片游标计数溢出 / 低秩残差与 GPTQ 立方计算量护栏 / 证书残差拓扑与完整状态哈希 / 分析与解释全候选筛选护栏 / 验证集构造样本上限预检 / WSPM vector 非规范字节 / ShardReplay 失败事务 / 学习式特征与复核护栏 / 探针与行定位工作量护栏 / gauge 行排序护栏 / bias_f32 补丁事实 noop / 任务向量与合并保留 bias_f32 / 移植拒绝 f32 偏置层 / repair 作用域行号溢出 / LowRankResidual 非有限权重与非法 scale / TIES Fraction 与 margin 校验 / 学习提议行扫描护栏 / MCP 引用 UTF-8 安全 / 审计 applied/rolled_back 矛盾 / 打分器元数据校验 / 失配 limit=0 全量语义 / safetensors 保留元数据名 / delta trim 有限范围校验 / MCP task_scale map 与 patterns 选择器互斥 / WSP3 RLE 绝对长度上限 / 稀疏缩放未命中规则保留 f32 偏置 / GPTQ 与残差 group=0 拒绝 / WSP1 arch 层数行数预检 / MCP HTTP 请求读取总期限 / 任务缩放模式与单位索引工作量护栏 / 行为采样样本×网络规模护栏 / MCP HTTP 响应写出总期限 / 隐藏层对齐累计工作量护栏 / 模式集合排序预处理护栏 / 检查点分片状态自洽 / 检查点可选计数类型 / 模式段数 / 任务缩放选择器重复坐标 / safetensors 有限大权重三值化 / Layer::from_f32 有限大权重与非有限值 / ShardReplay 直接检查点状态自洽 / GPTQ absmean 空形状 / 验证集评估工作量护栏 / initialize 通知不开会话 / ShardCursor 继承 oracle 校验 / 双三编辑组合枚举与 repair 全候选及搜索预算护栏、调权评估与三方重放分类及偏置合并工作量护栏、单元移植输出规模与每任务 DARE 零权重及加权 rate 校验顺序护栏、权重差分候选规模 / 行内定位批量累计复核 / 学习式输出候选上限护栏、精确差集行级对齐与补丁候选规模及 MCP HTTP 批次上限护栏、MCP HTTP 请求头条目上限 / 非 POST 请求体跳过 / 在途请求体预算 / LowRankGate 外积写入上限护栏 / GPTQ 有限大权重三值化 / 编辑计划采样与隐藏候选评分护栏 / gauge 行匹配护栏 / 差分统计饱和 / WSP4 未知格式与原样长度上限 / 补丁应用与脚本执行工作量护栏 / 补丁事实位图去重 / 检查点恢复自洽校验 / 行探针惰性选行 / 标量 λ 批处理上限与模式解析数量及哈希去重 / 仅含 f32 偏置层缩放缺失 λ 校验 / MCP HTTP 头级预检与请求体读取时机 / 行块映射选择器键数上限 / 权重程序步骤与累计工作量护栏 / 模式集合范围段排序预处理与解析总数上限 / align 累计护栏先于网络克隆 / MCP HTTP 错误 Content-Type 与 204 分帧）；新增攻击面优先写入对应 round 并在 `docs/security/WSP-REDTEAM-STACK.md` 记一条。
5. #11 隐性推理最小实验（三位数加法）已完成（Rust 穷举，见 RESULTS §16）；后续可开的新方向（均未开工）：把默认搜索入口切到计数版的独立设计题，以及 `plan` / `WeightProgram` / JSON 索引之外新的对抗面。
6. 分支与 PR 状态以 `docs/research/WSP-BRANCH-MAP.md` 与远端为准；合并前只需一次人工 review。

## 9. 分支整理

已完成一轮 WSP 相关分支清理，详细表在 `docs/research/WSP-BRANCH-MAP.md`：

- PR #1311 已 squash 合入 `main`（`6e62b101`）；`feat/wsp-formalization` 保留为历史分支。
- 计数增量 #1315–#1348 均已 squash 合并；#1369 / #1370 把选中写回与 `Safe` 接上，#1373–#1378 接上 Rust 规则 fixture / `Seq` 树 / `sameRule` / `sameLayers` / 候选 `SafeChecked`，#1381 把 `AdjacentCols` 与整条 `RulesCheckedL` 提到选中状态，当前 `main` 为 `8d4cc09d`。
- PR #1198 已 squash 合入 `main`（`c5c52632`），远端分支已删；本地 `feat/direct-v0-deref` 仅作历史。
- 当前克隆归档并删除 30 个已 MERGED 的本地分支，删除 6 个干净 worktree。
- `D 克隆` 归档并删除 4 个已 MERGED 的 WSP 分支。
- 所有被删分支的 tip 都在 `refs/archive/wsp/<branch>`，可用 `git branch <branch> refs/archive/wsp/<branch>` 恢复。
- 保留：`agent/10-hmac-canonical`（#804 CLOSED）、`chore/backend-build-clean`，以及 `D 克隆` 的 `bak/trit-wspace-m2-20261206`、`feat/trit-wspace-m3`、`feat/wspace-dim-sweep`、`fix/wspace-dim-sweep-ci`。
- 远端分支未删；只做了 `git remote prune origin`。

## 10. 相关会话索引

见 `docs/research/WSP-SESSION-INDEX.md`：按主题整理了“权重空间编程用最新 lean 验证和主库”“游戏真实感制作需求清单”“trit-agent-kernel 扩展与论文查看方法”“修复问题”“优化 MCP”“检查老项目更新”等会话的结论与落点，并标出哪些是 WSP 主线、哪些只是同仓库的其他线。
