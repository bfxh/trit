### Fixed（wspace：第十一轮红队 R44–R47 残差拓扑的线格式、校验和、差集与 JSON 索引盲区）

- WSP1 规范层头新增 `layer N resid`，`from_wsp` 解析后恢复 `.residual()`；普通网 WSP1 文本与既有校验和逐字节不变，`checksum` 现在覆盖 `resid`，证书摘要、任务基准与审计重放绑定跳连拓扑（R44）。
- `to_wsp2` 拒绝残差层（`Error::Wire`），不再把残差网静默写成普通 WSP2；Lean `WSPWire.WLayer` 增加 `resid` 字段并新增 `toWsp2_residualFile`，`Wsp2WireVectors` 同步重新生成（R45）。
- `Patch::diff` 在逐层循环开始拒绝 `resid` 不一致的网络（`Error::Wire`），不再对仅拓扑不同的网返回空补丁（R46）。
- `BlockIndex::from_json` 在解析条目与预分配前执行 `MAX_LAYERS = 4096` 上限检查；Lean `WSP2IndexJson.indexFromJson` 同步拒绝分支（R47）。
- 新增 `tests/redteam_round11.rs`（R44–R47），`docs/security/WSP-REDTEAM-STACK.md` 更新为 50 条，`WSP-HANDOFF.md` 与 `lean/README.md` 同步。
