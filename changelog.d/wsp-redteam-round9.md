### Fixed（wspace：第九轮红队 R35–R39 公共构造入口面积溢出与分配护栏）

- `LowRankResidual::build`、`safetensors::write_tensors`、`Layer::from_f32` 的面积计算统一走 `net/shape.rs::checked_area`，消除 `rows * cols` 裸乘在 debug 下的溢出 panic 与 release 下的回绕校验绕过。
- `Layer::new` 改为按调用方传入的 `bias.len()` 预置默认 scale，形状不匹配时不再先按 `rows` 分配。
- 新增 `net/alloc.rs::checked_alloc_area`（`1 << 24` 元素上限，与 WSP1 `codec::sizes::MAX_ELEMS` 同口径），`Layer::zeros` / `Net::zeros` / `Net::random` 先校验面积与上限再分配，`Net::random` 同时消除 `rows * cols` 溢出。
- 新增 `tests/redteam_round9.rs`（R35–R39），`docs/security/WSP-REDTEAM-STACK.md` 更新为 42 条，`module_budget_baseline.json` 登记 `net/alloc.rs` 并收紧 `residual.rs` / `safetensors.rs`。
