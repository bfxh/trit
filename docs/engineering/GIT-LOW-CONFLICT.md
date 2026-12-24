# Git 低冲突方案（2026-11-29）

> 结论先行：**不先换 VCS，也不把 AST 塞进数据库再指望自动合并。**
> 低冲突的第一性原理是：**不同 agent 不同时写同一块；所有合并串行；格式本身可合并。**
> Git 在这三件事上都还能用，缺的是工作流和一层认领门，不是缺一个“更高级的版本库”。

## 0. 结论

1. **Git / GitHub 继续做主线和发布面。** 不把 `trit-vcs` 提升为默认 VCS，不让它接管 `main`。
2. **先做“写入分区 + 合并队列”，不先做语义合并。** 这两件事能消掉 80% 的冲突；语义合并是剩下的 20%，成本高一个数量级。
3. **一个 agent 一个 worktree、一个任务一个分支。** 多个 agent 不共用一个工作区，不在同一个 worktree 里反复切分支（门禁：`scripts/worktree_guard.py`）。
4. **写之前先认领路径。** 认领是 fail-closed 的：别人已认领的路径，本轮不写；TTL 到期自动释放。
5. **合并必须串行。** 用 GitHub merge queue，或一个等价的自建合并队列；不允许“各自本地 rebase 完就同时合”（门禁：`scripts/gitflow.py`、`scripts/merge_gate.py`）。
6. **格式要可合并。** 追加型文件用 `merge=union`，机器基线用确定性 JSON union；源码不搞 union；锁文件不手工合。
7. **`trit-vcs` 只做 R&D 侧车。** 它的 claims、哈希链、结构化冲突对象可以借鉴/试点，但当前 `publish=false`、非 Git 兼容、网络 v0 无 TLS，不适合当主线。
8. **语言/编译产物那条线单独做。** 如果以后编译产物是数据库，Git 里只提交“稳定 ID 的文本对象 + manifest”，数据库本身当本地缓存，永不进 Git。

---

## 1. 冲突到底从哪来

| 来源 | 典型现象 | 现有证据 | 优先级 |
|---|---|---|---|
| 多 agent 同文件并行写 | 同一段代码两边改，合并冲突 | `docs/engineering/VCS-BRANCH-ISSUES.md` 记录多 worktree/分支问题 | P0 |
| 分支基线漂移 | PR 里混进别人的提交，`main..HEAD` 变空 | 同上 §1.5 | P0 |
| 合并没有串行 | 两个 PR 分别绿，先后合并后 main 红 | 现有 MERGE-POLICY 只规定验证，不规定合并队列 | P0 |
| 巨型文件/生成文件 | 一个文件几千行，任何改动都撞 | 仓库已有大量单文件模块和台账 | P1 |
| 追加型文件被改写 | CHANGELOG、baseline 每次 main 前进就冲突 | `.gitattributes` 已用 `merge=union` / `json-union`：CHANGELOG、三本棘轮 baseline、`scripts/mutants/*.json`、`.agent/checks/registry.json` 都走 `scripts/merge_json_union.py`；文档表格与源码仍靠手工 | P1 |
| 锁文件/格式化 | `Cargo.lock`、`cargo fmt` 互相覆盖 | 常见 | P1 |
| 语义冲突 | 两边都能合并，但合起来行为错 | 目前无结构化合并 | P2 |

**关键判断：** 前三条是流程问题，不用改 VCS 就能解决；第四、五条是仓库布局和 merge driver；只有最后一条才需要 AST/对象级语义合并。

---

## 2. 方案总览：四层低冲突

```text
L1 工作区隔离    一个 agent = 一个 worktree = 一个分支
L2 写入认领      写之前 claim 路径/glob；重叠 fail-closed
L3 合并串行      merge queue：rebase → CI → 一次合一个
L4 格式可合并     union / json-union / 稳定 ID / 生成物不进 Git
```

### L1：工作区隔离

规则：

- 每个 agent 从 `origin/main` 开独立 worktree，分支名 `agent/<agent-id>/<task-slug>`。
- 一个 worktree 只检出一个分支，整个任务期间不切分支。
- 任务开始先 `git fetch origin`，再 `git rebase origin/main`；任务结束前再 rebase 一次。
- 合并后立刻删除 worktree 和本地分支；不攒“看似未合并”的残留分支。
- 不允许两个 agent 共享一个工作目录；不允许在别人的 worktree 里改文件。

命令模板：

