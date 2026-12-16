//! 池的公开契约：`Pool` 能跨线程共享；`par_rows_mut` 接受 `Send + !Sync` 元素。

use std::cell::Cell;
use trit_ops::pool::{Pool, par_rows_mut};

fn assert_send_sync<T: Send + Sync>() {}

#[test]
fn pool_is_send_and_sync() {
    assert_send_sync::<Pool>();
}

#[test]
fn par_rows_mut_accepts_send_not_sync_elements() {
    let mut rows: Vec<Cell<u32>> = (0..64).map(|_| Cell::new(0)).collect();
    // SAFETY: 每个元素只被一个 worker 拿到，互不重叠。
    unsafe {
        par_rows_mut(rows.as_mut_ptr(), rows.len(), |p, _| {
            let cell = &*p;
            cell.set(cell.get() + 1);
        });
    }
    assert!(rows.iter().all(|c| c.get() == 1));
}
