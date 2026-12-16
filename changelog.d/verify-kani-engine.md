### Added（M4.2：Kani 引擎与 `Ternary` 三条 harness）

M4.1 把报告与门禁立起来后，`engines` 里还只有 Verus。这一件接第二个引擎：Kani。

- `crates/trit-core/kani/proofs.rs`：三条 `#[kani::proof]` harness，钉在标量算子上：
  - `not_involution`：`alg.not(alg.not(a)) == a`；
  - `and_commutes`：`alg.and(a, b) == alg.and(b, a)`；
  - `de_morgan`：`alg.not(alg.and(a, b)) == alg.or(alg.not(a), alg.not(b))`。
  输入用 `u8 % 3` 映射三值、`u8 % 3` 选 `Kleene / Lukasiewicz / Bochvar`，无堆无并发，
  CBMC 可穷举。文件放在 `crates/trit-core/kani/` 而不是 `src/`，只在 `cfg(kani)` 下由
  `algebra.rs` 末尾 `#[path]` 引入；普通构建、clippy、变异门都不编译它。
- `crates/trit-core/Cargo.toml`：`[lints.rust] unexpected_cfgs` 登记 `cfg(kani)`，
  避免 `-D warnings` 把 Kani 专用 cfg 当未知 cfg。
- `scripts/verify.py`：`--engine` 增加 `kani`；新增 `kani.toolchain` 与逐条
  `kani.<harness>` 记录。版本取 `cargo kani --version`，每条只认一个
  `VERIFICATION:- SUCCESSFUL` 且没有 `FAILED`；本机没有 Kani 时记 `skip` 并带理由，
  `ok=false`（没跑不算绿）。
- `.github/workflows/kani.yml`：ubuntu-latest 装 `kani-verifier@0.68.0`（`cargo kani setup`
  拉 CBMC 6.11.0 + nightly-2026-08-21），跑 `--engine kani --report kani-report.json`，
  再由 `verify_report_gate.py --strict` 判。job 暂不进 `.github/required-checks.txt`：
  提升 required 要同步 GitHub 分支保护，留到 M4.3 一件做，避免台账与服务端漂移。
- `docs/engineering/VERIFICATION.md`：补 Kani 安装、`--engine kani|all`、CI 段与 M4 路线图。

本机（Windows）读数：`verify.py --engine kani --report` 写出 1 项 `kani.toolchain` skip、
`ok=false`，理由是 `cargo` 的 `no such command: kani`；真实三条 harness 由 CI 的 ubuntu
job 跑。Kani 官方只支持 Linux / macOS，本机不装。
