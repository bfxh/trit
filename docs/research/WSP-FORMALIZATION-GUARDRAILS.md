# WSP 形式化：问题登记、防范与绕过

这份文档只做三件事：**出问题有地方记**、**已知坑有地方查**、**绕过手段不限制实验自由**。
它不是流程门禁，不要求每次改动都填表；只在“踩过一次、还会再踩”的地方追加一条。

## 自由度原则

- 登记是**追加式**的，不阻塞任何实验；可以先写 `probe/`、临时文件、失败分支，再补记录。
- 只有提交前才需要满足现有门禁：`lake build`、关键定理 `#print axioms`、相关 `cargo test`。
- 允许负结果、失败尝试和回滚；失败尝试记一条 `status: reverted` 即可，不必删除历史。
- 不强制统一脚本、不强制每个定理都登记；登记的目标是省下一次重复踩坑的时间。

## 问题登记

机器可读日志：`docs/research/wsp-issues.jsonl`（一行一个 JSON，追加写，不重排历史）。
人读索引就是下面的表；新增问题时同时追加一行 JSONL，并在表里加一行。

| ID | 区域 | 症状 | 触发条件 | 绕过 / 处理 | 状态 |
|---|---|---|---|---|---|
| WSP-ISSUE-0001 | `SearchStats` | 给结构体加 `filtered` / `deduped` 后，`WSPCanonicalCostSearch` 大量证明失配 | 证明按五字段字面量做 `simp` / `change` 匹配 | 先加 `mkStats` / `addStats` 命名构造器与 `mkStats_eq` 投影引理，再逐处迁移；不要直接改结构体 | mitigated |
| WSP-ISSUE-0002 | 三元 `foldl` | `searchCounts` 的 incumbent 投影证明卡在 `(best, filtered, deduped)` 累加器形状 | `simp` 后累加器稳定成嵌套 pair，通用折叠引理模式对不上 | 先放弃旁路解释器；改走命名构造器路线，避免和投影形状缠斗 | reverted |
| WSP-ISSUE-0003 | `bounded` 计数 | 无法把 Rust `stats.bounded` 接进 `pruneNow` | Lean incumbent 只有扁平前缀 `pre`，拿不到 `best_layer` 与当前层号 | 已找到不需要扩类型的表示：`best_layer` 就是整键在 `pre.length` 后的等长段（`incumbentLayer`）；剪枝判定与精确性在 `WSPCanonicalBoundedSearch` 落地，单列表计数在 `WSPCanonicalBoundedStats` 进 `SearchStats`（含 `bounded ≤ pruned`）；两列表预算 / zipper 已接，Rust 逐节点 trace 由 `WSPCanonicalTrace` 机械对拍（PR #1364） | mitigated |
| WSP-ISSUE-0004 | `scanned` 初值 | `searchBestStatsCost` 与 `searchBestStats` 整记录不相等 | 前者扫描初值是 `(all s).length`，后者是 `(kept s).length` | 只证 `best` 投影相等，不证整记录相等 | resolved |
| WSP-ISSUE-0005 | `normalize` 最小键 | `normalize` 前后最小键相同是假命题 | 单层反例 `normalizeNet_single_layer_searchMin_ne` | 不再作为目标；改用选中状态 / 选中网对齐 | resolved |
| WSP-ISSUE-0006 | 运行环境 | Bash 工具在 Windows 主机被禁用，仓库只在客户端 | 切到 `vm` 或直接调 Bash | 固定在 Windows 客户端用 PowerShell 7；切换环境后先确认仓库存在 | mitigated |
| WSP-ISSUE-0007 | `SearchStats` 计数填值 | 给 `mkStats` 填真实 `filtered` / `deduped` 后，预算搜索证明里的统计 witness 仍按五字段字面量构造，出现 12+ 处 type mismatch | `searchBestStatsCost` / `searchBestCost` 计数非零，而 `refine` witness 默认计数为 0 | 已改走旁路累加器：`mkStatsCounts` / `addStatsCounts` / `searchBestStatsCounts` / `searchBestCostCounts`，公共 `mkStats` / `addStats` 保持五字段；`eraseCounts_*` 证明擦掉计数后与原搜索完全一致（PR #1317、#1319） | mitigated |
| WSP-ISSUE-0008 | 根构建覆盖 | `lake build` 只有 274 个任务，`WSPCanonicalCostSearch` 等模块根本没编译，出现“局部绿、全量红” | 新模块没接进 `lean/TritFormal.lean` 根导入 | 新 canonical 模块必须加进根导入；`lake build` 预期 312 jobs（2026-12-14，PR #1389） | resolved |
| WSP-ISSUE-0009 | 合并门禁 | PR 显示 `BLOCKED`，但 `required_approving_review_count=0` | 分支提交未签名，`required_signatures.enabled=true` | 配 SSH signing key + `commit.gpgsign=true`；签名提交后正常 squash；只有签名链不可用时才用 `--admin` 绕过（PR #1311、#1315） | mitigated |
| WSP-ISSUE-0010 | Windows 模块名 | 合并 base 与 WSP 线时同名模块大小写冲突（`WspPatch` / `WSPPatch`） | Windows 文件系统大小写不敏感，Linux 侧正常 | 在根导入和模块预算里同时保留两套名字，按内容而不是文件名合并（PR #1311） | resolved |
| WSP-ISSUE-0011 | 自审 | `gh pr review` 与 GitHub connector 都返回 `Can not approve your own pull request` | 仓库只有当前账号，无法给自己批 PR | 不依赖 self-approve；签名与 required checks 满足后直接 squash；必要时 `--admin` | mitigated |
| WSP-ISSUE-0012 | SSH 签名验证 | 本地 `git log %G?` 显示 `N` 或挂起，但 GitHub 显示 `verified=true` | 配了不存在的 `gpg.ssh.allowedSignersFile` | 移除该配置；用 `gh api repos/.../commits/<sha> --jq .commit.verification` 作为准绳 | mitigated |
| WSP-ISSUE-0013 | 折叠引理匹配 | `rw [eraseCounts_foldl_addStatsCounts]` 找不到模式，fold 函数依赖 `acc.best` 或被 `let` 包裹 | 递归结果先 `let r := ...` 再 `addStatsCounts acc r` | 把 `f` 显式参数化为 `Option (List Int × σ) → α → SearchStats`，用 `simpa` 传显式参数；必要时先 `simp only [def]` 做 zeta 归约 | mitigated |
| WSP-ISSUE-0014 | `match` 辅助声明 | 折叠步在两个声明里各生成一个 `match_N`；`match` 作用在变量上时二者不 defeq，`simpa` / `exact` 失配，报错里两边类型看起来完全一样 | 定义体内联 `match`，引理里又原样抄一遍 | 把步函数作为存在量词里的变量传入，调用点 `refine ⟨_, h, ...⟩` 让统一从 `h` 反推；witness 用 `_`，`?_` 是 synthetic opaque，`isDefEq` 不能赋值 | mitigated |
| WSP-ISSUE-0015 | `List` 拼接与 `rw` | 证 `best = pre ++ layer ++ rest` 时 `rw` 把等号两边的 `best` / `best.drop` 一起改写，goal 变成自我嵌套；按右结合写 `pre ++ x ++ rest` 又与 `KeyLt.append_of_length_eq` 产出的 `(pre ++ x) ++ rest` 对不上 | 等式两边都含被改写项；拼接按哪种结合写没有先看 `++` 的结合性 | `++` 在 Lean 4 是左结合：按 `(a ++ b) ++ c` 写，必要时 `simp only [List.append_assoc]` 统一；只改一处用 `calc` / `Eq.trans` 构造单向等式，或取反方向后只改 LHS；`dif_pos` / `dif_neg` 改用 `dite_eq_left` / `dite_eq_right`，`List.length_take` 的参数名是 `i` 不是 `n` | mitigated |
| WSP-ISSUE-0016 | `if` 条件与 `rw` / `simp` | 对 `if (match best with …) = true then …` 直接 `rw [if_pos h]` 报 “Did not find an occurrence”；`simp [searchBestPrefixLayer]` 把嵌套 `if` 化成 `cond = false → …` 的蕴含目标，`h : cond = true` 用不上 | 条件里带作用在变量 `best` 上的 `match`，`rw` 的模式匹配对不上；`simp` 用 `ite_eq_iff` 先拆成蕴含 | 先 `cases best`（`none` / `some b`），让条件变成普通 Bool 等式（`prefixPruneExact pre b.1 = true`）；再 `simp only [def, hpre, Bool.false_eq_true, ite_true, ite_false]`；`(mkStats …).best` 要把 `mkStats` / `mkStatsCounts` 一并放进 simp 集，最后 `rfl` 收口 | mitigated |


