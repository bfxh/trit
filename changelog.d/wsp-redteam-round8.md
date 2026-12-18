### Fixed（wspace：第八轮红队 R32–R34 索引读取守卫与二次方放大）

- `BlockIndex` 的手工构造可绕过 `from_json` 几何校验：新增 `wsp2/read_guard.rs`，`BlockIndex::layer()` 在取层前统一重跑本层 `geom::check_layer`，切片与流式读入口覆盖溢出 / 越界 / 行块覆盖检查并返回 `Error::Wire`。
- `plan::verify_plan` 的重复步骤检查由 `Vec::contains` 改为 `HashSet`（拆出 `plan/verify.rs`），消除伪造计划上的 O(n²) CPU 放大，复核语义保持不变。
- `wsp2` 多行块读取改为 `partition_point` 二分定位，`read_rows` / `read_rows_io` 不再对每个行块线性扫描，消除合法多块索引的 O(B²) 放大。
- 新增 `tests/redteam_round8.rs`（R32–R34），`docs/security/WSP-REDTEAM-STACK.md` 更新为 37 条，`.github/lean-scope.txt` 补入 `plan/verify.rs` 与 `wsp2/read_guard.rs`。
