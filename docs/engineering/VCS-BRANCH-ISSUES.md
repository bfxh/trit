# trit-vcs 分支与更新问题清单（主库侧观察）

状态：**只记录，不修**（用户要求先写文档）。原先"待查"的五格已在 §2、§3 答完（账本 A458，一次源码勘查，对象 commit `32cda1b9`）；这类结论会随对面提交漂，复算口径见 §6。

后续（`bfxh/trit-vcs#87`，`89b1569`）：分支维度 ACL（token 行 `allow=/deny=`、403 `ref_forbidden`）与非快进原因码拆分（`non_fast_forward_behind` / `non_fast_forward_diverged`，HTTP 仍 409）见 `bfxh/trit-vcs#87`；§1.2、§2.1、§2.2、§3.2、§4、§5 中“未做”的描述已过时，以本节与 §7 为准，§2/§3 主体保留 `32cda1b9` 勘查原貌。

对象：`bfxh/trit-vcs`（已从主库拆出；主库只留指针与跨仓记录）。

## 0. 口径

每条都标来源：

- `账本`：`_handoff/LEDGER.md` / `CHANGES.md` 的既有记录；
- `实测`：在主库的多 worktree 上可直接复现；
- `源码`：在 `bfxh/trit-vcs` 仓读到的实现，带 commit；**那是另一个仓**，行号会随它自己的提交漂掉，只当"去哪儿看"的入口，不当判据。标 `源码` 的每条都要作者**自己打开那一行看过**——转述（包括勘查 subagent 的汇报）不算实测，A459 就是为一句转述付的代价；
- `待查`：没有读到实现细节，不写成结论。

本文件不是 `trit-vcs` 的完整审计，只是把主库侧撞到的问题集中到一处，避免每个会话重新踩。

引用外部仓时把行号写在反引号**外面**（形如 `repo.rs`:272-303）：本仓的文档指针对账门只把"整段反引号里带冒号和行号"当指针解析，那种写法会被判成"指向本仓一个不存在的文件"。以下 §2、§3 里所有文件名都相对 `trit-vcs` 的 `src/`，commit `32cda1b9`。

## 1. 已确认的问题

### 1.1 `pull` 不动客户端 HEAD，也不删多余文件（账本 A344）

- 现象：`trit-vcs pull --central <path>` 只做树清单 + 稀疏物化；客户端 HEAD/ref 不变，工作区多余文件保留。
- 影响：拉取后“当前分支”与实际文件不一致；`pull` 不能完成“更新分支”。
- 建议：`pull` 增加 `--update-ref <branch>`：快进才写 ref，分叉拒绝；报告未跟踪/多余文件。

### 1.2 中央仓是另一个目录（账本 A344）

- 现象：无网络协议、无鉴权、无跨机认领表；多人并发更新同一 ref 没有仲裁。
- 影响：并发更新可能互相覆盖；冲突只能事后人工发现。
- 建议：ref 写入用 compare-and-swap（旧值不匹配即拒绝），失败原因结构化。
- **复查修正（源码 `32cda1b9`）**：这条的三个断言里有**两个已经过期**。① "无网络协议"不再成立——`serve` / `push` / `fetch` 已实现（HTTP + Bearer，`net/mod.rs`:11 起）。② "无鉴权"也不再成立——token 至少 16 字节、常量时间比较、没配 token 服务端不启动（`net/mod.rs`:181-236），而且 token→actor 绑定会把主体写进事件（`net/mod.rs`:414-441 → `remote.rs`:385-426）。③ "没有仲裁"写重了：仲裁在 `publish` 层而不是 `set_ref` 层——同目录的 ref 写被状态锁串行化，非快进被拒（细节见 §2.1）。
- 所以"加 CAS"不是缺口；勘查时还缺两样（`#87` 已补，见 §7）：**授权**（当时有 token 就能推任意分支，没有分支维度的 allow/deny，见 §3.2）和**结构化原因**（当时"分叉"与"单纯落后"都归成 `NonFastForward`，主库脚本分不出该重跑还是该停）。

### 1.3 squash 合并后的本地分支判定（实测）

- 现象：PR 以 squash 合并后，`git branch -d <feat>` 报“未合并”，因为历史没有 ancestry；内容其实已在 main。
- 影响：分支清理不能只看 `git branch --merged`；会留下大量“看似未合并”的分支。
- 建议：以 PR 状态（MERGED）+ 远端分支已删为准；`-D` 前先核对 PR head SHA。

