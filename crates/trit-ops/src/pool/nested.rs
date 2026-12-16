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
    /// 当前这一层作业所属的池是否有 `run_lock`（n > 1）。
    static LOCKED: Cell<bool> = const { Cell::new(false) };
}

pub(super) fn is_inside(pool: *const ()) -> bool {
    INSIDE.with(|c| c.get() == pool)
}

#[cfg(not(feature = "loom"))] // 只有非 loom 的等待图读它。
pub(super) fn locked() -> bool {
    LOCKED.with(Cell::get)
}

/// 标记本线程进入了 `pool` 的作业；`Guard` 落地（含 panic 展开）时恢复原标记。
pub(super) fn enter(pool: *const (), holds_lock: bool) -> Guard {
    let previous = INSIDE.with(|c| c.replace(pool));
    let previous_lock = LOCKED.with(|c| c.replace(holds_lock));
    Guard(previous, previous_lock)
}

pub(super) struct Guard(*const (), bool);

impl Guard {
    /// 在标记有效期内执行作业：主线程内联跑的那份作业也必须走这里，否则查不到标记。
    pub(super) fn call<R>(&self, f: impl FnOnce() -> R) -> R {
        f()
    }
}

impl Drop for Guard {
    fn drop(&mut self) {
        INSIDE.with(|c| c.set(self.0));
        LOCKED.with(|c| c.set(self.1));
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
#[path = "nested_tests.rs"]
mod tests;
