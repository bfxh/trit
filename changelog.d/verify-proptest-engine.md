### Added（M4.3：proptest 引擎与 Kani 进阶 required）

M4.2 让 `engines[]` 里有了 Kani，但还缺第三类引擎；这一件补 proptest，并把 Kani 从
「CI 每轮跑」提升为 GitHub 真正拦的必需检查。

- `crates/trit-core/tests/proptest_algebra.rs`：三套代数各六条定律，共 18 个测试：
  `not_involution`、`and_commutes`、`or_commutes`、`de_morgan`、`and_idempotent`、
  `or_idempotent`；输入用 `(0u8..3)` 映射三值，每模块 256 例。模块名
  `kleene` / `lukasiewicz` / `bochvar` 同时是 `cargo test` 的过滤词。
- `scripts/verify.py`：`--engine` 增加 `proptest`；按三个模块各跑一次
  `cargo test -p trit-core --test proptest_algebra <模块>`，每条只认
  `test result: ok. N passed` 且 `N > 0`，写 `proptest.<模块>` 记录。Windows 上
  proptest 改用已装的 GNU 工具链（`1.100.0-x86_64-pc-windows-gnu`）：Verus 环境固定
  MSVC，而没有 Visual Studio 的机器上 MSVC 不能链接。
- `.github/workflows/proptest.yml`：ubuntu-latest 跑 `--engine proptest` 写
  `proptest-report.json`，同一道 `verify_report_gate.py --strict` 判红绿。
- `.github/required-checks.txt`：Kani required 的登记延后。`branch protect --apply`
  因 12 个开着的旧 PR（#1284–#1294、#1198）的 head 没有 `kani.yml` 而拒推：设成必需
  会把它们永久卡在「等一个不会上报的检查」。清单先维持 23 条，等队列清空或逐个
  `gitflow pr sync` 带来 workflow 后再加。proptest job 同样暂不进 required，留到 M4.4。
- `docs/engineering/VERIFICATION.md`：补 `--engine proptest`、proptest CI 段与 M4 路线图。

本机读数：`verify.py --engine proptest --report` → 三条全 pass，各 6 个测试、共 18 个；
`verify_report_gate.py --strict` 绿。
