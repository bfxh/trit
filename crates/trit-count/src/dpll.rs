//! Exact Boolean model counting by DPLL with component caching.
//!
//! The solver is deliberately small: unit propagation, connected-component
//! decomposition, a canonical residual key, and a memo table.  It is not a
//! competing SAT solver but the counting reference for the prototype.
//!
//! 每节点的传播走 `residue`：计数器 + 扁平出现表（CSR），一趟做完强制闭包与残基构造；子句表进入时已是规范形（`count_cnf` 整理一次，分支用 `insert_unit` 插回有序位置），
//! 不再逐节点重排全表（定序交给 `order`，缓冲复用）。实测（匹配族，交错 6 轮，节点/分支/组件/缓存逐位不变）：**1.21×**。
//! 第一版只换成计数器传播但用 `Vec<Vec<u32>>` 出现表，实测仅 1.05× —— 瓶颈是
//! **每节点 2(k+1) 次小分配**而不是扫描次数，扁平化才拿到收益。
//! 消融实测（同一份例子，把 `decompose` 强制走 `None`）否证了"省掉分解/拷贝是下一刀"的猜想：
//! 匹配族 8 对从 2.2 ms / 203 节点涨到 **23.1 ms / 10,019 节点**，12 对从 4.7 ms / 323 节点涨到
//! **1807 ms / 729,059 节点**（节点数 ×384）。分解的花费跟它省下的搜索不是同一量级，所以
//! µs/节点 随规模上升（10.7→47.9 µs）是**子问题变大**的正常结果，不是分解做多了。
//!
//! 2026-11-06 再一刀：残基子句表也扁平化 —— `Table` 是一段文字流加一张段起点表，
//! `residue` / `renumber` 不再为每条子句分配一个 `Vec`，`decompose` 只传段下标（不克隆子句）。
//! 用 `examples/matching_alloc_probe.rs` 同一把尺量：**allocs/节点从 164.1 / 925.5（8 对 / 40 对）
//! 变成 37.3 / 41.3**，也就是不再随规模增长。四个计数列逐位不变
//! （8 对 203/45/56/90-135 … 40 对 1163/237/344/570-807）。交错 4 轮的耗时：
//! **µs/节点 40 对 48.1 → 25.1（1.92×）**、8 对 9.9 → 6.6（1.51×），上升线从 4.9× 压到 3.8×
//! —— 剩下的增长来自子问题本身，不是分配。
//!
//! 第一版死在占位段上：`Table::sort` 重建表时少写一个 0，第一条真实子句被当成占位丢掉，
//! 症状是计数偏大（`tests/cnf_fuzz.rs` 的 432 条里有 88 条与穷举不一致），现在由 `dpll::tests`
//! 的四条不变量测试直接钉住，并已用"少写那个 0"的变异反证过它们真会红。
//!
//! 2026-12-10 再一刀：组件分组从 `HashMap<根变量, Vec<段下标>>` 换成「根变量 → 组号」数组。
//! 根必然是 `0..=k` 的变量号，直接下标就够，省掉每节点每条子句一次 SipHash 查表；而节点数
//! 远多于真的分裂成多组件的次数（40 对：1163 节点 / 344 次组件）。匹配族交错 6 轮：
//! **µs/节点 26.7 → 23.4~23.8（1.14×）**，40 对 31.1 → 27.2~27.7 ms，8 对 8.3 → 6.8~6.9 µs，
//! 节点 / 分支 / 组件 / 缓存四个计数逐位不变。
//! 试过并否掉的两刀（都量过，写在这里免得下次再走）：给缓存键换 Fx 风格逐元素哈希
//! （31.9 µs/节点 —— 逐元素乘转的依赖链比 SipHash 的 8 字节压缩还慢）；把 `residue` 的段视图
//! 摊平换成按需 `Table::clause`（24.5 µs/节点 —— 热循环里两次段表查表比一次连续读贵）。
//!
//! 2026-12-10 又一刀：`decompose` 给每个组件取变量时，先按「见过没」挡掉重复再排 —— 原来把
//! 全部文字一股脑 `collect` 再 `sort + dedup`，比较规模是文字数 L 而不是不同变量数 V
//! （匹配族同一节点 L ≈ 5V）。编号仍是升序，换号结果逐位相同。匹配族交错 4 轮：
//! **40 对 µs/节点 23.6 → 19.3（1.22×）**，8 对 6.8 → 6.4，八档全部 −6%～−18%，
//! 节点 / 分支 / 组件 / 缓存四个计数逐位不变。同轮试过并否掉：把缓存查询提到 `decompose`
//! 之前（分解过的节点从不写缓存，「能分解」与「键已存在」互斥，语义上成立）—— 实测
//! 25.2~26.2 µs，更慢：命中的都是深层小表，省下的分解很便宜，反倒让 344 个分解节点多付哈希。
//!
//! 2026-12-10 再一刀：把「每节点三遍全表」并成两遍 —— `residue` 写残基时顺手并连通块
//! （`parent` 直接带走），`decompose` 不再为「谁跟谁连通」单走一趟；组件变量集合与换号交给
//! `renumber` 在同一趟里算（`seen` / `map` 跨组件复用，不再每组件一次收集 + 排序 + 分配）。
//! 匹配族交错 5 轮：本轮 **19.4 → 17.5 µs/节点（1.11×）**，累计（含 #1221）23.6 → 17.5（1.35×），
//! 8 对 6.8 → 5.6，八档全部 −12%～−18%，四个计数逐位不变。
//!
//! 2026-12-11 再一刀：`residue` 的十几块短命缓冲（出现表、计数、trail、map …）挂到 `Counter` 上跨节点复用（`Scratch`），每节点分配从 ~19 次降到 4 次；读数见 `changelog.d`。

