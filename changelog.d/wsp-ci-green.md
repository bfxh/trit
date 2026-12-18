### Fixed（wspace：Lean 对拍跨平台确定性与职责面台账）

- `repair/softplus.rs` 与 `lean_vectors/repair_search.rs` 的 `softplus` 改用纯 Rust `libm`（`log1pf(expf(v))`），消除不同平台 / glibc 版本 `f32::exp` / `ln_1p` 的 ±1 ulp 漂移，使 `RepairSearchVectors` 的 `energy` 位模式跨平台逐位一致；`Cargo.toml` / `Cargo.lock` 登记 `libm 0.2.16`。
- 重新生成 `scripts/god_object_surface.json`，登记新增的 `net_f32.rs` / `repair_search.rs` 向量类型与 `semantic/gate.rs::LowRankGate` 职责面条目，并收紧陈旧上限。
