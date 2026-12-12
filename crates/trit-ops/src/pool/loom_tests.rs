//! loom 模型检查：2 线程池的「派发 → 自旋等 pending → 停表 → join」把所有交错走一遍。
//!
//! 只跑 `--features loom cargo test -p trit-ops --lib loom`；它证明的是
//! epoch/pending 的 Release/Acquire 握手与 `Drop` 的停表顺序没有坏交错，不是性能测试。

use super::*;

#[test]
fn dispatch_and_drop_have_no_bad_interleaving() {
    loom::model(|| {
        let pool = Pool::new(2);
        pool.run(|_| {});
        drop(pool);
    });
}