```bash
git fetch origin
git worktree add -b "agent/<id>/<task>" "../wt/<id>-<task>" origin/main
cd "../wt/<id>-<task>"
git config rerere.enabled true
```

收尾：

```bash
git fetch origin
git rebase origin/main
git push -u origin HEAD
# 开 PR；合并队列通过后：
git worktree remove "../wt/<id>-<task>"
# squash 合并后 git branch -d 可能报“未合并”，先按 PR=MERGED + head SHA 核对，
# 再 git branch -D；不要只看 git branch --merged。
git branch -D "agent/<id>/<task>"
```

### L2：写入认领（claim）

这是最像 `trit-vcs` 的一层，但不把它做成新版本库，只做成写前锁。

最小可用版（单机多 agent）：

- 在 `.git/trit-claims/` 下放一个带 OS 排他锁的 JSON/SQLite；不进版本库，不产生 Git 冲突。
- CLI：`trit-claim acquire --owner <id> --ttl 45m --path <path-or-glob>...`
- API：`acquire / renew / release / list`。
- 语义：
  - 写 claim 与读 claim 分开；读不阻塞。
  - 两个写 claim 的路径集合有交集 → 后来者失败，返回占用者和到期时间。
  - claim 过期自动回收；owner 崩溃后最多等 TTL。
  - 工具层在每次 `write_file` / `apply_patch` / shell 写之前校验 claim；没有 claim 直接 fail-closed。
- 多机版：把同一套 API 做成小 HTTP 服务，状态落 SQLite；只绑内网/回环，Bearer + TLS 由反代负责。

边界：

- claim 只防“同时写”，不防“先后写错”。后者靠测试和 review。
- claim 不追求全局完美；宁可误拒，不可放过重叠写。
- claim 记录不提交到 Git；需要审计时单独导出事件日志。

### L3：合并串行（merge queue）

首选 GitHub merge queue（仓库设置里开，配合 branch protection）：

- 要求 PR 通过 required checks 后才入队。
- 队列逐个把 PR rebase 到当前 `main`，再跑一次 required checks，成功才合。
- 队列里一次只有一个合并落地；前一个失败，后面的重新排队。
- 禁止直接 push `main`；禁止 admin 绕过，除非 break-glass 并留记录（门禁：`scripts/gitflow.py`、`scripts/hooks.py`）。
- 如果当前仓库套餐没有 merge queue，用下面的自建队列，不退回“各自合并”。

没有 GitHub merge queue 时的等价物：

- 一个 `merge-queue` bot / 本地脚本，串行执行：
  1. `git fetch origin`
  2. `git rebase origin/main`
  3. 跑 `cargo fmt --check`、`clippy`、`test`
  4. `git merge --ff-only` 或 `gh pr merge --rebase`
  5. 失败则把 PR 踢出队列并评论原因
- 队列状态可以放一个 JSON 文件或 SQLite；同一时间只允许一个 worker。

配套的 PR 预检：

```bash
# 在 PR 分支上，先看能不能无冲突合进当前 main
git fetch origin
git merge-tree --write-tree origin/main HEAD
```

返回非 0 就是有冲突，先 rebase/解决，不进队列。

### L4：格式可合并

按文件类型定策略，不要全局 `union`（合并驱动：`scripts/merge_json_union.py`）：

| 文件类型 | 策略 | 说明 |
|---|---|---|
| 源码 `.rs` / `.py` / `.ts` | 正常 merge，不 union | union 会把两边冲突代码都留下 |
| `CHANGELOG.md` | `merge=union` | 只允许在顶部追加整块；每笔 PR 改走 `changelog.d/<slug>.md` 片段（见下） |
| `scripts/*baseline.json`、`scripts/mutants/*.json`、`.agent/checks/registry.json` | `merge=json-union` | 驱动 `scripts/merge_json_union.py`：棘轮取 max/min；追加型清单按 name/id 三方并，判不清留给冲突 |
| 生成文件 | 不提交，或 `linguist-generated` + CI 校验 | 生成物冲突没有语义，直接重生成 |
| `Cargo.lock` | 不手工合 | 冲突时取一侧后 `cargo check` 重生成；指定一个 owner |
| 二进制/数据库 | 不进 Git | `.wal`、`.sqlite`、CAS chunk、编译产物数据库都不提交 |
| 语言编译产物 | 稳定 ID 文本对象 + manifest | 见 §5 |

仓库布局规则：

