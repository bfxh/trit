# Creusot 评估：本轮不接必跑

> 定位：M4.4 的评估报告，回答「Creusot 要不要进 `scripts/verify.py` / CI」。
> 结论：**不接（本轮）**。不新增引擎、不加 CI job、不引入 `creusot-std` 依赖。
> 边界：只评估接入成本与收益，不评估 Creusot 本身的证明能力；本机实测停在安装阶段，
> 没有跑到第一条证明，下面把「没跑成」也作为证据写清楚。

## 1. 结论与理由

1. **平台与安装成本最高。** 上游 CI 只覆盖 `ubuntu-latest`（x86_64-linux）与
   `macos-latest`（aarch64-darwin），没有 Windows；安装链是 cargo + opam + Why3 +
   why3find + alt-ergo / z3 / cvc4 / cvc5，冷启动要建本地 opam switch。本机在
   2 vCPU / 4 GB 的 Ubuntu 22.04 上跑了约 35 分钟，仍停在 opam 初始化，没进到证明。
2. **与现有三层证明重叠。** `Ternary` 的同一批算子已经有三条证据：Verus 的
   188 条验证（`verus/` 独立 workspace）、Kani 的三条 harness（输入 `u8 % 3`，
   覆盖 3×3 组合）、proptest 的 18 条定律（每模块 256 例）。Creusot 再来一遍，
   证的是同一组命题，不新增覆盖面。
3. **注解与维护成本最高。** Creusot 的契约是 Pearlite，要写在源码上或维护一份
   平行的 spec crate；工具链锁 nightly（当前 `nightly-2026-12-06`，还要
   `rustc-dev`、`llvm-tools`），Why3 与求解器版本也要一起锁。对「一件一 PR、
   九道门 + CI 十分钟级反馈」的节奏，这是长期负担，不是一次性接入。

## 2. 上游事实（2026-12-13，master）

| 项 | 读数 |
|---|---|
| 版本 | `0.17.0-dev`（`cargo run --bin creusot-install -- --help` 输出） |
| Rust 工具链 | `nightly-2026-12-06`，组件 `rustfmt` / `rustc-dev` / `llvm-tools` |
| 上游 CI 平台 | `ubuntu-latest`（x86_64-linux）、`macos-latest`（aarch64-darwin）；无 Windows |
| 安装入口 | `./INSTALL`（cargo + opam + curl），建本地 switch 到 `$XDG_DATA_HOME/creusot` |
| 证明器 | Why3、why3find、alt-ergo、z3、cvc4、cvc5；可 `--external` 复用系统里的 |
| 使用入口 | `cargo creusot`，把 Rust 翻成 Coma，再交给 Why3 |
| 规格语言 | Pearlite，依赖 `creusot-std` |

上游文档明确建议用 `./INSTALL` 或 nix；nix flake 的 `systems` 也只有
`aarch64-darwin` 与 `x86_64-linux`。Windows 开发机不在覆盖范围内，这与本仓
Windows 本机 + Linux CI 的日常不一致。

## 3. 本机实测：停在安装

环境：Ubuntu 22.04（内核 6.6），2 vCPU，4 GB 内存，约 9.7 GB 可用磁盘。

| 步骤 | 命令 | 结果 |
|---|---|---|
| 1 | `apt-get install opam ocaml-nox z3` | 成功：opam 2.1.2、OCaml 4.13.1、z3 4.8.12 |
| 2 | `git clone --depth 1 creusot` | 成功（9603 个文件） |
| 3 | `cargo run --bin creusot-install -- --help` | 成功，dev 构建 47 s |
| 4 | `./INSTALL --external z3` | 失败：`Opam has not been initialised`，exit 1 |
| 5 | `opam init --bare -n -y --disable-sandboxing default https://opam.ocaml.org` | 索引已取到，但 180 s 超时（rc=124） |
| 6 | `opam switch create … ocaml-system` | 失败：`No compiler matching 'ocaml-system' found` |

第 4 步失败不是参数问题：`INSTALL` 假定 opam 已初始化。第 5 步在超时前已经打印
`[default] Initialised`，但进程没有退出；第 6 步说明这个 opam 根里没有注册系统
编译器，仍要回到「下载 OCaml 源码并编译」的路径。评估预算到这里用完，**没有产生
任何 Creusot 证明读数**。

这不是「Creusot 证不出来」，而是「接入它的固定成本已经超过本轮可接受范围」。
把这个失败写进报告，比只抄一句「需要 nightly + Why3」更有用：它说明在干净
runner 上做冷启动并不便宜，CI 缓存一旦失效就会很难看。

## 4. 与现有三层的关系

| 层 | 位置 | 覆盖 | 本轮结论 |
|---|---|---|---|
| Verus | `verus/` 独立 workspace | `Ternary` / B4 标量与代数律，188 verified | 已接，继续作为主证明 |
| Kani | `crates/trit-core/kani/proofs.rs` | `not_involution` / `and_commutes` / `de_morgan`，3×3 组合 | 已接，CI 每轮跑 |
| proptest | `crates/trit-core/tests/proptest_algebra.rs` | 三套代数各 6 条定律，18 个测试 | 已接，CI 每轮跑 |
| Creusot | 无 | 拟覆盖同一批算子 | **不接** |

Creusot 的差异化能力在所有权、别名、`unsafe` 边界与 panic/overflow 自由这类
性质上；这些性质目前不在 `trit-core` 的证明目标里，而真正需要的位平面 / 并发
路径也不是 Creusot 的强项（前者是整数位运算，后者要的是 loom 一类模型检查）。
换句话说：**现在接它，证的是已有答案；要证的新问题，它并不合适。**

## 5. 如果将来复评：最小形态

只有满足下面任一条才复评：

- 出现一个 Verus / Kani 都表达不了的**别名或所有权**性质，且它真的在关键路径上；
- 上游提供不依赖 opam 的预编译 Linux 包，或提供官方 CI 镜像 / nix shell，
  冷启动可压到 10 分钟以内；
- 我们愿意维护一个独立的 `creusot/` workspace（与 `verus/` 同构），
  而不是把 Pearlite 契约写进生产 crate。

接入时也只做**非必需**形态：

- 独立 workspace，`publish = false`，不进入运行时依赖；
- 只放一组 smoke 规格（取反对合、与交换、德摩根），先证明工具链可复现；
- 定时 / nightly job，超时 15 分钟，失败不拦 PR；缓存 `~/.local/share/creusot`
  与 opam switch；
- 版本三件套一起锁：Creusot commit、nightly、求解器版本；不追 latest。

## 6. 复评记录

| 日期 | 结论 | 依据 |
|---|---|---|
| 2026-12-13 | 不接必跑 | 本机安装超预算（§3）；与 Verus / Kani / proptest 覆盖重叠（§4）；无 Windows 支持（§2） |
