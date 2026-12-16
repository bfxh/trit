### trit-gpu：宿主侧 `FitBounds` 约束与 `try_run` 结构化拒收

`MatmulShape` 在开设备、生成输入或构造 uniform 之前校验 `main_tiled` Lean 证明依赖的
u32 不溢出前提（`m*n`、`m*words`、`n*words`、`words+7` 均 `< 2^32`），并额外要求
正维度、`k <= i32::MAX`（i32 累加器）及 31 格边距（寄存器阻塞内核的 tile 基址）。
`matmul::try_run` 返回 `Result<Option<MatmulReport>, ShapeError>`，`matmul::run` 保留原签名
但遇到非法形状给出明确 panic；`Inputs::generate/from_dense` 同样拒绝越界形状。
`mask2::plan` 与 `Session::new` 共用同一校验，uniform 参数不再做截断式 `as u32`。
新增 `shape.rs` 单测与 `matmul_fit_bounds` 集成测试，覆盖四条边界与各内核乘积上限。
