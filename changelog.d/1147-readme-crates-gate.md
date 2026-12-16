### Docs（README「稳定 API」表改口径，并加一道会自己判红的对账门）

- `README.md` 那张表的口径从「可发布到 crates.io，N 个」改成「对外承诺的子集，N 个，均可发布到 crates.io」：它本来就是精选子集（`trit-log` / `trit-fsguard` / `trit-fmt` / `trit-data` / `trit-embedded` 可发布但不上表），旧措辞却在暗示「全量」。
- 删掉 `trit-orch` 一行——它已 `publish = false`，挂在「可发布」表里会让读者照着 `cargo add` 撞 404。
- 新增 `scripts/readme_crates.py`：判三件事（表头计数 == 表内行数、每行都有 `crates/<name>/Cargo.toml`、每行都没被 `publish = false` / `[]` 禁掉，含 `publish.workspace = true` 的继承情形），带 `--self-test`（1 个正例 + 计数不符 / 不存在 / publish=false / 重复行 4 个反例）。接进 CI 的 `docs gates` job，不新增 job、不动必需检查清单。
