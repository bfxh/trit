# 深层风险地图：更新 / 认领 / 牵连

状态：2026-11-12 第二轮。上一轮（#419/#421/#422）把“共享工作树 + 冲突”堵住了；
这一轮处理用户点名的三类深层问题：**负更新（分支更新把东西改回去）、认领先到先得、改动牵连**。
文末附技术/论文对照与仍未修的清单——每条都写“怎么判”，不写“注意一下”。

## 1. 本轮落地的判据

### 1.1 负更新：`scripts/branch_update.py`

| 情形 | 判据 | 结果 |
|---|---|---|
| 新分支（远端 SHA 全 0） | — | 放行 |
| 快进 | `git merge-base --is-ancestor old new` | 放行 |
| 干净重写 | 非快进但 `git cherry <new> <old>` 里 old 的提交全是 `-`（补丁等价），再用 `git range-diff` 取证：旧提交在新历史里无对应 ⇒ 拦；补丁落点变化 ⇒ 列出人工确认 | 警告放行（rebase/amend 常态），矛盾证据 fail-closed |
| **负更新** | 有 `+` 行：old 上有提交在新历史里没有等价补丁 | **拦**，列丢失提交/删除文件 |
| **棘轮回退** | 测试面计数变小、模块预算上限变大/消失、CHANGELOG 字节变小、盘符路径计数变大。单位随文件/crate 一起删除不算回退（删减 ≠ 回退）；现存单位计数变小仍拦 | **拦** |
| 取证失败 | 旧提交对象不在本仓 / git 失败 | **拦**（先 fetch；看不见 ≠ 没问题） |

已接进 `pre-push`（稳定副本 `trit-update-guard.py`）：推任何 `refs/heads/*` 都先过一遍；
`ALLOW_NON_FF_PUSH=1` 只放行“丢提交”，`ALLOW_RATCHET_PUSH=1` 只放行棘轮，
两者分开——不给人一把“全放行”的钥匙。删除分支（local SHA 全 0）放行。

### 1.2 认领：不是先到先得（`scripts/agent_claims.py`）

- 名单是 read-modify-write；两个会话同时 `claim` 会拿到同一个 id（实测 `c3` 撞过）。
  现在 `claim/release/renew/repair/plan` 走**文件锁**（Windows `msvcrt` / POSIX `flock`）。
- `claim --plan` / `--plan-file`：方案存 `CLAIMS.plans/<id>.md`（长文本不进 8 列定宽表）。
- `compare --paths ... [--repo]`：把在效重叠声明的方案并排打出来；
  **没有方案 = 没有资格参与比较**，`compare` 判红（rc=1）。
- `plan --id cN --plan ...`：裁决前补方案也来得及。
- `repair [--apply]`：修历史并发留下的重复 id（默认 dry-run），方案文件跟着改名。
- 裁决标准写进 `AGENTS.md`：问题解释 / 兼容 / 牵连 / 回滚 / 验证，**不看谁先到**；
  败方 `release` 或收窄路径，重叠自然消失。

### 1.3 牵连：`scripts/impact.py`

改动文件 → 归属 crate（最深前缀）→ **反向依赖闭包**，输出风险档、建议门、以及
“会被牵连但没有任何活动声明覆盖”的 crate。实测本仓：

```text
$ python scripts/impact.py --files crates/trit-core/src/lib.rs
牵连面：1 个文件 → crates｜风险 high
  - 反向依赖闭包 37/44（>=66%）
  建议跑：cargo test --workspace
  仅测试面牵连（dev 依赖）：trit-float, trit-gpu
```

依赖按 kind 分账：**运行时 35/44**（normal + build），**测试面 37/44**（再加 dev 依赖）；
`dev_only` 单列。改 `trit-core` 一个文件牵连 35~37 个 crate——只认领 `crates/trit-core/src`
在“谁在动什么”的层面没漏，在“谁会被影响”的层面漏了一大片。`--strict` 把未认领牵连变成 rc=1。

### 1.4 三条“未证栏”的收口（2026-11-12 第二轮）