- 一个模块一个文件；源码文件受 `scripts/module_budget.py` 的 800 行预算约束（存量超限债务冻结、只减不增）；不是为 Git 而拆，是为 review 和冲突隔离而拆。
- CHANGELOG 片段：每个 PR 写一个 `changelog.d/<slug>.md`（一个 `###` 小节），收口时 `python scripts/docs_hygiene.py --fold` 聚合进 `## [Unreleased]`；`merge=union` 只作兜底。
- 生成代码放 `generated/`，CI 检查“生成物与源一致”，不把生成物当手写文件合。
- 大 JSON 拆成一条记录一个文件，或按稳定 key 排序；不一个文件装整个数据库。
- 格式化提交单独成批；不和逻辑改动混在一个 PR。

---

## 3. 具体落地：先做哪几刀

### 第一刀（1–2 天，不改产品代码）

1. 把本文（`docs/engineering/GIT-LOW-CONFLICT.md`）从草案定稿：把 L1–L4 规则、分支命名、claim 协议、队列流程写死。
2. 加脚本 `scripts/agent-worktree.sh`：创建/回收 worktree，带唯一分支名和基线检查。
3. 开 `git rerere`：本地 `rerere.enabled=true`，把重复冲突的解决复用起来。
4. 加 PR 预检 workflow：`git merge-tree --write-tree origin/main HEAD`，冲突直接红。
5. 在 branch protection 里禁止 direct push `main`（门禁：`scripts/gitflow.py`）。

验收：

- 两个 agent 同时从 `main` 开 worktree，互不影响。
- 一个 agent 切分支被脚本拒绝（一个 worktree 只能一个分支）。
- 有冲突的 PR 在进队列前就被预检拦下。

### 第二刀（3–5 天）

1. 实现 `trit-claim` 最小版（本地文件锁 + JSON；先单机）。
2. 把 claim 校验接进 agent 的写工具（`write_file` / patch / shell 写）。
3. CI 加“PR 改动路径重叠”检查：两个 open PR 改同一路径超过阈值时评论/阻塞。
4. 开 GitHub merge queue，或写串行 merge bot。

验收：

- 两个 agent 同时 claim 同一文件，第二个失败并给出占用者。
- claim 过期后自动可抢。
- 三个 PR 同时入队，合并后 `main` 全绿，无“先绿后红”。

### 第三刀（1 周试点）

- 选 `trit` 仓库，3 个 agent、3 个真实任务试点。
- 记录：冲突 PR 数、平均 rebase 时间、队列等待、claim 误拒率。
- 每周复盘一次；误拒太多就放宽 glob，冲突太多就收紧 claim 粒度。

### 第四刀（按需）

- 多机 claim 服务：小 HTTP + SQLite，只绑内网，Bearer/TLS 由反代。
- JSON/TOML 结构化 merge driver：按 key 合并，冲突输出结构化对象，而不是文本冲突标记。
- `trit-vcs` 试点：只用它的 claim/审计事件格式，不接主仓；不做默认 VCS。

---

## 4. 与 `trit-vcs` 的关系

`trit-vcs` 已经有几件对的事：

- 写前认领门（claim gate），三态判决，未认领默认拒。
- 哈希链事件日志，ref 移动可审计。
- 结构化冲突对象：300 行单点争用 381 B，对比两侧全文 7,780 B。
- Git import/export 保留多父图。

但它现在不能当主线：

- `publish = false`，明确不属于稳定 API。
- 定位是“替代 Git 的候选”，不是 Git 兼容层。
- 网络 v0 明文 HTTP、无 TLS、多 bearer token、无多租户。
- Git 桥不保真 submodule、签名信任、附注标签 message。
- `docs/engineering/VCS-BRANCH-ISSUES.md` 已记录 `pull` 不动 HEAD、worktree 分支占用等问题。其中「ref 无 CAS」
  一条经 A458 源码勘查改成实测结论：那边有状态锁串行化 + `publish` 层快进门，缺的是分支维度的授权
  （任何合法 token 可写任何分支），见那篇 §2.1、§3.2。

**结论：** 把 `trit-vcs` 当“claim + 审计 + 结构化冲突”的实验室；主线继续 Git。等它的分支授权、TLS、Git 桥保真都过了验收，再讨论把某一条线切过去。

---

## 5. 如果编译产物是数据库：怎么让 Git 不冲突

这是另一条线，但和低冲突直接相关。

**避免**把编译产物做成一个大的 SQLite/自定义 DB 文件提交进 Git。二进制数据库的冲突没法合并，只会逼你选一边。

要这样做：

