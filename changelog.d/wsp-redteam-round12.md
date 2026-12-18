### Fixed（wspace：第十二轮红队 R48–R50 残差层在导出与分片合并中的静默丢失）

- `export-safetensors` 与 `export-safetensors-dir` 在写出任何张量前检查 `Layer::is_residual()`，残差层直接报错且不生成目标文件（R48）。
- GGUF 目录读取 `read_source` 拒绝残差单层 WSP1，覆盖 `export-gguf` 与 `gguf-audit` 两条路径（R49）。
- `artifact_shard::join` 拒绝包含 `resid` 标志的分片，不再静默重建普通层；普通分片合并与 WSP1 往返保持不变（R50）。
- 新增 `tests/redteam_round12.rs`（R48–R50），`docs/security/WSP-REDTEAM-STACK.md` 更新为 53 条，`WSP-HANDOFF.md` 同步。