### 1.4 一个分支只能在一个 worktree 检出（实测）

- 现象：多会话并行时，`git switch` 同一分支失败；`git worktree add` 同分支也被拒。
- 影响：并行会话各自开分支；分支命名冲突/残留会阻塞新会话。
- 建议：会话启动脚本生成唯一分支名（`feat/<主题>-<会话id>`）；收工按 PR 状态回收 worktree。

### 1.5 同一 worktree 内并行切分支会导致起点漂移（实测）

- 现象：主库某个 worktree 的 HEAD 从自建分支被更新到别人的合并提交；`git log main..HEAD` 一度为空。
- 影响：提交可能落到错误基线；PR diff 混入别人的提交。
- 建议：一个 worktree 固定一个分支；切分支前 `git status` 干净，且由同一会话独占。

### 1.6 发布/合并分支的命名与清理没有统一入口（实测）

- 现象：`feat/*`、`fix/*`、`docs/*` 混用；临时 worktree 与本地分支在合并后残留。
- 影响：`git branch` 列表噪声大；新会话难以判断哪些分支还活着。
- 建议：主库脚本统一“创建 → 推送 → 合并 → 回收”的命名与状态机；文档只列规则，不替用户删分支。

## 2. 已查清的三格（源码 `trit-vcs` @ `32cda1b9`）

### 2.1 ref 更新：有锁、有快进门，**没有 CAS**

- `Repo::set_ref`（`repo.rs`:272-303）是**无条件赋值**：既不比较旧值，也没有 expected-value 参数——按 git 的口径就是没有 compare-and-swap。
- 但不是裸写：`set_ref` 先取状态锁 `lock_state`（`repo.rs`:436 → `fslock.rs`:48-77），OS 级 advisory flock，抢不到直接返回 `StateLocked` 且**不重试**。同一中央目录上的 ref 写因此是串行的。
- "快进才放行"的门在上一层 `central::publish`（`central.rs`:87-105 → `remote.rs`:396-417）：拿旧 tip 与新 head 求 `merge_base`，新 head 不是旧 tip 的后代就拒（`NonFastForward`），HTTP 侧回 409（`#87` 后拆成 behind / diverged 两个原因码，见 §7）。
- 于是同分支并发 push 的实际行为：后到者若基于前者 ⇒ 成功；若没拿到前者的提交 ⇒ 409 拒。**不会静默覆盖，也不会自动合并**。
- 线协议里没有"我以为是哪个"这一格，只有 `X-Trit-Tip`（`net/mod.rs`:536）——判断依据是服务端自己读到的旧 tip，不是客户端声明的旧值。
- 绕过 `publish` 直接调 `set_ref` 确实能静默回退，`trit-vcs` 自己的测试就是这么写的（`repo/tests.rs`:677）。三条"能回退吗"要分开看：
- **中央仓本地** `publish --force`：可以，非快进时写一条 `trit-force-v1` 事件（`reason=non_fast_forward`），且该事件要与同 op_id/side 的成功 sync 事件对上，孤立的 force 事件判红（`central.rs`:106-122、`audit/force_event.rs`:82-95）——改写留不下伪证。
  - **网络路径**：显式拒绝，原话是「网络不开放 --force：快进只进不退，改写历史只能在中央仓本地做」（`remote_cli.rs`:176-178）；服务端那条写 ref 的函数签名里根本没有 force 参数（`remote.rs`:385-417）。⇒ 走网络不可能让 ref 后退。
  - **客户端** `pull --force`：放行的是**本地工作区覆盖**（`reason` 为 `dirty_worktree` / `non_fast_forward` / `requested`），同样写 force 事件（`central.rs`:187-263）。主库脚本要记住的分工是"远端不可回退、本地可覆盖且留痕"。
- ref 文件不是 tmp+rename 原子写（同仓别处都这么做：`claims.rs`:455-457、`sparse.rs`:79-81），崩溃靠事务快照 `refs/**` 兜（`repo/txn.rs`:124-128）。
- 已钉住的测试：`central.rs`:433（`state_lock_blocks_publish_and_pull`，锁住时 publish/pull 都被挡）、`central.rs`:497（重复 pull 幂等：不该再传内容、已一致就不重写）、`central.rs`:679（`publish_only_moves_a_ref_forwards`）、`tests/remote_cli.rs`:341-360（非快进回 409）与 :363-379（网络面直接拒 force）。**跨进程真并发没有测试**（这些都是一条命令接一条命令，没有两个进程抢同一个 ref）。

