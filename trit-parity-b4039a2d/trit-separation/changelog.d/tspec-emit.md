### Added（`.tspec` 的 C / Lean 产物）

- `trit_ir::emit`：同一份 `.tspec` 生成 C 片段与 Lean 定理，两个目标都用前缀全括号打印，没有优先级陷阱。
- 生成时把产物正文读回来、重建成 IR，再和规格做一次全枚举比对；不等价直接判错，不落文件。
- 示例 `examples/tspec_emit.rs`：`--out-dir` 落文件，`--check` 在本机找到 `cc` / `lean` 时真编译、真证明。
- `spec.rs` 拆成 `spec.rs`（公开面）+ `spec/lower.rs`（解析与实例化），公开 API 不变。
- 测试 7 条：两目标往返、改算子被拒、断言不成立不出产物、Lean 禁词、确定性、三代数、`cc` 存在时逐位对拍。
