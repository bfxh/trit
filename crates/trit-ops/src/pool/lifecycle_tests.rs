//! 池的生命周期：`Drop` 必须把每个 worker 收回来，不能把线程留在自旋里。
//!
//! 回归背景：worker 曾持有 `Arc<Pool>`，池的强引用永远到不了零 ⇒ `Drop` 不跑、
//! 线程永远自旋。后来把共享状态拆成 `Arc<Shared>`（worker 只拿它），`Drop` 停表 +
//! join；这里的断言就是「drop 返回时 alive == 0」。

use super::shared::Shared;
use super::*;
use std::sync::Arc;

fn alive(shared: &Arc<Shared>) -> usize {
    shared.alive()
}

#[test]
fn dropping_pool_joins_every_worker() {
    for _ in 0..8 {
        let pool = Pool::new(4);
        pool.run(|_| {});
        let shared = Arc::clone(&pool.shared);
        drop(pool);
        assert_eq!(alive(&shared), 0, "drop 返回后仍有 worker 在转：线程泄漏");
    }
}

#[test]
fn repeated_create_run_drop_does_not_accumulate_workers() {
    for _ in 0..32 {
        let pool = Pool::new(3);
        for _ in 0..4 {
            pool.run(|_| {});
        }
        let shared = Arc::clone(&pool.shared);
        drop(pool);
        assert_eq!(alive(&shared), 0, "每轮 drop 后都应清零");
    }
}

#[test]
fn pool_outliving_one_round_still_serves_later_rounds() {
    let pool = Pool::new(3);
    for _ in 0..10 {
        pool.run(|_| {});
    }
    let shared = Arc::clone(&pool.shared);
    assert_eq!(alive(&shared), 2, "3 线程池应有 2 个 worker 常驻");
    drop(pool);
    assert_eq!(alive(&shared), 0);
}