1. 编译输出拆成**内容寻址对象**：一个语义节点一个文件，文件名 = 稳定 ID / 内容哈希。
2. 额外输出一个**文本 manifest**：排序稳定、每行一个对象引用；manifest 冲突可用 union/结构化合并。
3. 本地数据库只做**索引/缓存**：可以从对象 + manifest 全量重建；DB 文件进 `.gitignore`。
4. 对象里带稳定 ID，不随行号漂移；重命名/移动只改 manifest，不改对象内容。
5. CI 加“从对象重建 DB，再对比行为”的门；重建失败就不算通过。

这样 Git 合并的是“对象文件 + manifest”，不是数据库页；冲突面从“整库二进制”降到“少数 manifest 行”。这也是 Blood 那套 AST-in-DB 能低冲突的真正原因，不是因为它用了 SQLite，而是因为**合并单位变成了内容寻址的 AST 节点**。

---

## 6. 指标

试点期只看五个数，不凭感觉：

| 指标 | 定义 | 目标 |
|---|---|---|
| 冲突 PR 率 | 有文本冲突的 PR / 总 PR | < 10%，争取 < 5% |
| 平均 rebase 时间 | 从开 PR 到可入队 | < 5 min |
| 队列等待 | 入队到合并 | < 30 min |
| claim 误拒率 | 被 claim 拒绝但实际不重叠 | < 10% |
| main 回红次数 | 合并后 required checks 失败 | 0 |

每次试点结束写一页复盘：哪条规则没生效、哪个文件最容易撞、下一个该改布局还是改 claim 粒度。

---

## 7. 不做什么

- 不做通用 AST 语义合并器（现在没有稳定 AST/格式，做了也会被格式变更推翻）。
- 不用 `merge=union` 合源码。
- 不让多个 agent 共用一个 worktree。
- 不把 `Cargo.lock`、生成物、DB 文件当手写文件合。
- 不把 `trit-vcs` 直接接到 `main`。
- 不指望“push 前先 pull”解决冲突；它只减少 stale base，不解决并发写同一块。
- 不因为“Git 冲突烦”就换一个没有生态、没有 CI、没有 GitHub 的 VCS；先算迁移成本。

---

## 8. 决策表

| 方案 | Git 兼容 | 解决什么 | 代价 | 结论 |
|---|---|---|---|---|
| Git + worktree + claim + merge queue | 完全 | 并发写、stale base、合并串行 | 脚本/纪律/CI | **主线，先做** |
| Jujutsu（jj）作为 Git 前端 | 完全（Git-backed） | 自动 rebase、无暂存区、冲突一等公民、workspace 隔离 | 新工具、学习成本 | **可选试点**，不强制全员 |
| `trit-vcs` 主仓 | 不兼容 | claims、审计、结构化冲突 | 生态/网络/TLS/稳定性 | **R&D 侧车**，不进主线 |
| AST-in-DB 语义合并 | 需自建 | 真正的语义冲突 | 格式/工具/迁移巨大 | **远期**，先做对象化产物 |

**我的建议：** 先按 §3 做前三刀，两周内把冲突率打下来；同时用 `jj` 在一个小仓库试点，验证“自动 rebase + 冲突对象”是否比自建队列更省事。`trit-vcs` 继续当实验室，不占主线注意力。

---

## 9. 第一周清单

- [ ] `docs/engineering/GIT-LOW-CONFLICT.md` 定稿（规则、命名、claim 协议、队列）- [ ] `scripts/agent-worktree.sh`：创建/回收/基线检查
- [ ] PR 预检 workflow：`git merge-tree --write-tree`
- [ ] branch protection：禁 direct push `main`
- [ ] `git rerere` 默认开启（本地 + 文档）
- [ ] `trit-claim` CLI 骨架（单机文件锁版）
- [ ] CI 重叠检查：两个 open PR 改同一路径时告警
- [ ] 选 3 个试点任务，记录基线冲突率

---

## 10. 编译器后端视角：Git / DB 的边界

先给结论：**Git 和数据库都不该进 codegen 热路径。**
后端保持纯函数：`输入 → 输出`。Git 放 `SourceProvider`，数据库放 `BuildStore / Index`，两者都只是边界适配器。

在 backend 里直接调 Git / 写 DB，会同时破坏四件事：

- 可复现：同一份输入在干净仓库和脏仓库编出不同结果。
- 可并行：全局锁 / 单写者把并行编译卡死。
- 可测试：隐藏状态让单测依赖上一次构建。
- 可离线：没有网络或没有 Git 凭据就编不了。

### 10.1 Git 加在哪

