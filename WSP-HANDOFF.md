# WSP 形式化交接（2026-12-13）

给下一个会话用的总入口。先读这一份，再按需跳到 `docs/research/WSP-INTERNAL-LOGIC.md`、`WSP-INTERNAL-LOGIC-RESULTS.md` 和 `WSP-FORMALIZATION-GUARDRAILS.md`。

## 0. 一分钟交接

- 仓库：`<repo>`，PR 分支 `feat/wsp-formalization`（Windows 工作树 `trit-wsp-rebase`），head 以 PR 页为准，base `main`。
- PR #1311：`MERGEABLE`，40 项检查通过、2 项跳过、0 失败；`BLOCKED` 仅因等待 review（`reviews=0`）。
- 主线任务 `#10`：预算成功 ⇒ `normalizeNet` first-min 选中网的定理在 `WSPCanonicalCostZipper.lean`；`GaugeRule` 序列与最终 `Net` 写回的完整 refinement 尚未接。
- 子任务 `#13`：预算双向契约与 `searchBestBoundedCost` 根契约在 `WSPCanonicalCostSearch.lean`；`filtered` / `deduped` 计数仍为 0（`WSP-ISSUE-0007`），`bounded` 仍缺带层键的 incumbent（`WSP-ISSUE-0003`）。
- 全量 `lake build`：Windows 与 Linux 均 274 jobs 通过，`sorry` / `admit` 为 0。
- 已 push 到 `origin/feat/wsp-formalization`；本地工作树干净。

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

公理面：上述 `normalizeNet` 端到端定理为 `[propext, Classical.choice, Quot.sound]`；`Classical.choice` 来自存在性结论，属于允许的覆盖性证明。其余关键定理通常只含 `[propext, Quot.sound]`。

### 4.3 计数层已铺好的底座

- `SearchStats` 已加入 `filtered` / `deduped` 字段，默认 0。
- `mkStats` / `addStats` 命名构造器，`mkStats_eq` / `addStats_eq` 作为 `[simp]` 展开回旧字面量。
- `WSPCanonicalCostSearch` 的定义侧已全部走 `mkStats` / `addStats`，旧证明不用逐点改。
- `scannedTotal_eq_sum`：整棵过滤搜索树 `扫描 = 过滤 + 去重 + 展开`。
- `filtered_add_deduped_le_scannedTotal`：`过滤 + 去重 ≤ 扫描`。

## 5. 未闭合边界（按优先级）

### 5.1 `filtered` / `deduped` 填真实计数（最高优先）

现状：字段和构造器已就位，但 `mkStats` 仍是五参数，计数恒为 0。尝试给非剪枝节点填：

```text
filtered = (all s).length - (minBranches all s).length
deduped  = (minBranches all s).length - (kept s).length
```

结果：`WSPCanonicalCostSearch` 中 12+ 处 `refine` witness 仍按五字段字面量构造，计数默认 0，与真实计数不匹配。已回滚，登记为 `WSP-ISSUE-0007`。

下一步二选一：

1. 把预算搜索证明里的 witness 全部迁到带计数的 `mkStats`（工作量大，但一次到位）；
2. 先给 `addStats` 建计数投影引理，让证明只关心 `best / nodes / scanned / pruned / leaves`，计数作为旁路不参与等式（更稳，但要设计投影接口）。

### 5.2 `bounded` 计数

Rust `stats.bounded` 是 `pruned` 的子集，触发点在 `canonical.rs:256–259`：当前层所有有符号置换的最小键仍大于 incumbent 对应层键时，整棵子树剪掉。Lean 的 `pruneNow` 只有扁平前缀 `pre`，拿不到 `best_layer` 和当前层号。要建模 `bounded`，必须先把 incumbent 从 `List Int` 前缀扩成“带当前层键的最优状态”。登记为 `WSP-ISSUE-0003`。

### 5.3 Rust 控制流锚点

尚未逐行建模：

- `canonicalize_impl` 的 `search` / `best` 返回值状态机；
- 候选两两不同性；
- 逐行过滤顺序；
- `stats` 与预算截断在搜索层的集成；
- `choices_at_min_layer_key` 的 `(kept, skipped)` 与 Lean `minBranches` / `dedupBranches` 的逐分支对拍。

