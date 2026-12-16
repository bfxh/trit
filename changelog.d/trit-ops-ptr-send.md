### Fixed（`Ptr` 不再是公开的跨线程裸指针包装）

- `pool::Ptr` 改为 crate 内可见，`Ptr::new` 不再对外；`par_rows_mut` 增加 `T: Send` 约束。此前外部可以用安全构造器把任意 `*mut T` 包成 `Send + Sync`，是公开的健全性漏洞。
- `Ptr` 的 `Send`/`Sync` 只在 `T: Send` 时成立，与「每个元素只交给一个 worker」的契约一致；`Cell<T>` 这类 `Send + !Sync` 的元素仍然可用。