```text
SourceProvider：Git / 目录 / tar / 自己的 VCS → SourceSnapshot
ArtifactSink：backend 产物 → 本地 FS / CAS / Git manifest / DB index
```

`SourceSnapshot` 至少带：

```text
commit_sha
dirty: bool
working_tree_hash   // 脏工作区按内容算，不只看 commit
submodule_hashes
```

`BuildKey` 带 `commit_sha + dirty_hash`：干净仓库同 commit 同 key；脏工作区按实际内容算，不误命中；多 agent 各自 worktree 的缓存不会串。

自己的 Git（`trit-vcs`）适合做 artifact store / claim store：

- 内容寻址对象，对象 ID 就是内容哈希，天然适合产物去重。
- 写前 claim 可按编译单元/路径认领，防止两个 agent 同时编同一块。
- 哈希链审计可记录“哪个 commit、哪套 flags、哪个工具链、产出了什么”。
- 部分拉取适合大产物仓，不用全量同步。

但它不适合接管源码主线：`publish=false`、非 Git 兼容、网络 v0 无 TLS、Git 桥不保真 submodule/签名/附注标签。
**结论：** 自己 Git 只做 `ArtifactSink / ClaimStore` 的可选后端，不接管 Git 主线。

### 10.2 数据库加在哪

两种角色，分开：

| 角色 | 用途 | 推荐 | 风险 |
|---|---|---|---|
| Build DB / 查询缓存 | `key → artifact`、依赖图、诊断缓存、构建历史 | SQLite | schema/GC/失效 |
| IR / AST 数据库 | 语义合并、跨文件查询、IDE | 等 IR 稳定后再做 | schema 漂移、锁、迁移 |
| 三值分析库 | 三值事实、义务、证据、tritvec | `trit-db` 旁路 | 单写者、M0/M1 成熟度 |

- **Build DB 用 SQLite，不用 `trit-db`**：SQLite 有成熟 WAL、崩溃恢复、跨进程读；`trit-db` 是 M0/M1 骨架，单写者、无 MVCC/优化器/跨进程锁，适合轨迹/分析，不适合编译缓存关键路径。
- **AST/IR 数据库先不做**：IR schema 会随编译器快速变化，迁移、版本兼容、损坏恢复都很贵；等有稳定节点 ID 和 canonical serialization 再上。
- **`trit-db` 放三值分析/审计**：`True / Unknown / False` 的分析事实、义务、证据、三值向量索引，这是它的独特位置，不是 codegen 的 build cache。

### 10.3 利弊总表

| 做法 | 得到什么 | 失去什么 | 建议 |
|---|---|---|---|
| Git 进 backend | 方便拿 commit | hermetic、并行、离线、可测试 | 不做 |
| Git 做 SourceProvider | 版本/分支隔离、provenance | 要处理 dirty/submodule/LFS | 做，边界层 |
| Git 做 artifact store | 内容寻址、审计 | 二进制效率差、对象膨胀 | 用 CAS，Git 只存 manifest |
| SQLite 做 build DB | 增量、依赖图、诊断缓存 | 要管 schema/GC/失效 | **先做** |
| `trit-db` 做 build DB | 三值/列存/pgwire | 单写者、无 MVCC、M0 成熟度 | 不做关键路径 |
| `trit-db` 做分析库 | 三值事实、义务、证据 | 运维/迁移成本 | 可选，旁路 |
| AST/IR 进 DB | 语义合并、查询 | schema 漂移、锁、迁移 | 远期 |
| 自己 Git 接管主线 | 完全控制、claims、审计 | 生态/TLS/稳定性 | 只做 R&D/侧车 |
| DB 当唯一真相源 | 查询强 | Git 不能 diff、损坏难救 | 不做 |

### 10.4 对 `trit-build` 的直接结论

`trit-build` 现在已经有 `build.json`、`cache_key` 和 `.trit-cache/<key>.json`，方向是对的；要补的是：

1. `hash64`（FNV-1a 64）换成 BLAKE3/SHA-256 做 artifact ID；FNV 只留本地快速校验。
2. cache key 补工具链二进制哈希、target、依赖产物哈希、环境白名单。
3. `build.json` 用相对路径、稳定排序、schema 版本、provenance（commit/dirty/toolchain/target）。
4. 加 `BuildStore` trait：`LocalFs → SqliteIndex → CasStore`；backend 不直接依赖 Git/SQLite/trit-db。

---

## 11. 构建存储怎么降

构建存储不是“把文件压小”一件事，按收益从高到低排：

