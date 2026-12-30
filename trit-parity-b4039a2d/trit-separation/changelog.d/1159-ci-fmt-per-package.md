### Fixed（CI 的 fmt 门改逐包，绕开 Windows 的 os error 206）

- `.github/workflows/ci.yml` 的 `Check formatting` 不再跑 `cargo fmt --all -- --check`，改成用
  `cargo metadata --no-deps` 取包名后逐包 `cargo fmt -p <包> -- --check`，末尾报「N 个包全绿」
  或「N 个包里有个红的」。
- 原因与 `changelog.d/1107-fmt-gate-per-package.md` 同一条：`--all` 把所有包攒进一次 cargo-fmt
  调用，Windows 上撞 CreateProcess 的命令行上限，报 `os error 206（文件名或扩展名太长）`。
  同一个 commit 在 ubuntu-latest 与本地都是绿的，只有 windows-latest 稳定红在这一步，
  且失败发生在 cargo-fmt 真正格式化任何文件之前。
- 覆盖面不变：`cargo metadata --no-deps` 列出的 52 个包逐个 `fmt --check`，本机实测 52/52 绿，
  与 `--all` 等价。
- 包列表拿不到时门直接红（`fmt: 拿不到包列表，门不能空跑`）：这道门空跑等于关闭，
  宁可红也不要静默变绿。