### 2.2 分叉检测：做到了；`merge` 不是只有快进

- `merge_base` 走完整父图（`repo.rs`:664-673，配 `graph.rs`:20 处理多于两个父），分叉判定是"既不是旧 tip 也不是新 head 的后代"（`remote.rs`:400）。在 `32cda1b9` 时实现里**不区分**"分叉"与"单纯落后/回退"，都归为"非后代即拒"——主库侧拿到的错误码分不出这两种，这是 §1.2 那条"失败原因结构化"的真正落点；`#87` 后已拆成 `non_fast_forward_behind` / `non_fast_forward_diverged`，见 §7。
- `trit-vcs merge` 会做行级三方合并并产出结构化冲突（`merge.rs`:419-428），但**不动 HEAD、不动 ref、不动索引**（`merge.rs`:356-359）。合并结果要落地仍需显式提交再 publish，所以"合并"本身不构成对快进门的绕过。
- 测试：`repo/graph.rs`、`repo/tests.rs`:547（分叉图上的 `merge_base`）、`central.rs`:704-748。

### 2.3 稀疏未物化目录：在 status/diff 里**根本不出现**

- `Kind` 只有 Added/Modified/Deleted（`worktree.rs`:23-29），没有"未物化"这一类；`status_scoped` 只在 `meta.sparse` 给的前缀内比树（`worktree.rs`:126-142、152-166），前缀外的路径既不报增删也不报修改。全仓搜不到占位符/tombstone 概念。
- `sparse --clear` 之后那 6 个删除才如实出现（`worktree.rs` 自测 677、`tests/sparse_checkout.rs`:80-102、`remote/tests.rs`:490）。与自述一致（README.md 371-372、`docs/AUDIT-STRENGTH.md` 45），且 sparse 不进 `state_digest`、TVAB 带 sparse 直接拒（`docs/AUDIT-STRENGTH.md` 419-421）。<!-- stale-ref-ok: 外部仓 trit-vcs -->
- **主库侧的口径**：`trit-vcs status` 报"干净"**不等于**工作区干净，只等于"稀疏范围内干净"。凡是要拿脏/净当放行条件的脚本（例如 `pull --update-ref`、合并门），要显式清 sparse，或把"范围外未检查"写进读数，否则会拿一个失明当绿灯。
- **勘查给的一条推断已撤回**（A459）：原话是"带过期 sparse 索引做全量 checkout 会静默覆盖范围外改动"。回读 `worktree.rs` 之后不成立——脏检查与写回共用同一个 `prefix`（`worktree.rs`:253），`prefix=None` 时 `in_scope` 恒真（:113-119）、带 prefix 时写回**跳过**范围外（:286-290）。两条路上范围外的文件都不会被动。
- 真不对称的是 **pull**：`central::pull` 只在 `prefix=None` 时过两道前置门——HEAD 快进、有 staged 就判 `Dirty` 拒（`central.rs`:187-215 开头那句注释写的就是"失败时一个字节都不该动"）；**带 prefix 的稀疏 pull 两道都不过**，直接物化过滤后的清单。它顺手写下的 `SparseIndex`（`central.rs`:257）在 `worktree.rs` 里没有任何读取点（grep 零命中）——记了"这个工作区只是局部视图"，但没人拿它当守卫。
- ⇒ 稀疏 pull 报成功**不代表**客户端 HEAD 与暂存态没被越过。主库要做的那条 `pull --update-ref` 自己补这两道门，不假设对面已经判过。

## 3. 已查清的后两格（同一 commit 勘查）

### 3.1 分支删除/重命名：链里没有"分支"这一类事件，但**不是无痕**