## 已知防范清单

### Lean 证明

- `let F := ...` 会让 `omega` 把 `F.nodes` 与展开式当成两个原子；用 `change` 统一成同一种表达式，或不要 `let`。
- `simp only [hc]` 不会重写 lambda 内部；折叠函数逐点相等要用专门的 `foldl_*` 引理，或 `rw [ih]` 后 `exact/simpa`。
- `List.foldl f none cs` 不会自动做 iota 归约；用 `foldl_none_of_step`，并先 `change` 成 `none` 累加器。
- 对 `some ... = List.foldl ... none cs` 直接 `cases` 会依赖消去失败；先化成 `none = some ...`。
- `simp only [ite_false]` 可能因 `Decidable` 实例不匹配失效；用完整 `simp [pruneNow]` 或补 `Bool.false_eq_true`。
- 结构体加字段前先看证明是否按字面量匹配；命名构造器 + `[simp]` 展开引理比逐点改证明稳。
- 公共构造器/累加器（`mkStats` / `addStats`）形状是 36+ 处证明的隐式契约；要加计数就另开 `mkStatsCounts` / `addStatsCounts`，再证 `eraseCounts_*` 投影，不要直接改公共入口。
- 递归定义里先 `let r := ...` 再累加，会让折叠引理的模式匹配失败；把递归结果写成显式函数参数（如 `f : Option (List Int × σ) → α → SearchStats σ`），或先 `simp only [def]` 做 zeta 归约。
- 内联 `match` 的折叠步不要抄进引理：两个声明各自生成 `match_N`，作用在变量上时互不 defeq。让步函数以变量形式进入引理，用 `_` 让 `h` 反推它；`?_` 不能承担这个角色。
- `simp only [ite_false]` 之外，`if False then ...` 有时也归约不掉；先用 `simp only [def, pruneNow]` 展开一次，再用完整 `simp [hn, hs]` 收尾，比一口气 `simp only` 稳。
- 新增 `mkStats` 这类构造器后，直接读投影的证明要补 `mkStats_scanned` 等投影引理；只做结构比较的证明通常不用改。
- 负结果要保留定理名和反例，不要静默删掉；研究文档里标“已证伪，不再作为目标”。
- `++` 是左结合（`infixl`）：`pre ++ c ++ suffix` = `(pre ++ c) ++ suffix`。引理结论要和 `KeyLt.append_of_length_eq` 产出的 `(a ++ x) ++ y` 对齐；两边分组不同时用 `simpa [List.append_assoc]`。
- 等式两边都出现被改写项（例如 `best` 既在 LHS 又在 `incumbentLayer … best` 里）时，`rw [h]` 会把两边一起改；用 `calc` 或把等式取反后只改目标一侧。
- `if h : p then … else …` 的 `dif_pos` / `dif_neg` 已弃用；用 `dite_eq_left` / `dite_eq_right`，布尔等价条件显式构造两个方向比 `simp [h]` 稳。
- 条件里含 `match best with …` 的 `if` 不要直接 `rw [if_pos h]`：先把 `best` `cases` 成 `none` / `some b`，条件变成普通 Bool 等式后再 `simp only [h, Bool.false_eq_true, ite_true, ite_false]`。
- `simp` 会把 `(if c then a else b) = x` 拆成 `c = false → …` 的蕴含；`simp only` 带上 `ite_true` / `ite_false` / `Bool.false_eq_true` 可以保住目标形状。
- `(mkStats …).best`、`(mkStatsCounts …).best` 不会自动归约；把 `mkStats` / `mkStatsCounts` 放进 simp 集，或最后用 `rfl` 收。