| 手段 | 省什么 | 代价 | 优先级 |
|---|---|---|---|
| 内容寻址去重 | 相同产物只存一份 | 要维护 blob 索引 | P0 |
| 冷缓存压缩 | 文本产物压 50–80% | 解压 CPU | P1 |
| 未引用 blob GC | 旧构建残留 | 要保证 manifest 可达 | P1 |
| 语义缓存 | 只存 `truth.tritbin`，CSV/C 重生成 | 要能重放 lowering | P2 |
| 硬链接/CoW | 输出与缓存共享块 | 输出被改写会污染缓存 | P2 |
| 分布式 CAS | 跨机去重 | 网络/鉴权/一致性 | P3 |

`trit-build` 最小落地版本：

1. `<out>/.trit-cache/blobs/<hash>` 存内容寻址 blob；相同内容只写一次。
2. 文本 blob 用 gzip 冷存；小文件压缩不划算时存 raw。
3. `write_artifact` 先写 blob，再从 blob 物化到 `out/`；manifest 记录 `hash / bytes / stored / encoding`。
4. `cache_hit` 输出缺失时从 blob 物化；输出被篡改时仍判 miss，走重建。
5. `trit-build --cache stats` 输出逻辑字节、存储字节、去重/压缩节省。
6. `trit-build --cache gc` 删除没有任何 manifest 引用的 blob。
7. 测试覆盖：二次构建命中、删产物后从 blob 恢复、篡改产物仍 miss、GC 不删可达 blob。

这不是“省一点磁盘”，而是把构建存储变成**可去重、可压缩、可回收、可重建**的 CAS；后面接自己的 Git 或远程 CAS 时，manifest 不用改。

**2026-11-29 已落地第一版**：`crates/trit-build/src/store.rs` 做内容寻址 blob + gzip 冷存；`--cache stats` / `--cache gc` 已可跑；**默认只写 `expr.txt` + `truth.tritbin` + `build.json`（lean）**，`--full` 恢复 CSV/lookup/direct/design.v，`--compact` 保留为显式 lean，派生面由 `--decode` 重生成。10 变量实测：full 2.07 MiB → lean 12.7 KiB（0.60%）；缓存层逻辑 2.16 MB → 实际 218 KB。新增 `--cache prune --cache-keep 64`：按 mtime 只留最近 64 份 manifest，再回收无引用 blob，解决旧 manifest 永久钉住 blob 的问题；`gc` 行为不变。cargo 层同步裁了 SAT 与 `clap` 终端链：`trit-circuit` 依赖树 53 → 20（含根包），`trit-build` 50 → 39 且不含 `varisat` / `anstream`；新增 `profile.lean`，单包隔离 target 从 211.8 MiB 降到 114.9 MiB；过期根 `target` 963.7 MiB 与 31.2 GB 孤儿 worktree target 已清，`E:` 余量回到 78.2 GiB。细节与复算命令见 `docs/reference/TERNARY-TOOLCHAIN.md` §14 / §14.1。

**同日第二轮**：`--no-cache` 一次性构建不建 `.trit-cache`；`--cache top --cache-top N` 按 `stored` 字节列出最大 blob；`--cache-prune-after` 在构建成功后按 `--cache-keep` 顺手 prune（默认关闭）；`--cache-max-bytes M` 在 keep 上限内按“最新清单优先 + 唯一 blob 存储字节”压预算；`.tri` 的 `--expect` / `--output` 从缓存键归一化；`--verify-c` 和 `--verify-hdl` 都从缓存键拆开，命中后补跑对应验证（HDL 从 `truth.tritbin` 重建 tb/mem 并跑 iverilog）；`wt_target.py` 增加 `--cache-report` / `--prune-caches` 巡检。sccache 的 `SCCACHE_BASEDIRS` 补齐 9 个 worktree 源码根，但复测仍主要被 `multiple input files` / `incremental` / `crate-type (bin)` 挡住，不宣称命中率提升。公共 CI 没有持久化 `out/`，不跑真实 prune；`.github/workflows/ci.yml` 新增无条件的 `wt_target --self-test` 门，覆盖 prune 参数拼装与缺二进制分支；`--cache-prune-after` / `--cache prune` / `wt_target --prune-caches` 仍作为显式 CI/巡检入口，不塞进普通构建默认路径。

最后复核：2026-11-29。本文是方案，不是实现；每一项落地后把状态改成“已实现/未做”，不只改日期（状态口径见 `docs/positioning/STATUS.md` §1）。