- 事件的 `kind` 是裸 `String`，没有枚举（`journal.rs`:27）；与 ref 有关的只有 `set_ref_audited_locked` 写的 `"ref"`（`repo.rs`:278-303）。全仓没有 `delete_ref` / `rename_ref` 这类 API，`bin/trit-vcs/main.rs`:57-113 的用法表里也没有 branch/ref 子命令。`Kind::Deleted` 指工作树文件，不是分支（`worktree.rs`:24-28、`handoff.rs`:274）。
- 分支名**不落链**：commit 时把当前分支解析成 OID 写进 payload（`commit.rs`:186；`merge.rs`:281 的 `MergePayload.source_branch` 注释自己写着"存 OID 不存名"）。
- 但删除会亮红：`audit.rs`:240-249 因"账上有 `ref` 事件、盘上没这个文件"追加 `ref_missing`；重命名表现为 `ref_missing` 与 `ref_unlogged` 同时出现（`audit.rs`:228-238），**和"ref 文件被误删或被手改"分不开**。链验证本身照绿——`verify_chain` 只比 payload 的 `prev` 哈希（`revlog.rs`:292-341），refs 只是边表（`verify.rs`:224-259）。
- 重放能算出"某个名字曾经指向哪个提交"（`audit.rs`:148-190 从 `"ref"` 事件重算 `expected_refs`），但没有任何代码把它写回盘；`report.refs`（`audit.rs`:486）只报现状，唯一入口是 `audit log ref`（`audit.rs`:488-500）。
- 一个真洞：事务回滚会把本次操作新建的 ref 文件**静默删掉**，不追加任何事件（`repo/txn.rs`:185-197）。
- 测试只钉住"盘上多出来的 ref 被抓"（`audit.rs`:623、`tests/audit_cli.rs`:199）；`ref_missing`、`ref_mismatch` 这两个 kind 在 src 与 tests 里除了定义处**零命中**。docs 也漏：`docs/AUDIT-STRENGTH.md`:505-530 与 README.md:24 的 issue kind 清单都没列它们。<!-- stale-ref-ok: 外部仓 trit-vcs -->
- 主库口径：`trit-vcs` 的哈希链是**内容/提交账本**，不是**分支账本**。别拿"链验绿"当"分支历史完整"。本仓 gitflow 的 squash 合并 + `delete_head_branch` 在那边留下的正是"一条只有 OID 的合并事件 + 一个 `ref_missing` 红"——要么接受这个红并把它解释清楚，要么在主库侧另记一份分支生命周期。

### 3.2 分支保护/权限：勘查时**鉴权有，授权没有**（`#87` 已补 token 级 ref ACL）

> 本节正文是 `32cda1b9` 的勘查记录；`#87`（`89b1569`）之后的状态见 §7。

- 有：Bearer token，常量时间比较（`net/auth.rs`:27-46）；token 太短或没配 ⇒ 服务端不启动（`net/mod.rs`:226-260、`net/tests.rs`:90）；token→actor 绑定把主体写进事件（`net/mod.rs`:414-441 → `remote.rs`:385-426）。
- 没有：任何 ref 级的 allow/deny——**任何合法 token 都能写任何分支**。`grep -i protect src` 零命中；`policy.rs`:38-70 的六个开关全是 witness/intent/签名/配额，没有 refs 字段；角色 `author|auditor|release`（`policy.rs`:16、`audit/attestation_event.rs`:266）只管签名人数，不管写权限。`gate.rs`:1-8 那个"门"是按 claim 覆盖路径判本地提交，属本地写门，不是服务端分支保护。
- 唯一硬门槛还是快进（§2.1）。`--force` 不算绕过保护的开关：网络面不开放，本地面留 `force` 事件。
- 与自述**一致**，不是文档漂移：`docs/AUDIT-STRENGTH.md`:104 明说跨机靠"Bearer token + 收端重算 BLAKE3 + 只准快进"；`:661`、`:676` 把"受保护 ref 的 N 个独立 cosigner"列在 P3 未落；`:752` 的对比表直接把"分支保护/审批"归给 GitHub 而不是 trit-vcs。<!-- stale-ref-ok: 外部仓 trit-vcs -->
- 主库含义：`--source vcs` 的信任模型不建立在"对面有分支保护"上。勘查时任何持 token 者可写任意 ref；`#87` 后 token 行可通过 `allow=/deny=` 限制可写 ref，但这是按 token 的 opt-in ACL，不等于完整的托管分支保护/审批，门审继续独立于对面。

## 4. 仍查不出（不是没查，是那边没有）

- 分支删除/重命名的**事件类型**：不存在。
- `ref_missing` / `ref_mismatch` 两条对账路径的测试：不存在。
- ref 级服务端 ACL、按 token 区分可写分支：勘查时（`32cda1b9`）不存在；`#87` 已补 token 行的 `allow=/deny=`（按角色区分仍不存在，角色只用于签名人数，见 §3.2/§7）。
- 跨进程真并发 publish 同一 ref：代码路径能推出"串行 + 后来者非后代即拒"，但**没有哪个测试同时起两个进程抢同一个 ref**——`tests/remote_cli.rs`:341-360 是在一个测试进程里先推一条、再从另一个目录推一条不相干历史。

