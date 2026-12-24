# 自动更新与一键更新（任务草案）

状态：**第二步已实现**（`--check` + `--apply`；账本登记 A415）。`--apply` 走预检 → **先审后落**
（隔离副本 + 判定者取更新前的树）→ 快进 → 依赖 fetch → 报告；门红默认自动回滚。
台账默认不动（只有 `--refresh-ledgers` 会在落地后收紧基线，且只报告不提交）；不提交/推送/合并。上游那半边（合并时该看什么证据）在 §4，读数和合并决策在 `scripts/gitflow.py`，判据本体在 `scripts/merge_gate.py`。
目标：一条命令把主库的工具链、依赖、生成台账与门状态对齐到最新，并给出可回滚的证据。

## 1. 为什么需要

- 多 worktree / 多会话并行是常态，手工 `git pull` + `cargo update` + 重新生成台账容易漏项。
- 台账（`module_budget` / `test_surface` / `mutants`）与依赖锁是“只许收紧”的棘轮；漏更新会让门在别人 PR 上红。（门禁：`scripts/module_budget.py`）
- 跨仓（`trit-vcs`、`repo-tools`）更新没有统一入口。

## 2. 一条命令的边界（`scripts/self_update.py` 草案）

```text
python scripts/self_update.py [--check|--apply] [--offline] [--base main] [--keep-on-red]
                      [--allow-payload-cargo-config] [--refresh-ledgers] [--deps-report|--no-deps-report]
                      [--allow-payload-build] [--payload-build check|clippy|nextest] [--allow-ledger-drop]
                      [--no-history] [--align-preview] [--preview] [--no-lean]
```

| 步骤 | 做什么 | 失败时 |
|---|---|---|
| 1 预检 | 工作区必须干净；当前分支与 upstream 可快进；不在 detached HEAD | 拒绝，不改任何文件 ；门禁：`scripts/self_update.py` || 2 同步 | `git fetch origin <base>`（`--offline` 跳过）；分类 已最新/可快进/领先/分叉 | 分叉 ⇒ rc1 且零改动 |
| 3 隔离审判 | `--apply` 且可快进：新树先用 `git archive` 物化成**仓库外**副本，把更新前树里的 `scripts/` 镜像进去，再跑门 | 红 ⇒ 主检出一动不动，载荷代码没执行过 |
| 4 落地 | 审绿才 `git merge --ff-only origin/<base>`；落地后核对 HEAD == 刚审过的 SHA | 不一致 ⇒ 判红并默认回滚 |
| 5 依赖 | 存在 `Cargo.lock` 时 `cargo fetch --locked`（`--offline` 跳过） | 红 ⇒ 默认自动回滚 |
| 5a Lean 门 | 载荷触碰证明域（`.github/lean-scope.txt`）时，落地后跑 `lake build` + 存在的 `lean_axioms.py` / `lean_align.py` / `wsp_lean_align.py`；只触碰**未证明面**（`.github/lean-pending.txt`）时跑窄门：`wsp_lean_align.py` + 只建 `TritFormal.WspVectors`；`--no-lean` 显式跳过（记台账） | 红 ⇒ 默认自动回滚 |
| 5b 台账刷新 | `--refresh-ledgers`（默认关）：落地后跑 `module_budget.py --update` 与 `test_surface.py --update` 收紧棘轮 | 任一 rc≠0 ⇒ 先按路径收走本命令自己写的基线，再默认回滚 |
| 5c 依赖报告 | `--deps-report`（默认开，`--no-deps-report` 关）：有 `Cargo.lock` 且非 `--offline` 时跑 `cargo update --dry-run` 报会升哪些 | 报告不是门：起不来/离线/没锁只记「这轮没有读数」，不判红、不落锁 |
| 6 报告 | 旧 SHA → 新 SHA、隔离审判读数、门结果、台账刷新读数、回滚命令 | — |

- `--check` 只做预检 + fetch + 审当前检出，不落地；`--apply` 先审后落 + 依赖 fetch，台账默认不动。
- **`--preview`（只配 `--check`）**：可快进时把新树 `git archive` 到仓库外副本，用**当前判定者**的
  脚本跑同一套门，回执给「预览绿 / 预览红：哪些门」。这样定时 `--check` 不只报「有更新」，还报
  「这次更新过不过得了门」。仓库零写入（副本落在 `trit-audit`，用完即删）；Lean 门与编译门仍只在
  落地后跑（它们要执行载荷代码）。分叉 / 已最新 ⇒ 明说「没得预览（不是绿）」。
- 默认不自动提交、不自动推、不自动合并；“一键更新”指**工作区与门**，不是替用户做发布决定。
- 脏工作区一律拒绝（与 `trit-vcs pull` 的“脏则拒”口径一致）。（门禁：`scripts/self_update.py`）
- **判定者不取载荷**：刚快进下来的 `scripts/*.py` 属于被审数据。门清单按判定者树里是否存在
  该脚本来挑，执行前逐字节核对副本与判定者的脚本；只在载荷里出现的新门记成「未审」，不执行。
- **门红默认自动回滚**（`git reset --hard <旧 SHA>`）；`--keep-on-red` 改成只打印命令、保留现场。
  更新后主检出又冒出别的改动时**拒绝**自动回滚 —— 那可能不是这次更新带来的手活。
- **隔离副本放短根**（Windows）：默认 `<系统盘>:\trit-audit`，`TRIT_AUDIT_ROOT` 可覆盖，建不出来才回落
  `%TEMP%`。`%TEMP%` 常在用户目录下（含长用户名时路径很长），副本根再套
  `quarantine/crates/<crate>/tests/...` 就能撞上 260 字符上限，`cargo fmt --check` 报
  `os error 206（文件名或扩展名太长）`——那是**路径红**，不是代码红（2026-12-03 实测：同一棵树
  换到一个短路径的检出下跑同样的命令是绿的）。
- **`--refresh-ledgers` 把「载荷代码这次没执行」这条线后移了一步**，所以默认关、只在 `--apply` 生效：
  它跑的是**落地后**树里的 `module_budget.py` / `test_surface.py`，也就是刚快进下来的那份码。
  口径依据是「落地之后当前树的 `scripts` 本来就是下一次更新的判定者」——同一批码迟早要在你机器上跑，
  这里只是把收紧台账从人手提前到落地那一刻；刷新成功也只报告不提交，基线 diff 留给人审。
  刷新判红时先按路径（只有那两个基线文件）收走本命令写的半套台账：跟踪过的 `checkout` 恢复、
  没跟踪过的删掉——不清走就轮不到自动回滚（脏守卫会把半套基线当成「别人的手活」拒绝回滚，
  留下一个滚不回去的树）。`--keep-on-red` 时反过来：半套基线连现场一起留着查证。
- **fmt 门逐包跑，但覆盖面必须等于 `cargo fmt --all`**：根 workspace 的成员用 `cargo fmt -p <包>`；
  **workspace 之外的路径依赖**（被 `exclude` 的 `third_party/` 之类）用 `cargo fmt --manifest-path <清单>`。
  `--all` 会连那些包自己 workspace 里的全部成员（含从根不可达的）一起格式化，而
  `cargo metadata --no-deps` 的 `packages` 里只有根成员，`cargo fmt -p <非成员>` 直接报
  `not a member of the workspace` —— 只遍历根成员就是**本地绿、CI 的 `cargo fmt --all -- --check` 红**。
  计划沿 `dependencies[].path` 逐层往外走（dev / build / 可选 / target 专属的路径依赖都在里面），
  `cargo metadata` 读不到、输出解不开、计划为空 ⇒ 一律判红（空集不是绿）。（门禁：`scripts/self_update.py`）
- **载荷台账面单独判**：三本棘轮台账（`scripts/module_budget_baseline.json`、
  `scripts/test_surface_baseline.json`、`scripts/docs_hygiene_baseline.json`）按 git 对象与更新前逐条比，
  **更松**（行数上限抬高 / 预算线抬高 / 测试计数改小 / CHANGELOG 字节下限降低 / 盘符路径上限抬高，
  含载荷新增的键）⇒ 点名具体条目并**拒绝落地**，没有放行旗标；台账被删、载荷新增、JSON 或形状读不懂
  ⇒ 按最坏处理。这一面必须单独判的理由：审副本时判定者的 `scripts/` 整份盖进副本，
  **载荷自己的台账在副本里根本不存在**，门读的是判定者的台账 —— 载荷把上限抬高在审的那一步完全隐形。
  `--check` 只报告不判红（读数不是门），且同样只读 git 对象、不写工作区。（门禁：`scripts/self_update.py`）
- **追加型台账面**：`scripts/mutants/*.json`（按 `name`）与 `.agent/checks/registry.json`（按 `id`）
  同样按 git 对象逐条比。**条目被删而它覆盖的代码还在载荷里**（变异条目的 `file` 还在、登记条目的
  `scope` 还匹配得上现存文件）⇒ 点名并拒绝落地，`--allow-ledger-drop` 才落；条目连同它覆盖的文件
  一起没了 ⇒ 合法删除，只报数；已有条目被改写 ⇒ 只报数（方向判不出）；判不出覆盖面的被删条目
  ⇒ 按最坏处理。**清单形状读不懂只报数、不拦**：改形状的载荷一旦被拦，判定者（更新前的树）
  永远学不到新形状，而脏树不能改判定者、改了又变成「本地领先」，那就把更新路径锁死了。
- **载荷编译门**（`--allow-payload-build`，默认关）：在隔离副本里跑
  `cargo check --workspace --all-targets`（载荷带 `Cargo.lock` 才加 `--locked`，`--offline` 时加
  `--offline`），红 ⇒ 不落地，`--check` 侧同样判红（副本在仓库外，零写入自证不受影响）。
  **这一步会执行载荷的 build.rs 以及它拉起的任何程序** —— 正是「判定者不取载荷」要避免的，
  所以必须显式放行；副本里的载荷 cargo 配置先摘掉（摘不动就不跑、按红处理）；
  超时按 `TRIT_BUILD_TIMEOUT_SECS`（默认 1800 秒）算「没结论 = 红」。
  **target 目录默认落在副本自己的暂存目录里**（用完随副本删），不用环境里的 `CARGO_TARGET_DIR`：
  本机那份是共享的，两个会话各跑一轮就抢同一把 target 锁，cargo 只等不编、编译门静默挂到超时
  （变异门 2026-11-05 实测踩过）。图快可以 `TRIT_BUILD_TARGET_DIR` 指一个共享目录，回执会明说
  「可能等锁」。（门禁：`scripts/self_update.py`）
- **副本祖先目录的 cargo 配置**只报数不拦：cargo 从 cwd 往上找 `.cargo/config{,.toml}`，
  副本的祖先目录里若有这么一份（本机环境，不是载荷），编译门会读它 —— 回执里点名，不判红。