| 原缺口 | 现在怎么处理 | 读数/限制 |
|---|---|---|
| impact 闭包把 dev/build 混在一起，偏保守 | `load_graph` 按 `kind` 分账：normal+build → `runtime`，dev → `dev_dependents`；输出 `runtime` / `closure` / `dev_only` | 实测 trit-core：运行时 35/44、测试面 37/44、dev-only 2；风险按 runtime 判 |
| `git cherry` 的补丁等价可能忽略落点差异 | 等价时再跑 `git range-diff`：`<`（旧提交无对应）与等价结论矛盾 ⇒ 拦；`!` 且文件区有 +/- ⇒ 列出“落点不同（人工确认）”，不直接拦（rebase 常态） | 自测覆盖：amend 只改消息不误报；cherry-pick 到新基线会点名；冲突 rebase 照样走 `--allow-rewrite` |
| 棘轮回退对“故意删 crate/收缩测试”误拦 | 计数变小/上限消失时，先看新树里该单位/文件是否还存在；随文件删除 ⇒ 删减放行；文件还在 ⇒ 仍判回退 | 自测：删 `scripts/gone.py` + 删台账单位 ⇒ 绿；`scripts/u.py` 还在但计数 5→4 ⇒ 红 |

## 2. 仍未修（按“爆炸半径 × 可判性”排序）

| # | 问题 | 现状证据 | 建议判据（可复算） | 代价 |
|---|---|---|---|---|
| 1 | `trit-vcs` 中央仓缺**分支维度的授权**（原记的「无 CAS / 无鉴权」两格经 A458 源码勘查已排除：状态锁串行化 + `publish` 层快进门 + Bearer token 与 actor 归属都在） | `docs/engineering/VCS-BRANCH-ISSUES.md` §2.1、§3.2；主库侧只能在本机 pre-push 拦 | 撤掉 `ref update --old`；改成：拆开「落后」与「分叉」的原因码、跨进程并发各起一个 publish 抢同一 ref、主库 `self_update` 自己比对 `X-Trit-Tip` | 中（独立仓，需在那边加测试） |
| 2 | GitHub 服务端不执行仓库里的自定义 merge driver | 本地 `git merge` 实测生效；服务端仍按文本合并 | 合并队列 / 服务端可识别的 `.gitattributes` 策略；或接受冲突并在 CI 重跑 | 低-中（需 admin） |
| 3 | CI 只按 crate 闭包选测试；mutation 全量约 1 小时 | `scripts/ci_scope.py`；mutation.yml 90/120 分钟 | 改动→测试映射（历史失败 + 文件级），先 crate 内选择、保守回退全量 | 中 |
| 4 | feature 组合只在手工 step 覆盖 png/gpu；MSRV 只跑默认特性 | ci.yml 的 feature steps；MSRV job | 声明式 feature 矩阵（`cargo-hack --feature-powerset` 限定组），MSRV × 关键 feature | 低-中 |
| 5 | 无 API 兼容门 | 大多数 crate `publish=false`，但内部 API 仍会破 | `cargo-semver-checks` 对核心 crate + 例外登记 | 低 |
| 6 | 语义冲突（两边改动互相抵消）无检测 | `merge_forensics` 只查“整块丢失”；union 驱动只保并集 | 合并结果跑关键语义测试（DSL/eval/不变量），或结构化合并 | 高 |
| 7 | 棘轮只防放松，不防“误登记过紧” | `test_surface/module_budget --update` 只许收紧 | 台账变更需两条证据（测试输出 + 文件行数），或双人复核记录 | 低 |
| 8 | 牵连面接入认领（**已修**，`scripts/impact.py`） | `claim` 登记后自动跑 impact：实测 `crates/trit-core/src` ⇒ 闭包 37/44、未认领 36 点名、dev-only 2；`--strict` 未认领 ⇒ rc1 | 剩余差距：只到 crate 粒度；`check` 不重复算（claim 时已点名） | 低 |
| 9 | 分支/工作树堆积（**prune 已认 squash 证据**） | 16 worktrees、229 分支；阈值 180 已超。原 `branch prune` 只认 `--merged` 祖先，squash 合并认不出 ⇒ 预算红收不了口 | 现加 MERGED PR 证据（`headRefOid==本地 tip`）：祖先 `-d`、证据 `-D`；tip 不一致/当前/保护/检出中/无记录不删；gh 读不到判红、真空集另算；默认 dry-run。自测 166、变异 112 全抓。实测 dry-run 165 候选（0 祖先+165 证据）⇒ `--apply` 后 229→64<180 | 低 |
| 10 | 一键更新（**已修两步**） | `--check`：预检 + 快进/分叉分类 + 只读门 + 零写入自证（自测 22、变异 6）。`--apply`：先审后落（隔离副本 + 判定者取更新前的树 + 逐字节核对门脚本）+ 门红默认自动回滚（自测 47、变异 3 抓 2 等价 1） | 剩余：不验 tag 签名，未接 trit-vcs，载荷的 `.cargo/config.toml` 仍会被 cargo 读到；required checks 那半由 #11 的合并门补 | 中→低 |
| 11 | 合并即执行（**gitflow merge 已加四条证据门**） | `gh pr merge` 只受分支保护约束，保护没设/`strict=false` 时 GitHub 不替你拦；`gh pr checks <分支>` 读的是“读那一刻的 head”；台账点名的 job 改名或 `if:` 跳过，bucket 口径全看不见 | 本地三条：审前审后各读一次 `headRefOid`（对不上作废重审）+ `green_audit`（必需检查在场且真跑，台账取 base 分支那份）。服务端两条（2026-12-02 补）：`protection_problems`（台账 ⊆ `required_status_checks.contexts` 且 `strict=true`，缺则点名 + 给 `branch protect --apply`）与 `tag_gate`（远端 tag 的 `verification` 读数，默认不拦；开了 `required_signatures` 才硬判，历史未签名 tag 由 base 分支上的 `.github/legacy-unsigned-tags.txt` 逐条交代）；判据本体抽到 `scripts/merge_gate.py`（gitflow 单文件 3501 行（主干 3161）越了 §GIT-LOW-CONFLICT 的 3000 行口径，本步只记账不拆），gitflow 只留读数与轮询。自测 262 + 判据模块 55 + 发版 25、变异登记（gitflow 133 / merge_gate 34 / release 11，全 0 存活）。实测：main 保护已推平到台账 22 条（推前 20 条，缺 `security gate (quick, fail-closed)`、`alloc guard (limits enforcement)`；10 条主干 PR 上这两条推前就都是 `pass`，没卡住人）；拦路证明按 PR 的 head commit 取 workflow——fork PR 的分支名在 base 仓 404，按分支名读会把「取错 ref」说成「没这个 job」。合并调用本身也纠了一次：`gh pr merge` 的预检读异步 `mergeable_state`，主干刚动过时把「已放行」说成「政策拦截」（#1064 实测 22 条全绿仍挡到超时），改走 `PUT /pulls/<n>/merge?sha=<审过的 head>` 当场合入 `000f8d74`；容量重跑的桶名按 gh 真读数改成 `cancel`（run 编号从红检查自己的 link 取，不看 workflow 级 conclusion）。`required_signatures` 已于 2026-12-03 开并回读核对（先名单与判据进 main、再修 PUT 形状，反过来当天合并全判红），main 的 squash 合并提交实测 `verified=true`；远端 6 个 tag 全 `unsigned` 且已逐条进名单；`release.py` 这侧改成默认 `git tag -s`、签不了就拒绝 | 中→低 |
| 12 | 跨仓副本漂移（trit / trit-immune / trit-vcs） | claims 的 `crate_twin` 只提醒；无文件对账 | 双仓 manifest 哈希对账 + 冲突清单 | 中 |
| 13 | 平台覆盖：钩子只在 Windows Git Bash 真装过 | 本机 `.git/hooks`；CI 只跑自测 | Linux/macOS 安装脚本实机验证；镜像仓同步测试 | 低 |

