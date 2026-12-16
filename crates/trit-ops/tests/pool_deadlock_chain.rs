//! 跨池成链但不成环必须放行（从 `deadlock::tests` 挪出，单文件行数预算所限）。

use std::sync::Arc;
use std::sync::mpsc;
use std::time::Duration;
use trit_ops::pool::Pool;

#[test]
fn cross_pool_chain_without_cycle_is_allowed() {
    let (tx, rx) = mpsc::channel();
    std::thread::spawn(move || {
        let a = Pool::new(2);
        let b = Pool::new(2);
        let c = Pool::new(2);
        let (b_in, c_in) = (Arc::clone(&b), Arc::clone(&c));
        a.run(move |_| {
            let b_in = Arc::clone(&b_in);
            let c_in = Arc::clone(&c_in);
            b_in.run(move |_| {
                c_in.run(|_| {});
            });
        });
        let _ = tx.send(true);
    });
    assert!(rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false));
}