- **Lean 门**（默认开，`--no-lean` 关并记进更新台账）：作用域清单只有一处 ——
  `.github/lean-scope.txt`，CI 的 lean job 与 `self_update` 都通过 `scripts/lean_scope.py` 读它。
  为什么放在**落地后**：`lean_align.py` / `wsp_lean_align.py` 都要 `cargo run` 载荷代码，
  落地前跑就违反「判定者不取载荷」；`lake build` 在 elaboration 阶段还会执行 `#eval`。落地之后
  这棵树已经是你的，跑的是本地验证，不是替载荷背书。红 ⇒ 走默认自动回滚（`--keep-on-red` 只留现场）。
  没装 `lake` ⇒ 红（没跑过不等于绿）：装 elan，或显式 `--no-lean`。
  `TRIT_LAKE_BIN` 可指定 lake（允许带参数，自测用桩），超时按 `TRIT_LEAN_TIMEOUT_SECS`（默认 1800 秒）。
  只触碰**未证明面**（`.github/lean-pending.txt`）时跑窄门：`wsp_lean_align.py` + 只建
  `TritFormal.WspVectors`。为什么不跑全量：那些路径还没有证明，跑整包等于拿别的证明冒充；
  为什么还得跑：Rust 语义改了、Lean 向量没跟上，缺口清单就从「已知」变成「未知」。
  窄门同样没装 `lake` ⇒ 红。
  同一道门落地后还跑 `lean_axioms.py`（存在就跑）：`sorry` / `admit` / `axiom` 一律红 ——
  `lake build` 对 `sorry` 只给 warning、退出码照样 0，「编得过」不等于「证得对」；
  `native_decide` 按 `scripts/lean_native_decide_baseline.json` 做棘轮（只许减，抬高要
  `--update --force` 并在 PR 里说明）。这个闸的基线是**载荷自己的**，所以它不进落地前的审面：
  审副本里 `scripts/` 被判定者整份盖掉，拿判定者基线判会把合法的「抬基线 + 加 native_decide」误杀。
- **CI 的 lean job 与本地同一张清单**：`lean.yml` 在 `pull_request` 上不按 `paths` 过滤
  （路径过滤会让必需检查在无关 PR 上永远等不到），由 `lean_scope.py` 判作用域后决定跑不跑；
  它已进 `.github/required-checks.txt`，合并路径不再能跳过证明。每周一另有一次定时跑，
  抓「没人改也会烂」的证明（工具链漂移 / 漏登记的路径）。
- **单实例锁**（只有 `--apply` 抢）：锁文件落在**仓库外**的稳定根（`<系统盘>:\trit-audit`，
  `TRIT_AUDIT_ROOT` 可覆盖），文件名按仓库绝对路径取哈希（不同仓库互不干扰），内容是
  `{pid, host, branch, started, token}`，`O_EXCL` 抢。取舍写死成三条：
  别人**还活着**（同 host 且 pid 在）⇒ 拒绝落地、HEAD 一动不动，回执点名 pid / 分支 / 起始时间，
  让人等它结束；pid **已死**（残留锁）⇒ 接管并明说「旧锁 pid=… 已不在了」；
  锁**读不懂**或**别的机器写的** ⇒ 判不出死活，按最坏处理拒绝并给路径让人手工清。
  `--check` 只**报数**（「本轮读数可能与它交错」），不抢锁、不判红。
  用完只删自己 token 的那把锁 —— token 对不上说明锁已被接管，别人的锁不许动。（门禁：`scripts/self_update.py`）
- **更新台账**（只有 `--apply` 写，`--no-history` 关）：同一个稳定根下按仓库取名的
  **append-only** JSONL。start 行在**落地前**写（时间 / 仓库 / 分支 / 这次带的放行旗标），
  end 行在**收尾**写（rc / relation / old→new / 落地后的 HEAD / 前 60 行回执）。
  start 行写不进去 ⇒ **不落地**（这次更新会没记录，要落就显式 `--no-history`）；
  end 行写不进去只大声报 —— 落地已经发生，不为记账回滚。
  代价写在明处：`--apply` 从此不是零写入（`--check` 仍是），而台账在仓库外、可被手工改，
  判定从不读它，它只做审计。
- **分叉时的对齐预演**（`--align-preview`，读数不是门）：用 `git merge-tree --write-tree`
  无副作用地算出 `merge(本地, origin)` 的结果树，物化成仓库外副本后跑同一套门
  （判定者仍是当前树的 `scripts/`），回执明说**审的是「载荷＋你本地的提交」的混合树、不是纯载荷**，
  并给「合并后门全绿 / 会红：<门名>」。有冲突 ⇒ **不跑门**：`merge-tree` 冲突时仍会写出一棵带
  冲突标记的树并 rc=1，满树冲突标记不能当门读数。分叉照旧 rc=1 —— 预演不替你做 merge/rebase。
  为保住 `--check` 的零写入，合并树写进**仓库外的临时对象库**（`GIT_OBJECT_DIRECTORY` +
  alternates 指回仓库对象库），副本物化带同一份 env 才读得到，仓库 `count-objects` 一个字节都不多。
- **编译门分级**（`--payload-build check|clippy|nextest`，默认 `check`）：
  `check` = `cargo check --workspace --all-targets`；
  `clippy` = `cargo clippy --workspace --all-targets -- -D warnings`；
  `nextest` = `cargo nextest run --workspace`。档位越往后执行面越大：`nextest` **真跑载荷的
  测试代码**，所以只在显式点名时用；档位起不来（没装 cargo-nextest 之类）算红；
  回执里点名实际跑的命令；档位写错 ⇒ 用法错 rc2。
- **回执编码**：python 门子进程另加 `PYTHONIOENCODING=utf-8`（中文 Windows 上子进程默认按
  cp936 写管道），判定者先按 utf-8 严格解、解不动再按本机首选编码回退 —— 判定用的仍是 rc，
  回执不再出现乱码行。

## 3. 与 trit-vcs 的关系

- `trit-vcs pull` 已做“过滤后的树清单 + 稀疏物化”，但**不动客户端 HEAD、不删本地多余文件**（账本 A344 自曝缺口）。
- 自动更新的最终形态应复用 `trit-vcs` 的 ref/commit 语义：更新 = 快进 ref，分叉 = 显式拒绝，不静默覆盖。
  A458 勘查确认对面现状正是如此（VCS-BRANCH-ISSUES §2.1），这条从设想变成了可对接的既有实现。
- 「等 `trit-vcs` 补齐 merge / branch update」这个前提已不成立（A458）：`publish` 就是快进改 ref，
  `merge` 是行级三方合并且**不动 HEAD / ref / 索引**（那篇 §2.2）。主库侧仍只做 Git 快进 + 门校验
  （门审的是隔离副本，判定者取更新前的树），但理由换成了对面缺 `pull --update-ref`（那篇 §1.1）；
  分支维度的授权已由 `bfxh/trit-vcs#87`（`89b1569`）补上（token 行 `allow=/deny=`，见那篇 §3.2），
  不再是缺口。

### 3.1 对接契约（trit-vcs 侧已实现，主库侧未接）

对象是 `bfxh/trit-vcs`（已拆库，主库只留指针），问题清单见 `docs/engineering/VCS-BRANCH-ISSUES.md`。
主库侧要的不是新协议，是把 §2 那六步的**数据源**从 `origin/<base>` 换成 trit-vcs 的 ref，
判定与回滚语义一条都不许变（门禁：`scripts/self_update.py`）。四条口径：

- **更新 = 快进 ref，别无他途**。`branch update <ref名> <提交id>` 只在目标是当前值的后代时写；
  其余（分叉、落后、非祖先）会拒绝并回结构化原因。主库侧 `self_update` 把「分叉」继续判成
  rc1 零改动，不因为对面是 trit-vcs 就退化成“取最新快照”。快进门已经存在于 `branch update` / `publish` 层
  （主库不需要再要求加 CAS）；`bfxh/trit-vcs#87`（`89b1569`）已把非快进原因拆成
  `non_fast_forward_behind`（目标落后于当前）与 `non_fast_forward_diverged`（与当前分叉），
  HTTP 状态仍是 409，remediation 分别给对应下一步，主库据此有区分重跑与停止的读数。
  （门禁：scripts/self_update.py 的预检/自测）
- **ref 写了，工作区才算跟上**。`pull --update-ref <branch>` 的验收面是 HEAD 与该 ref 一致、
  物化后多余的本地文件被点名（不是静默保留、也不是静默删）。`self_update` 侧仍要求脏工作区一律拒绝，
  并沿用 §2 的逐字节零写入自证：两侧对“什么算脏”必须同口径，否则 trit-vcs 的未物化目录会被
  主库误判成别人的手活（VCS-BRANCH-ISSUES §2.3 已答：未物化目录在 status/diff 里**根本不出现**，
  所以对面报「干净」只代表稀疏范围内干净——主库必须把范围外当未知，不能当干净）。（门禁：`scripts/self_update.py`）
- **并发写 ref 的仲裁已经在那边了**。同一中央目录的 ref 写被状态锁串行化，非快进都拒（HTTP 409），
  跨机有 Bearer token 且 actor 进事件；`self_update` 侧把 409 / `NonFastForward` 当作「这轮没更新」
  而非「红」，前提是它确实等于撞车。`bfxh/trit-vcs#87`（`89b1569`）补了两块：
  ① **分支维度的授权**：`serve --token-file` 的 token 行支持 `allow=p1,p2` / `deny=p1,p2`
  （模式限 ASCII 字母数字与 `. _ - * ?`，`*` 任意长度、`?` 单字符，deny 优先；不写这两个字段的旧 token
  保持可写任意 ref）。publish 被拒回 403 `ref_forbidden` 并落 `deny` 审计事件，不写 ref。
  ② **原因码拆分**：`branch update` / `publish` / `pull` 的非快进拆成 `non_fast_forward_behind` 与
  `non_fast_forward_diverged`（HTTP 仍 409，remediation 分开）。主库侧尚未接 `--source vcs`，
  仍读 `origin/<base>`；接线前 `self_update` 继续按现有预检逻辑处理。
- **判定者仍在主库**。把载荷交给 trit-vcs 物化不改变先审后落的边界：门脚本仍取**更新前**的树，
  物化结果先当被审数据。跨仓带来的新面（trit-vcs 自己的 `scripts/`、hook、物化过滤器）按 §2 的
  cargo 配置同一判据处理——新增可执行/可取源面 ⇒ 点名并拒绝落地，除非显式旗标放行。