### 5.4 完整端到端 refinement

`#10` 还差：`normalize` 起点 + 规则序列 + 最终 `Net` 输出与 Rust `canonicalize` 的完整 refinement。当前已证的是“预算成功 ⇒ 选中状态等于 `normalizeNet` 的 first-min 选中网”，还没有把 `GaugeRule` 序列和最终写回 `Net` 接上。

### 5.5 已证伪 / 不再作为目标

- “`normalize` 前后最小键相同”是假命题（`normalizeNet_single_layer_searchMin_ne`）。
- `searchBestStatsCost` 与 `searchBestStats` 整记录不相等，只能证 `best` 投影（扫描初值不同）。
- 三值输入含 `Unknown` 时，`False` 非自环的一般 DFA 不满足 `runCellAccept` 等式（`nonSelfFalseDfa_unknown_ne`），`hstep` / `_selfFalse` 是真实边界。

## 6. 任务板

| 编号 | 状态 | 内容 |
|---|---|---|
| #1–#9 | completed | 补丁事务、编码、工程门禁、DFA 编译、冒泡、规则安全、bias/残差、端到端骨架 |
| #10 | in_progress | 端到端 `canonicalize` refinement；预算 → `normalizeNet` 已接，`GaugeRule` 序列与 `Net` 写回未接 |
| #11 | pending | 隐性推理最小实验（三位数加法） |
| #12 | completed | 分支盘点与归档（30 + 4 个已合并分支，见分支地图） |
| #13 | completed | 预算解释器与根契约；计数 / `bounded` 留在 §5 |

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

1. 读 `docs/research/WSP-FORMALIZATION-GUARDRAILS.md`，确认已知坑和 `WSP-ISSUE-0007`。
2. 读 `WSPCanonicalCostSearch.lean` 的 `SearchStats` 构造点、`searchBestStatsCost`、`searchBestCost`、`fold_some_stats_aux`。
3. 计数接线：选“witness 迁移”或“计数投影旁路”，只改一个模块，构建通过再扩。
4. `bounded`：把 incumbent 扩成带当前层键的最优状态，先写最小反例 / 模型，不直接改 `pruneNow`。
5. `#10` 的 `GaugeRule` 序列 + 最终 `Net` 输出 refinement；`normalizeNet` 选中状态可作为终点锚点。
6. 分支与 PR 状态以 `docs/research/WSP-BRANCH-MAP.md` 为准；合并前只需一次人工 review。

## 9. 分支整理

已完成一轮 WSP 相关分支清理，详细表在 `docs/research/WSP-BRANCH-MAP.md`：

- 当前分支 `feat/wsp-formalization`（PR #1311，base `main`，head 以 PR 页为准）。
- PR #1198 已 squash 合入 `main`（`c5c52632`），远端分支已删；本地 `feat/direct-v0-deref` 仅作历史。
- 当前克隆归档并删除 30 个已 MERGED 的本地分支，删除 6 个干净 worktree。
- `D 克隆` 归档并删除 4 个已 MERGED 的 WSP 分支。
- 所有被删分支的 tip 都在 `refs/archive/wsp/<branch>`，可用 `git branch <branch> refs/archive/wsp/<branch>` 恢复。
- 保留：`agent/10-hmac-canonical`（#804 CLOSED）、`chore/backend-build-clean`，以及 `D 克隆` 的 `bak/trit-wspace-m2-20261206`、`feat/trit-wspace-m3`、`feat/wspace-dim-sweep`、`fix/wspace-dim-sweep-ci`。
- 远端分支未删；只做了 `git remote prune origin`。

## 10. 相关会话索引

见 `docs/research/WSP-SESSION-INDEX.md`：按主题整理了“权重空间编程用最新 lean 验证和主库”“游戏真实感制作需求清单”“trit-agent-kernel 扩展与论文查看方法”“修复问题”“优化 MCP”“检查老项目更新”等会话的结论与落点，并标出哪些是 WSP 主线、哪些只是同仓库的其他线。
