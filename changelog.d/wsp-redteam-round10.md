### Fixed（wspace：第十轮红队 R40–R43 残差跳连标志的语义盲区）

- `Net::permute_rows` 拒绝目标层或下一层带 `resid` 的行置换（`Error::Wire`），避免只置换 `act` 而漏置换跳连通道导致行为静默改变；同步更新 Lean `WSPNetF32.residBlocksPermute` / `permuteRowsF` 与 `NetF32Vectors`（13 条 permute，含 3 条残差拒绝）。
- `Net::pre_activations` 在每层算完后应用 `residual::skip` 再把跳连后的激活传给下一层，并对行列不等的残差层返回 `Error::Shape`。
- `merge_vote` 拒绝 `resid` 不一致的两个网络，并在一名层均为残差时保留结果层的 `.residual()` 标志。
- `artifact_shard::split` 拒绝单层残差网，避免 WSP1 无 `resid` 语法导致分片合并后静默变成普通层。
- 新增 `tests/redteam_round10.rs`（R40–R43），`docs/security/WSP-REDTEAM-STACK.md` 更新为 46 条，`module_budget_baseline.json` 登记并收紧相关文件。