- 规格与证明分文件：`lean/TritFormal/Spec/` 只放纯定义（`def` / `abbrev` / `structure` / `inductive` / `class`），不得出现 `theorem` / `lemma` / `by` / `sorry` / `axiom` / `partial` / `unsafe`；新增规格必须登记 `.github/lean-spec-files.txt` 并由非伞证明模块 import，同时在 `scripts/lean_spec_mutants.json` 配至少一条 `expect=reject` 反向变异。
- 规格/证明改动跑：`python3 scripts/lean_proof_triple.py --spec-audit` 与 `--spec-mutation`；公理集合变化跑 `python3 scripts/lean_choice_free.py`；`partial` 基线只降不升，新增 `unsafe` 一律判红。
- WSP 类型状态改造不要把新代码堆进既有模块超过 `module_budget.py` 台账：新增实现放新子模块，旧文件只留最小接线并同步跑 `python3 scripts/module_budget.py --update` 收紧台账。
### 构建与提交

- 提交前先 `git status --short`，只 `git add --` 明确路径；禁止 `git add -A`。
- 大改前先小步构建目标模块；失败就 `git checkout --` 回滚，不把半成品留在工作树。
- 临时探针文件（`Probe*.lean`）用完删除，不提交。
- 关键定理提交前跑一次 `#print axioms`；覆盖性存在证明允许 `Classical.choice`，可执行路径尽量 choice-free。
- 全量门禁：`lake build`、关键定理公理检查、`cargo test -p trit-wspace gauge::canonical`。
- `lake build` 的预期任务数是 326；如果只有 274，先查 `lean/TritFormal.lean` 根导入，不要相信单模块绿色。
- 预算不足必须显式返回 `none` / 报错，不允许静默回退；失败侧契约要有 `iff` 或 `none_iff` 定理。
- 提交必须 SSH 签名（`commit.gpgsign=true`）；本地 `%G?` 显示 `N` 不代表 GitHub 不认，先查 `gh api .../commits/<sha> --jq .commit.verification`。
- 不要给 `gpg.ssh.allowedSignersFile` 配一个不存在的文件；它会让 `git log %G?` 挂起，且对 GitHub 验证没有帮助。