## 5. 建议的验收面（将来补实现时）

- `ref update`：快进成功与非快进被拒**在 trit-vcs 里已有测试**（`central.rs`:679、`tests/remote_cli.rs`:341-360），"并发 CAS 失败"这格按 §2.1 撤掉——它要的不是 CAS。还缺两条：跨进程各起一个 publish 抢同一 ref；`ref_missing` / `ref_mismatch` 各一条测试（§3.1，现在零命中）。"分叉"与"单纯落后"的不同原因码已由 `#87` 补上（见 §7）。
- `pull --update-ref`：HEAD 与工作区一致；脏工作区零改动。其中"脏"的判定显式覆盖稀疏范围外，否则是 §2.3 的失明当绿灯。
- 稀疏 pull（带 prefix）：补上 HEAD 快进与 staged 脏两道门，或者显式拒绝并说明只动了范围内（§2.3）。原来那格"全量 checkout 静默覆盖范围外改动"按 A459 撤回，不再算验收面。
- 分支清理：squash 合并的分支能按 PR 状态识别并安全删除；对面是 trit-vcs 时还要承认删除分支会留一个 `ref_missing` 红（§3.1），别把它当篡改去查。
- worktree：同一分支不复用；会话分支命名唯一。
- 事件日志：分支删除/重命名后仍可验链与重放——链侧本来就绿（§3.1），真正的验收面是"能不能从链里答出谁在什么时候删了哪条分支"，现在答不出，需要那边加一类事件或在主库侧另记。

## 6. 复算口径

外部仓勘查的做法（一次性的，行号会随 trit-vcs 自己的提交漂）：浅克隆 `bfxh/trit-vcs`，`git rev-parse HEAD` 记下 commit 再读。六个入口能覆盖 §2、§3：

- `grep -rn "fn set_ref" src/repo.rs` —— §2.1 的"有没有 CAS"；
- `grep -rn "merge_base" src/central.rs src/remote.rs` —— §2.1/§2.2 的快进门与分叉判定；
- `grep -rn "enum Kind" src/worktree.rs` —— §2.3 的"有没有未物化这一类"；
- `grep -rn "\"ref_missing\"\|\"ref_unlogged\"" src/audit.rs` —— §3.1 的删除到底亮不亮红；
- `grep -rin "protect" src` —— §3.2 应当是零命中；一旦不为零，这条结论作废；
- `grep -rn "TokenBinding" src/net` —— §3.2 的"鉴权有、授权没有"。

本文件的 §2、§3 正文只在 `32cda1b9` 上成立。后续 trit-vcs 动了 ref 写入、sparse 口径或加了 ACL，以它自己的测试为准。

## 7. 后续状态：`bfxh/trit-vcs#87`（`89b1569`）

- **非快进原因码已拆分**：`branch update` / `publish` / `pull` 的非快进拒绝分 `non_fast_forward_behind`（目标落后于当前，回退）与 `non_fast_forward_diverged`（与当前分叉）；HTTP 状态保持 409，错误文案与 remediation 分别给对应下一步。`NonFastForwardKind::Behind` / `Diverged` 由 `merge_base` 是否为 target 判定。
- **按 token 的 ref ACL 已落地**：`serve --token-file` 每行 `<token> [actor] [allow=p1,p2] [deny=p1,p2]`；模式限 ASCII 字母数字与 `. _ - * ?`，`*` 任意长度、`?` 单字符，deny 优先；不写 `allow=`/`deny=` 的旧 token 保持可写任意 ref。publish 被 ACL 拒绝回 403 `ref_forbidden`，落 `deny` 审计事件，不写 ref；pull 读路径不在 ACL 约束内。角色（`author|auditor|release`）仍只管签名人数，不代表 ref 写权限。
- **仍未做**：`pull --update-ref`（§1.1）；稀疏 pull 的 HEAD 快进 / staged 脏两道门（§2.3）；跨进程并发 publish 同 ref 的测试与 `ref_missing` / `ref_mismatch` 测试（§4、§5）；分支删除/重命名事件（§3.1）。主库 `self_update --source vcs` 仍未接上（见 `docs/engineering/AUTO-UPDATE.md` §3.1）。
