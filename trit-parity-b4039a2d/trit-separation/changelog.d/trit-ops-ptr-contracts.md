### Fixed（把 Ptr/par_rows_mut 的线程契约钉成编译期门禁）

- `par_rows_mut` 增加 compile_fail 文档：`Rc<_>` 这类 `!Send` 元素必须编译失败，防止把 `T: Send` 删回去。
- 新增 `tests/pool_contracts.rs`：`Pool: Send + Sync` 编译期成立；`Cell<T>` 这类 `Send + !Sync` 元素仍可安全分片。
- rows 分片用例拆到 `rows_tests.rs`，给 compile_fail 文档腾行数预算。
