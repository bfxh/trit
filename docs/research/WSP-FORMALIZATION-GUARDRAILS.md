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
| WSP-ISSUE-0003 | `bounded` 计数 | 无法把 Rust `stats.bounded` 接进 `pruneNow` | Lean incumbent 只有扁平前缀 `pre`，拿不到 `best_layer` 与当前层号 | 需要把剪枝模型从 `pre` 扩成“带当前层键的最优状态”；在此之前 `bounded` 只登记不建模 | open |
| WSP-ISSUE-0004 | `scanned` 初值 | `searchBestStatsCost` 与 `searchBestStats` 整记录不相等 | 前者扫描初值是 `(all s).length`，后者是 `(kept s).length` | 只证 `best` 投影相等，不证整记录相等 | resolved |
| WSP-ISSUE-0005 | `normalize` 最小键 | `normalize` 前后最小键相同是假命题 | 单层反例 `normalizeNet_single_layer_searchMin_ne` | 不再作为目标；改用选中状态 / 选中网对齐 | resolved |
| WSP-ISSUE-0006 | 运行环境 | Bash 工具在 Windows 主机被禁用，仓库只在客户端 | 切到 `vm` 或直接调 Bash | 固定在 Windows 客户端用 PowerShell 7；切换环境后先确认仓库存在 | mitigated |
| WSP-ISSUE-0007 | `SearchStats` 计数填值 | 给 `mkStats` 填真实 `filtered` / `deduped` 后，预算搜索证明里的统计 witness 仍按五字段字面量构造，出现 12+ 处 type mismatch | `searchBestStatsCost` / `searchBestCost` 计数非零，而 `refine` witness 默认计数为 0 | 先保留字段但计数为零；下一步把 witness 迁到带计数的 `mkStats`，或为 `addStats` 建计数投影引理后再填值 | open |

## 已知防范清单

### Lean 证明

- `let F := ...` 会让 `omega` 把 `F.nodes` 与展开式当成两个原子；用 `change` 统一成同一种表达式，或不要 `let`。
- `simp only [hc]` 不会重写 lambda 内部；折叠函数逐点相等要用专门的 `foldl_*` 引理，或 `rw [ih]` 后 `exact/simpa`。
- `List.foldl f none cs` 不会自动做 iota 归约；用 `foldl_none_of_step`，并先 `change` 成 `none` 累加器。
- 对 `some ... = List.foldl ... none cs` 直接 `cases` 会依赖消去失败；先化成 `none = some ...`。
- `simp only [ite_false]` 可能因 `Decidable` 实例不匹配失效；用完整 `simp [pruneNow]` 或补 `Bool.false_eq_true`。
- 结构体加字段前先看证明是否按字面量匹配；命名构造器 + `[simp]` 展开引理比逐点改证明稳。
- 新增 `mkStats` 这类构造器后，直接读投影的证明要补 `mkStats_scanned` 等投影引理；只做结构比较的证明通常不用改。
- 负结果要保留定理名和反例，不要静默删掉；研究文档里标“已证伪，不再作为目标”。

### 构建与提交

- 提交前先 `git status --short`，只 `git add --` 明确路径；禁止 `git add -A`。
- 大改前先小步构建目标模块；失败就 `git checkout --` 回滚，不把半成品留在工作树。
- 临时探针文件（`Probe*.lean`）用完删除，不提交。
- 关键定理提交前跑一次 `#print axioms`；覆盖性存在证明允许 `Classical.choice`，可执行路径尽量 choice-free。
- 全量门禁：`lake build`、关键定理公理检查、`cargo test -p trit-wspace gauge::canonical`。
- 预算不足必须显式返回 `none` / 报错，不允许静默回退；失败侧契约要有 `iff` 或 `none_iff` 定理。

### 环境

- 仓库只在 Windows 客户端；`vm` 没有仓库，切过去不要假设文件存在。
- 当前主机 Bash 禁用，统一用 PowerShell 7 语法；不要用 `&&` / `||` 以外的 Bash 习惯。
- 磁盘满会连带 PowerShell 写脚本失败；先确认空间，再重试。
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
