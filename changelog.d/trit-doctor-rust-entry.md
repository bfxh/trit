### Changed（tools：doctor 主入口切 Rust `trit-doctor`）

- 新 crate `crates/trit-doctor`：七面探针 + Belnap 四值的 Rust 实现，作为 `tools/doctor.py` 的主入口；Python 版保留为 reference oracle，两版读数可在同一台机上对账。
- 暖态 0.110 s（6.1×），registry 命令探测去重 + `DirEntry` 元数据读取，压掉重复 stat。
- `tools/doctor.py` 的 git 面暖缓存改由 Rust 侧写 `.agent/trit-doctor-git-cache.json`（`.gitignore` 已收录，本机状态不入库）。
- 只读 git 探测不再制造 `index.lock` 假阳性（sandbox 修复）。
