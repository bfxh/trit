//! Exact Boolean model counting by DPLL with component caching.
//!
//! The solver is deliberately small: unit propagation, connected-component
//! decomposition, a canonical residual key, and a memo table.  It is not a
//! competing SAT solver; it is the counting reference for the prototype.
//!
//! 每节点的传播走 `residue`：计数器 + 扁平出现表（CSR），一趟同时做完强制闭包与残基构造，
//! 子句表进入时已是规范形（`count_cnf` 整理一次，分支用 `insert_unit` 插回有序位置），
//! 不再逐节点重排全表。实测（匹配族，交错 6 轮，节点/分支/组件/缓存逐位不变）：
//! **1.21×**，八档全部 −13%～−19%。第一版只换成计数器传播但用 `Vec<Vec<u32>>` 出现表，
//! 实测仅 1.05× —— 瓶颈是**每节点 2(k+1) 次小分配**而不是扫描次数，扁平化才拿到收益。
//!
//! 消融实测（同一份例子，把 `decompose` 强制走 `None`）否证了"省掉分解/拷贝是下一刀"的猜想：
//! 匹配族 8 对从 2.2 ms / 203 节点涨到 **23.1 ms / 10,019 节点**，12 对从 4.7 ms / 323 节点涨到
//! **1807 ms / 729,059 节点**（节点数 ×384）。分解本身的花费跟它省下的搜索比不是同一量级，
//! 所以 µs/节点 随规模上升（10.7→47.9 µs）是**子问题变大**的正常结果，不是分解做多了。
//!
//! 2026-11-06 再一刀：残基子句表也扁平化 —— `Table` 是一段文字流加一张段起点表，
//! `residue` / `renumber` 不再为每条子句分配一个 `Vec`，`decompose` 只传段下标（不克隆子句）。
//! 用 `examples/matching_alloc_probe.rs` 同一把尺量：**allocs/节点从 164.1 / 925.5（8 对 / 40 对）
//! 变成 37.3 / 41.3**，也就是不再随规模增长。四个计数列逐位不变
//! （8 对 203/45/56/90-135 … 40 对 1163/237/344/570-807）。交错 4 轮的耗时：
//! **µs/节点 40 对 48.1 → 25.1（1.92×，四次重复的极差分别是 47.4–49.1 与 24.8–25.3）**、
//! 8 对 9.9 → 6.6（1.51×），上升线从 4.9× 压到 3.8×
//! —— 剩下的增长来自子问题本身，不是分配。
//!
//! 第一版死在占位段上：`Table::sort` 重建表时少写一个 0，第一条真实子句被当成占位丢掉，
//! 症状是计数偏大（`tests/cnf_fuzz.rs` 的 432 条里有 88 条与穷举不一致）。
//! 现在由 `dpll::tests` 的四条不变量测试直接钉住，并已用"少写那个 0"的变异反证过它们真会红。
//!
//! 2026-12-10 再一刀：组件分组从 `HashMap<根变量, Vec<段下标>>` 换成「根变量 → 组号」数组。
//! 根必然是 `0..=k` 的变量号，直接下标就够，省掉每节点每条子句一次 SipHash 查表；而节点数
//! 远多于真的分裂成多组件的次数（40 对：1163 节点 / 344 次组件）。匹配族交错 6 轮：
//! **µs/节点 26.7 → 23.4~23.8（1.14×）**，40 对 31.1 → 27.2~27.7 ms，8 对 8.3 → 6.8~6.9 µs，
//! 节点 / 分支 / 组件 / 缓存四个计数逐位不变。
//! 试过并否掉的两刀（都量过，写在这里免得下次再走）：给缓存键换 Fx 风格逐元素哈希
//! （31.9 µs/节点 —— 逐元素乘转的依赖链比 SipHash 的 8 字节压缩还慢）；把 `residue` 的
//! 段视图摊平换成按需 `Table::clause`（24.5 µs/节点 —— 热循环里两次段表查表比一次连续读贵）。
//!
//! 2026-12-10 又一刀：`decompose` 给每个组件取变量时，先按「见过没」挡掉重复再排 —— 原来把
//! 全部文字一股脑 `collect` 再 `sort + dedup`，比较规模是文字数 L 而不是不同变量数 V
//! （匹配族同一节点 L ≈ 5V）。编号仍是升序，换号结果逐位相同。匹配族交错 4 轮：
//! **40 对 µs/节点 23.6 → 19.3（1.22×）**，8 对 6.8 → 6.4，八档全部 −6%～−18%，
//! 节点 / 分支 / 组件 / 缓存四个计数逐位不变。同轮试过并否掉：把缓存查询提到 `decompose`
//! 之前（分解过的节点从不写缓存，「能分解」与「键已存在」互斥，语义上成立）—— 实测
//! 25.2~26.2 µs，更慢：命中的都是深层小表，省下的分解很便宜；反倒让 344 个分解节点
//! 多付了一次大表的键哈希。

use std::collections::HashMap;

use crate::cnf::Cnf;

mod residue;
mod saturate;
mod table;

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
}

