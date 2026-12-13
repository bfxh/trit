//! 跨池嵌套成环的检测。
//!
//! 同池自锁由 [`super::nested`] 的线程标记拦；但 A 的作业里跑 B、B 的作业里再跑 A，
//! 每个线程单看自己的标记都是"换了个池"，合起来却互相握着对方的 `run_lock`：
//! A 的 `run` 等作业返回，作业等 B 的 `run`，B 的作业又等 A 的 `run_lock`。
//!
//! 单线程的"持有链"看不见别的线程，所以这里维护一张进程级的等待图：每次
//! **在作业里**发起 `run(Q)`，就加一条 `P → Q`（P 是当前作业所属的池），
//! 加边后从 Q 出发找是否已有回到 P 的路径；有就是成环，立刻 panic，绝不去拿锁。
//! 顶层 `run` 没有父节点，不加边，热路径不碰全局锁。

use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};

static GRAPH: OnceLock<Mutex<Graph>> = OnceLock::new();

#[derive(Default)]
struct Graph {
    /// `edges[p][q]` = 当前有多少个 P 的作业正阻塞在 `run(Q)` 里（含等 Q 的锁）。
    edges: HashMap<usize, HashMap<usize, usize>>,
}

/// 一次嵌套 `run` 的边；落地（含 panic 展开）时把计数减回去。
pub(super) struct Link {
    parent: Option<usize>,
    child: usize,
}

/// 在派发 `child` 之前登记 `current_job_pool → child` 这条等待边。
///
/// 必须在拿 `run_lock` **之前**调用：成环时在这里就 panic，不能先去阻塞。
pub(super) fn enter(child: *const ()) -> Link {
    let child = child as usize;
    let parent = super::nested::INSIDE.with(|c| c.get());
    if parent.is_null() {
        return Link {
            parent: None,
            child,
        };
    }
    let parent = parent as usize;
    let mut graph = graph().lock().unwrap_or_else(|e| e.into_inner());
    graph.add(parent, child);
    if let Some(path) = graph.path(child, parent) {
        graph.remove(parent, child);
        drop(graph);
        panic!("{}", message(parent, path));
    }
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

impl Graph {
    fn add(&mut self, from: usize, to: usize) {
        *self.edges.entry(from).or_default().entry(to).or_insert(0) += 1;
    }

    fn remove(&mut self, from: usize, to: usize) {
        let Some(out) = self.edges.get_mut(&from) else {
            return;
        };
        if let Some(n) = out.get_mut(&to) {
            *n -= 1;
            if *n == 0 {
                out.remove(&to);
            }
        }
        if out.is_empty() {
            self.edges.remove(&from);
        }
    }

    /// 从 `from` 出发找一条到 `to` 的路径；`from == to` 也算（自环）。
    fn path(&self, from: usize, to: usize) -> Option<Vec<usize>> {
        if from == to {
            return Some(vec![from]);
        }
        let mut seen = HashMap::from([(from, from)]);
        let mut stack = vec![from];
        while let Some(node) = stack.pop() {
            let Some(next) = self.edges.get(&node) else {
                continue;
            };
            for &peer in next.keys() {
                if seen.contains_key(&peer) {
                    continue;
                }
                seen.insert(peer, node);
                if peer == to {
                    let mut path = vec![peer];
                    let mut cursor = node;
                    while cursor != from {
                        path.push(cursor);
                        cursor = seen[&cursor];
                    }
                    path.push(from);
                    path.reverse();
                    return Some(path);
                }
                stack.push(peer);
            }
        }
        None
    }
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