use std::collections::HashMap;

use crate::cnf::Cnf;

mod components;
mod heuristic;
mod order;
mod propagate;
mod residue;
mod saturate;
mod scratch;
mod table;

use components::{decompose, renumber};
use heuristic::{cache_key, choose_var};
use residue::residue;
use table::Table;

/// Solver counters.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct CountStats {
    /// Recursive nodes visited.
    pub nodes: u64,
    /// Cache lookups that hit.
    pub cache_hits: u64,
    /// Cache lookups that missed.
    pub cache_misses: u64,
    /// Nodes split into more than one component.
    pub components: u64,
    /// Branch decisions.
    pub branches: u64,
    /// 计数乘加达到 `u128` 上限、被饱和的次数。
    ///
    /// 非零表示 `count` 是 `u128::MAX`（下界），不是精确值；调用方必须如实报告，
    /// 不能把它当成普通计数去和别的引擎对拍（#591）。
    pub overflows: u64,
}

/// Result of counting a CNF.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct CountResult {
    /// Number of satisfying Boolean assignments.
    pub count: u128,
    /// Solver counters.
    pub stats: CountStats,
}

/// Counts all satisfying assignments of `cnf`.
#[must_use]
pub fn count_cnf(cnf: &Cnf) -> CountResult {
    let nested = normalize(&cnf.clauses, cnf.nvars); // 唯一一次全表规范形整理
    if nested.iter().any(Vec::is_empty) {
        return CountResult::default();
    }
    let clauses = Table::from_nested(&nested);
    let mut counter = Counter {
        cache: HashMap::new(),
        stats: CountStats::default(),
        scratch: scratch::Scratch::default(),
    };
    let count = counter.count_core(&clauses, cnf.nvars);
    CountResult {
        count,
        stats: counter.stats,
    }
}

struct Counter {
    cache: HashMap<Vec<i32>, u128>,
    stats: CountStats,
    scratch: scratch::Scratch,
}

impl Counter {
    fn count_core(&mut self, clauses: &Table, k: usize) -> u128 {
        self.stats.nodes += 1;
        // 进来的子句表已经是规范形（见 `count_cnf` 与 `insert_unit`），不再逐节点重排。
        // residue 顺手把变量压成 1..=m 的新编号：省掉一次全表复制与一次重排。
        let (mut numbered, m, assigned, parent) = match residue(clauses, k, &mut self.scratch) {
            Some(got) => got,
            None => return 0,
        };
        let free_factor = self.exp2(k - assigned - m);

        if m == 0 {
            return free_factor;
        }

        if let Some(parts) = decompose(&numbered, parent) {
            self.stats.components += 1;
            let mut product = free_factor;
            // 一份 scratch 走完所有组件：变量集合与发号由 `renumber` 顺手算出来，
            // 不必先给每个组件收集一遍变量再排序。
            let mut seen = vec![false; m + 1];
            let mut map = vec![0i32; m + 1];
            for indices in parts {
                let (local, vars) = renumber(&numbered, &indices, &mut seen, &mut map);
                let part = self.count_core(&local, vars);
                product = self.mul(product, part);
            }
            return product;
        }

        let key = cache_key(&numbered, m);
        if let Some(cached) = self.cache.get(&key) {
            self.stats.cache_hits += 1;
            return self.mul(free_factor, *cached);
        }
        self.stats.cache_misses += 1;

        let branch = choose_var(&numbered, m);
        self.stats.branches += 1;
        // 两个子节点共用这一份表：插单位子句 → 递归 → 原位摘掉 → 插反面。
        // 省下的是每个分支节点一次全表复制（分支数 ≈ 节点数的一半）。
        let at = numbered.insert_unit(branch as i32);
        let positive = self.count_core(&numbered, m);
        numbered.remove_unit(at);
        let at = numbered.insert_unit(-(branch as i32));
        let negative = self.count_core(&numbered, m);
        numbered.remove_unit(at);
        let total = self.add(positive, negative);
        self.cache.insert(key, total);
        self.mul(free_factor, total)
    }
}

/// Sorts, deduplicates, and drops tautological clauses.
fn normalize(clauses: &[Vec<i32>], k: usize) -> Vec<Vec<i32>> {
    let mut out = Vec::with_capacity(clauses.len());
    for clause in clauses {
        let mut lits = clause.clone();
        lits.sort_unstable_by_key(|lit| (lit.unsigned_abs(), *lit < 0));
        lits.dedup();
        debug_assert!(lits.iter().all(|lit| lit.unsigned_abs() as usize <= k));
        if lits.windows(2).any(|pair| pair[0] == -pair[1]) {
            continue;
        }
        out.push(lits);
    }
    out.sort();
    out
}

#[cfg(test)]
mod tests;
