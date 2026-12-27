# Rust 工具链更新策略

> 目标：**安全更新优先，但不把旧 stable 钉死**。全量重编是编译器版本切换的正常成本，不是故障。
> 这篇只管工具链；构建缓存与 target 体积见 [BUILD-PERF.md](BUILD-PERF.md)。

## 1. 硬规则

1. **跟随 stable**。CI、release、日常开发都用滚动 stable；`rust-version = "1.101"` 是兼容下限，
   2026-12-27 起随最新 stable 走（依赖 trit 的仓一起对齐），本地某次构建慢也不长期固定旧版本。
2. **安全更新优先**。有安全公告或点版本发布时，24–48 小时内更新并复验；常规六周版本放到维护窗口。
3. **每次更新同一套门**：
   - `cargo build --workspace --locked`
   - `cargo clippy --workspace --all-targets --locked -- -D warnings`
   - `cargo test --workspace --locked`
   - `python scripts/module_budget.py`
   - 文档改动另跑 `python scripts/docs_hygiene.py` / `python scripts/doc_pointers.py`
4. **记录版本**。CI 在编译前打印 `rustc --version` 与 `cargo --version`；发布产物/日志带上
   `rustc -vV`，避免事后无法归因。
5. **接受首轮全量重编**。rustc 版本一变，target 指纹整体失效；这是缓存正确性，不是 cache 配置坏了。
   跨版本共享 target 或指望 sccache 跨编译器版本复用产物都不成立。CI 的 `rust-cache` 会随
   rustc 版本换代，首轮冷、后续暖。
6. **坏了就修，不长期 pin**。新 stable 的 lint/编译失败优先 fix forward。只有确认是编译器
   regression 时，才用 `rust-toolchain.toml` 临时固定到上一个 stable，并同时开 issue、写回归期限；
   修好后立即恢复 stable。
7. **工具链更新不等于依赖安全**。保留每周 `cargo audit` 与 `security gate (quick)`；审计/模糊测试的
   安装走预编译二进制，不从源码全量编译。

## 2. 2026-12-27 状态

- 2026-12-27 用户口径：本仓与依赖 trit 的仓一起升到当时最新的 Rust stable，MSRV 不再钉在 1.89。
- 本仓：`workspace.package.rust-version` 由 1.89 抬到 **1.101**，`crates/trit-immune/Cargo.toml` 同步；
  CI job 更名 `MSRV (1.101)`（pin `dtolnay/rust-toolchain@4c1076c`，即 1.101 分支），
  `.github/required-checks.txt` 与分支保护里的必需检查名一并换成 `MSRV (1.101)`。
- 本机：rustup 1.29.4；默认 `stable-x86_64-pc-windows-gnu` = **1.101.0**（`rustc 1.101.0 (4fe83d837 2026-12-22)`）；
  MSVC stable = 1.101.0；nightly（gnu / msvc）= 1.103.0-nightly。elan 4.5.0，Lean 默认 v4.37.1（最新正式版）。
- 1.101.0 验证读数：
  - `cargo clippy --workspace --all-targets --locked -- -D warnings`：154.6s，rc=0
  - `cargo test --workspace --locked`：5440 passed / 0 failed / 16 ignored，564 个 `test result:` 行，717s，rc=0
    （干净 main 浅克隆、`-j 4`；同机另有两个会话的 Lean 进程占内存，未加 `-j` 时曾 OOM 中断，不是代码失败）
- cargo 1.101 的 manifest lint 新报 unused-dependency 警告（workspace 级若干 + `trit-ops` 的 `trit-log`，
  后者只在 `bench-tools` 的 bench 二进制里用到）；只是警告，rc 不受影响。
- 例外（上游钉死，不是本仓可选）：`verus.yml` 的 `toolchain: "1.100.0"` 与 `scripts/verify.py`
  的 `host_toolchain()` 由 Verus `0.2026.11.22.1ce6a59`（其 `rust-toolchain.toml` 为 1.100.0）绑定。
  Verus 出新版再随它抬；在那之前，跟它跑同一条工具链的 `verify.py` 的 **bridge** 与 **proptest**
  两条 `cargo test` 带 `--ignore-rust-version`（它们不是 MSRV 门，MSRV 由 `MSRV (1.101)` job 守）。
- Kani：`0.68.0` 的 compiler 是 1.100.0-nightly，低于 1.101，cargo 拒编 trit-core；已升到 `0.69.0`
  （beta-2026-12-22，首个 Rust 1.102 beta，满足 >= 1.101 且仍是上游钉死的版本）。
- 顺带：`agent-checks` job 与 `trit-thread-sweep.yml` 显式装当前 stable —— ubuntu-latest 镜像预装的
  Rust 仍是 1.100.1（镜像更新滞后于 stable），registry 里真编译的 Rust 测试会被 MSRV 挡下。
- clippy 1.101 新 lint：`manual_isolate_lowest_one`（`trit-circuit/src/sat/coverage.rs` 改用
  `u64::isolate_lowest_one()`，1.101 起稳定）。

### 2026-11-30 状态（历史）

- 本机默认 GNU stable 为 **1.99.0**（`rustc 1.99.0` / `cargo 1.99.0`）；曾升到 1.100.1 后按
  当前开发口径退回，1.100.1 仍安装在机器上，但不是默认。
- MSVC stable 仍为 1.99.0；nightly 未改动。
- 1.100.1 的验证读数（回退前）：
  - `cargo build --workspace --locked`：30.8s，rc=0
  - `cargo clippy --workspace --all-targets --locked -- -D warnings`：22.4s，rc=0
  - `cargo test --workspace --locked`：3983 passed / 0 failed / 2 ignored，483 个套件，556.1s
- 1.100.1 首轮暴露 13 条 unused-dependency 警告（7 条 workspace 级、6 条 crate 级），
  rc 不受影响；本轮构建卫生已清理，并在 1.100.1 下复验。
- CI 的 stable job 现在在编译前打印 `rustc --version` / `cargo --version`；
  `quality.yml` 的 `cargo-audit` / `cargo-fuzz` 改走预编译安装，不再每周从源码全量编译。
- 已知边界：CI 里的 `sccache-action` 仍只装二进制，没有接管 rustc；当前收益主要来自
  `rust-cache` 与 nextest。接 sccache 是另一件事，先不把它的历史收益算进构建账。

## 3. 复算

```bash
# 工具链
rustc -vV
cargo --version
rustup show active-toolchain

# 更新后的门（Windows 全量测试需把 PowerShell 目录放进 PATH）
cargo build --workspace --locked
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked
python scripts/module_budget.py
```

## 4. 回滚

- 临时固定版本只写 `channel = "stable"`，不写具体点版本；确认 regression 才写上一个 stable，
  并附 issue 与恢复期限。
- 本机回退命令：`rustup default <上一个 stable>`；旧工具链保留，方便复现。
- 冻结/解冻工具链时同步检查 CI 的 `rust-cache` 键是否随版本换代，旧 target 不当新版本产物。