实现前要先答的三件事（都落在 trit-vcs 那侧，主库不动手）已经答完（A458，`VCS-BRANCH-ISSUES` §2）：
CAS 那格**不需要**（状态锁 + 快进门已在，原因码也已补齐）；分叉检测**真做了**（`merge_base` 走完整父图）；
未物化目录**在 status/diff 里根本不出现**（脏口径因此由主库补齐）。另外两格改了主库的前提：
删除分支会在对面留下 `ref_missing` 红而不是无痕（那篇 §3.1），对面有 token 鉴权与按 token 的 ref ACL，
但没有托管分支保护/审批（那篇 §3.2）——门审继续独立于对面，不指望远端替你拦。
主库这边的接法不变：`self_update` 加 `--source vcs` 时只是把 precheck 第 2 步的 ref 读取换掉，
其余五步与全部旗标语义复用现有实现，反证夹具同样复用 §5 那批。

落地情况（A468 / #87）：trit-vcs 已按第一条落了 `branch update`（`bfxh/trit-vcs#81`，`9938b3f`；#87 补原因码）——
目标在库里、ref 不存在则创建、已指向则 no-op（不写事件），只有 `merge_base(current, target) == current` 才写，
回退/分叉/未知目标都拒（分别带 `non_fast_forward_behind` / `non_fast_forward_diverged` 原因码，未知目标实际落到 `Store`）。
#87（`89b1569`）还落了 token 行 `allow=/deny=` 的分支 ACL 与 403 `ref_forbidden`。主库侧尚未切数据源：
`self_update` 仍读 `origin/<base>`，`--source vcs` 还没做；`trit-vcs` 侧的 `pull --update-ref` 也仍未实现。

## 4. 合并时证据门（`scripts/gitflow.py merge`）

先审后落只管「我这台机器落地的那一刻」。上游那半边由合并链补：`gh pr merge` 只受**分支保护**约束，
保护没设或 `strict=false` 时 GitHub 不替你拦，而 `gh pr checks <分支>` 读的是“读的那一刻的 head”。
四条判据（读数与轮询在 `watch_and_merge`，判据本体在 `scripts/merge_gate.py`——纯函数才能逐条反证）：

| 判据 | 拦什么 | 落点 |
|---|---|---|
| 审的 SHA == 合的 SHA | 审核中途有人追一个 commit ⇒ 拿旧 commit 的证据合新代码 | `pr_evidence` 前后各读一次，对不上就作废这轮、重审 |
| 必需检查在场且真跑 | 把台账点名的 job 改名或删掉 ⇒ 清单里再没这个名字，bucket 口径只看见“剩下的都绿”；给它加 `if:` 让它 skipping 同理 | `green_audit` + `required_ledger` |
| 服务端真拦 | 台账加了门但没推保护 ⇒ 那道门在 GitHub 侧从来不存在，红着也合得进去；`strict=false` 则分支落后也放行 | `protection_evidence` + `protection_problems` |
| tag 签名有读数 | 发布锚点本该是不可伪造的签名，而合并日志里看不出这件事 | `remote_tag_evidence` + `tag_gate`（默认只报数；服务端开了 `required_signatures` 或加 `--require-signed-tags` 才拦，见下） |

- **台账取 base 分支那份**（`gh api .../required-checks.txt?ref=<base>`），不读 PR 自带的那份：
  读 PR 的那份等于让被审代码自己定要求，删两行台账就少两道门——和先审后落同一个口径。
- 台账读不到 ⇒ 空清单不等于没要求，明说「这轮只按 bucket 判」，不静默当绿。保护规则读不到同理（只说话不拦）。
  `baseRefName` 读不到（gh 抖动、分支对应多个 PR）时服务端那半边整个没跑，也必须声明
  （`server_note_src`）——本地判据照跑（bucket + 台账在场；head SHA 和 base 是同一次 `gh pr list` 读的，
  这一次多半也一起没了），但不许把「没查」写成「查过」（门禁：`scripts/merge_gate.py`）。
- **保护对账判的是服务端**：`required_status_checks.contexts ⊇ 台账` 且 `strict=true`，缺一条就点名并给修法
  （`python scripts/gitflow.py branch protect --apply`）。这道门可能当场修不上——`branch protect` 要先证明
  开着的 PR 上这些 job 真会跑，某个 head 读不到 workflow 时它就拒推。所以留了个只放这一段的名字：
  `--allow-protection-gap` / `ALLOW_PROTECTION_GAP=1`，放行会把口令来源和每条缺口一起打出来。
- **合并成功后会自己补保护**：`gitflow merge` 合入后读这次 squash 的 `merge_commit_sha`，
  若本次改动碰了 `.github/required-checks.txt`，当场跑一遍 `branch protect --apply` 把新清单推上
  服务端；推不上就判红并给人工命令（此时 PR 已经合进去了，红的是「服务端还按旧清单拦」）。
  读不到 PR/commit 只说话不判红：自动同步是补位，不能反过来吞掉合并结果。
- **开关翻了脸，`branch protect --apply` 顺手把它翻回来**：`allow_force_pushes` / `allow_deletions` /
  `enforce_admins` 的安全值只有一份（`merge_gate.SAFE_SWITCHES`，判据与修法同源，两份副本迟早漂成"门说拦、
  命令说不动"）。PUT 是整份替换，从前这三个开关的值得原样沿用服务端现值 ⇒ 一次翻转就能永久留在坏值上。
  现在只在"读到的是坏值"时才改，改完读回整份 protection 核对（PUT 200 不等于生效，不一致判红并给回滚点）；
  读不到的不动也不猜（`switch_audit` 那句"读不到 ≠ 安全"照旧）。确有理由保留现值加 `--keep-server-switches`。
- **合并前复读保护**：等待器一跑就是 30-40 分钟，服务端事实不能只按开工那一刻算（`server_read` 那份缓存
  只为省 gh 调用，不是"保护不会变"的承诺）。真要合并时重读一遍 `.../branches/<base>/protection` 并跑同一个
  `protection_problems`：抓到就作废这轮、把缓存复位重审，而不是在旧读数上按"服务端拦得住"合下去。
  tag 那半边不重跑（一次要打好几次 `gh api`），`--allow-protection-gap` 那条路径也不复读——放行本身就是
  声明"知道服务端没拦仍然合"。
- **超时也要有读数**：等待窗口跑满不等于"CI 没过"。四种停摆长得一样（都是没合上）、补救完全不同：
  检查还在跑、服务端每次都拒、head 被主干带着动所以每轮证据作废、自动同步把额度刷光。所以
  `watch_and_merge` 边跑边记 `waited`/`tried`/`head_moves`/`syncs_used`/`last_refuse`，超时那遍把四个数
  和最后一轮 `green_audit` 点名的必需检查一起打出来——只说"合并超时（约 40 分钟）"就是把判断推回给人猜。
  补救话术里明写"别抬同步额度"：多刷的 merge commit 让主干动得更快，等于把活锁藏得更深。
- **主干单飞**：同仓并行跑 `gitflow merge` 时每条都在往 main 里刷 merge commit ⇒ 主干动得比 CI 快，
  `strict=true` 下谁都合不上（A444 实测：22 条必需检查全绿仍长期 `BLOCKED`）。所以真要动主干前先抢一把锁，
  锁目录落在 `git rev-parse --git-common-dir`——多个 worktree 共享同一把才算"单飞"。锁里只写 pid 和目标分支，
  判据交给 `merge_gate.merge_lock_verdict`：锁不在、或持有者进程已不在 ⇒ 接管并把话说明白（"接管陈旧锁"）；
  **读不到 pid 一律当它还活着**，不猜死，交给人删锁；`TRIT_MERGE_ALLOW_CONCURRENT=1` 才并行。等锁不占同步额度、
  不动主干，超时诊断多出"等主干单飞锁 N 轮"这一读数。锁龄故意不读：判"挂了一小时"要在等待里读墙上时钟，
  自测装的假时钟没有这个读数——与其编一个数，不如只报 pid 与分支，活着就该等、死了就该接管。（门禁：`scripts/merge_gate.py`）
- **门版本先自报**：合并链的判据长在 `scripts/gitflow.py` 里，脚本从哪个目录跑就用哪份的门。多 worktree +
  叠栈时最容易踩的坑不是 CI，是队列的 `cd` 停在一个旧分支上：A444/A446 那些加固已经在 main 里了，跑着的合并
  却拿 `gh pr merge` 的滞后缓存判 "prohibited the merge"，实测那份副本落后 main 17 个 commit。所以 `merge`
  开工先比 blob（工作区这份 vs `origin/main` 那份）再报一句：相同 / 旧 N 个 / 新 N 个 / 分叉 / 工作区改过没提交，
  old 与分叉额外点名"这份不含哪些已合并的加固"（自测 8 条）。这是读数不是门——不拦路，否则叠栈调试全做不了；读不到就明说读不到。
- **删 head 分支前先看谁拿它当 base**：squash 合并收尾要删来源分支，而叠栈的下层 PR 的 base 正是这条分支——
  GitHub 不会替它们改指主干，删完就成"PR 还 open、分支没了、内容也没进 main"的死档（#1074/#1077 实测，两条
  只能靠手工 retarget 到 main 才救回来）。所以 `delete_head_branch` 先用 `open_base_index` 查谁在用它当 base：
  有人用 ⇒ 留着并点名是哪几条；清单读不到 ⇒ 也留着（读不到 ≠ 没人在用）；确认没人用才发 DELETE。
  退回路径的 `gh pr merge` 也不再带 `--delete-branch`——删分支只剩这一个会看叠栈的出口。
- **"没保护"和"读不到保护"是两件事**：GitHub 对这两种情况回同一个 404，所以
  `protection_evidence` 在 GET 失败后再读一次 `.../branches/<base>` 的 `protected`——只有读到 `False`
  才判"这条分支一条规则都没有"（`unprotected`），其余是 `unreadable`。主干 + `unprotected` ⇒ 判红
  （必需检查、`strict`、tag 签名、五个开关全都不生效，绑 SHA 也救不回来），叠栈的中间分支 + `unprotected`
  ⇒ 只说一句"服务端这轮不拦，红线全靠本地门，服务端的保证要到它合进主干那一跳"。三态读数是
  `read`/`unprotected`/`unreadable`，`is_trunk` 由 `GET /repos/{repo}` 的 `default_branch` 定，读不出主干名
  就留 `None` 不替它猜。修法命令也得真能修：`branch protect --apply` 在无保护分支上走 `create` 路径
  新建规则，没有现值可沿用 ⇒ 按 `SAFE_SWITCHES` 写并逐值回读核对（从前这条路只打印一句提示就返回 0）。
- **写入侧也不许猜**：PUT 是整份替换，"没送这个键"等于把它改成 GitHub 默认（`enforce_admins` 默认关、
  `required_signatures` 默认关）。`enforce_admins` 读不到时写判据表的安全值（不更弱，也不会因为读不到就
  永远修不上）；`required_signatures` 读不到又没被点名 ⇒ `unreadable_carried` 直接拒写，
  要么 `--require-signed-commits` 显式开，要么明知按默认写下去才 `--force`。（门禁：`scripts/merge_gate.py`）
