### Added（self_update 的单实例锁 / 更新台账 / 分叉对齐预演 / 编译门分级）

- 新增**单实例锁**（只有 `--apply` 抢）：锁文件落在仓库外的稳定根（`<系统盘>:\trit-audit`，`TRIT_AUDIT_ROOT` 可覆盖），文件名按仓库绝对路径取哈希，内容 `{pid, host, branch, started, token}`，`O_EXCL` 抢。别的会话还活着 ⇒ 拒绝落地、HEAD 一动不动并点名 pid / 分支 / 起始时间；pid 已死（残留锁）⇒ 接管并明说；锁读不懂或别的机器写的 ⇒ 判不出死活，按最坏处理拒绝并给路径。`--check` 只报数（「本轮读数可能与它交错」），不抢锁、不判红；用完只删自己 token 的那把锁。Windows 上「活着」判定是保守的：进程已退出但句柄没关时仍判活（fail-closed，回执让人手工清锁）。
- 新增**更新台账**（只有 `--apply` 写，`--no-history` 关）：同一稳定根下按仓库取名的 append-only JSONL。start 行在落地前写（时间 / 仓库 / 分支 / 这次带的放行旗标），end 行在收尾写（rc / relation / old→new / 落地后的 HEAD / 前 60 行回执）。start 行写不进去 ⇒ 不落地（这次更新会没记录，要落就显式 `--no-history`）；end 行写不进去只大声报，不为记账回滚。代价：`--apply` 从此不是零写入（`--check` 仍是），台账在仓库外可被手工改，判定从不读它。
- 新增**分叉时的对齐预演**（`--align-preview`，读数不是门）：`git merge-tree --write-tree` 无副作用算出 `merge(本地, origin)` 的结果树，物化成仓库外副本后跑同一套门（判定者仍是当前树的 `scripts/`），回执明说审的是「载荷＋本地提交」的混合树，并给「合并后门全绿 / 会红：<门名>」。有冲突 ⇒ 不跑门（冲突树满树冲突标记，当门读数只会假红假绿）；分叉照旧 rc1。为保住 `--check` 的零写入，合并树写进仓库外的临时对象库（`GIT_OBJECT_DIRECTORY` + alternates 指回仓库对象库；实测仓库 `count-objects` 25 → 25，不带则 36 → 37）。
- 编译门**分级**（`--payload-build check|clippy|nextest`，默认 `check`）：`clippy` 带 `-D warnings`，`nextest` **真跑载荷的测试代码**（执行面最大，只在显式点名时用），档位起不来算红，回执点名实际跑的命令，档位写错 ⇒ 用法错 rc2。
- 回执编码：python 门子进程另加 `PYTHONIOENCODING=utf-8`，判定者先按 utf-8 严格解、解不动再按本机首选编码回退 —— 判定用的仍是 rc，回执不再出现乱码行。
- 自测 148/148（新增 23 条：锁四种形状与 `--check` 只报数、台账 start / end / `--no-history` / start 写不进去、预演本地侧红 / 载荷侧红 / 冲突不跑门 / 全绿 / 仓库零写入、三档命令拼装与 clippy·nextest 真跑、编码两条）；变异门新增 19 条（合计 68 条），全量复跑 **68/68 抓住 —— 67 断言钉住 + 1 崩溃判红**（`回执解码异常类型写错`），0 存活、0 缺判决。其中 `python 门不带 PYTHONIOENCODING` 第一轮靠分片环境继承的 `PYTHONIOENCODING` 存活，摘掉后才被抓；`更新台账不写` 第一轮只炸在无守卫的 `rows21()` 上（崩溃判红），改成读空返回 `[]` 后由断言点名。
- 对齐 origin/main（60 个提交，与本分支改动零交集 ⇒ 无冲突）后的读数：`--check --offline` rc0、
  `cargo fmt --check` 62 个包全绿、六门全绿、自测 148/148、零写入逐字节一致。预演在对齐前报的三面红
  是**判定者自带旧基线**（先审后落故意用当前树的 `scripts/`，基线还停在 2020 文件）去审合并树的必然
  结果，基线随 main 进来后同一套门绿；main 新增的 `output_write_gate` 只扫 Rust 裸写，锁与台账那两处
  python 写盘不在它审面内。
- CI 反咬一口（已修）：`nextest` 档那条自测断言原本假设机器装了 `cargo-nextest`，GitHub runner 没装
  ⇒ 基线自测 147/148 判红 ⇒ `mutation (changed crates)` 拒给任何变异判决、`agent checks` 的
  C098 / C103 跟着红。断言改成按本机探测换形状（装了钉「真跑且绿」，没装钉「档位起不来按红且点名」），
  产品侧「档位起不来算红」的口径不动。两支都在本机验过：装着 `cargo-nextest` 跑 148/148；把 nextest
  所在的 `WinGet\Links` 摘出 PATH（探测 rc101、`cargo` 仍在）走 else 支再跑仍 148/148。
