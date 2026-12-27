# 构建性能：实测、取舍与落地（2026-11-10）

> 口径：所有读数都是本机或 CI 上**实跑**出来的，命令随读数给出；论文/博客数字标来源并注明"未复现"。
> 本文回答一个问题：**编译时间还能压到多低，压在哪一层才有用。**

## 0. 一句话结论

本机的边际编译已经是"根代码级"（改一个 crate → `cargo check` **3.1s**、测试二进制 **5.4s**；
从零 `cargo check --workspace` **10.9s**，24 核 / NVMe）。真正的浪费不在本机，而在 CI：
**只改脚本的 PR 也在全量重编 Rust 代码**（Windows job 12 分钟里 10 分钟花在没变的 Rust 上）。
本次落地的是把这类改动从 cargo 矩阵里摘出去；本机加了 sccache，但它的收益有明确边界（见 §3）；
测试执行换 cargo-nextest（跨二进制并行，见 §8）。CI 的编译缓存主力仍是 `rust-cache` 的 target
目录缓存；sccache 在 2026-12-16 才把 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED` 真正接到 rustc 上
（此前从未生效的证据与更正见 §8；接线后的读数见 §8 补记）。
> 工具链版本切换不在本文的“性能回归”口径里：rustc 版本一变，target 指纹整体失效，首轮全量重编
> 是预期行为。更新节奏、复验门与临时固定版本的边界见 [RUST-UPDATES.md](RUST-UPDATES.md)。

## 1. 本机读数（24 核 Intel Ultra 7 270K Plus，NVMe SSD，rustc 1.99.0）

| 场景 | 命令 | 读数 |
|---|---|---|
| 从零全工作区检查（201 个编译单元） | `CARGO_INCREMENTAL=0 cargo check --workspace --locked`（空 target） | **10.9s** 墙钟 / 108.5s CPU 合计 |
| 改一个 crate 后增量检查 | 改动 `trit-core` 后 `cargo check -p trit-core` | **3.1s** |
| 改一个 crate 后测试二进制 | 同上后 `cargo test -p trit-core --lib --no-run` | **5.4s** |
| 从零全工作区构建（含 codegen+链接） | `CARGO_INCREMENTAL=0 cargo build --workspace --locked`（空 target） | **29.9s** |
| 同路径清空重建 + sccache 热缓存 | 同上（同 target 路径，先 `cargo clean`） | **21.3s（113 命中，-29%）** |
| 不同 target 目录 + sccache | 同上（换 target 目录） | **30s，0 命中** |

工作区规模：**37 个 crate、292 个锁定依赖包**。`cargo check --workspace` 的 201 个单元
在 24 核上被压进 11 秒，说明前端（parse/typecheck/borrow）已不是瓶颈；
再往下压的边际收益在**链接与重复编译**，不在"让 rustc 更快"。

## 2. 编译时间花在哪：分层看

1. **不重复编译**（缓存）：同一份代码第二次编 = 0。CI 已用 `Swatinem/rust-cache`；本机用 sccache（§3）。
2. **少编译**（作用域）：只编改动 crate 的反向依赖闭包（`scripts/ci_scope.py` 已做）。
   **本次补上的缺口**：改动集完全不含 Rust 面时，连闭包都不用算——直接跳过 cargo 矩阵（§4）。
3. **编得快**（并行/链接）：24 核 + dev 默认 `codegen-units=256` 已把前端并行拉满；
   Linux 自 Rust 1.90 起默认 `rust-lld`，链接这一层无需额外配置。
4. **测得快**（执行）：cargo-nextest 跨二进制并行（见 §8）。

## 3. sccache：能力边界比开关重要

本机已装 sccache 0.19.0，用户级配置：`rustc-wrapper = "sccache"`、缓存目录指向 SSD、
`SCCACHE_BASEDIRS` 归一化源码根。实测边界：

- **同一 target 路径**：清空后重建 29.9s → **21.3s**（113 命中）。对"删 target / 换 feature 重编"有效。
- **不同 target 路径（不同 worktree）**：**0 命中**。`--out-dir` 进入缓存键，
  `SCCACHE_BASEDIRS` 只归一化源码路径，救不了 target 目录名不同 ⇒ **25 个 worktree 互不共享**。
  共享 target 目录可以让命中成立，但会带来 cargo 锁竞争与指纹互相失效，不推荐。
- 结论：**sccache 的收益集中在"路径稳定"的场景**（本机同 worktree 重建、删 target 重编）；
  多 worktree 的快速切换靠的是增量编译（已默认开启）+ 24 核并行，而不是缓存。
  CI 表面上"每次同一路径"；2026-12-16 起 ci.yml 已接上 rustc 包装器与 GHA 后端（见 §8 补记），
  此前只装二进制、没接 rustc 的归因更正同样保留在 §8。
- **2026-11-29 本机复测**：`sccache --show-stats` 总命中率 **55.83%**（Rust **53.69%**、C/C++ 100%），
  缓存 **3.0 GiB / 上限 10 GiB**；非缓存原因里 `incremental` 360 次、`crate-type (bin)` 96 次。
  结论：日常 `dev` 仍应保留增量编译，不为追 sccache 命中率把它关掉；`lean`/CI 这种无增量场景才更适合吃 sccache。
- **同日 basedirs 补齐**：此前 `SCCACHE_BASEDIRS` 只列 target 根；现已加入主 worktree 与 8 个
  `trit-*` / `wt/verify-point-ops` 源码根，避免源码绝对路径不同导致跨 worktree 键不同。
  重启 sccache 后复测一次 `lean` 构建：38 个请求中 `multiple input files` 16、`incremental` 15、
  `crate-type (bin)` 4，仍全部不可缓存。结论：basedirs 只解决路径归一化，不能把不可缓存请求变可缓存；
  命中率仍由增量和 bin 主导，不再宣称扩展 basedirs 带来收益。

停用方法：删掉用户级 cargo 配置里 `[build] rustc-wrapper` 两行，或用
`RUSTC_WRAPPER=` 单次覆盖；没有其它副作用。

## 4. CI 实测拆解与本次改动

以 PR #238（只改脚本 + 变异登记表）的 Windows job 为例，12 分钟的总时长拆到 step：

| step | 耗时 | 说明 |
|---|---|---|
| Test | 240s | 全量 `cargo test --workspace` |
| Test (trit-gpu gpu feature, shader smoke) | **372s** | 编 wgpu/`gpu` feature + 1×1×1 冒烟 |
| Clippy | 41s | 全量 `--all-targets` |
| rust-cache 恢复 | 19s | 缓存命中后仍需恢复 |
| fmt / 其它 | < 10s | |

同一提交 ubuntu 3m40s、macOS 4m15s——**Windows 的 12 分钟里约 10 分钟是没必要的**：
PR 没碰任何 Rust 文件。落地改动（`.github/workflows/ci.yml`）：

- "Detect docs-only" 步骤扩展为 **"改动集不含 Rust 面"**（输出键名沿用 `only_docs`）：
  `docs/`、`*.md`、`scripts/`、`.github/`、`sweeps/`、`tests/`（仅夹具）、`other-languages/`、
  `benchmarks/`、`t3/` 全部命中时，跳过 fmt/clippy/test 及其 feature 变体。
- 安全性依据：主 workspace 只含 `crates/*`；`other-languages/`、`benchmarks/` 不是成员；
  `t3/` 是独立 workspace（`t3.yml` 自跑）；Rust 测试不读取 `scripts/` 下的任何文件
  （`trit-orch` 的对拍测试读的是仓内 JSON 夹具）。
- 门族 job（module budget / mutation / test surface / hazard / secret 等）不在这个 job 里，照常全跑。
- 预期：脚本类 PR 的 Windows job 12min → **约 1 分钟**（只剩检出、装 Rust、缓存与 fmt 判定以外的门）。

## 5. 未采纳及原因（都试过或查过，不是没想）

| 技术 | 结论 | 原因 |
|---|---|---|
| 精简 dev 调试信息（本仓 `line-tables-only`，依赖 `false`） | **已落地**（§10） | 11-11 只测了 GPU 冒烟那一步：`CARGO_PROFILE_DEV_DEBUG=0` **27.2s vs 27.5s**，那一步瓶颈是 wgpu 编译；11-15 按整个测试构建重测：测试二进制 75% 的字节是调试信息，体积减半、构建快约 35% |
| nightly `-Zthreads` / `-Zshare-generics` | 观望 | 外部实测约 22.7%（[Depot](https://depot.dev/blog/guide-to-faster-rust-builds-in-ci)，未复现）；要求 nightly，与本仓 stable/MSRV 口径冲突 |
| Cranelift 后端（dev 构建） | 未采纳 | 仍需 nightly 组件；外部报告在低层依赖上直接失败（同上来源） |
| mold（Linux 链接器） | 不需要 | Linux 自 Rust 1.90 起默认 `rust-lld`（[Rust 官方博客](https://blog.rust-lang.org/2025/09/01/rust-lld-on-1.90.0-stable/)），再换收益边际 |
| cargo-nextest（测试执行） | **已落地**（读数见 §8） | 跨二进制并行；本机热态 63.7s → 58.4s（2502 条测试，24 核） |
| CI 上的 sccache（GHA 后端） | **2026-12-16 已接线**（此前只装了二进制，见 §8） | 此前 workflow 没设 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`，sccache 不接管 rustc；现在两者写入 `GITHUB_ENV`，效果看真实 run 的 `sccache --show-stats`。CI 收益仍以 `rust-cache` + nextest 为主（§8） |
| 多 worktree 共享 target 目录 | 不推荐 | 锁竞争 + 指纹互相失效；实测跨目录 sccache 0 命中，共享目录也难两全 |

## 6. 复算命令

```bash
# 本机全工作区冷检查（换一个空 target 目录，去掉本机配置里的 target-dir 影响）
CARGO_INCREMENTAL=0 CARGO_TARGET_DIR=<空目录> cargo check --workspace --locked

# 边际循环
#  （改动任意 crate 后）
cargo check -p <crate>            # 期望 ~3s 级
cargo test -p <crate> --lib --no-run

# sccache 读数
sccache --show-stats | grep -E "Cache hits|misses"

# CI 各 step 耗时（把 <run-id> 换成任意一次 CI 运行）
gh api repos/bfxh/trit/actions/runs/<run-id>/jobs --jq '.jobs[] | {name, started_at, completed_at}'
```

## 7. 回收

- CI 作用域改动只影响 `if:` 条件，回滚 = 恢复那一行正则。
- 本机 sccache：删用户级 cargo 配置的 `[build]` 两行即可；缓存目录可直接删除（可重建）。

## 8. 测试执行：cargo-nextest（2026-11-11 落地）

- **本地（24 核，热态，2502 条测试 / 1 skipped）**：`cargo test --workspace --locked` **63.7s**，
  `cargo nextest run --workspace --locked` **58.4s**（其中执行 50.0s）——本机核心多，收益只有 ~8%；
  CI 的 4 核 runner 上跨二进制调度收益更大（见下）。
- **CI 首轮（缓存未命中，整仓冷编译）**：Windows job 727s → 700s、macOS 255s → 217s、Ubuntu 220s → 200s；
  其中 `Test` step 240s → 218s（另有独立 doctest step 7s，nextest 不跑 doctest，doctest 单列）。
- **CI 稳态（`rust-cache` 命中，同一提交重跑）**：Windows job **727s → 493s（-32%）**，其中 GPU 冒烟 372s → 219s、Test 240s → 167s；macOS 255s → 222s、Ubuntu 220s → 200s。
  说明：target 缓存要第二趟才热（首趟全编），这一趟的收益来自恢复 `rust-cache` + nextest 跨二进制并行。
- 成本：安装步骤 sccache 1s（装了但没接上 rustc，见下）、nextest 3s（`taiki-e/install-action`，版本钉死）。
- 口径：`cargo nextest run $SCOPE_ARGS --locked` 与 `cargo test $SCOPE_ARGS --locked --doc` 成对出现，
  少任何一条都算测试面缩水。

**归因更正（2026-11-15）**：上面首轮/稳态两处，连同本节原标题，原先写的是「sccache 冷缓存 /
sccache 命中」——错。CI 里的 sccache 从未生效，`rust-cache` 是唯一的编译缓存。证据：

- `git log -S "RUSTC_WRAPPER" -- .github/workflows/ci.yml` 与
  `git log -S "SCCACHE_GHA_ENABLED" -- .github/workflows/ci.yml` 两条都是空：这两个变量从没进过这个文件。
  `git log -S "sccache-action" -- .github/workflows/ci.yml` 只有一条：`05131a58`（#404）。
- #404 分支上的 ci.yml（`git show 0a8d2743:.github/workflows/ci.yml`）只有 `sccache-action` 一个安装
  步骤，没有任何一处把 sccache 设成 rustc 包装器；`sccache-action` 负责装二进制并导出 `SCCACHE_PATH`，
  不接管 cargo 调用。
- main 最近一次 CI（run 43591149930，Windows job 591s）的日志：`Compile requests 0`、`Cache hits 0`、
  `Cache location Local disk`（用 runner 本机盘，不是 GHA 后端）；同一 job 的 `rust-cache` 是
  `full match: true`。同一现象在 #502 的四个 job 上重复（§10）。
- 所以 727s → 493s 该记在「`rust-cache` 命中 + nextest」上，不是 sccache。这一对数字出自 #404 当时
  的运行，分支已随合并删除、CI run 只剩最后一次（那次改动集只有 `.github/`，被 `only_docs` 整段跳过、
  什么也没编），现在无法再从 CI 复算——本篇按「当时读数、机制可推、不再复算」处理，可复算的替代读数
  是 §10 第四轮。
- 要真接 sccache 是另一件事：workflow 需设 `RUSTC_WRAPPER` 与 `SCCACHE_GHA_ENABLED: true`，再接一轮
  实测。本 PR 不接，也不认领它过去的「收益」。

**接线补记（2026-12-16）**：`.github/workflows/ci.yml` 已补上接线——安装
`mozilla-actions/sccache-action`（版本钉 `v0.19.0`）后，把 `RUSTC_WRAPPER=sccache` 与
`SCCACHE_GHA_ENABLED=true` 写入 `$GITHUB_ENV`；`CARGO_INCREMENTAL=0` 已在 job env，满足 sccache
缓存条件。此前 `Compile requests 0` 的结论只描述接线前的状态，不再代表当前 workflow。
判断是否有效不能只看 `rust-cache` full match 的 run（没有编译请求时 sccache 自然是 0）：
要看冷缓存或缓存换代那一轮的 `--show-stats`（`Compile requests` / `Cache hits` / `Cache misses`
与 job 墙钟）。PR #1511 首轮 Windows job（`e52241a5`）虽换了 `rust-cache` 键，但旧缓存里的产物对新
profile 仍有效，整轮零条 `Compiling`，`--show-stats` 仍是 `Compile requests 0`，所以这一轮同样不算
实测。若命中率对墙钟没有正收益，就删回安装与接线两步，别留“看起来有缓存”的噪音。

**实测收口（2026-12-17）**：接线后抽查 2026-12-16 的 CI run（如 `49931339922`、`49931102915`），
每个 job 末尾 `Post sccache（GHA 后端）` 会自动打印 `--show-stats`：

| 平台 | 抽到的 job 结果 | 结论 |
|---|---|---|
| Ubuntu | 1788 个 compile requests 中 1703 个不可缓存（多输入文件 909、crate-type 668、bin 109 等）；可缓存的 85 个全部命中（另有 run 为 36 hit / 7 miss，miss 后有 7 次写入）；读取命中耗时约 20–57 s，无读写错误 | sccache 真实接管 rustc，命中缓存有效 |
| macOS | 1745 个请求中 1600 个不可缓存；可缓存的 145 个全部命中（另有 run 为 43 hit / 16 miss + 16 次写入）；无读写错误 | 同上 |
| Windows | 后续步骤 env 里没有 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`，`Compile requests 0`，缓存位置是 `Local disk` | 接线失效：该步默认 shell 是 pwsh，`$GITHUB_ENV` 未定义，变量没写进去 |

所以保留 sccache 与接线，并给「接入 sccache」步骤显式加 `shell: bash` 修好 Windows；
`rust-cache` 仍是主力（1700+/1745 的请求是 clippy / bin / 多输入文件等 sccache 不缓存的形态），
两者互补而不是替代。

修好后的 Windows 实测验证（run `49939341091`，在带 Rust 改动的分支上临时触发）：`接入 sccache` 之后的步骤 env 已同时出现 `RUSTC_WRAPPER: sccache` 与 `SCCACHE_GHA_ENABLED: true`；`Post sccache` 的缓存位置变为 `ghac`（不再是 `Local disk`）；冷缓存下 `Compile requests 2263` / `executed 531` / `misses 526` / `hits 0`，`Cache errors 0`。后续命中情况需在 Windows 连续运行同一构建后再抽样确认。

**热命中复核（2026-12-17）**：修好后 PR #1544（run `49953288538`）的 Windows job `153970225816` 再次运行同一构建，日志里 `RUSTC_WRAPPER: sccache`、`SCCACHE_GHA_ENABLED: true` 齐全；`Post sccache` 读数：`Compile requests 2269` / `executed 531` / `Cache hits 469`（C/C++ 1、Rust 468）/ `Cache misses 57`（均 Rust）/ `Cache hits rate 89.16%` / `Cache errors 0` / `Average cache read hit 0.066 s`，缓存位置 `ghac`。Windows 接线真实生效且热缓存命中率高，保留 sccache 配置。
但墙钟收益尚未被同作用域 A/B 证实：该 job 总耗时 845s，修复后的对照 job（run `49931339922` 的 Windows job `153895392294`）为 800s；step 时长 Clippy 71s→97s、nextest 570s→542s、GPU 检查/测试 4s→20s 与 9s→34s。runner 负载与改动作用域不同，总时长没有明显缩短，不能把命中率直接换算成墙钟收益；后续如需评估，应在同一提交、同一 scope 下对比开关 sccache 两轮。


## 9. worktree 的产物落盘：E: 策略自动传播（2026-11-14 落地）

§3 的遗留缺口：`target-dir` 指向产物盘 `cargo-target/...` 的本机覆盖文件只在主 worktree 手工放过
（`.git/info/exclude` 不入库），`git worktree add` 出来的每个 worktree 都没有它——构建产物
写回 D 盘直到写满（2026-11-14 实际发生：D 盘 100%，链接报 `No space left on device`）。

本次落地两层：

- **本机自动层**：`.git/hooks/trit-hooks.py`（post-checkout，不入库的本机资产）在
  checkout/worktree add 时幂等生成 `.cargo/config.toml`；条件：策略根（产物盘的
  `cargo-target/` 目录）存在 + 顶层有 `Cargo.toml` + 配置尚不存在。生成失败静默，钩子永不阻塞 checkout。
- **入库层**：`scripts/wt_target.py`（`--all` / `--status` / `--status --sizes` / `--orphans` / `--prune-orphans` / `--cache-report` / `--prune-caches` / `--self-test`）把同样的
  逻辑做成可复制、可审计的批量工具；`--status --sizes` 同时显示每个 worktree 的 target 体积和孤儿候选，
  `--orphans` 只报告没有同名 worktree、也没有同名代码检出的 `trit-*` target，`--prune-orphans` 才显式删除；
  `--cache-report` 报告 `.trit-cache`，`--prune-caches` 才显式 prune；
  `.gitignore` 收 `.cargo/config.toml`；`AGENTS.md` 工程口径加一行指引。新 clone 没有本机钩子时用它补齐。

仍然每 worktree 独立 target 目录，不共享（§3：共享 = cargo 锁竞争 + 指纹互相失效）；
`SCCACHE_BASEDIRS` 已含产物盘策略根和 9 个 worktree 源码根，跨目录重建有 sccache 兜底；实测仍受不可缓存请求限制（§3）。

### 9.1 可选内存 target 档（2026-12-16 落地）

默认关闭。仅显式 `TRIT_RAM_TARGET=1` + `TRIT_RAM_ROOT=<已挂载内存盘目录>` 时启用；
`scripts/wt_target.py` 只认已有挂载点，不挂载、不安装驱动。启用前依次检查：根目录存在且可写、
可用物理内存 ≥ `TRIT_RAM_MIN_FREE_GB`（默认 8）——任一不满足自动退回 `TRIT_RAM_FALLBACK_ROOT`
（默认 D 盘 `cargo-target` 目录，写模式会按需建目录）。`--status` 会打印 `mode`/`reason`
（`ram` / `disk` / `disk-fallback:low-memory` 等）。只把 `target/` 放内存：源码、`out/` 与
`.trit-cache` 留在磁盘；热构建产物不压缩（解压拖慢链接），冷层压缩沿用 `.trit-cache` 的 gzip
与 sccache 的 zstd。已存在的生成配置（含 `generated by scripts/wt_target.py`）随策略根幂等重写，
手工配置不覆盖；多 worktree 各用 `<RAM_ROOT>/<树名>`，并行实验会成倍占内存，所以默认关。
自测 `python scripts/wt_target.py --self-test` 覆盖默认关、内存阈值、缺根/不可写/读不到内存的
fallback 以及生成配置换根重写（42 条）。

**等内存到位后的手动准备（Windows，可选，不自动装驱动）**：

- 建议可用物理内存 16 GiB 以上再开；`python scripts/repo_doctor.py --build` 会直接打印当前可用内存、
  阈值、`mode`/`reason`、target 剩余空间与 nextest/sccache 是否可用。
- 用 ImDisk Toolkit / OSFMount 手工建一个仅驻留内存的盘并挂载到固定盘符（4–8 GiB 起步，只给
  `target/` 用；重启自动清空，不占 SSD，也正好让实验分支互不污染）。脚本不安装驱动、不挂载盘。
- PowerShell 只在当前会话临时启用（默认仍关闭）：
  `$env:TRIT_RAM_TARGET = "1"`、`$env:TRIT_RAM_ROOT = "<已挂载内存盘目录>"`，再跑
  `python scripts/wt_target.py --status`；看到 `mode=ram reason=ok` 才算生效，否则按 `reason`
  自动退回磁盘（如 `disk-fallback:low-memory`）。
- 只把热 `target/` 放内存：源码、`out/` 与 `.trit-cache` 留磁盘；多实验并行时每个 worktree 各占
  一份内存，先算总量再开。`--status` 在内存不足时继续如实报退回磁盘，不会强行写内存盘。

## 10. 构建瘦身：收窄补缺口、GPU 冒烟并行、调试信息减重（2026-11-15 落地）

**收窄补缺口（`scripts/ci_scope.py`）**：`scripts/**` 原先在「归不到 crate ⇒ 全量」名单里，
可它不参与 Rust 编译（§4 已据此把纯脚本 PR 整个跳过）。抽样 40 个已合并 PR：36 个走了全量，
其中 32 个只是因为顺手改了 `scripts/` 下的台账（基线 / 登记表）。改为 `NEUTRAL_DIRS` 略过后，
同一样本全量 36 → **4**，按 crate 收窄 30 个，整段跳过 Rust 矩阵 6 个；剩下 4 个
（`Cargo.lock`、`.gitignore`、workflow、闭包 38/45）都该全量。前提由代码守：`rust_reads`
扫每个成员的 `*.rs` 与 `Cargo.toml`，一旦出现对 `scripts/` 的引用（注释除外），这次运行就把它
踢出中性集、退回全量，并在日志里点名文件:行号。MSRV job 用同一把尺子收窄（之前每个 PR
都全量 build + test）。

**GPU 冒烟后台化（`.github/workflows/ci.yml`）**：1×1×1 冒烟在 Windows WARP 上是纯运行时间
（抽样 PR 263s，是该 job 516s 里最长的一段），和 nextest/doctest/clippy 互不依赖。改成两步：
Clippy 之后当场 `--no-run` 编好（编译错误当场判红），用例放后台跑；job 末尾「— wait」打印完整
日志、按退出码判红（后台进程失踪靠 20 分钟超时判红）。fmt/clippy 的快速失败不受影响。
引入它的 PR（#502）在 CI 上跑了三轮，三轮都是整仓冷编译（`rust-cache` 换代前恢复的是作废的
旧缓存，见下文「调试信息减重」）。冒烟在关键路径上只剩「— start」+「— wait」：97s / 50s / 137s
（原来串行 272–375s）。Windows job 528s / 436s / 689s，main 最近 6 次合并后全量 583–751s（常态
约 600s）；同一 job 三轮之间差 250s，冷编译下整 job 的快慢判不了。ubuntu / MSRV / macOS 同理
（274/214/306s、266/157/248s、350/341/329s，main 为 177–222s、164–251s、185–310s）。

**第四轮（暖缓存，run 43632123371，head `bd1dc0a4`，同一提交）**：前三轮恢复的都是换键前的旧键
（`v0-rust-check-Windows_NT-…`），full match 但产物作废，所以三轮都是整仓冷编译。第四轮恢复的是
带根 `Cargo.toml` 哈希的新键（`v0-rust-ed26d419…-check-Windows_NT-…`，`full match: true`），产物
有效；四个 job 的 `rust-cache` 全部 `full match: true`，sccache 仍 `Compile requests 0`：

| job | 第四轮（暖缓存） | main 暖缓存基线 |
|---|---|---|
| fmt + clippy + test (windows-latest) | **446s**（19:35:43→19:43:09） | 583–751s（常态约 600s） |
| fmt + clippy + test (ubuntu-latest) | **157s** | 177–222s |
| fmt + clippy + test (macos-latest) | **190s** | 185–310s |
| MSRV (1.88) | **171s** | 164–251s |

（上表是第四轮的历史读数；第五轮因 `rusqlite 0.41` 需要 rustc 1.89，MSRV 上调到
1.89；2026-12-27 起 MSRV 随 stable 升到 1.101，当前 CI job 名为 `MSRV (1.101)`。）

Windows 上冒烟在关键路径上只剩「— start」**14s**（19:37:09→19:37:23）和「— wait」**109s**
（19:41:12→19:43:01）。口径：同一提交、`rust-cache` full match、且是冷编译三轮之外的第四轮——只有
这一轮能和 main 的暖缓存基线比；前三轮的 job 耗时（528/436/689s）不能，原因见上。复算：`gh api
repos/bfxh/trit/actions/jobs/<job-id> --jq '.steps[] | {name, started_at, completed_at}'` 拿 step
级起止；是否 full match 看该 job 日志里 rust-cache 步骤的 `Restored from cache key "…" full match:
true`。

顺手修复：全量兜底分支漏设 `needs_build_gpu`（#376 引入），push main 时 trit-build 的
GPU 测试与 clippy 一直被跳过；现在补上（只会多跑）。

**调试信息减重（根 `Cargo.toml`）**：`[profile.dev] debug = "line-tables-only"`，
`[profile.dev.package."*"] debug = false`，test profile 继承 dev。panic 回溯仍有本仓文件:行号；
debug-assertions / overflow-checks / opt-level 不变——测什么、怎么判都没变，只是不再生成没人读的
完整调试信息。本机实测（x86_64-pc-windows-gnu，调试信息是嵌在二进制里的 DWARF，与 Linux 同形态；
`cargo test -p trit-wspace --no-run --locked`，空 target 目录，不经 sccache，调换顺序复测一轮）：

| 指标 | 改前 | 改后 |
|---|---|---|
| target 目录 | 4362 MB | 2184 MB（−50%） |
| 测试二进制（58 个）合计 | 2227 MB | 1094 MB（−51%） |
| 其中调试信息段 | 1675 MB（75%） | 579 MB（−65%） |
| 墙钟（两轮） | 40.3s / 38.2s | 25.9s / 25.5s（约 −35%） |

§5 那次 27.2s vs 27.5s 测的是 GPU 冒烟那一步（瓶颈在 wgpu 编译）；测试构建要链接几十个
测试二进制，调试信息的生成、搬运和写盘才是大头。CI 上链接同样变轻，`rust-cache` 要存取的
依赖产物也变小。要单步调试时本地临时把 `debug` 调回 `true`（本地临时改动，提交前还原）。

改 profile 同步换代 CI 缓存：`rust-cache` 的键只哈希依赖（`Cargo.lock` 与各清单的依赖段），
不含 `[profile]`。#502 的前三轮 CI 都 full match 恢复了 main 的旧缓存（main 最近一次 push 也是
同一把键），产物在新 profile 下全部作废、整仓重编，随后又因「键已存在」不保存——合并后 main
也会一直这样。现在 ci.yml / mutation.yml 的 `rust-cache` 都带 `key: ${{ hashFiles('Cargo.toml') }}`，
根清单一改就换代（改依赖时 `Cargo.lock` 本来就会换键）。另：CI 里的 sccache 从来没生效过——
各 job 日志 `Compile requests 0`、缓存位置是本地盘（不是 GHA 后端）：`sccache-action` 只装二进制，
workflow 没设 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`。核实结论（`git log -S` 逐条查过）：
`RUSTC_WRAPPER` 与 `SCCACHE_GHA_ENABLED` 在 `.github/workflows/ci.yml` 的历史里都是空，两个变量
从没进过这个文件；`sccache-action` 只在 #404（`05131a58`）引入过一次，且当时就没有配包装器。
所以 §8 里把收益记在 sccache 头上是错的，详见那一节的「归因更正」。接上它是另一件事：
2026-12-16 起 `ci.yml` 已补 `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED` 接线，当前状态与读数口径见 §8「接线补记」。

**防复发（`scripts/worktree_guard.py` + `scripts/gitflow.py`）**：回收规则早在 AGENTS.md 里，
仍攒下 33 个已合 PR 的工作树——没人跑，也不删外置 target。现在 `--apply` 连带删除该树
`策略根/<树名>` 的外置 target（只删绝对路径、树外、同名、没有别的工作树指向的那份；策略根
本身名字对不上，永远不删）；当前工作树按 `git rev-parse --show-toplevel` 保护，主工作树显式保护；
`gitflow.py worktree add` 新建前自动跑一次（尽力而为，`TRIT_NO_AUTO_RECLAIM=1` 关闭）；自测接进
CI 的 recovery job。仓库设置已开「合并后自动删除远端分支」。

**回滚**：每一项都是独立的一处——`NEUTRAL_DIRS` 置空、ci.yml 两步并回一步、删掉 `Cargo.toml`
末尾两段 profile、设 `TRIT_NO_AUTO_RECLAIM=1`。

### 10.1 SAT 可选、最小 `clap` + `lean` 构建档（2026-11-29 落地）

`trit-circuit` 把 ATPG/bridge/X-pessimism 收进 `sat` feature。工作区依赖默认关闭该 feature，`trit-build` 直接继承；`sansheng`、`trit-cli`、`trit-wasm` 这些 SAT 消费者显式开启 `sat`。关 SAT 后 `trit-circuit` 依赖树 **53 → 20** 个包（含根包）。`trit-build` 的 `clap` 再改成 `std / derive / help / usage / error-context / suggestions` 最小集，去掉彩色终端链，依赖树 **50 → 39** 个包；`varisat` 与 `anstream` 都不再进图。

根 `Cargo.toml` 增加 `[profile.lean]`（继承 dev，`incremental = false`、`debug = false`）。隔离 target 干净构建 `trit-build` 的单包口径：

| 档位 | target 体积 | 备注 |
|---|---|---|
| `dev`（无 SAT + 最小 clap） | 211.8 MiB | 保留增量、本仓行号表 |
| `lean`（无 SAT + 最小 clap） | 114.9 MiB | 无增量、无本仓 debug |
| 改造前 `dev` 记录 | 327.8 MiB | 上一轮同口径，只作参考 |

用法：`cargo build --profile lean -p trit-build`。全工作区主 target 当前约 2.0 GiB（清理 `trit-build` 旧产物后复测）；`lean` 档不生成增量目录。过期根 `target` 963.7 MiB、孤儿 外部 clone 的同名 target 31.2 GB 已删，该盘余量从 0 回到 78.2 GiB。完整说明与测试读数见 `docs/reference/TERNARY-TOOLCHAIN.md` §14.1。

孤儿 target 现在由 `python scripts/wt_target.py --orphans` 只报告，`--prune-orphans` 才显式删除；判定要求既没有同名 worktree、也没有同名代码检出（防止把 外部 clone 这类外部 clone 的 target 误删）。2026-11-29 实测该目录对应仍有一个外部 clone 和正在合并 PR 的进程，因此保留未动。

缓存维护新增显式入口：`--no-cache` 一次性构建不写 `.trit-cache`；`--cache top --cache-top N` 按 `stored` 字节列出最大 blob；`--cache-prune-after` 在构建成功后按 `--cache-keep` 顺手 prune；`--cache-max-bytes M` 再按“最新清单优先 + 唯一 blob 存储字节”压到预算内。默认行为不变，只有显式传参才生效。

`--verify-c` 和 `--verify-hdl` 都不再进缓存键：同一产物命中后只补跑这次请求的验证，并把 `verified` 写回 `build.json` / manifest。C 对拍写回 `verified.c`；HDL 从 `truth.tritbin` 重建 `design_tb.v` / `expected.mem` 后跑 iverilog，写回 `verified.hdl`。`--verify-hdl` 与 `--emit-verilog` 共用 `design.v` 的缓存键，tb/mem 不再分裂产物缓存。

`wt_target.py` 增加 `.trit-cache` 巡检：`--status --sizes --cache-report` 报告目录、manifest 数和体积；`--prune-caches --cache-keep N [--cache-max-bytes M]` 显式调用 `trit-build --cache prune`，不删任何东西除非显式加 `--prune-caches`。公共 CI 不持久化 `out/`，所以 CI 不跑真实 prune；`.github/workflows/ci.yml` 新增无条件的 `wt_target --self-test` 门，覆盖 prune 参数拼装、每个缓存目录调用一次和缺 `trit-build` 失败分支，脚本单独改动也能被拦住。跨 job 保留产物的流水线可在构建命令后加 `--cache-prune-after --cache-keep N`，或单独跑 `--cache prune` / `wt_target` 巡检。

2026-11-29 测试补强：`trit-build` 从 191 增到 **227 passed / 1 ignored**，新增 36 个测试；其中 54 组随机表达式在 kleene/lukasiewicz/bochvar 上用独立 `trit_eval` oracle 逐行对拍，另有缓存多清单/预算/损坏恢复、CLI 契约和 `wt_target` 27/27 自测。

### 10.2 可选 `dist-min` 体积档与依赖重复审计（2026-12-16 落地）

`[profile.dist]` 已删符号 + thin LTO + 单 CGU；想再压体积时可用单独档
`[profile.dist-min]`（继承 dist，`panic = "abort"`），默认 `dist` / `release` / `dev` 全部不变。
本机 x86_64-pc-windows-gnu 干净 target 实测 `cargo build --profile dist --locked -p trit-cli --bin trit`
的 `trit.exe`：**4,171,264 → 3,526,144 字节（-15.5%）**，墙钟 54.8s → 68.3s（需显式选档，发布默认仍用 `dist`）。

代价是改 panic 语义：panic 不 unwind，`Drop` 不运行、`catch_unwind` 抓不住；依赖 panic 恢复或析构清理的
服务不适合用这个档。依赖侧审计（`cargo tree -p trit-cli -d --locked`）：当前重复版本主要来自旧版 `varisat 0.2.2`
带的 `itoa 0.4.8`、`syn 1.0.109/2.0.119`（主干其余路径用 `itoa 1.0`、`syn 3.0`）；它们都由可选
`trit-circuit/sat` 链路引入，直接删/换 SAT 求解器风险大于收益，因此本次只记录不动依赖图。

### 10.3 发版二进制体积门（2026-12-17 落地）

`release.yml` 的三平台 `dist` 构建在打包后运行 `scripts/release_size.py check`：读取
`scripts/release_size_baseline.json`，比较未压缩二进制（`binary_bytes`）与压缩归档
（`archive_bytes`）：二进制超基线即判失败；归档超基线先告警，超出 4 KiB 压缩/元数据抖动
容差才判失败。构建耗时（`build_seconds`）与体积一起写进
`artifacts/release-size-<asset>.json` 并作为 artifact 保留 7 天，超过基线 1.5 倍只告警，
避免 runner 抖动误判。user-facing Release 仍只收 `trit-*` 归档，体积报告不对外发布。

基线是三平台 `dist` 实测值（2026-12-16 workflow_dispatch）：

| 平台 | 二进制（未压缩） | 归档（压缩后） | 构建耗时 |
|---|---:|---:|---:|
| `x86_64-unknown-linux-gnu` | 4,344,456 B | 1,853,263 B | 55 s |
| `x86_64-pc-windows-msvc` | 4,977,664 B | 1,899,344 B | 118 s |
| `aarch64-apple-darwin` | 3,540,832 B | 1,627,565 B | 115 s |

有意增大产物时用 `python scripts/release_size.py record ...`
更新对应平台，改动会出现在 PR diff。`release_size.py --self-test` 与 `validate` 同时在
CI 的 release-preflight job 和 `release.yml` 的 guard 运行（门禁：`scripts/release_size.py`）。
`check` 即使判失败也会写 `--out`，可直接从 artifact 看实际体积与差额。

### 10.4 链接器裁剪与 fat LTO 实验（2026-12-17，仅记录不改默认档）

目标是在不改运行语义、不改默认 `dist` 的前提下，实测链接器参数与 LTO 档位还能不能继续缩小
`trit`。全部变体都能正常输出版本（`trit 0.12.0`）；本机还跑了 `cargo test -p trit-cli --locked`
全部通过。CI 数字来自临时 workflow 的冷构建，未叠加 `release.yml` 的路径重映射，绝对值和 §10.3
差几百字节，只看同批相对差与耗时：

| 平台 / 环境 | 变体 | 二进制 | 相对 `dist` | 构建耗时 |
|---|---|---:|---:|---:|
| 本机 `x86_64-pc-windows-gnu`（rustc 1.100.1） | `dist` 基线 | 4,171,264 B | — | 56.1 s（删 exe 重链 0.8–1 s） |
| 同上 | `rust-lld`（`-C link-arg=-fuse-ld=lld`） | 4,174,336 B | +3,072 B（+0.07%） | 70.0 s（重链 0.98 s） |
| 同上 | `dist-fat`（`inherits = "dist"; lto = "fat"`） | 3,986,432 B | −184,832 B（−4.43%） | 75.9 s |
| CI `x86_64-unknown-linux-gnu` | `dist` 基线 | 4,345,224 B | — | 69 s |
| 同上 | `dist-fat` | 4,135,512 B | −209,712 B（−4.83%） | 66 s |
| CI `x86_64-pc-windows-msvc` | `dist` 基线 | 4,979,200 B | — | 119 s |
| 同上 | `/OPT:REF /OPT:ICF` | 4,979,200 B | 0 B（0%） | 130 s |
| CI `aarch64-apple-darwin` | `dist` 基线 | 3,540,832 B | — | 91 s |
| 同上 | `-dead_strip` | 3,540,832 B | 0 B（0%） | 100 s |

结论：

- **链接器裁剪项没有额外收益**：Linux 的 rustc 默认链接参数已带 `-Wl,--gc-sections`
  （`rustc --print link-args --target x86_64-unknown-linux-gnu` 可复核；实验里再传裸
  `-C link-arg=--gc-sections` 会被 cc 当成驱动参数拒绝，属于写法错误而非收益失败）；MSVC 的
  `/OPT:REF /OPT:ICF` 与 macOS 的 `-dead_strip` 加上后字节数完全不变，说明默认流程已启用等价裁剪。
  Windows GNU 换 rust-lld 反而略大且构建更慢，不采用。
- **fat LTO 有稳定但有限的体积收益**：Windows GNU 与 Linux 都约 −4.4%～−4.8%（185～210 KB），
  不改变运行语义，但发布构建更吃内存/链接时间（本机 Windows GNU 构建 56→76 s；CI 耗时受 runner
  波动影响，Linux 两档 69 s / 66 s 不能当成变快）。收益不足以新增一个需要长期维护的可选档，
  本次只记录、不改 `Cargo.toml` 与默认 `dist`；需要极限体积时已有带语义代价的 `dist-min`（§10.2）。

## 11. Verilog 真值表：逐行标量 → 64 行位并行（2026-12-10 落地）

**现象**：同一个 3ⁿ 真值表，`.tri` 表达式链路 12 变量 / 531,441 行只要 **0.07s**；
Verilog 网表链路 8 输入 / 256 门要 **4.97s**，10 输入 / 256 门 **45.38s**，
按 `3^n × 门数` 外推 12 输入要 **3–4 分钟**。门数再大就是"卡爆"。

**根因**（不是"三值运算慢"，是三笔重复账）：

1. `trit-build::verilog::load` 对每一行调用一次 `propagate`，于是
   `validate + is_acyclic + topological_order` 被重跑 `3^n` 次；
2. 旧的 `topological_order` 实现是 `while` 里对全部未排序门反复 `order.contains(i)`，
   n 个门就是 O(n²) 串比较；
3. `propagate` 每行都建 `BTreeMap<String, Ternary>` 信号表和每门一个
   `BTreeSet<String>` origins——行数一上去，分配与字符串比较成为主成本。

**改法**：

- `trit-circuit` 新增 `simulate_output` / `simulate_outputs`：一次 `validate` + 一次
  Kahn 拓扑排序，把网表编译成"下标 + 9 项 LUT"；仿真按 **64 行一块**，每个信号
  压成 `pos` / `neg` 两根 `u64` 位平面。内存只跟信号数有关
  （`16 B × 信号数`），不跟行数有关；12 输入 / 5,000 门峰值 **20 MB**。
- `topological_order` 改成 Kahn：名字只在建图时查一次，之后全按下标走，O(n + e)。
- `trit-build::verilog::load` 改用位并行表；`cross_check` 的表达式侧也改用
  `bitplan::table`，不再逐行建 `Assignment` 标量求值。
- 行序与 `bitplan` 保持同一口径：code 以 3 为基，第一个主输入最低位，
  0 / 1 / 2 = False / Unknown / True。

**读数**（2 核 Linux VM / 3 GB，release；`--force --no-cache`；改后为 5 轮中位，改前为单次）：

| 场景 | 改前 | 改后 | 倍数 |
|---|---|---|---|
| 8 输入 / 256 门 | 4.97s | **0.011s** | 452× |
| 10 输入 / 256 门 | 45.38s | **0.017s** | 2,669× |
| 12 输入 / 128 门 | 未跑完（外推 3–4 分钟） | **0.061s** | — |
| 12 输入 / 2,000 门 | 不可行（`3^n × 门数`） | **0.176s** | — |
| 12 输入 / 5,000 门 | 不可行 | **0.439s** | — |

- 正确性：8 输入 / 256 门的 `truth.tritbin` SHA-256 与改前逐字节相同
  （`164f1a1b3b7c61fc`）；`trit-circuit` 新增测试对 1–5 输入、多组门链、三种语义
  逐行对拍 `propagate`；`trit-build` 全量测试通过。
- 复算：`cargo test --release -p trit-build --test build_lower -- --ignored --nocapture bench_verilog_table`
  打印 12 输入 / 256 门墙钟；手工口径见本节表格上方命令。

**边界与负结果（不能顺手说成"全都快了"）**：

- 位并行只覆盖"完整 3ⁿ 表"，构建上限仍是 12 变量；`MAX_BUILD_VARS` 没有放宽。
- `trit-circuit::analyze` 与 `detect_faults` 已在 #1210 改为位并行输出域枚举；
  10 输入上限不变；故障注入的 `2^n × 故障数` 已在 §12 换成"块外层 + 扇出锥"，
  但深链形状（每道门都通向主输出）只有约 1.8×。
- `--verify-hdl` 的 iverilog 真仿真是外部事件驱动仿真，531,441 行全量仍慢
  （release 8.06s）；新增 `TRIT_HDL_SAMPLE=N` 抽样，N=256 时 **0.286s（约 28×）**，
  但默认仍是全量，抽样不能替代全量验证。
- 以上读数来自 2 核 VM，不能直接外推到 24 核主机；位并行倍数主要来自去掉
  `3^n` 次重复校验/排序与字符串分配，属于算法级；HDL 抽样倍数来自少跑行数，
  不是同一类加速。

## 12. 故障注入：整表重算 → 块外层 + 扇出锥（2026-12-10 落地）

**现象**：`analyze` 的输出域枚举已经位并行（#1210），但 stuck-at 判定还是
"引脚 × 极性 × 每个 64 行块"各重算一遍整张网表：`2 × 引脚数 × 块数` 次完整仿真，
每个块还要重新铺一遍输入平面。10 输入 / 3000 门的随机网表 `analyze_faults` 要 3.05s，
分层网表 3.95s，其中绝大多数时间花在跟故障无关的扇出锥外。

**改法**（`crates/trit-circuit/src/circuit/sim/table/fault.rs`，从 `analysis.rs` 拆出——
那边已顶到模块预算的 180 行）：

- **块外层**：一个块只铺一次输入、只算一次基线，整份平面留作回滚底；
  故障循环放到块内，`witness` 仍按 mask 升序取第一个，判定口径不变。
- **锥重算**：反向拓扑序给每个门建一张扇出锥位集（`gates × ceil(gates/64)` 个 u64，
  超过 64 MiB 自动退回"从故障门重算到结尾"的粗档）。故障只重算锥里的门，
  锥外门保持基线值；重算过的信号记在 `dirty` 里，下一故障前逐槽回滚。
- **死逻辑**：不通向任何主输出的门，锥就是它自己——它的输出仍要算（决定
  `redundant_inputs`），但不必再算它下游的整条链。
- `same_gate`（两极是否在本门输出上同形）与冗余判定照旧；`witness`、`reason`
  的取值与旧实现逐位一致。

**读数**（本机 24 核 Windows，release，10 输入，`analyze_faults` 单跑，
`cargo run --release -p trit-circuit --example fault_bench`）：

| 形状 | 门数 | 改前 | 改后 | 倍数 |
|---|---|---|---|---|
| 链（每门吃上一门） | 1,001 | 0.435s | **0.194s** | 2.2× |
| 链 | 3,001 | 3.537s | **2.020s** | 1.8× |
| 随机扇入 | 1,001 | 0.291s | **0.005s** | 58× |
| 随机扇入 | 3,001 | 3.053s | **0.019s** | 161× |
| 分层 10×300 | 3,001 | 3.954s | **0.027s** | 146× |
| 分层 20×150 | 3,001 | 3.854s | **0.159s** | 24× |

CLI 端到端（`trit circuit <netlist> --from text --format json`，含 3^n 输出域与 JSON）：

| 网表 | 改前 | 改后 |
|---|---|---|
| 链 10 输入 / 1,000 门 | 0.57s | **0.32s** |
| 分层 10×20×50（1,000 门） | 0.39s | **0.10s** |
| 随机扇入 10 输入 / 1,000 门 | 0.36s | **0.07s** |

**正确性**：

- 新增单元测试 `fault_report_matches_scalar_simulation`：把引脚换成常量后重建电路，
  逐 mask 做标量 `propagate`，独立算出 witness / observable / 冗余，和位并行结果
  逐条对拍；覆盖 4 张随机网表 × Kleene / Łukasiewicz / Bochvar 三种语义。
- 上面三张 CLI 网表的 JSON 输出与改前 **SHA-256 逐字节相同**（含每条 fault 的
  witness、reason 与 `redundant_inputs`）。

**边界（不能顺手说成"全都快了"）**：

- 深链形状只有 1.8–2.2×：链上每道门都通向主输出，锥就是整段后缀，能省的只有
  "锥外重算"和"每块只铺一次输入"。想再快只能改判定口径（例如故障列表传播），
  不在这一刀的范围里。
- 锥位集是 `O(门数²/64)` 的内存（3,000 门约 1.1 MB）；超大网表走粗档，只慢不误。
- 10 输入上限不变；`2^n` 的行为面没有放宽。

## 13. 本地开发快车道：`scripts/dev.py`（2026-12-17 落地）

本地常用检查不再靠手拼 `cargo clippy -p ...` / `cargo nextest run -p ...`，也不往
`.cargo/config.toml` 塞 alias（本机钩子与 `.gitignore` 占用该文件）：

```bash
python scripts/dev.py fast            # 用 ci_scope 算受影响 crate，跑 fmt -> clippy -> nextest
python scripts/dev.py fast --base <sha> --dry-run
python scripts/dev.py ci              # 全工作区 fmt / clippy / nextest + doctest
python scripts/dev.py scope --json    # 只看作用域决策，不跑 cargo
```

- **作用域同一把尺子**：直接复用 `scripts/ci_scope.py` 的 `load_graph` / `decide` /
  `NEUTRAL_DIRS`，改动集合包含 `base...HEAD` 的已提交差异与暂存、未暂存、未跟踪文件；
  未传 `--base` 时自动取 `HEAD` 与 `origin/main`（找不到则 `main`）的 merge-base。拿不到
  base 且没有工作区改动时保守全量；依赖图读不到也回退全量。
- **顺序与口径**：`fmt` 与 ci.yml 一样逐包跑 `cargo fmt -p <pkg> -- --check`（Windows 上
  `cargo fmt --all` 会撞 CreateProcess 命令行上限，实测报 os error 206）；`clippy` 是
  `--all-targets --locked -- -D warnings`（窄化时带 `-p` 列表，全量时 `--workspace`）；
  `nextest` 是 `cargo nextest run --locked`。`trit-parts` 的 8 个复核 bin 带
  `required-features = ["verify-tools"]`，`trit-ops` 的 4 个工具 bin 带
  `required-features = ["bench-tools"]`，因此全量 clippy/nextest 自动带
  `--features trit-parts/verify-tools,trit-ops/bench-tools`（窄化且包含对应 crate 时只带对应 feature），
  避免 bin 内单测被跳过。
  任一步失败立即停止并透传非零退出码。
- **ci 模式**：忽略 diff 作用域，对全工作区跑同一套三门并补 `cargo test --workspace --locked --doc`
  （nextest 不跑 doctest）。它是本地 Rust 编译/测试快照，不替代 CI 的 prove / mutation /
  docs 等门；`fast` 在 `ci_scope` 判定 `only_docs` 时跳过 Rust 门，若改动脚本且被 crate 引用，
  仍按 `ci_scope` 规则保守回退全量。
- **非 Rust 改动的轻量门（2026-12-17 补）**：`fast` 在 Rust 门之前先按改动面跑 Python 门——
  文档/`*.md`/`changelog.d` 改动跑 `docs_hygiene.py`、`doc_gate.py`、`doc_pointers.py`；
  `scripts/**` 改动跑 `test_surface.py`；`.github/workflows/**` 改动跑 `ci_integrity.py`；
  多类都改就按 docs → test-surface → workflow 顺序全跑（只改文档/脚本/workflow 时不会因为跳过
  Rust 门而什么都不查）。`ci` 模式仍只跑 Rust 四门，不包含这些 Python 门。
- **不落配置**：命令由脚本按 argv 列表直接执行，Windows / Linux / macOS 通用；不写
  `.cargo/config.toml`，也不改现有 `scripts/trit-build-fast.sh` 单包入口。

验证：`python scripts/dev.py --self-test`（22 项：顺序、逐包 fmt、窄化/全量命令、ci doctest、
verify-tools / bench-tools 触发、文档/脚本/workflow Python 门触发与顺序、失败即停、临时 git 仓的 base/改动集合/暂存/未跟踪/无效 rev）；
`python scripts/dev.py ci --dry-run` 核对四条全量门。`ci.yml` 的 check job 无条件跑该自测，
脚本变异 11/11 被杀。

## 14. 编译耗时排查：`cargo build --timings`（2026-12-17）

目的：找出 workspace 全量构建最慢的编译单元与链接阶段，判断有没有值得拆分的重 crate 或不必要的 feature 分支。本段只记录实测与候选方向，不改默认 profile、依赖或运行时语义。

环境与命令：Intel Ultra 7 270K Plus（24 逻辑核）、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；独立空 target 目录，`cargo build --workspace --locked --timings`（dev profile，开启 incremental）。墙钟 99.7s，256 个 unit，最大并发 25，HTML 报告 unit 时间合计 1996.5s（累计时间，不是墙钟）。

| 维度 | 实测读数 |
| --- | --- |
| 全部 unit | 256 个 / 1996.5s |
| 47 个 `bin` 链接单元 | 890.8s，占累计 unit 时间 44.6%；单个 7.1s～33.6s，均值约 19.0s |
| 最慢单个编译单元 | `windows-sys 0.61.2` 63.5s（frontend 2.2s / codegen 61.3s；8 个 Win32 feature） |
| 最慢本地 crate | `trit-immune` 34.3s（FE 6.8 / CG 27.5，features `default,full`）；`trit-circuit` 33.7s（4.8 / 28.9，`default,sat`）；`trit-parts` lib 33.2s（5.1 / 28.1）；`trit-orch` 32.0s、`trit-ops` 30.4s、`trit-net` 30.1s、`trit-wspace` 29.5s、`trit-schedule` 28.2s |
| 最慢链接单元 | `trit-cli` `trit` 33.6s；`trit-build` 33.1s；`pwaudit` 32.6s；`trit-data` 30.4s；`trit-orch` 29.7s；`trit-redteam` 28.8s；`trit-unsafe` 27.0s；`trit-re` 24.9s |
| 按 crate 聚合 | `trit-parts` 15 个 unit 合计 319.4s，其中 14 个 bin 链接 286.2s（占全部 bin 链接时间 32.1%，占全构建 unit 时间 14.3%）；`trit-ops` 4 个 93.8s；`trit-codec` 3 个 61.2s；`pwaudit` 2 个 44.6s |

结论与候选方向（原始排查记录；其中 trit-parts / trit-ops 部分已在 §14.1 / §14.2 落地）：

- **最大结构性成本是链接 47 个二进制，不是某个库的 codegen。** 47 个 `bin` 链接单元占全部累计 unit 时间约 45%，且彼此独立，24 核也难完全摊平；干净构建尾段主要在等链接。
- **`trit-parts` 最值得单独看。** 它的 14 个 bin 每个链接 7s～25s，其中多数是 `parts-*-verify` 校验工具。可以评估把纯校验工具改为 `examples/`（`cargo build --workspace` 默认不构建 examples）或合并成子命令；`trit-ops` 的 `bench_tryte` / `scorecard` 等基准工具也类似。这里会改变 CLI 或脚本调用方式，值得先盘点 tests / CI / 文档引用，再单独做实验，不混入本排查。
- **`windows-sys` 是最慢单点，但 feature 面已经很窄。** 只有 8 个 Win32 feature，主要来自 clap/anstream 链路、`tempfile`、`trit-fsguard`（dev 依赖）与 `trit-mmap`；`trit-build` 已使用最小 clap。可审计其它 CLI crate 能否同样收窄 clap 默认 feature，但收益只影响首次冷构建，且要防 CLI 帮助/着色行为变化，先记录不改。
- **没有明显可删的本地 feature。** `trit-immune` 的 `default = ["full"]` 与 `trit-circuit` 的 `sat` 是本地 crate 最慢来源，但当前 workspace 默认构建确实需要这些能力（`trit-immune` 的 bin 也带 `required-features = ["full"]`），为 timings 数字改默认 feature 不划算。
- **不做的事：** 不调整 dev profile 的 `opt-level` / `debug`，不为时序结果改运行时语义；`incremental` 的复测与调整见 §15。不把 sccache 变成本地默认（它是 CI `rust-cache` 的补充，见 §8）。

### 14.1 trit-parts bin 收敛（2026-12-17 落地）

盘点 14 个默认 bin 的引用面：`parts-cli` / `parts-guard` 被 crate 测试与脚本依赖；`parts-depth-verify` / `parts-extract-verify` / `parts-verify` 被 `scripts/depth_sweep.py`、`scripts/depth_catalogue.py` 按可执行文件名直接调用（脚本假定 `cargo build --release` 后能在 `target/release` 找到它们）；`parts-depth-unet` 暂留默认。其余 8 个资产/场景/对象/GLB/预览复核器（`parts-asset-verify`、`parts-splat-verify`、`parts-scene-verify`、`parts-objects-verify`、`parts-compose-verify`、`parts-preview-verify`、`parts-glb-verify`、`parts-objectmesh-verify`）没有脚本、CI 或工具引用，但 bin 内有 27 条单测（nextest 实测 326→353），不能删掉或改成 `examples/`（实测 nextest 不收集 example 内的单测）。

落地方案：新增 `verify-tools` feature，这 8 个 bin 设 `required-features = ["verify-tools"]`；默认 `cargo build --workspace` 不再链接它们，需要时 `cargo build -p trit-parts --features verify-tools`。CI 的 clippy / nextest / test（含 MSRV job）和 `scripts/dev.py` 在作用域包含 `trit-parts` 或全量时显式带上 `--features trit-parts/verify-tools`，bin 内单测照常运行。

实测（同机、独立空 target 目录、`cargo build --workspace --locked --timings`）：baseline 256 unit、累计 1159.8s，47 个 bin 链接 392.5s，trit-parts 14 个 bin 126.9s，墙钟 61.8s（复测 79.9s）；`verify-tools` 默认关闭后 248 unit、累计 920.3s（-239.5s，-20.6%），39 个 bin 链接 304.5s（-88.0s，-22.4%），trit-parts 6 个 bin 53.4s（-73.5s），墙钟 55.3s。

### 14.2 trit-ops 工具 bin 收敛（2026-12-17 落地）

盘点：`trit-ops` 默认有 4 个工具 bin——`bench`、`bench_affinity`、`bench_tryte`、`scorecard`（后两者由 `src/bin/` 自动发现）。没有脚本/CI 按可执行文件名调用它们：`bench` 仅在 README / `tools/thread-sweep.ps1` 作为人工复现命令，`scorecard` 用于生成 `docs/reference/SCORECARD.md`，`bench_affinity` / `bench_tryte` 只在 `docs/research/` 里复算。4 个 bin 内共有 13 条单测（nextest 147→160：bench 0、bench_affinity 2、bench_tryte 5、scorecard 6），不能改成 `examples/` 丢掉测试。

落地方案：新增 `bench-tools` feature，4 个 bin 设 `required-features = ["bench-tools"]`；默认 `cargo build --workspace` 不再链接它们，需要时 `cargo run --release -p trit-ops --features bench-tools --bin bench`（README / thread-sweep / SCORECARD / research 复算命令已同步补 feature）。CI 的 clippy / nextest / test（含 MSRV job）和 `scripts/dev.py` 在作用域包含 `trit-ops` 或全量时显式带上 `--features trit-ops/bench-tools`，bin 内单测照常运行。

实测（同机、独立空 target 目录、`cargo build --workspace --locked --timings`）：门控前 249 unit / 40 个 bin 链接，trit-ops 5 个 unit 合计 34.2s（其中 4 个工具 bin 28.67s：bench_affinity 7.67s、bench_tryte 7.05s、bench 7.01s、scorecard 6.94s；lib 5.47s）；`bench-tools` 默认关闭后 245 unit / 36 个 bin 链接，trit-ops 只剩 lib 5.27s（-28.9s）。墙钟 73.9s→54.5s，但公共单元绝对耗时受同机负载波动（windows-sys 59.0s→41.9s），墙钟差值不单独归因；结构性收益是稳定少 4 个编译单元与 4 个 bin 链接。

### 14.3 剩余默认 bin 盘点（2026-12-17）

`bench-tools` 门控后默认构建剩 245 unit / 36 个 bin（链接累计 211.1s）；多 bin 的 crate 只有下面 4 个，其余 24 个 crate 各 1 个默认 bin（合计约 139.7s）：

| crate | 默认 bin | 链接合计 | 后续判断 |
| --- | --- | ---: | --- |
| `trit-parts` | `parts-cli`、`parts-depth-unet`、`parts-depth-verify`、`parts-extract-verify`、`parts-guard`、`parts-verify` | 28.3s | 前 5 个被脚本/测试引用；`parts-depth-unet` 已由 `train-tools` 门控（§20） |
| `trit-codec` | `trit-codec`、`codec_verify` | 18.9s | `codec_verify` 已由 `verify-tools` 门控，ci.yml 三进制专项 step 已同步启用（§20） |
| `trit-train` | `train-bench`、`shape_bench` | 17.7s | `train-bench` / `shape_bench` 已由 `bench-tools` 门控（§20） |
| `trit-texture` | `trit-texture`、`gguf-to-mod` | 6.5s | `gguf-to-mod` 已由 `gguf-tools` 门控（§20） |

## 15. 增量构建异常复测与 dev 关闭 incremental（2026-12-17）

背景：§14 记录过 touch `trit-core` 后增量重编墙钟反超干净构建的异常。本轮用两个独立空 target 目录复测，并加做 `CARGO_INCREMENTAL=0` 对照。

环境：Intel Ultra 7 270K Plus（24 逻辑核）、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；命令 `cargo build --workspace --locked --timings`。

| 配置 | 干净构建墙钟 / unit 累计 | touch `crates/trit-core/src/lib.rs` 后墙钟 / 重编 unit 累计 |
|---|---|---|
| 默认 dev（incremental 开） | 64.2s / 256 unit / 1248.3s | 102.9s / 78 unit / 2047.4s |
| `CARGO_INCREMENTAL=0` | 38.6s / 256 unit / 611.9s | 21.8s / 78 unit / 386.2s |

- 复现稳定：增量模式下干净构建单 crate 耗时约翻倍（windows-sys 39.0s 对 24.1s、trit-parts 32.5s 对 8.35s）；touch 后确实只有 78 个脏 unit（占 256 的 30%），但 trit-orch 73.9s、trit-parts 67.5s、trit-re 65.5s、trit-data 65.4s、trit-circuit 64.5s、trit-wspace 62.8s、trit-immune 62.0s，累计 2047.4s，小改动因此反比全量重建更慢。
- 根因不在依赖重编数量，而在本机/工具链下 rustc incremental 模式本身让每个脏 unit 的编译与链接耗时约翻倍；关掉增量后同样 78 个脏 unit 只花 21.8s。
- 决策：`[profile.dev]` 显式 `incremental = false`，不改 `debug` / `opt-level` 与产物语义；本地需要增量时用 `CARGO_INCREMENTAL=1` 覆盖，`profile.lean` 继续显式关闭。CI 的 job env 本来就设 `CARGO_INCREMENTAL=0`，与本地默认口径一致。
- 报告文件：`cargo-timing-20261217T021706765Z-c7695d48cf39e943.html`（增量干净）、`cargo-timing-20261217T021816117Z-c7695d48cf39e943.html`（增量 touch）、`cargo-timing-20261217T022031608Z-c7695d48cf39e943.html`（非增量干净）、`cargo-timing-20261217T022110190Z-c7695d48cf39e943.html`（非增量 touch）。

## 16. clap / windows-sys feature 面审计（2026-12-17）

盘点：除已使用最小 clap 的 `trit-build` 外，仍有 5 个 crate（`trit-cli`、`trit-procscan`、`trit-re`、`trit-redteam`、`trit-unsafe`）声明 `clap = { version = "4.6.7", features = ["derive"] }`，默认带 `std` / `color` / `help` / `usage` / `error-context` / `suggestions`。workspace 构建中 `windows-sys 0.61.2` 统一启用 8 个 Win32 feature；其中 `Win32_System_Console` 来自 clap → anstream → anstyle-query / anstyle-wincon，其余由 `tempfile`、`trit-fsguard`、`trit-mmap` 等路径拉入。

隔离原型（与 §15 同一 worktree、`CARGO_INCREMENTAL=0`、独立空 target 目录）：把 5 个 crate 的 clap 改成 `default-features = false` + `["std", "derive", "help", "usage", "error-context", "suggestions"]` 后重新 `cargo build --workspace --locked --timings`：

| 指标 | 基线 | 收窄 clap 后 |
|---|---|---|
| 编译单元数 | 256 | 248（少 anstream / anstyle-query / anstyle-wincon 等 8 个） |
| `windows-sys` 编译时间 | 24.1s（8 个 Win32 feature） | 15.85s（7 个，去掉 Win32_System_Console） |
| `clap_builder` / `trit-cli` | 4.21s / 11.96s | 3.15s / 8.24s |
| 墙钟 / unit 累计 | 38.6s / 611.9s | 33.0s / 606.6s |

结论：收窄只影响首次冷构建（墙钟约 -5.6s），代价是这 5 个 CLI 的 help / 错误输出失去着色，属于用户可见行为变化；`windows-sys` 本体也仍被 `tempfile` / `trit-fsguard` / `trit-mmap` 拉入，不能靠 clap 消除。因此保持默认不改，原型清单改动已回退。

## 17. trit-wspace 集成测试 target 合并试点（2026-12-18）

背景：Cargo 默认把 `tests/*.rs` 顶层每个文件当一个独立集成测试二进制；仅 `trit-wspace/tests` 就有 106 个（另有 `trit-cli` 56 个、`trit-build` 33 个本轮未动）。每个测试二进制都要独立链接同一份库、依赖与行号表，是 `cargo test` / nextest 与 `rust-cache` 体积的主要重复成本。

落地方案：`crates/trit-wspace/Cargo.toml` 设 `autotests = false`，按域在 `tests/groups/` 下用 9 个显式 `[[test]]` target（`wspace_core` / `wspace_diff` / `wspace_plan` / `wspace_weights` / `wspace_format` / `wspace_wsp` / `wspace_analyze` / `mcp` / `redteam`）通过 `#[path = "../<原文件>.rs"] mod ...;` 合并；`lock` / `lock_age` / `lock_hardlink` 保留原 target 名与共享 `common` 夹具，文档里 `--test mcp` / `--test redteam` / `--test lock` 复算命令仍可直接跑。测试文件本身零改动，模块路径只是多了分组前缀。

实测（同机 Intel Ultra 7 270K Plus 24 逻辑核、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；两个独立空 target、命令 `cargo test -p trit-wspace --no-run --locked`；墙钟与体积基线为 b4039a2d，rebase 到 e3ea46cc 后 #1609 新增的 `redteam_round7` 已并入 `redteam` 组）：

| 指标 | 合并前（106 个集成 target） | 合并后（12 个集成 target） |
|---|---|---|
| 干净构建墙钟 | 83.9s | 27.3s（-67.5%） |
| target 总大小 | 3708.2 MB | 1656.9 MB（-55.3%） |
| trit-wspace 输出 exe 数 / 大小 | 140 个 / 2985.7 MB | 46 个 / 934.5 MB（-68.7%） |
| nextest suite 数 | 108 | 14 |
| nextest 测试总数 | 749 | 749 |
| 实跑 `cargo nextest run -p trit-wspace --locked` | — | 738 passed / 11 skipped（e3ea46cc 基线） |

下一步同法可继续收 `trit-cli`（56）与 `trit-build`（33）；本轮只做 `trit-wspace` 试点，不混入其它 crate。
## 18. trit-cli 集成测试 target 合并（2026-12-18）

背景：继 `trit-wspace` 试点（§17）之后，`crates/trit-cli/tests` 顶层有 56 个集成测试文件，Cargo 默认把每个文件当成独立测试二进制，重复链接同一份 `trit` 依赖与行号表。

落地方案：`crates/trit-cli/Cargo.toml` 设 `autotests = false`，在 `tests/groups/` 下按域合并成 8 个显式 `[[test]]` target（`cli_core` / `cli_cert` / `cli_prove_core` / `cli_prove_auto` / `cli_prove_cert` / `cli_prove_check` / `cli_prove_modn` / `cli_prove_witness`），通过 `#[path = "../<原文件>.rs"] mod ...;` 引入。原测试文件与断言零改动；多个文件各自 `#[path = "support/bin.rs"] mod bin;`，wrapper 顶层用 `#![allow(clippy::duplicate_mod)]` 说明这是有意的分组内重复引入。测试总数保持 321（8 个集成 target + 单测）。

实测（同机 Intel Ultra 7 270K Plus 24 逻辑核、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；两个独立空 target、命令 `cargo test -p trit-cli --no-run --locked`）：

| 指标 | 合并前（56 个集成 target） | 合并后（8 个集成 target） |
|---|---|---|
| 干净构建墙钟 | 69.7s | 33.4s（-52.1%） |
| target 总大小 | 779.9 MB | 410.3 MB（-47.4%） |
| `debug/build/trit-cli` 下 exe 数 / 大小 | 58 个 / 503.5 MB | 10 个 / 134.1 MB（-73.4%） |
| nextest suite 数 | 57 | 9 |
| nextest 测试总数 | 321 | 321 |
| 实跑 `cargo nextest run -p trit-cli --locked` | — | 321 passed / 0 skipped，20.0s |

下一步同法可继续收 `trit-build`（33 个集成测试文件）。

## 19. trit-build 集成测试 target 合并（2026-12-18）

背景：继 `trit-wspace`（§17）与 `trit-cli`（§18）之后，`crates/trit-build/tests` 顶层有 33 个集成测试文件（其中若干文件还带 `mod common;` 与各自子目录回归模块），Cargo 默认把每个顶层 `.rs` 当作独立测试二进制。

落地方案：`crates/trit-build/Cargo.toml` 设 `autotests = false`，在 `tests/groups/` 下按域合并成 6 个显式 `[[test]]` target（`build_core` / `build_artifacts` / `build_cache` / `build_backends` / `build_lower` / `build_machines`），通过 `#[path = "../<原文件>.rs"] mod ...;` 引入；33 个文件全部恰好归属一次。`build_artifacts` 与 `build_cache` 多个原文件各自 `mod common;`，wrapper 顶层用 `#![allow(clippy::duplicate_mod)]` 说明是有意重复引入。原测试断言未改，仅更新 `tests/bench_verilog.rs` 文件头的复算命令注释；测试总数保持 264（260 run + 4 skipped，6 个集成 target + 单测）。

实测（同机 Intel Ultra 7 270K Plus 24 逻辑核、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；两个独立空 target、命令 `cargo test -p trit-build --no-run --locked`）：

| 指标 | 合并前（33 个集成 target） | 合并后（6 个集成 target） |
|---|---|---|
| 干净构建墙钟 | 21.0s | 15.4s（-26.7%） |
| target 总大小 | 415.2 MB | 208.0 MB（-49.9%） |
| `debug/build/trit-build` 下 exe 数 / 大小 | 35 个 / 298.9 MB | 8 个 / 91.8 MB（-69.3%） |
| nextest suite 数 | 34 | 7 |
| nextest 测试总数 | 264（260 run + 4 skipped） | 264（260 run + 4 skipped） |
| 实跑 `cargo nextest run -p trit-build --locked` | — | 260 passed / 4 skipped，53.2s |

下一步可继续审计其它顶层测试文件较多的 crate（如 `trit-data`、`trit-ops` 等）。

## 20. 其余工具 bin 门控：trit-train / trit-codec / trit-parts / trit-texture（2026-12-18）

背景：§14.3 盘点后默认构建还剩 36 个 bin；本轮把引用面已确认的 5 个工具/实验 bin 用 `required-features` 收口，不删除任何代码与单测。

落地方案：
- `trit-train` 新增 `bench-tools` feature：`train-bench`（`src/bin/bench.rs`）与 `shape_bench`（`src/bin/shape_bench.rs`，补显式 `[[bin]]`）设 `required-features = ["bench-tools"]`；README / `HANDOFF-BITPLANE-BACKWARD-FRONTEND.md` / `docs/handoff/bitplane-backward-metrics.json` 复算命令同步加 `--features bench-tools`。
- `trit-codec` 新增 `verify-tools` feature：`codec_verify` 设 `required-features = ["verify-tools"]`；`ci.yml` 三进制专项复核 step 改为 `cargo run --locked -q -p trit-codec --features verify-tools --bin codec_verify -- --corpus target/ternary-corpus`，`TERNARY-AUDIT.md` 复算命令同步补 feature；bin 内 10 条单测仍由 CI / `scripts/dev.py` 在作用域含 `trit-codec` 或全量时显式启用 `verify-tools` 保留。
- `trit-parts` 新增 `train-tools` feature：`parts-depth-unet` 设 `required-features = ["train-tools"]`；其余 5 个默认 bin 仍由脚本 / 测试 / CLI 使用，保持默认。
- `trit-texture` 新增 `gguf-tools` feature：`gguf-to-mod` 设 `required-features = ["gguf-tools"]`；`TTX.md` 与 bin 头注释同步补 feature。
- `ci.yml` 的 clippy / nextest / MSRV test 与 `scripts/dev.py` 的 `TOOL_FEATURES` 统一转发 `trit-parts/verify-tools,trit-parts/train-tools,trit-ops/bench-tools,trit-train/bench-tools,trit-codec/verify-tools,trit-texture/gguf-tools`；`scripts/dev.py --self-test` 22/22 通过。

实测（同机 Intel Ultra 7 270K Plus 24 逻辑核、rustc 1.100.1、host/target `x86_64-pc-windows-gnu`；两个独立空 target 目录，`cargo build --workspace --locked --timings -j 8`，基线 `4ac2c0cd`）：

| 指标 | 门控前 | 门控后 |
|---|---|---|
| 编译单元总数 | 245 | 240（-5） |
| 默认 bin 链接单元数 | 36 | 31（-5：`train-bench` / `shape_bench` / `codec_verify` / `parts-depth-unet` / `gguf-to-mod`） |
| bin 链接累计耗时 | 99.4s | 89.9s（-9.5s；受同机负载噪声影响） |
| 全量 unit 累计耗时 | 361.0s | 328.2s（-32.8s，含机器负载波动，不单独归因） |
| 干净构建墙钟 | 48.4s | 48.2s（公共依赖占比大，墙钟差异在噪声内） |

结构性收益稳定少 5 个 bin 编译/链接单元；需要这些工具时显式加对应 feature 即可。

## 21. `CARGO_PROFILE_TEST_DEBUG=0` 与本地 sccache A/B（2026-12-18 实验记录）

### 21.1 测试 target 关调试信息

实验对象：`trit-cli`，干净 target 目录、`-j 8`，默认 `debug = 2` 对比 `CARGO_PROFILE_TEST_DEBUG=0`。

| 指标 | 默认 `debug = 2` | `CARGO_PROFILE_TEST_DEBUG=0` |
|---|---:|---:|
| 干净构建墙钟 | 68.7s | 21.9s（-68.1%） |
| target 总大小 | 410.3 MB | 313.3 MB（-23.6%） |
| 10 个测试 exe 总大小 | 134.1 MB | 61.1 MB（-54.4%） |

代价：测试二进制不再携带 DWARF 调试信息，测试失败时的源码行号 / backtrace 调试体验变差。因此只记录实验，不改默认 profile / CI 配置。

### 21.2 本地 sccache A/B（未设为默认）

环境：sccache 0.19.0，rustc 1.100.1，独立空 target 与独立 sccache 缓存目录，target 落 E 盘（不使用 C/F 盘）。

- 冷缓存 `-j 8`：失败（exit 101，`cache_errors` Rust=1、`compile_fails`=10，出现 metadata stub / rlib 错误与 `STATUS_STACK_BUFFER_OVERRUN`）；降 `-j 4` 增量续跑 14.0s 成功。
- 清空 target 后热缓存 `-j 4`：干净构建 25.0s 成功；累计请求 252 / executed 181 / hits 77 / misses 89 / writes 89。
- 对照组：同机默认无 sccache、`-j 8` 干净构建 33.4s；无 sccache `-j 4` 干净构建因本机 15.4 GiB 物理内存 / 31.4 GiB commit 上限资源不足失败（rustc 找不到 std），无法得到同并发干净对照。
- 约束：本地 cargo 默认 `rustc-wrapper` 是盘符守卫 `cargo-drive-guard.exe`，直接校验 `--out-dir` 后 exec rustc，不能无改造串联 sccache。

结论：不把本地 sccache 设为默认。CI 已有 GHA sccache（历史 Windows 热命中 89.16%，见 §8），本地冷缓存不稳定且存在 wrapper 串联与内存约束；保留现有 drive guard 策略。
