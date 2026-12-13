### Changed（锁 unwrap 进危险门）

- 新增危险门规则 `lock-unwrap`：产品代码里 `.lock()/.read()/.write().unwrap()` 一律红，要么走带恢复的取锁 helper（`pool/lock.rs` 的做法），要么在 ALLOW 表登记为什么这里必须 fail-fast。现状扫描 2334 文件 0 findings，规则用来防回归。
- 自审夹具加 `bad_lock_unwrap.rs` 与 `good_lock_recover.rs`：前者必须红，后者（`unwrap_or_else(into_inner)`）必须不红。
