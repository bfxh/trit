//! 「在池的作业里再调同一个池」会自锁：worker 在等自己派发的那个作业跑完，
//! 主线程在等 worker 收工，`run_lock` 还握在手上——不是慢，是永远不返回。
//!
//! 这种写法很容易出现在组合 API 里（作业体调用 `par_rows_mut` / `gemv`，它们内部
//! 又去取 `global()`）。与其线上挂死只能 kill，不如在派发口就把线程标记查出来，
//! panic 一条能直接定位的错。标记按池地址区分：作业里调**另一个**池是合法的。

use std::cell::Cell;

thread_local! {
    /// 当前线程正在为哪个池执行作业（空指针 = 不在任何作业里）。
    pub(super) static INSIDE: Cell<*const ()> = const { Cell::new(std::ptr::null()) };
}

pub(super) fn is_inside(pool: *const ()) -> bool {
    INSIDE.with(|c| c.get() == pool)
}

/// 标记本线程进入了 `pool` 的作业；`Guard` 落地（含 panic 展开）时恢复原标记。
pub(super) fn enter(pool: *const ()) -> Guard {
    let previous = INSIDE.with(|c| c.replace(pool));
    Guard(previous)
}

pub(super) struct Guard(*const ());

impl Guard {
    /// 在标记有效期内执行作业：主线程内联跑的那份作业也必须走这里，否则查不到标记。
    pub(super) fn call<R>(&self, f: impl FnOnce() -> R) -> R {
        f()
    }
}

impl Drop for Guard {
    fn drop(&mut self) {
        INSIDE.with(|c| c.set(self.0));
    }
}

/// 派发口的前置检查：本线程正为这个池执行作业时再 `run` 必然自锁。
pub(super) fn assert_not_nested(pool: *const ()) {
    assert!(
        !is_inside(pool),
        "在同一个池的作业里再调 Pool::run 会自锁（worker 等的就是当前作业）；\
         请把派发移到作业外，或换一个池"
    );
}

#[cfg(all(test, not(feature = "loom")))]
mod tests {
    use super::super::{Arc, Pool};
    use std::panic::{AssertUnwindSafe, catch_unwind};
    use std::sync::mpsc;
    use std::time::Duration;

    /// 真自锁时这个用例会永远不返回；看门狗把它变成 15 秒后的失败，而不是挂住 CI。
    fn with_watchdog<F: FnOnce() -> bool + Send + 'static>(f: F) -> bool {
        let (tx, rx) = mpsc::channel();
        std::thread::spawn(move || {
            let _ = tx.send(f());
        });
        rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false)
    }

    #[test]
    fn nested_run_on_same_pool_panics_instead_of_deadlocking() {
        assert!(with_watchdog(|| {
            let pool = Pool::new(2);
            let inner = Arc::clone(&pool);
            let outer = Arc::clone(&pool);
            let caught = catch_unwind(AssertUnwindSafe(move || {
                outer.run(move |_| {
                    inner.run(|_| {});
                });
            }));
            caught.is_err()
        }));
    }

    #[test]
    fn nested_run_on_another_pool_is_allowed() {
        assert!(with_watchdog(|| {
            let outer = Pool::new(2);
            let inner = Pool::new(2);
            outer.run(move |_| {
                inner.run(|k| {
                    std::hint::black_box(k);
                });
            });
            true
        }));
    }
}
