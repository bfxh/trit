//! 跨池嵌套成环的检测。
//!
//! 同池自锁由 [`super::nested`] 的线程标记拦；跨池 A→B→A 则互相握着对方的 `run_lock`：A 的 `run` 等作业返回，作业等 B 的 `run`，B 的作业又等 A 的 `run_lock`。
//! 这里维护一张进程级的等待图：每次**在作业里**发起 `run(Q)` 就加一条 `P → Q`。
//! 判环放在**真要阻塞**的那一刻（`run_lock` 试拿失败）才做：锁空着就没人等，不存在死锁；纯 n=1 的环允许自终止。

mod graph;

use graph::Graph;
use std::sync::{Mutex, OnceLock};

static GRAPH: OnceLock<Mutex<Graph>> = OnceLock::new();

/// 一次嵌套 `run` 的边；落地（含 panic 展开）时把计数减回去。
pub(super) struct Link {
    parent: Option<usize>,
    child: usize,
}

/// 真要去等 `child` 的 `run_lock` 时才查环；边本身先登记，别的线程靠它看见等待。
pub(super) fn assert_acyclic(child: usize) {
    let parent = super::nested::INSIDE.with(|c| c.get());
    if parent.is_null() {
        return;
    }
    let parent = parent as usize;
    let graph = graph().lock().unwrap_or_else(|e| e.into_inner());
    if let Some((path, true)) = graph.path(child, parent) {
        panic!("{}", message(parent, path));
    }
}

/// 在派发 `child` 前登记 `current_job_pool → child`：必须在拿 `run_lock` 之前，也要在 `n == 1` 内联分支之前。
pub(super) fn enter(child: *const (), child_locked: bool) -> Link {
    let child = child as usize;
    let parent = super::nested::INSIDE.with(|c| c.get());
    if parent.is_null() {
        return Link {
            parent: None,
            child,
        };
    }
    let parent = parent as usize;
    let parent_locked = super::nested::locked();
    let mut graph = graph().lock().unwrap_or_else(|e| e.into_inner());
    graph.add(parent, child, parent_locked || child_locked);
    Link {
        parent: Some(parent),
        child,
    }
}

impl Drop for Link {
    fn drop(&mut self) {
        let Some(parent) = self.parent else { return };
        let mut graph = graph().lock().unwrap_or_else(|e| e.into_inner());
        graph.remove(parent, self.child);
    }
}

fn graph() -> &'static Mutex<Graph> {
    GRAPH.get_or_init(|| Mutex::new(Graph::default()))
}

fn message(parent: usize, mut path: Vec<usize>) -> String {
    // path 是 child→…→parent；补上成环的那条 parent→child，读起来就是完整的环。
    path.push(parent);
    let chain = path
        .iter()
        .map(|p| format!("{p:#x}"))
        .collect::<Vec<_>>()
        .join(" → ");
    format!(
        "检测到跨池嵌套成环，继续跑会永久挂死：{chain}；\
         环上每个 run 都在等下一个池的 run 返回。请把其中一次 run 移到作业外，\
         或让这两条链共用同一个池"
    )
}

#[cfg(all(test, not(feature = "loom")))]
mod tests {
    use super::super::{Arc, Pool};
    use std::panic::{AssertUnwindSafe, catch_unwind};
    use std::sync::mpsc;
    use std::time::Duration;

    /// 真死锁时用例不会返回；看门狗把它变成 15 秒后的失败，而不是挂住 CI。
    fn with_watchdog<F: FnOnce() -> bool + Send + 'static>(f: F) -> bool {
        let (tx, rx) = mpsc::channel();
        std::thread::spawn(move || {
            let _ = tx.send(f());
        });
        rx.recv_timeout(Duration::from_secs(15)).unwrap_or(false)
    }

    #[test]
    fn cross_pool_cycle_panics_instead_of_deadlocking() {
        assert!(with_watchdog(|| {
            let a = Pool::new(2);
            let b = Pool::new(2);
            let (a_in, a_back) = (Arc::clone(&a), Arc::clone(&a));
            let b_in = Arc::clone(&b);
            let caught = catch_unwind(AssertUnwindSafe(move || {
                a_in.run(move |_| {
                    let b_in = Arc::clone(&b_in);
                    let a_back = Arc::clone(&a_back);
                    b_in.run(move |_| {
                        a_back.run(|_| {});
                    });
                });
            }));
            caught.is_err()
        }));
    }

    #[test]
    fn cross_pool_chain_without_cycle_is_allowed() {
        assert!(with_watchdog(|| {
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
            true
        }));
    }
}