## 3. 技术 / 论文对照（这些判据不是拍脑袋）

| 方向 | 依据 | 本仓对应 | 差距 |
|---|---|---|---|
| 任务分配按“投标质量”而不是先后 | Smith, *The Contract Net Protocol*, 1980（[PDF](https://www.reidgsmith.com/The_Contract_Net_Protocol_Dec-1980.pdf)） | `agent_claims.py` 的 `--plan` + `compare` + 败方 release | 质量判断仍是人/智能体做；工具只保证“有方案才能比、比完必须收窄” |
| 变更牵连（CIA / ripple） | Li et al., *A survey of code-based change impact analysis techniques*, STVR 2012（[PDF](https://zhang-sai.github.io/pdf/li-stvr12.pdf)）；Kretsou et al., *Change impact analysis: a systematic mapping study*, 2021（[ScienceDirect](https://www.sciencedirect.com/science/article/abs/pii/S016412122030282X)） | `impact.py` 反向依赖闭包 + 未认领牵连 | 只到 crate 粒度；没有函数/测试粒度，没有动态调用信息 |
| 按改动选测试 | Machalica et al., *Predictive Test Selection*, Meta 2018/ICSE-SEIP 2021（[arXiv](https://arxiv.org/pdf/1810.05286)、[工程博客](https://engineering.fb.com/2018/11/21/developer-tools/predictive-test-selection/)） | `ci_scope.py` 只做 crate 闭包 | 没有历史失败/覆盖率/测试级映射；“选少”与“漏测”的权衡未量化 |
| 结构化/语义合并 | Zhu et al., *Conflict Resolution for Structured Merge via Version Space Algebra*, OOPSLA 2018（[PDF](https://feihe.github.io/materials/oopsla18.pdf)）；Cavalcanti et al., *Semistructured versus Structured Merge*（[PDF](https://www.se.cs.uni-saarland.de/publications/docs/CBS+19.pdf)） | `merge_json_union.py`（确定性 union）、`merge_forensics.py`（整块丢失） | 只处理“台账/整块丢失”，没有语义冲突检测 |
| feature 组合兼容 | `cargo-hack` 的 `--feature-powerset`（[crates.io](https://crates.io/crates/cargo-hack)）；Cargo Book：features 与 SemVer（[doc.rust-lang.org](https://doc.rust-lang.org/cargo/reference/features.html)） | 手工 feature steps | 没有声明式矩阵；组合数会爆炸，需要分组 |
| 库 API 兼容 | `cargo-semver-checks`（[docs.rs](https://docs.rs/crate/cargo-semver-checks/latest)） | 无 | 先对核心 crate 跑，例外写清单 |
| 非快进/补丁等价 | Git `git cherry`（补丁等价）、`--force-with-lease`（CAS 式推送） | `branch_update.py`、pre-push 守卫 | 中央仓（trit-vcs）还没有同样的租约/CAS 语义 |
| 合并前看服务端事实而不是本地意图 | GitHub 分支保护（required status checks + `strict`）与 signature要求（[docs](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches)）、`git verify-tag`/`%G?` 的签名语义（[Git Book](https://git-scm.com/book/en/v2/Git-Tools-Signing-Your-Work)） | `protection_problems`、`tag_gate`（走 `gh api` 的 `verification`，不拉本机 gpg） | 服务端要求签名时仓库没有签名密钥可配（`user.signingkey` 未设、gpg-agent 挂着陈旧锁）⇒ 只能报读数 |

## 4. 下一批建议（按顺序，带验收判据）

1. **把 impact 接进认领**（**已做**）：`claim` 后自动跑 `impact.py --strict`，未认领牵连直接列在该声明输出里；
   验收：`claim` 改 `crates/trit-core/src` 必须列出 37 个下游 crate 并提示补认领/通知。
   实测读数：闭包 37/44（含种子）、未认领 36 逐个点名、dev-only `trit-float`/`trit-gpu`、风险 high、
   建议 `cargo test --workspace`；`--strict` 未认领 ⇒ rc1（声明仍写入），下游补认领后转绿。
   口径：`--root` 显式指定检出，缺省按 cwd 检出的 origin 尾段匹配 `--repo`（不匹配 ⇒ 警并不算）；
   整仓声明跳过；cargo 取证失败 ⇒ 警（看不见不等于没有牵连）；`--no-impact` 跳过。
2. **`self_update.py --check|--apply`**（**已做**，AUTO-UPDATE 第一/二步）：干净树 + 可快进 + 门读数，零写入；
   `--apply` 先审后落 + 门红默认自动回滚。
   验收：脏树 rc=1 且 `git status --porcelain` 前后逐字节一致；载荷门脚本执行过 ⇒ 判红。
   实测读数：`--check` 自测 22/22、变异 6/6；`--apply` 自测 47/47、变异 3 条抓 2（1 条等价）。
   分叉打印旧/新 SHA 与分叉点；门按存在性挑（fmt --check + 六个 python 门），空集明说。
3. **mutation 分片**（**已做**）：`--shard i/n`（crc32(file\0name) 稳定分片，越界 rc2，空片真空集明说）
   + `--partition n [--logs]` 聚合门（干净划分 + 逐条判决对账，缺/重/非杀死/读不到全判红）；
   CI full 改 4 片矩阵 + 聚合保持原名 `mutation (full)`（非 required）。
   实测读数：自测 121/121、变异 32/32 全断言抓住；全表 1498 条 4 片 = [380, 367, 393, 358]。
   验收：4 片并行总时长 < 20 分钟、合并后 caught 集合与全量一致 —— 待合入后 dispatch 实测补读数。
4. **feature 矩阵门**：先覆盖 `trit-texture png`、`trit-gpu gpu`、`trit-build gpu` 的
   “单独开 / 全开 / 全关”三态；验收：每个组合一条命令 + 失败点名到组合。
5. **trit-vcs 授权与原因码**：CAS 那格按 A458 撤掉——`docs/engineering/VCS-BRANCH-ISSUES.md` 的 §2/§3
   已从「待查」改成实测结论，那边本来就有状态锁 + 快进门。剩下要加的是分支维度的 allow/deny、
   「落后」与「分叉」分开报错、跨进程并发一条测试；主库侧的接法是在 `self_update --source vcs`
   里自己比对 `X-Trit-Tip`，判不出来就按分叉停。
