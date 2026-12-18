### Fixed（release_verify：符号链接清单与 gh 参数注入加固）

- `verify_assets` 现在显式拒绝本身是符号链接的 `SHA256SUMS`，不再通过 `is_file()` 跟随链接读取目录外的清单。
- `_collect_provenance_files` 拒绝以 `-` 开头的资产文件名，同时传给 `gh attestation verify` / `download` 的资产路径改为绝对路径，避免恶意文件名被 `gh` 解析成命令行选项。
- 自测补上符号链接清单、`-` 开头文件名拒绝、绝对路径传递与对应 mutation 用例。
