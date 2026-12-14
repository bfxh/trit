//! 跨池嵌套成环的检测。
//!
//! 同池自锁由 [`super::nested`] 的线程标记拦；跨池 A→B→A 则互相握着对方的 `run_lock`：A 的 `run` 等作业返回，作业等 B 的 `run`，B 的作业又等 A 的 `run_lock`。
//! 每次**在作业里**发起 `run(Q)` 就加一条 `P → Q`；判环在**真要阻塞**时（`run_lock` 试拿失败）才做：锁空着就没人等。
//! 节点是「池 + 执行线程」：单线程池的 `run` 由调用线程内联执行，两个线程同时内联同一个池不会混成一个节点。

mod graph;

use graph::Graph;
use std::sync::{Mutex, OnceLock};

static GRAPH: OnceLock<Mutex<Graph>> = OnceLock::new();

#[derive(Clone, Copy, PartialEq, Eq, Hash)]
pub(super) struct Node {
    pub(super) pool: usize,
    pub(super) thread: u64,
}

pub(super) fn node(pool: usize, locked: bool) -> Node {
    Node {
        pool,
        thread: if locked { 0 } else { super::thread_key::key() },
    }
}

/// 一次嵌套 `run` 的边；落地（含 panic 展开）时把计数减回去。
pub(super) struct Link {
    parent: Option<Node>,
    child: Node,
}

/// 真要去等 `child` 的 `run_lock` 时才查环；边本身先登记，别的线程靠它看见等待。
pub(super) fn assert_acyclic(child: usize, child_locked: bool) {
    let parent = super::nested::INSIDE.with(|c| c.get());
    if parent.is_null() {
        return;
    }
    let parent = node(parent as usize, super::nested::locked());
    let graph = graph().lock().unwrap_or_else(|e| e.into_inner());
    if let Some((path, true)) = graph.path(node(child, child_locked), parent) {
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
            child: node(child, child_locked),
        };
    }
    let parent_locked = super::nested::locked();
    let parent = node(parent as usize, parent_locked);
    let child = node(child, child_locked);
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

fn message(parent: Node, mut path: Vec<Node>) -> String {
    path.push(parent); // child→…→parent，补上成环的 parent→child 就是完整环。

    let chain = path.iter().map(|&n| tag(n)).collect::<Vec<_>>().join(" → ");
    format!(
        "检测到跨池嵌套成环，继续跑会永久挂死：{chain}；\
         环上每个 run 都在等下一个池的 run 返回。请把其中一次 run 移到作业外，\
         或让这两条链共用同一个池"
    )
}

fn tag(node: Node) -> String {
    if node.thread == 0 {
        format!("{:#x}", node.pool)
    } else {
        format!("{:#x}@t{}", node.pool, node.thread)
    }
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
}