### 环境

- 仓库只在 Windows 客户端；`vm` 没有仓库，切过去不要假设文件存在。
- 当前主机 Bash 禁用，统一用 PowerShell 7 语法；`Bash` 工具入口在 Windows 上实际也由 PowerShell 执行，命令体不要写 `export` / `&&` 之类 Bash 语法，先 `$env:PATH = ...`。
- 磁盘满会连带 PowerShell 写脚本失败；先确认空间，再重试。
- 新开的 PowerShell 会话 PATH 里可能没有 `git` / `gh` / `lake`：`scripts/*.py` 会直接抛 `FileNotFoundError: [WinError 2]`。先把 Git、GitHub CLI 的安装目录和 elan 的 bin 目录（`$env:USERPROFILE\.elan\bin`）补进 PATH 再跑门禁，不要误判成脚本坏了。
- 不主动 push、不改用户未跟踪文件；清理只删自己产生的临时探针。

## 绕过模式

1. **命名构造器 + 展开引理**：结构体要加字段时，先加 `mkStats` / `addStats` 和 `mkStats_eq`，让旧证明通过 `simp` 回到原字面量，再逐处迁移。
2. **旁路记录**：不想动主解释器时，另开 `*Counts.lean` 之类的旁路；但旁路必须能证明与主解释器的投影一致，否则只当探针，及时回滚。
3. **局部探针**：用 `Probe*.lean` + `lake env lean` 快速验证公理面和类型，不进入主构建。
4. **最小反例**：遇到假命题先找单层 / 单节点反例，写成 `*_ne` 定理，再决定是否放弃目标。
5. **失败即回滚**：证明改动导致大面积失配时，先 `git checkout --` 回到绿色，再把坑登记为 `reverted`，不要在现场硬修。

## 新增问题模板

```json
{"id":"WSP-ISSUE-0007","date":"2026-12-13","area":"lean/...","symptom":"...","trigger":"...","workaround":"...","status":"open","evidence":"命令 / 定理名 / 提交号"}
```

状态取值：`open`、`mitigated`、`resolved`、`reverted`。只追加，不改旧行；需要更正时新增一条并引用旧 ID。