impl Counter {
    fn count_core(&mut self, clauses: &Table, k: usize) -> u128 {
        self.stats.nodes += 1;
        // 进来的子句表已经是规范形（见 `count_cnf` 与 `insert_unit`），不再逐节点重排。
        // residue 顺手把变量压成 1..=m 的新编号：省掉一次全表复制与一次重排。
        let (mut numbered, m, assigned) = match residue(clauses, k) {
            Some(got) => got,
            None => return 0,
        };
        let free_factor = self.exp2(k - assigned - m);

        if m == 0 {
            return free_factor;
        }

        if let Some(parts) = decompose(&numbered, m) {
            self.stats.components += 1;
            let mut product = free_factor;
            for (part_vars, part_indices) in parts {
                let local = renumber(&numbered, &part_indices, &part_vars);
                let part = self.count_core(&local, part_vars.len());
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

/// 把组件的文字换成 `1..=vars.len()` 的新号，产出一张带第 0 段占位的新表。
/// `indices` 是父表的**段下标**，所以这里不再逐条子句克隆出新的 `Vec`。
fn renumber(source: &Table, indices: &[usize], vars: &[usize]) -> Table {
    let max = vars.iter().copied().max().unwrap_or(0);
    let mut map = vec![0i32; max + 1];
    for (index, &var) in vars.iter().enumerate() {
        map[var] = (index + 1) as i32;
    }
    let literals: usize = indices
        .iter()
        .map(|&index| source.clause(index).len())
        .sum();
    let mut out = Table {
        lits: Vec::with_capacity(literals),
        starts: Vec::with_capacity(indices.len() + 2),
    };
    out.starts.push(0);
    out.starts.push(0);
    for &index in indices {
        for &lit in source.clause(index) {
            let mapped = map[lit.unsigned_abs() as usize];
            debug_assert!(mapped != 0);
            out.lits.push(if lit > 0 { mapped } else { -mapped });
        }
        let end = out.lits.len() as u32;
        out.starts.push(end);
    }
    out.sort();
    out
}

/// A connected component: its variables and its clause indices into the parent table.
type Component = (Vec<usize>, Vec<usize>);

/// Splits a CNF into connected components when there is more than one.
fn decompose(clauses: &Table, k: usize) -> Option<Vec<Component>> {
    if k == 0 {
        return None;
    }
    let mut parent: Vec<usize> = (0..=k).collect();
    fn find(parent: &mut [usize], mut x: usize) -> usize {
        while parent[x] != x {
            parent[x] = parent[parent[x]];
            x = parent[x];
        }
        x
    }
    fn union(parent: &mut [usize], a: usize, b: usize) {
        let ra = find(parent, a);
        let rb = find(parent, b);
        if ra != rb {
            parent[ra] = rb;
        }
    }
    for clause in clauses.iter() {
        let first = clause[0].unsigned_abs() as usize;
        for lit in &clause[1..] {
            union(&mut parent, first, lit.unsigned_abs() as usize);
        }
    }

    // 组件只带**段下标**，克隆留给 `renumber`：分解一个 500 条子句的节点时，
    // 这里省下的是 500 次 `Vec` 分配，不是扫描。
    //
    // 分组用「根变量 → 组号」数组而不是 `HashMap`：根必然是 0..=k 的变量号，直接下标即可。
    // 原来每条子句都要做一次 SipHash 查表，而节点数远多于「真的分裂成多组件」的次数：
    // 匹配族同一份例子 40 对 µs/节点 26.7 → 23.8（省下的 2.9 µs 全在这一步），
    // 节点 / 分支 / 组件 / 缓存四个计数逐位不变。试过的反面：给缓存键换 Fx 哈希、
    // 去掉 `residue` 的段视图摊平，两刀都更慢（31.9 / 24.5 µs），没有采纳。
    let mut group_of_root = vec![u32::MAX; k + 1];
    let mut groups: Vec<Vec<usize>> = Vec::new();
    for (segment, clause) in (1..).zip(clauses.iter()) {
        let root = find(&mut parent, clause[0].unsigned_abs() as usize);
        let slot = &mut group_of_root[root];
        if *slot == u32::MAX {
            *slot = groups.len() as u32;
            groups.push(Vec::new());
        }
        groups[*slot as usize].push(segment);
    }
    if groups.len() <= 1 {
        return None;
    }
    let mut out = Vec::with_capacity(groups.len());
    // 组里的变量去重后再排：分量内部的重复文字远多于不同变量（匹配族同一节点 5 倍上下），
    // 先按「见过没」挡掉重复再排，比较次数从 L·logL 掉到 V·logV。编号顺序仍是升序，
    // 所以换号结果与逐条收集再排序去重**逐位相同**（四个计数不变）。
    let mut seen = vec![false; k + 1];
    for indices in groups {
        let mut vars: Vec<usize> = Vec::new();
        for &segment in &indices {
            for lit in clauses.clause(segment) {
                let var = lit.unsigned_abs() as usize;
                if !seen[var] {
                    seen[var] = true;
                    vars.push(var);
                }
            }
        }
        vars.sort_unstable();
        for &var in &vars {
            seen[var] = false;
        }
        out.push((vars, indices));
    }
    Some(out)
}

/// Picks the most frequent variable; ties go to the lowest index.
fn choose_var(clauses: &Table, k: usize) -> usize {
    let mut score = vec![0u32; k + 1];
    for clause in clauses.iter() {
        let weight = 1u32 << (10 - clause.len().min(10));
        for &lit in clause {
            score[lit.unsigned_abs() as usize] += weight;
        }
    }
    (1..=k)
        .max_by_key(|&var| (score[var], std::cmp::Reverse(var)))
        .expect("nonempty component")
}

/// Canonical cache key: variable count, clause count, then clauses.
fn cache_key(clauses: &Table, k: usize) -> Vec<i32> {
    let mut key = Vec::with_capacity(2 + clauses.literals() + clauses.len());
    key.push(k as i32);
    key.push(clauses.len() as i32);
    for clause in clauses.iter() {
        key.push(clause.len() as i32);
        key.extend_from_slice(clause);
    }
    key
}

#[cfg(test)]
mod tests;