- **拦路证明按 PR 的 head commit 取 workflow，不按分支名**：fork PR 的分支名在 base 仓不存在
  （`?ref=feat/xxx` ⇒ 404），按分支名读会把「我取错了 ref」说成「这个 head 上没有这些 job」，
  进而把要推的门误判成「设了会卡死别人」。`open_pr_list` 因此读 `headRefOid`，
  `remote_workflow_jobs` 按 SHA 取，拦路点名带 `分支名@sha8`；读不到才退回分支名，仍按「证明不了就不许设」判。（门禁：`scripts/gitflow.py`）
- **tag 签名默认不拦**：远端已发布的 6 个 tag 读回来全是未签名（轻量 tag，直接指向 commit，
  没有签名块），一上来判红就是一把永远关不上的门。升级为拦只有两条路：服务端开了
  `required_signatures`（那就是已经生效的要求），或加 `--require-signed-tags`。不拦也必须把
  `v0.11.0=未签名(unsigned)` 这样的读数打出来——「没查」和「查了但没要求」要能被区分。
  签名读数一律走 `gh api .../git/tags/<sha>` 的 `verification`，不碰本机 gpg：
  `git log --format=%G?`、`git verify-tag` 在这台机上会拉起挂着陈旧锁的 gpg-agent 直接卡死。（门禁：`scripts/merge_gate.py`）
- **升级的次序是「先交代历史，再开门」**，反过来会让当天所有合并判红：
  1. `scripts/release.py` 从 `git tag -a` 换成 `git tag -s`——签不了名（没配 `user.signingkey`、
     `gpg.format=ssh` 但私钥文件不在、或签名命令卡死）就**拒绝**，不静默退回 `-a`；有意留一个
     未签名 tag 要显式 `--allow-unsigned`，代价打在输出里。打 tag 走 `tools/proc_tree.py` + 60 秒
     超时：卡死连进程树一起收，不会留下半个 tag 和一个烧核的孙子进程。
  2. 历史那批未签名 tag 逐条列进 `.github/legacy-unsigned-tags.txt`——**读 base 分支那份**
     （同 `required_ledger` 的「判定者不取载荷」），PR 里删行等于给自己发豁免，不算。
  3. `python scripts/gitflow.py branch protect main --require-signed-commits --apply`：写服务端
     `required_signatures` 并**回读核对**（PUT 200 不等于生效；schema 被忽略或 token 无权时
     判红给回滚点）。`--require-signed-commits` 不配 `--apply` 只报现状态并明说没写。
- **名单读不到不能塌成一个状态**：`read`（文件在；空名单＝严格，照拦）／`missing`（确实 404 ⇒
  判红并给修法「把已发布的未签名 tag 一行一个列进去」）／`unreadable`（gh 抖动、无权 ⇒ 这轮只报数
  并说「这不是绿」）。第三种判红会把所有人的合并卡在一次网络故障上。名单里的 tag 若已能验签（判据在 `scripts/merge_gate.py`），
  门会提醒「这行可以删了」——豁免名单烂在原地也是一种债。`--require-signed-tags` 点名要拦时
  不认「读不到」的退路，按空名单硬判。
- **合并台账不许只看两边**：mutants 清单与检查登记是「会删条目也会改条目」的追加型台账，
  把棘轮那套 max/min 搬上去会把对面删掉的条目复活。所以 `scripts/merge_json_union.py` 对这两种
  形状改用 git 传来的共同祖先（`%O`）做三方判定：mutants 按 `name`、`checks` 按 `id` 整条目比——
  一边没动取另一边，两边动成一样取那个值；一边删一边改、同名各自新增且不同、清单里 name 重复、
  顶层键两边同改，一律退出 1 留给 git 报冲突。`covers` 这类行号列表只在两边都只是在祖先上追加时
  取并集，并按数值排（`L30` 排在 `L204` 前，不能按字典序）。写出的键序也得固定：字段按
  祖先 → 我们新增 → 他们新增 的顺序遍历，遍历 `set` 会让同一对分支两次同步写出只差键序的 diff——
  自测里用 `PYTHONHASHSEED` 2/5/10/11 各起一个子进程复跑比对字节。接线在 `.gitattributes`
  （`scripts/mutants/*.json`、`.agent/checks/registry.json` 走 `merge=json-union`）；装过旧驱动的
  检出要重跑一次 `python scripts/hooks.py install` 刷新稳定副本 `trit-json-union.py`，
  否则合并时跑的还是不认识这两种形状的老驱动。
- 真 PR 读数（#1051，43 条检查）：41 pass + 2 skipping；`skipping` 那两条正是台账开头列为不可设为
  必需的 `mutation (full)` 系列 ⇒ 新判据不误伤日常合并。
- 真仓读数（2026-12-02，`bfxh/trit:main`）：保护 contexts 已推平到台账 22 条（推之前 20 条，缺
  `security gate (quick, fail-closed)`、`alloc guard (limits enforcement)`；`strict=true` 一直没动）；
  推之前 10 条主干 PR 上这两条检查都已是 `pass`，所以设成必需没卡住任何人。
