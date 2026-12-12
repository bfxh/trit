# Rust 工具链更新策略

> 目标：**安全更新优先，但不把旧 stable 钉死**。全量重编是编译器版本切换的正常成本，不是故障。
> 这篇只管工具链；构建缓存与 target 体积见 [BUILD-PERF.md](BUILD-PERF.md)。

## 1. 硬规则

1. **跟随 stable**。CI、release、日常开发都用滚动 stable；`rust-version = "1.89"` 是兼容下限，
   不因为 stable 前进就抬高 MSRV，也不因为本地某次构建慢就长期固定旧版本。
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
   不要跨版本共享 target，也不要指望 sccache 跨编译器版本复用产物。CI 的 `rust-cache` 会随
   rustc 版本换代，首轮冷、后续暖。
6. **坏了就修，不长期 pin**。新 stable 的 lint/编译失败优先 fix forward。只有确认是编译器
   regression 时，才用 `rust-toolchain.toml` 临时固定到上一个 stable，并同时开 issue、写回归期限；
   修好后立即恢复 stable。
7. **工具链更新不等于依赖安全**。保留每周 `cargo audit` 与 `security gate (quick)`；审计/模糊测试的
   安装走预编译二进制，不从源码全量编译。

## 2. 2026-11-30 状态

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
- 本机回退命令：`rustup default <上一个 stable>`；不要删旧工具链，方便复现。
- 冻结/解冻工具链时同步检查 CI 的 `rust-cache` 键是否随版本换代，不要把旧 target 当新版本产物。
