### Changed（self_update 的审面与 CI 对齐：往 CI 加门不再被更新静默跳过）

- 新增**审面对齐 CI** 这道门（进审面，`--check` / `--apply` 两侧都跑）：从 `.github/workflows/*.yml{,.yaml}`
  的**非整行注释**读出「CI 字面点名跑过哪些 `scripts/*.py`」，逐个要求它要么在 `GATE_SCRIPTS`（判定者真跑）、
  要么在 `GATE_EXEMPT`（带理由的豁免）。两边都没纳管 ⇒ 判红并点名那道门；豁免写了名字不给理由 ⇒ 判红
  （豁免名单不能变成免检通道）；有 workflows 目录却一个 `scripts/*.py` 都读不出 ⇒ 判红（清单读不出 ≠ 这仓没门）；
  真的没有 workflows 目录 ⇒ 明说「跳过，不是绿」，既不判红也不装绿；豁免里 CI 已不再点名的条目算陈旧，只报数不拦。
- 加门的顺序由此固定：**先把脚本写进判定者的名单，再往 workflow 加那一步** —— 反过来的话更新会拒落
  （红项里直接把这句话打在点名后面）。同一个提交同时改两侧时，这一轮更新仍判红（先审后落用的是旧名单），
  与预演那条「判定者自带旧基线」同源。
- 审面从 6 道扩到 **16 道**（新增 `output_write_gate` / `ai_vendor_scan` / `tech_collide` / `readme_crates` /
  `publish_graph` / `alloc_guard` / `model_status` / `claims_evidence` / `secret_scan` / `ci_integrity`）。
  扩面的硬条件是「零参数就能跑、离线可跑、只读、在**没有 `.git`** 的隔离副本里也判得动」。
- **24 条豁免逐条写理由**，四类：CI 只跑它的 `--self-test`（工具自测不是判定门，13 条）；真跑会写盘或改仓
  （`release` / `snapshot` / `vendor` / `package_publishable`）；**会在被审树里执行载荷代码**
  （`lean_align` 零参数就 `cargo run -p trit-core --example lean_tables`、`verify` 要编译载荷）—— 这条就是
  「判定者不取载荷」的边界，要跑载荷只能走显式 `--allow-payload-build`；形状对不上审面（带参数、依赖仓外
  或本机工具链、一条变异就是几小时）。其中 `package_publishable.py` 是按用户要求点名豁免的：真跑
  `cargo package` 会产出 `.crate`（判定者写盘面）且单跑 80 秒，而其余 16 道审面门在无 `.git` 的副本里合计才 33 秒。
- 这轮唯一**实测撞上来**的硬条件是 `privacy_scan.py`：裸跑要 `.git`（`git ls-files` 取公开面），
  在无 `.git` 的隔离副本里 rc1「privacy: 需要在 git 仓库里跑」⇒ 进审面必假红，只能豁免。§6 那条
  「隔离副本里没有 `.git`」的口径从此有了具体实例。
- 真仓读数（判定者 = 当前树）：CI 字面点名 **40** 个 `scripts/*.py`，审面真跑 **16**、豁免 **24**，
  未纳管 0 / 空理由 0 / 陈旧 0；`run_gates` 一轮 **62 秒**、18 行回执全绿，末行
  `门 审面对齐 CI: 绿（CI 点名 40 个 scripts/*.py，审面真跑 16 个，豁免 24 个）`；16 道门在无 `.git`
  的 `git archive` 副本（37 MB）逐条计时合计 **32.8 秒**（最慢 `alloc_guard.py` 17.5 秒）。
- 自测 **156/156**（新增 8 条：CI 新门未纳管判红、workflow 注释行不算点名、清单读不出按红、豁免没理由判红、
  纳管且带理由判绿且陈旧只报数、无 workflows 的树明说跳过、接线（这条红要从 `run_gates` 出得来）、
  真仓口径 + `gates_for` 逐条对齐）；变异门登记表新增 6 条，68 → **74** 条。