- 真仓读数（2026-12-03 开，`bfxh/trit:main`）：`required_signatures` **已开**并回读核对过
  （`提交必须签名：True`）。次序是硬约束：先让豁免名单与判据进 main（#1053）、再修 PUT 的
  `required_signatures` 形状（#1060，否则整份 PUT 被 422 拒），最后才 `branch protect main
  --require-signed-commits --apply`。开完实测：main 最近 4 个 squash 合并提交 `verification.verified=true`
  （GitHub 自己签的），所以走 PR 合并这条路不受影响；直推 main 本来就因 `enforce_admins=true` 被拦。
  远端 6 个 tag `v0.11.0 v0.9.0 v0.8.2 v0.8.1 v0.8.0
  archive/orchestration-core-2026-11-03` 历史未签名 ⇒ 由 `.github/legacy-unsigned-tags.txt` 逐条交代，
  不需要重写任何已发布 ref。（门禁：`scripts/gitflow.py`）
- 真仓读数（2026-12-03，`bfxh/trit`）：签名门开着的情况下 #1064 以 squash 合入 main（`000f8d74`），
  `gh api repos/bfxh/trit/commits/000f8d74 --jq .commit.verification` 回来 `verified=true / reason=valid`
  ——这是**开关打开之后**取的第一个样本，前面那 4 个是回看历史。合并链这条路到此为止没被签名门堵过。
- gh 的两个字段坑（2026-12-03 实测，A435 第一轮就是栽在这两条上，判据登记完一次都没命中）：
  `gh pr checks <n> --json bucket` 里「被取消」的桶名是 **`cancel`**，不是 check-run conclusion 的
  `cancelled`；且 gh **没有 `timed_out` 桶**——超时在它 counts 里折进 `fail`。另一条：run 级
  `conclusion` 可以是 `failure` 而里面红的那个 job 是 `cancelled`（run `46957753916`，PR #1057），
  所以挑重跑对象不能看 run 清单的结论，只能看那条红检查自己的 `link` 里的 run 编号，再用
  `gh run view --json headSha` 核对是不是这一轮。
- 绑 SHA 的服务端合并（同一轮实测出来的）：#1064 在 22 条必需检查全 `success`、分支已含全部 main、
  无 ruleset、无待审的情况下，`gh pr merge` 连报「base branch policy prohibits the merge」到等待窗口
  用完；同一条 PR 换 `gh api -X PUT repos/bfxh/trit/pulls/1064/merge -f merge_method=squash
  -f sha=<head>` 立刻成功。gh 的预检读的是 GitHub 异步算出的 `mergeable_state`，主干刚动过时它滞后，
  于是「已经放行」会被说成「政策拦截」。工具侧现在优先走绑 SHA 那条（顺带把「审的 SHA == 合的 SHA」
  交给服务端自己判），并按 `mergeable_state` 分流，不再拿这句话当「再等等」。
- 分支保护对账（`ci_integrity.py`、`gitflow protect`）管的是「GitHub 侧要求与 workflow 一致」；
  这几条管的是「我按下合并这一刻，绿的是不是我要合的那个 commit、GitHub 有没有真拦」。两件事，都要有。

## 5. 验收判据（实现时补读数）

- 干净工作区：`--check` 前后 `git status --porcelain` 一致（不写任何文件）。
- 脏工作区：rc=1，零改动。
- 快进失败 / 分叉：rc=1，输出旧 SHA、新 SHA 与分叉点。
- 离线：`--offline` 只跑本地门，不访问网络。
- 同一 SHA 下，`self_update` 的门结果与逐条手工跑一致。
- 先审后落：判定的那一刻主检出仍是旧 SHA；载荷自带的门脚本即使被改坏也不会执行（标记文件反证）。
- 载荷自带的 `.cargo/config{,.toml}`：审副本时先摘掉再跑门；落地前比 blob，**新增或改动**且带
  执行/取源键（`build.rustc-wrapper`、`target.*.runner`、`env.RUSTC*`、`alias.*`、`source.*`、
  `registries.*`、`patch.*`、`net.git-fetch-with-cli`）⇒ 点名文件与键并拒绝落地。
  `--allow-payload-cargo-config` 才落，回执记「未隔离」。
- 门红：rc=1、HEAD 一动不动、载荷文件没进来；落地后失败默认回滚，工作区又变脏时拒绝回滚。
- 载荷台账：`--check` 明说倒退条目但仍 rc0（读数不是门）；`--apply` rc1、HEAD 一动不动；
  台账被删 / JSON 读不懂 / 形状读不懂同样拒绝；三本都收紧（净变化更严）⇒ 照常落地。
- fmt 覆盖面：嵌套 workspace 夹具（根 workspace `exclude` 掉 `third/`，`third/` 自带 3 个成员、
  其中一个从根不可达）里，计划 = 根成员 + 路径依赖 workspace 的全部成员，workspace 外的包走
  `--manifest-path`；把那个从根不可达的包改坏 ⇒ 逐包门与 `cargo fmt --all -- --check` 同红；
  `cargo metadata` 读不懂 ⇒ fail-closed。
- 追加型台账：`--check` 明说被删条目但仍 rc0；`--apply` 删掉「还覆盖现存代码」的条目 ⇒ rc1、HEAD 不动；
  `--allow-ledger-drop` ⇒ 落地且回执照样点名；条目连同它覆盖的文件一起删 ⇒ 只报数并落地；
  判不出覆盖面的被删条目 ⇒ 按最坏处理；整份清单被删 ⇒ 逐条点名；形状读不懂 ⇒ 只报数不拦；
  追加条目 ⇒ 照常落地。
- 载荷编译门：不带旗标 ⇒ 没有编译门，编不过的载荷照落（默认关）；带旗标 ⇒ 编译门红、不落地；
  `--check` 带旗标同样判红且零写入；载荷能编译 ⇒ 绿并落地；只有测试目标编不过 ⇒ `--all-targets`
  让它红；载荷带会绊倒编译的 `.cargo/config.toml` ⇒ 编译门先摘掉它、照样绿（配置面由落地前那一步
  单独判）；副本祖先目录的 cargo 配置被点名；超时（把 `TRIT_BUILD_TIMEOUT_SECS` 压到 0.01 秒）
  ⇒ rc1 且点名「没结论，按红处理」，进程树一起收掉（`subprocess.run(timeout=)` 只收直接子进程，
  rustc 孙子进程会继续占核）。
- Lean 门（真夹具）：载荷只改 `README.md` ⇒ 明说「未触碰证明域」、不跑、rc0；
  载荷改 `lean/**` ⇒ 落地后跑 `lake build` + 存在的对齐脚本（`TRIT_LAKE_BIN` 指桩），
  回执有 `门 Lean lake build: 绿`；桩判红 ⇒ rc1 且默认回滚到旧 SHA；
  `--no-lean` ⇒ 明确写「没证明，不是绿」并照落（更新台账 start 行带 `--no-lean`）。
- 单实例锁：别的会话还活着 ⇒ rc1、HEAD 不动、锁文件不动；pid 已死 ⇒ 接管（回执点名）并照常落地、
  锁用完即删；锁读不懂 / 别的机器写的 ⇒ 按最坏处理拒绝并给路径；`--check` 只报数、rc 不变、
  不抢锁、不写台账。
- 更新台账：一次 `--apply` 追加 start/end 两行且落在仓库外（仓库里没有台账文件）；end 行带
  rc / old→new / 落地后的 HEAD / 门回执；start 行带分支与这次带的放行旗标；`--no-history` 照常
  落地且行数不变；start 行写不进去（台账路径被占成目录）⇒ 不落地、HEAD 不动、锁也放掉。
- 对齐预演：不带旗标 ⇒ 只有拒绝、没有预演；本地侧的红读得到（合并树含本地提交）、载荷侧的红也
  读得到；两边改同一处 ⇒ 报冲突且**不跑门**；合并后门全绿 ⇒ 明说全绿但分叉照旧 rc1（预演不是门）；
  预演前后仓库 `count-objects`、HEAD、`git status` 全不动（合并树写进仓库外的临时对象库）。
- 编译门分级：`build_cmd` 三个档位逐字拼对（clippy 带 `-D warnings`、nextest 真跑测试）；
  真夹具上 `--payload-build clippy` / `nextest` 都绿且回执点名实际跑的命令；
  档位写错 ⇒ rc2 且一个门都不跑。
- 回执编码：python 门子进程带 `PYTHONIOENCODING=utf-8`（回执里能读到自己带上了）；解不动的字节
  不炸栈、按本机首选编码回退；非 utf-8 字节按本机首选编码解回来（中文回执不再变乱码）。
- 审面对齐 CI：CI 点名的门脚本既没进 `GATE_SCRIPTS` 也没进 `GATE_EXEMPT` ⇒ 判红并点名那道门；
  豁免有条目却不写理由 ⇒ 判红（豁免名单不能变成免检通道）；workflow 里只有**整行注释**提到它 ⇒ 不算点名；
  有 `.github/workflows` 目录却一个 `scripts/*.py` 都读不出 ⇒ 判红（清单读不出 ≠ 这仓没门）；
  真的没有 workflows 目录 ⇒ 明说「跳过，不是绿」（既不判红也不装绿）；豁免名单里 CI 已不再点名的条目 ⇒ 只报数。
  接线断言要求这条红从 `run_gates` 的返回值里出得来，不只是函数本体判红。
- 审面扩面的硬条件是「零参数就能跑、离线可跑、只读、在**没有 `.git`** 的隔离副本里也判得动」：
  `privacy_scan.py` 裸跑要 `.git`（`git ls-files` 取公开面），无 `.git` 的副本实测 rc1
  「privacy: 需要在 git 仓库里跑」⇒ 进豁免名单而不是审面。

`--apply` 实测（自测 163/163，2026-12-11 本机；Lean 门 4 条用例 + `--preview` 3 条在末尾）：

- 可快进：先审后落 ⇒ HEAD 变为 `origin/main`、新文件到位，报告 `git reset --hard <旧 SHA>`。
- 已最新：rc=0，不动作；脏树 / 分叉 / detached：rc=1，零改动。
- `--offline`：不 fetch、不跑 `cargo fetch`。
- 载荷在 `scripts/docs_hygiene.py` 里埋雷（执行即写标记文件）：门读数来自判定者脚本
  （`judge ran`），标记文件不存在（载荷脚本从没被执行过），且判定时主检出仍是旧 SHA。
- 门红（副本里出现 `bad.txt` 触发判定者红）：rc1、HEAD 一动不动、载荷文件没进来。
- 回滚三态：`--keep-on-red` 只给命令；默认自动回滚到旧 SHA；更新后又冒出别的改动 ⇒ 拒绝回滚。
- 隔离副本建不起来（坏 ref）⇒ fail-closed 不落地；用完即删，`git worktree list` 仍是 1 条。
- `--refresh-ledgers`（台账门用桩：门模式安静绿、`--update` 才写/拒收，否则审副本那步自己就红、
  测不到落地后这半边）：两门都绿 ⇒ rc0、两个基线以未跟踪新文件留在工作区、报告「2 个基线改动」、
  HEAD == `origin/main` 且没多出提交；不带旗标 ⇒ 一行刷新读数都没有；带着未提交的基线再跑 ⇒ 照旧脏树拒更。
- 刷新判红（`test_surface.py --update` 打 REFUSED rc1）：rc1、`已自动回滚到 <旧 SHA>`、半套基线没留下——
  未跟踪那份按路径删掉，已跟踪那份 `checkout` 恢复（另一条夹具把基线先提交，专测恢复不删的半边）。
  `--keep-on-red` 时相反：HEAD 停在新 SHA，module_budget 那份基线连着现场一起留着。
- 落地树里只有 `test_surface.py` 一个台账门 ⇒ 明说「跳过 module_budget.py（落地树里没有这个门）」，
  另一个照刷，rc0。
- `--deps-report`：离线 ⇒ 「依赖报告：--offline 跳过」；没有 `Cargo.lock` ⇒ 「没有 Cargo.lock，跳过」；
  有锁（零依赖包真跑 `cargo generate-lockfile` 生成）⇒ 跑 `cargo update --dry-run`，`Cargo.lock`
  逐字节不变、rc 不受它影响；不带旗标 ⇒ 没有依赖报告行。`--check` 与 `--apply` 两侧都接了。
- 变异反证 3 条：去掉镜像 ⇒ 4 项判红；先落地再审 ⇒ 6 项判红；去掉脏改动守卫 ⇒ 1 项判红。
  把 `run_gates(judge=root)` 改成 `judge=q` 是**等价变异**（镜像后两边逐字节相同），不登记。
- 载荷 cargo 配置（夹具里用 `build.rustc-wrapper = { path = "boom", args = [...] }` 这种
  「cargo 一读就报错并点名文件」的形状）实测：`--check` 明说面与键但仍绿（rc0，零写入）；
  `--apply` rc1、主检出 HEAD 不动、`.cargo/` 没进来；副本里那份在跑门之前被摘掉（回执
  `副本隔离`），摘掉后 `cargo fmt --check` 绿 ⇒ 门读不到载荷配置；反过来这份配置**落在**
  工作区时同一道门判红 ⇒ 读取面不是纸上的。`--allow-payload-cargo-config` 落地并记「未隔离」。
- 另外两种形状实测：载荷里 `.cargo/config.toml` 是**符号链接**（tree 里 mode 120000，对象
  读回来只是一段路径）⇒ 解析失败按最坏处理，`--apply` rc1、HEAD 不动、`.cargo/` 没进来；
  带执行键的**嵌套** `member/.cargo/config.toml`（门以副本根为 cwd 跑，本来读不到它）⇒
  落地前同样点名文件与键并拒绝。路径判据按分段认：`config.toml` 不在 `.cargo/` 下不算 cargo 配置。
- cargo 配置的变异反证 6 条全抓：不摘配置 ⇒ 4 项红；带执行面也不拦 ⇒ 3 项红；只按叶子认键
  ⇒ 5 项红；`.cargo/` 路径判据只看首段（漏掉嵌套）⇒ 1 项红；与更新前相同也算新增面（假红）
  ⇒ 1 项红；读不懂就当无键放行（fail-open）⇒ 2 项红。
- fmt 覆盖面（真仓）：计划 60 个包（50 个根成员 + `third_party/trit-db` 的 10 个包）；
  `cargo fmt --all -v` 与逐包 `-v` 打印的文件集合各 567 个、双向零差 ⇒ 覆盖面等于 `--all`。
  旧口径（只跑 50 个根成员）覆盖 539 个文件，**漏审 28 个文件**，全在那 10 个 workspace 外的包里
  —— 本地绿、CI 红的那一类假绿。
- 载荷台账（真仓自比）：三本台账都读得到、`problems=[]`；端到端 7 个场景逐条 rc1 + HEAD 不动 +
  点名具体条目（上限抬高 / 计数改小 / 字节下限降低 / 盘符上限抬高 / 台账被删 / JSON 读不懂 /
  形状读不懂），三本都收紧 ⇒ rc0 落地。变异门新增 7 条：fmt 不跑 workspace 外路径依赖、台账四类
  倒退不判红、形状读不懂 fail-open、台账被删不算倒退。
- 追加型台账（真仓自比）：117 处清单（116 份 `scripts/mutants/*.json` + `.agent/checks/registry.json`）
  逐条比过、`problems=[]`；端到端 9 个场景（被删而代码还在 / `--allow-ledger-drop` 放行 /
  连文件一起删 / 判不出覆盖面 / 登记 scope 已无文件 / 形状读不懂 / 追加条目 / 整份清单被删）。
  变异门新增 12 条：编译门不跑、编译门红放行、丢 `--all-targets`、编译前不摘载荷 cargo 配置、
  target 落进共享目录、编译门超时当绿、被删条目不拦、判不出覆盖面 fail-open、形状读不懂就拦、
  `--allow-ledger-drop` 不放行、整份清单被删不算倒退、这一面没接进 `--apply`。
- 载荷编译门（真仓）：副本里 50 个包全在（`cargo metadata --no-deps` packages=50、`crates/` 50 项、
  `.gitattributes` 无 export-ignore），`cargo check --workspace --all-targets --locked` 冷 target
  **50.2 秒全绿**、130 行 `Checking`、零 warning；target 落在副本自己的暂存目录里 0.83 GB，用完随
  副本删（`cleaned: True`）。走环境里那个共享 `CARGO_TARGET_DIR` 只要 21.0 秒，但那正是两个会话
  抢同一把 target 锁的形状，所以默认不那样。
- 单实例锁（真夹具）：同 host 的活 pid 锁 ⇒ rc1、HEAD 不动、锁文件不动；pid 已死 ⇒ 回执
  「接管：旧锁 pid=… 已不在了（残留锁）」并照常落地、锁用完即删；锁写成非 JSON ⇒ rc1 并给路径；
  锁写别的 host ⇒ rc1；`--check` 见到活锁只多一行读数、rc 不变、不抢锁、台账不多写。
- 更新台账（真夹具）：一次 `--apply` 追加 `start` / `end` 两行且落在仓库外（仓库里没有台账文件）；
  end 行带 rc / old→new / 落地后的 HEAD / 门回执；start 行带分支与放行旗标（`["--offline"]`）；
  `--no-history` 照常落地且行数不变；把台账路径占成目录 ⇒ rc1、HEAD 不动、锁也放掉。
- 对齐预演（真夹具）：本地侧红与载荷侧红都读得到（合并树两边都在）；两边改同一处 ⇒ 报冲突且
  **不跑门**；全绿 ⇒ 明说全绿而分叉照旧 rc1；仓库 `count-objects` 前后一致（夹具 13 → 13）。
  合并树必须导到仓库外：带 `GIT_OBJECT_DIRECTORY` 实测 25 → 25，不带则 36 → 37。（门禁：`scripts/self_update.py`）
- 编译门分级（真夹具，零依赖 crate）：`--payload-build clippy` ⇒ 回执
  `cargo clippy --workspace --all-targets --locked --offline -- -D warnings` 绿；`nextest` ⇒
  `cargo nextest run --workspace --locked --offline` 绿（真跑了载荷那 1 个测试）；档位写错 ⇒
  rc2 且一个门都不跑。`nextest` 那条断言**按本机探测换形状**：探得到 `cargo nextest` 就钉「真跑且绿」，
  探不到（CI runner 没装）就钉「档位起不来按红、回执点名 nextest」—— 产品行为不变（没跑过不等于绿），
  但断言不把工具有没有装当前提；否则基线自测在那类机器上判红，变异门连一个变异都不给判决。
  两支各自在本机跑过：装着 `cargo-nextest` 跑 148/148；把 nextest 所在的 `WinGet\Links` 摘出 PATH
  （探测 rc101、`cargo` 仍在）再跑仍 148/148，走的是 else 支。
- 回执编码（真夹具）：python 门子进程的回执里能读到自己带 `PYTHONIOENCODING=utf-8`；
  `_decode(b"\x80abc")` 不炸栈；本机首选编码下的中文字节解回来仍是原文。
- 审面对齐 CI（真仓 = 本仓 main 检出，判定者 = 当前树）：2026-12-25 读数，CI 字面点名 **63** 个 `scripts/*.py`，审面真跑 **20** 个、
  豁免 **43** 个，未纳管 0 / 空理由 0 / 陈旧 0。末行
  `门 审面对齐 CI: 绿（CI 点名 63 个 scripts/*.py，审面真跑 20 个，豁免 43 个）`。
  初版验收时（16 道 python 门）`run_gates(cwd)` 一轮 **62 秒**、18 行回执（16 道 python 门 +
  `cargo fmt --check` 64 个包 + 这道对齐）；逐条计时在无 `.git` 的 `git archive` 副本里合计 **32.8 秒**、全 rc0，
  最慢 `alloc_guard.py` 17.5 秒，其余 15 道合计 15.3 秒。同一轮跑完对副本逐文件对账
  （4293 个文件的 size / sha1 / mtime）：新增 0、删除 0、内容变 0、连 mtime 都没动 ⇒ 审面「只读」是量出来的。
  这些门里只有 `publish_graph.py` 会叫 `cargo metadata`（不编译、不执行载荷），其余全是静态解析。
- 变异门全量复跑（68 条，12 次分片逐条对账）：**68/68 抓住 —— 67 断言钉住 + 1 崩溃判红**，
  存活 0、超时 0、无结论 0；每片回执都带「收尾自证：1 个被改过的文件全部回到开工原样」。
  两处要指名：`python 门不带 PYTHONIOENCODING` 在 `9680f89d` 上是**存活**的——分片进程自己带
  `PYTHONIOENCODING=utf-8`，那条自测靠环境继承蒙过去了；`33d8070f` 在自测里先把这个变量摘掉，
  同一变异体才判 `147/148` 点名失败。`更新台账不写` 原先只记成崩溃判红——自测的 `rows21()` 读空
  台账就抛 `FileNotFoundError`，断言来不及开口；`bf824c81` 让它读空返回 `[]` 后改成断言点名
  （干净树 `--only 更新台账不写` 复跑：`实际 ([], True, False)`，rc0）。
- 变异门全量复跑（本轮 74 条，登记表 68 → 74）：CI `mutation (changed crates)` 一次跑满整个包，
  汇总 **断言抓住 73 + 崩溃抓住 1 = 74，存活 0 / 超时 0 / 无输出 0 / 未点名 0 / 假杀 0**；
  崩溃那一条仍是 `回执解码异常类型写错`。新增 6 条（都带「审面对齐」字样）逐条点名抓住，其中
  `审面对齐只跑清单头一道门` 落到「存在的 python 门真跑（绿）」这条断言上（那一轮 141/156，扩面后的
  门清单被砍剩一道 ⇒ 多处读数错位），不是靠崩溃。本地另跑了一遍抽样（`--only 审面对齐 --parallel 3`，
  独立检出 3 车道，2065 秒）：**6/6 抓住，crash 0 / hang 0**，与 CI 判决一致。
  CI 那一步同时反证了上一轮修的形状：runner 没装 `cargo-nextest`，基线自测仍 156/156 并照常给出判决。
- 对齐 origin/main（60 个提交，`3134aa49`）：本分支只碰 6 个文件，与 main 那 399 个改动**零交集**
  ⇒ merge 无冲突。合并树读数：`--check --offline` rc0（回执「本地领先 origin，无需更新」）、
  `cargo fmt --check` **62 个包**全绿（对齐前 60，main 带进 2 个包）、六门全绿（module_budget
  2176 文件 / docs_hygiene 150 篇 / hazard_gate 2068 文件 / layers 50 crate）、零写入自证逐字节一致，
  自测仍 148/148。
- 预演当时判红的 module_budget / test_surface / layers **不是载荷有问题**，是判定者自带旧基线：
  `--align-preview` 按先审后落的口径用**当前树的 `scripts/`** 当判定者，而当前树那两份基线还停在
  2020 文件，拿它审「载荷＋本地提交」的合并树（2176 文件、新 crate）必然红。合并把 main 更新过的
  基线一起带进来，同一套门就绿 ⇒ 预演的红要读成「对齐时得连基线一起拿」，不能读成「红在载荷里」。
- main 新增的 `output_write_gate.py` 只扫 `crates/**/src/**/*.rs` 的裸 `fs::write(` /
  `File::create(`，基线里没有 python 侧条目 ⇒ 单实例锁与更新台账那两处写盘（落在 `TRIT_AUDIT_ROOT`）
  **不在它的审面内**，别拿这道门的存在当作它审过新增写点。

第一步（`--check`）实测读数：

- 自测 22/22：夹具 git 仓真跑 fetch/clone/push，覆盖 干净最新 / 脏树点名 / 落后可快进 /
  分叉打印分叉点 / detached / offline 无 origin / fetch 失败 / `cargo fmt --check` 红绿 /
  python 门红绿 / 零写入逐字节自证。
- 变异 6/6 全抓住：脏树不拦 / 分叉不拦 / detached 不拦 / check 不 fetch / 门红不判红 /
  fmt 用写模式（零写入自爆）。
- 门清单按存在性挑：`cargo fmt --all -- --check` + module_budget / test_surface /
  docs_hygiene / doc_pointers / hazard_gate / layers；空集明说「不是绿」。

- `--preview`（2026-12-11 实测）：落后一个提交、载荷新增未登记脚本 ⇒ 不带旗标 rc0（不审新树），
  带 `--preview` rc1 并点名 `test_surface`；`git status --porcelain` 前后一致（副本在仓库外）。
- 证明完整性（`lean_axioms.py`，2026-12-11 实测）：真仓 55 个 `.lean`、562 条 theorem，
  `sorry`/`admit` 0、`axiom` 0、`native_decide` 20 对基线 20 ⇒ 绿；往任一文件加一行
  `by sorry` ⇒ rc1 并点名 `路径:行`（同一棵树 `lake build` 仍 rc0 —— 这条门补的正是编译管不到的那一面）。
  `native_decide` 多一处而不动基线 ⇒ 红；`--update` 不加 `--force` 拒绝抬基线，`--force` 才落盘。
- 证明域死条目（`lean_scope.py --verify`）：真仓 12 条 pattern 全命中 ⇒ rc0；把
  `scripts/wsp_lean_align.py` 这种不存在的路径塞回去 ⇒ `dead=…` 并 rc1。顺带修掉 `normalize()`
  里 `lstrip("./")` 会吃掉 `.github` 前缀的 bug（此前这类 pattern 看着命中，实际按 `github/…` 在匹配）。
- 未证明面单列：`.github/lean-pending.txt` 的 trit-wspace 路径不再进证明域，lean job 每轮打
  notice；改这些路径不再产生「跑了别的证明然后绿」的假读数。清单本身也有闸
  （`lean_scope.py --verify`）：文件缺失 / 一条 tracked 文件都不命中的死条目 / 与证明域重叠
  （同一路径既说已证又说没证）一律判红；改 pending 路径时 lean job 跑 `align`：
  `wsp_lean_align.py` + 只建 `WspVectors`，不跑证明，也不冒充绿。（门禁：`scripts/lean_scope.py`）
- **拆文件盲区**：清单命中的 Rust 文件若声明 `mod foo;`，`foo` 子模块也必须被 scope 或
  pending 命中；`repair.rs` 拆出的 `repair/**` 因此补进 pending，
  `zcheck` 拆出的子模块补进 scope。只跳过 `mod tests;`（测试不改变证明口径）。这条由
  `lean_scope.py --verify` 直接判，不依赖人工记得改清单。（门禁：`scripts/lean_scope.py`）

## 6. 未证栏

- 台账再生成已接进 `--apply`（`--refresh-ledgers`，默认关）：落地后跑 `module_budget.py --update` 与
  `test_surface.py --update`，任一红 ⇒ 按路径收走本命令写的基线再默认回滚。**真仓已量（A462）**：
  `module_budget --update` rc0、2020 文件、零 diff；`test_surface --update` rc0、只一处真变化
  （`crate/trit-data` 104→109，台账落后 5 条）。它不判红但会写脏工作区，而 `--apply` 是 ff、
  没有 commit 能带走 ⇒ 维持默认关；要用就在落地后由人单独 commit 那一条 delta。
- 依赖升级仍是全人审：`--deps-report` 只出 `cargo update --dry-run` 的读数（不落锁、不判红、
  `--offline`/无锁明说跳过）；真把锁升上去仍归人（CI 那侧由 `deps_lock` 门兜住不漂）。
  **真仓已量（A462）**：72 条待升、9.2 秒、跑前跑后 `git status` 逐字节一致 ⇒ 已改成**默认开**
  （`--no-deps-report` 关）；读数形状是逐条 `Updating <name> vX -> vY` 再收一句「…还有 N 条」。
- `trit-vcs` 侧已实现 ff-only 的 `branch update`（§3.1，`bfxh/trit-vcs#81`），主库侧**还没接**；
  更新来源仍是 `origin/<base>` 的 Git ref。发布链已补 `scripts/release_verify.py`：tag 签名走
  GitHub API 校验，`SHA256SUMS` 与发布文件逐字节对账，`release.yml` 发布前硬拦；但 `self_update`
  自身仍不校验 tag 签名或 release 产物（tag 签名归合并门那侧判，§4：默认报数，开了
  `required_signatures` 才硬拦）。
  required checks 被合并门管住了一半（§4：必需检查在场 + 审的 SHA 绑定），但那两条
  **只在经 `gitflow merge` 时生效**——在 GitHub 页面上手点合并、或直接 push main 都绕过它；
  **合进 main 的东西仍然会在下一次 `--check` 时被执行**（那时判定者就是当前树自己）。
  先审后落只堵住了「落地那一刻」的自判。
- 载荷的 `.cargo/config{,.toml}`：**审与落两侧都堵住了读取面，执行面只堵到编译门这一层**。副本里那份在跑门
  之前被摘掉；落地前比 blob，带执行/取源键就不落（§5）。`--allow-payload-build` 会在副本里跑
  `cargo check` —— 那一步**真会执行** build.rs 与载荷指定的 wrapper/runner，所以默认关、必须显式放行，
  且副本里的载荷配置在编译前同样被摘掉。没测到的是「编译门真会跑载荷指定的程序」：夹具只证明
  「配置被摘掉后编译照绿」，反过来（不摘就红）由变异门那条「编译门不摘载荷 cargo 配置」钉住。
  载荷里嵌套的 `.cargo/config.toml` 门读不到（cwd 在副本根），但会随落地进到你的树里 ⇒ 这条
  由落地前的 blob 比对拦住，符号链接形状读不懂也按最坏处理。另一处没堵：副本的**祖先目录**
  若有 `.cargo/config.toml`（TMPDIR 上头），门与编译门照样读得到，那是本机环境不是载荷 ——
  现在只**报数点名**、不拦；`--allow-payload-cargo-config` 落地后同理由用户自负。（门禁：`scripts/self_update.py`）
- 隔离副本里没有 `.git`：**已经撞上一次**——`privacy_scan.py` 裸跑要 `git ls-files` 取公开面，在无 `.git`
  的副本里实测 rc1（`privacy: 需要在 git 仓库里跑`）⇒ 它进的是豁免名单而不是审面。将来再接这类门时，
  要么先给副本补上最小 git 元数据，要么继续豁免；「门在 CI 里绿」不等于「门在审面里跑得动」。
- **审面对齐 CI 只对齐「workflow 字面点名」**：读的是 `.github/workflows/*.yml{,.yaml}` 里非整行注释行的
  `scripts/<name>.py`。三类东西不在读数面内：CI 动态枚举出来的（`mutation.yml` 按 diff 找带 `--self-test`
  的脚本，`self_update.py` 自己的基线自测就是这么跑的 ⇒ 它不在这份清单里）、路径写不全的（变量拼接、
  `tools/<name>.py` 这类非 `scripts/` 前缀）、只出现在整行注释里的。反过来，**行内** `#` 之后的引用会被算成
  点名 —— 方向是「多要求纳管」，不是「漏放行」。所以这道门拦的是「往 CI 加了一步却忘了改判定者」，
  拦不住「CI 换个写法跑同一道门」。真跑 16 / 点名 40 ⇒ 另 24 道门的读数仍只在 CI 那一侧。
  代价要说清：**一个提交同时加 CI 步骤和判定者名单**时，先审后落那一步用的是旧名单 ⇒ 这一轮更新判红
  （和预演那条「判定者自带旧基线」同源）；顺序是先落「只改名单」的提交，再落「加 CI 步骤」的提交。
- 台账面现在覆盖三本棘轮台账 + 两类追加型清单（`scripts/mutants/*.json`、`.agent/checks/registry.json`）。
  追加型按「被删条目是否还覆盖现存代码」判，删除本身是合法操作；**形状读不懂只报数不拦**
  （拦了判定者永远学不到新形状，脏树不能改判定者、改了又变成「本地领先」）。三本棘轮台账相反：
  形状读不懂按最坏处理，所以用 `caps` / `over_budget` 之外的私有形状写台账的树会被拦 ——
  换形状要同时改这一面，落地只能手工快进。
- 载荷编译门的覆盖面**仍不等于 CI**：`--payload-build` 现在分三档（`check` / `clippy` 带
  `-D warnings` / `nextest` 真跑载荷测试），把「只保证编得过」收窄了一大截；CI 那边还剩 doc test、
  按包开 feature 的构建（`trit-gpu`、`trit-parts-3d`、wasm target）没有对应档位。
  另外 `--check` 侧只在可快进时跑（已最新 / 本地领先时没有载荷可编）。
  `nextest` 这一档还多一层不确定：**它依赖跑判定者的机器装了 `cargo-nextest`**（CI runner 就没装）。
  断言按本机探测换形状，所以「没装」时这一档对载荷测试代码的覆盖面是**零** —— 那条探测本身也没有
  自己的变异（本轮扩到 74 条仍没有它），只被 if/else 两支断言的形状兜着。
- **单实例锁的「活着」判定是保守的**：Windows 上用 `OpenProcess` 探 pid —— 进程已经退出但还有句柄
  没关时会判成**活着**（实测：`Popen` 之后 `wait()` 但不关句柄，`_pid_alive` 仍为真）。
  那种形状下锁会一直拒绝，回执会点名 pid 与路径让人手工清；这是 fail-closed 的代价，不是漏判。
  跨机器的锁与读不懂的锁同样一律拒绝（判不出死活 ≠ 没有别的会话）。（门禁：`scripts/self_update.py`）
- **更新台账是新的信任面**：它落在仓库外、可被手工改写或删掉，判定从不读它（只做审计）；
  代价是 `--apply` 从此不是零写入（`--check` 仍是）。end 行写不进去只报不滚 —— 落地已经发生，
  不为记账回滚。
- **对齐预演练的是混合树**：`merge(本地, origin)` 里既有载荷也有你本地的提交，语义比纯载荷复杂；
  预演**不判红**（分叉照旧 rc1），不能替代「对齐之后重跑一遍门」。`merge-tree` 有冲突时不跑门
  —— 冲突树满树冲突标记，当门读数只会给出假红/假绿。合并树写进仓库外的临时对象库才保住了
  `--check` 的零写入（实测：带 `GIT_OBJECT_DIRECTORY` 时仓库 `count-objects` 25 → 25，
  不带则 36 → 37）。
- 自动回滚只在「本次更新自己判红」时触发；判红后留下的未跟踪文件不会被删（宁可留现场）。
- Lean 门的覆盖面只到 `.github/lean-scope.txt` 列出的路径：清单漏一行（新 crate / 新生成器）
  就会静默跳过——「读不到清单 ⇒ 全跑」有兜底，「清单少一条」仍然没有独立反证。
  `lean_scope.py --verify` 拦得住另一半：pattern 一条都命中不到 tracked 文件（拼错 / 目录搬走 /
  文件已删）判红，CI 每轮跑；未证明面清单也按同一套审（缺失 / 死条目 / 与证明域重叠）。
  它仍然拦不住「该加而没加」——加生成器时仍要同时加清单。
- **trit-wspace 只认领了一小块，别把整个 crate 当已验**：`src/trit.rs` 的三值权重语义
  （取反对合、整数读数、`ofInt` / `toInt` / `sign_of`）由 `lean/TritFormal/WspCore.lean` 覆盖，
  并由 `WspVectors.lean` 的 Rust 实跑向量 `decide` 对齐；`SetTrit` 组成的补丁事务由
  `WspPatch.lean` 覆盖（整批越界 ⇒ `none`，不存在半改状态）；撤销面由 `WspJournal.lean`
  覆盖（七种 `Edit` 变体：`SetTrit` / `SetBias` / `SetScale` / `NegateRow` / `SwapRows` /
  `SetTile` / `FillTile`）。`applyAllWJ` 正序记日志、`Journal::undo` 逆序写回，
  `applyAllWJ_revert` 证明一定逐位还原、`applyAllWJ_length` 证明日志条数等于编辑条数；
  逐点/`SetScale` 与块编辑存旧值，`NegateRow` 不存旧值、靠 `WspRow.negateRow_revert`
  的对合撤销；`SwapRows` 在基础层不存旧值、靠 `WspSwap.swapRows_revert` 的对合撤销，
  但该定理只到 `w` / `b` / `scales`，`bias_f32` 不在 `WspJournal` 的模型里；
  `SetBias` 在 Rust 的 `set_bias` 里会清空整层 `bias_f32`，`Undo::Bias` 现在存旧
  `bias_f32` 并在撤销时用 `restore_bias_f32` 写回，`tests/journal_bias_f32.rs` 钉住；
  Lean 侧由 `WF32Layer.setBias_revert` 覆盖单条完整层撤销。
  `SetTile` / `FillTile` 存矩形旧值表，靠 `WspTile.setTile_revert` / `fillTile_revert`
  与 `writePairs_restore` 整层还原。
  `SetScale` 把 f32 当 32-bit 位模式（`UInt32`）：`WspCore.setScale` 做定位写，
  `scaleBitsValid` 按符号位/指数位/非零精确判定有限正数，`setScale_revert` 写回旧位模式；
  不做 f32 算术。Rust 侧 `journalCases` / `netJournalCases` 真跑 apply→undo，生成器断言
  `net.layers()` 整层（含 `bias_f32` / `scales`）逐层相等；但 Lean 比对只有
  `w` / `b` / `scales` 三元组：`journalCases` 的 `afterS` / `revertS` 与
  `netJournalCases` 的逐层三元组把 scale 位模式纳入 Lean 比对，`bias_f32` 仍只由
  Rust 的 `assert_eq!(net.layers(), full)` 覆盖，不能算 Lean 已证。另有非法 scale 位模式
  （Inf/NaN）用例验证两边都拒绝。
  `WspPatchAll.lean` 把 `ops::validate_one` 对七种编辑的守卫转录成 `validateW`：
  `applyW_isSome_iff_validate` 证明单条成功 ⇔ 校验，`applyW_step` / `applyAllW_step`
  证明成功一步/一整批后行数、列数与良构性不变；`applyAllW_isSome_iff_forall_validate`
  进一步证明整批成功 ⇔ 每条都在原层上通过 `validateW`（对应 `Patch::validate` 的预校验），
  `validChain_iff_forall_validate` 把“按执行顺序校验”与整批预校验对齐。
  `WspNetEdit.lean` 再把 `Edit.layer` 纳入：`WNet` 是层列表，`WLayeredEdit` 带层号，
  `validateAt` 检查层存在且该层通过 `validateW`；`applyAt_isSome_iff_validateAt` 证明
  单条带层号编辑成功 ⇔ 校验，`applyAt_wf` / `applyAt_length` 保持整网良构与层数，
  `applyAllAt_isSome_iff_forall_validateAt` 证明整批跨层编辑成功 ⇔ 每条都在原网上通过
  `validateAt`（对应 `Patch::validate`）。`WspUsize.lean` 单独建模 64-bit `usize` 的
  `checkedAdd` / `checkedMul`、`tileFitsChecked`、`validateWChecked` 与带校验门的
  `applyWChecked`：`applyWChecked_isSome_iff_validateWChecked` 证明溢出输入在门口被拒，
  `validateWChecked_imp_validateW` / `applyW_isSome_of_validateWChecked` 证明 checked
  通过后旧 `applyW` 一定成功。`WspTileChecked.lean` 把 tile 分支的 apply 路径换成
  checked 版：`setTileChecked` / `fillTileChecked` 直接按
  `validateTileChecked` / `tileFitsChecked` 守卫执行，`applyWStrict` 在
  `.setTile` / `.fillTile` 分支走这两个定义（不是先过门再调旧 `WspTile`）；
  `applyWStrict_isSome_iff_validateWChecked` 证明成功 ⇔ checked 校验，
  `setTileChecked_eq_setTile` / `fillTileChecked_eq_fillTile` 证明通过时与旧
  `WTile.setTile` / `fillTile` 逐位相同，`applyWChecked_eq_applyWStrict` 进一步证明
  “门口校验 + 旧 apply”与 strict 路径在全部输入上行为相同。`WspNetEditChecked.lean`
  再把 checked 校验接到多层：`validateAtChecked` / `applyAtChecked` 的层内 apply 直接走
  `applyWStrict`（tile 分支即 `setTileChecked` / `fillTileChecked`），
  `applyAtChecked_isSome_iff_validateAtChecked`、`applyAtChecked_wf` /
  `applyAtChecked_length`，以及 `applyAllAtChecked_isSome_iff_forall_validateAtChecked`。
  `WspTileLoop.lean` 再把
  `Journal::undo` 的 tile 分支补上：Rust 是逐 trit `set_trit` 循环，Lean 侧
  `tileLoopPairs` 按行主序生成同一张 `(下标, 值)` 表，`tilePairs_eq_loop` 证明它与
  `tileIndices` 逐项一致，`setTileLoop_eq_setTileValues` / `fillTileLoop_eq_setTileValues`
  证明循环与块写逐位相同；`readTile_eq_flatMap` 同时把 Rust `snapshot` 的逐行读数纳入。
  因此 `edit.rs`（含 `edit/**`）从 `.github/lean-pending.txt` 搬进
  `.github/lean-scope.txt`：七种 `Edit` 的校验、应用、撤销与 tile 循环 ↔ 块写都有模型，
  不再只靠 apply 路径的 checked 门。整批事务的 `SetTrit` 版本另见 `WspPatch.lean`。行取反的原子语义由 `WspRow.lean` 覆盖（`negateFrom`
  逐元素取反、`negateFrom_double` 两次回原串、`negateRow_revert` 整行两次回原层）；
  行交换的原子语义由 `WspSwap.lean` 覆盖（`swapW` 对任意 payload 多态、`swapW_revert`
  两次回原串、`swapRowsAt_wf` 保持良构、`swapRows_revert` 回原层；`scales`
  也按行置换）。但 `swapRows_revert` 只覆盖 `w` / `b` / `scales`：`bias_f32` 不在
  `WLayer` 里。完整层由同文件的 `WF32Layer` 覆盖：`biasF32` 作为可选位模式列表，
  `swapAt` 把基础层与 `biasF32` 一起置换，`WF32Layer.swapAt_revert` / `swap_revert`
  才证明含 `bias_f32` 的完整层两次回原层；`swapBias_length` 同时保证附加偏置的
  行数不变。`swap_rows_f32_vector` 用 `decide` 对拍 `tests/swap_rows_f32.rs` 的
  `1.5 / 2.5` 与 `0.25 / -0.75` 四组位模式。没有 `WF32Layer` 的定理，不得把
  `swapRows_revert` 说成整层还原。
  块编辑的原子语义由 `WspTile.lean` 覆盖（矩形索引按行主序、
  `tileIndices_nodup` 保证无重复、`tileIndices_bound` 保证良构层内不越界、
  `setTile` / `fillTile` 的守卫显式检查非零行列/越界/`values` 长度）。多层撤销由
  `WspNetJournal.lean` 覆盖（`Edit.layer` 定位，`applyAllNJ` 的日志项带层号，跨层逆序写回
  一定还原整张层表，`netJournalCases` 用两层网络真跑并逐层比快照）。完整层多层日志另见
  同文件的 `WFLayers` / `applyAllNFJ`：日志项是 `(layer, WF32Back)`，`SetBias` 记旧
  `biasF32`，`SwapRows` 在目标层连 `biasF32` 一起换，`applyAllNFJ_revert` 证明整网逐层还原
  （含 `biasF32`）；`f32NetJournalCases` 真跑两层网络并逐层比完整快照。相邻层
  `rows = cols` 与 `sign(Σ w·x + b)` 逐层前向由 `WspNet.lean` 覆盖（含输入长度不对即
  `none`），两层网络的实跑输出与 Lean 重算比在同一张向量表里的 `netCases`；批量前向
  `forwardBatch` 与 `mapM id` 对齐（`forwardBatch_length` / `forwardBatch_eq_mapM`），
  生成器里断言 `Net::forward_batch` 与逐行 `forward` 的 collect 一致。
- **f32 口径写死（全层还原的边界）**：WSP 的 f32 分三层认领，定理必须点名自己落在哪层：（门禁：`scripts/lean_scope.py`）
  - **存储位模式（可证）**：`scales` 与 `bias_f32` 在 Lean 里是 `UInt32` 位模式，只做定位写
    与行置换，不做 f32 算术。`SwapRows` 必须同时置换 `w` / `b` / `scales` / `bias_f32`；
    只证 `w`/`b` 的对合**不算**整层还原。（门禁：`lean/TritFormal/WspJournal.lean`）
  - **符号行为（可证，但只到 `sign`）**：三值前向 `sign(Σ w·x + b)` 只用整数累加；`scales`
    只以正标量出现，正缩放不改符号；`bias_f32` 不进入符号判据。任何“行为不变”只在这个
    意义上成立。
  - **原始 f32 读数（未证，仍 pending）**：`Layer::raw` / `forward` 的 f32 累加、`scales`
    乘法、`bias_f32` 数值都未建模，`net.rs` 继续留在 `.github/lean-pending.txt`；不得用
    前两层的定理冒充第三层。（门禁：`scripts/lean_scope.py`）
  - **当前认领范围**：`edit.rs` 在 scope 里认领的是 `w` / `b` / `scales`。`bias_f32` 的
    Rust 撤销已补齐（`Undo::Bias` 存旧位模式，`restore_bias_f32` 写回），Lean 侧
    `WspJournal.lean` 的完整层批量日志已接上：`WF32Back` 区分普通记录、`SwapRows` 自逆记录
    与 `SetBias` 的旧 `biasF32`；`applyAllWFJ` 对七种 `WEdit` 统一记日志，
    `applyOneWF_undo` / `applyAllWFJ_revert` / `applyAllWFJ_length` 覆盖整层（含
    `bias_f32`）。`journal_setBias_f32_vector` 对拍 `tests/journal_bias_f32.rs`，
    `journal_swapRows_f32_vector` 对拍 `tests/swap_rows_f32.rs`。CI 侧由
    `examples/lean_vectors/f32_journal.rs` 真跑 `Patch::apply` / `Journal::undo` 生成
    `f32JournalCases`，`f32_journal_agree` 全量 `decide`，防止自带向量与 Rust 漂移。多层侧
    由 `WspNetJournal.lean` 的 `applyAllNFJ` / `applyAllNFJ_revert` 覆盖整网（日志项带层号，
    `SetBias` 保留旧 `biasF32`），`examples/lean_vectors/f32_net_journal.rs` 真跑两层
    `Patch::apply` / `Journal::undo` 生成 `f32NetJournalCases`，`f32_net_journal_agree`
    全量 `decide`。但 `applyAllWJ_revert` 仍是基础层 `WLayer` 的定理，
    `applyAllNJ` 也不含 `biasF32`，不得拿它们冒充完整层。
  `net.rs`（含 `net/**`）的 f32 读数/`scales` 乘法、`repair.rs`（含 `repair/**`）、
  `wsp2.rs` 仍在
  `.github/lean-pending.txt`，
  lean job 每轮打 notice；改它们会跑 WSP 向量对齐（窄门），但**对齐不是证明**。搬回证明域的
  前提是模型先覆盖对应语义，不是把路径写回清单。（门禁：`scripts/lean_scope.py`）
- **编辑面有穷举台账**：`crates/trit-wspace/tests/lean_coverage.rs` 对 `Edit` 做穷举 `match`，
  新增变体不归类就编译失败；当前七种变体全部 `Modeled`，未证集合为空。以后新增未证变体
  必须在 `.github/lean-pending.txt` 里逐名点名，集合变化测试也会红。防止“更新机制”悄悄
  长出新编辑而证明域不知情。（门禁：`scripts/lean_scope.py`）
- 完整性闸只判「有没有 sorry/axiom、native_decide 有没有变多」，不判定理**说的是不是** Rust 的语义；
  `native_decide` 的那 20 处仍然信任编译器（kernel 不检查），棘轮只保证它不再变多。

- 零写入自证是防御性断言：工具不写文件时它永远绿，没有独立反证（等价变异不登记）。
- 74 条里**只剩 1 条是崩溃判红**：`回执解码异常类型写错`（`except UnicodeDecodeError` 换成
  `LookupError`）——它证明守卫移除会炸，不证明有断言钉住。要钉住得让自测的 `run_main` 吞掉 `main()`
  里的在进程异常、折成 rc/回执，那会改掉全部条目共用的判定形状（崩溃这一类读数会整体消失）⇒ 改完必须
  全量复跑；本轮没动这条，仍按崩溃判红披露（CI 已把 74 条跑满：73 断言抓住 + 1 崩溃抓住、存活 0）。另一条 `更新台账不写` 已在 `bf824c81` 转成断言点名；它点名之后
  自测仍会在下一条取 `rows21()[-1]` 处停下（空台账本就没有行可读），门按第一条 `FAIL` 记账。（门禁：`scripts/mutation_check.py`）
