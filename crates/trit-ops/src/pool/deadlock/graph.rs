//! 等待图：节点是池地址，边 `P → Q` 表示 P 的作业正等 Q 的 `run` 返回。
//!
//! 边带 `locked`：两端只要有一个池有 `run_lock`，这条边就参与“真锁等待”。
//! 只有包含 locked 边的环才判死锁；纯 n=1 的环是内联递归，允许它靠自身终止。

use std::collections::HashMap;

#[derive(Default)]
pub(super) struct Graph {
    edges: HashMap<usize, HashMap<usize, Edge>>,
}

#[derive(Clone, Copy, Default)]
struct Edge {
    count: usize,
    locked: bool,
}

impl Graph {
    pub(super) fn add(&mut self, from: usize, to: usize, locked: bool) {
        let edge = self.edges.entry(from).or_default().entry(to).or_default();
        edge.count += 1;
        edge.locked |= locked;
    }

    pub(super) fn remove(&mut self, from: usize, to: usize) {
        let Some(out) = self.edges.get_mut(&from) else {
            return;
        };
        let Some(edge) = out.get_mut(&to) else {
            return;
        };
        edge.count -= 1;
        if edge.count == 0 {
            out.remove(&to);
        }
        if out.is_empty() {
            self.edges.remove(&from);
        }
    }

    /// 从 `from` 找一条到 `to` 的路径；同时返回路径上是否有一条 locked 边。
    /// `from == to` 视为自环，按 locked 处理（同池嵌套在此之前已被拦下）。
    pub(super) fn path(&self, from: usize, to: usize) -> Option<(Vec<usize>, bool)> {
        if from == to {
            return Some((vec![from], true));
        }
        // 状态是 (节点, 路径上是否已含 locked 边)：同一节点可能先以 unlocked
        // 到达、后以 locked 到达，必须分别记录，否则会漏掉带锁的环。
        let mut seen = HashMap::from([((from, false), (from, false))]);
        let mut stack = vec![(from, false)];
        while let Some((node, node_locked)) = stack.pop() {
            let Some(next) = self.edges.get(&node) else {
                continue;
            };
            for (&peer, edge) in next {
                let locked = node_locked || edge.locked;
                let state = (peer, locked);
                if seen.contains_key(&state) {
                    continue;
                }
                seen.insert(state, (node, node_locked));
                if peer == to {
                    let mut states = vec![state];
                    let mut cursor = state;
                    while cursor.0 != from {
                        let prev = seen[&cursor];
                        states.push(prev);
                        cursor = prev;
                    }
                    states.reverse();
                    return Some((states.into_iter().map(|(p, _)| p).collect(), locked));
                }
                stack.push(state);
            }
        }
        None
    }
}
