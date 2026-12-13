//! 闭包捕获值的 `Drop` 是用户代码：它在 `run` 收尾时 panic，不能把 `run_lock` 毒化。

use std::panic::{AssertUnwindSafe, catch_unwind};
use trit_ops::pool::Pool;

struct DropBomb;

impl Drop for DropBomb {
    fn drop(&mut self) {
        panic!("closure drop bomb");
    }
}

#[test]
fn closure_drop_panic_does_not_poison_the_pool() {
    let pool = Pool::new(2);
    let bomb = DropBomb;
    let caught = catch_unwind(AssertUnwindSafe(|| {
        pool.run(move |_| {
            let _ = &bomb;
        });
    }));
    assert!(caught.is_err(), "DropBomb 的 panic 必须传到调用方");
    // 旧实现会在持 run_lock 时丢闭包，panic 把 run_lock 毒化，这一行直接 panic。
    pool.run(|_| {});
}
