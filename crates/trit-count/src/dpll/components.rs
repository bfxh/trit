//! 连通块与换号：`decompose` 只切组、`renumber` 在新号下重写一张表。
//!
//! 从 `dpll.rs` 拆出来只为守住模块预算；并查集（`find` / `union`）也放这里，
//! 因为 `residue` 要边写边并、`decompose` 要按根分组，两边共用的就是这两个函数。

use super::Table;

/// 并查集：路径减半 + 按根合并（`residue` 与 `decompose` 共用）。
pub(super) fn find(parent: &mut [usize], mut x: usize) -> usize {
    while parent[x] != x {
        parent[x] = parent[parent[x]];
        x = parent[x];
    }
    x
}

pub(super) fn union(parent: &mut [usize], a: usize, b: usize) {
    let left = find(parent, a);
    let right = find(parent, b);
    if left != right {
        parent[left] = right;
    }
}

/// 把组件的文字换成 `1..=n` 的新号，产出一张带第 0 段占位的新表，返回 `(表, 变量数)`。
/// `indices` 是父表的**段下标**，所以这里不再逐条子句克隆出新的 `Vec`。
///
/// 变量集合与发号在这一趟里顺手算出来：`seen` / `map` 由调用方按 `m + 1` 分配、跨组件复用，
/// 所以这里没有每组件一次的 `Vec`。编号仍按老号**升序**发（`1..=max` 扫一遍），与旧写法
/// 「收集全部文字 → 排序 → 去重 → 按序发号」逐位相同，只是不再需要那次排序。
pub(super) fn renumber(
    source: &Table,
    indices: &[usize],
    seen: &mut [bool],
    map: &mut [i32],
) -> (Table, usize) {
    let mut max = 0usize;
    let mut literals = 0usize;
    for &index in indices {
        let clause = source.clause(index);
        literals += clause.len();
        for &lit in clause {
            let var = lit.unsigned_abs() as usize;
            if !seen[var] {
                seen[var] = true;
                if var > max {
                    max = var;
                }
            }
        }
    }
    let mut n = 0usize;
    for var in 1..=max {
        if seen[var] {
            n += 1;
            map[var] = n as i32;
        }
    }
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
    for var in 1..=max {
        if seen[var] {
            seen[var] = false;
            map[var] = 0;
        }
    }
    // 换号是**有序嵌入**（老号升序→新号升序、正负不变），段与段之间的字典序原样保留，
    // 所以这里不必再排一次：`renumber_preserves_the_table_invariants` 直接钉住这条。
    (out, n)
}

/// Splits a CNF into connected components when there is more than one.
///
/// 每个组件只返回**段下标**：变量集合与换号交给 `renumber` 顺手做，省掉每组件一次收集 + 排序。
/// 并查集由 `residue` 边写边并好传进来，这里不再为“哪些变量连通”单走一遍全表。
pub(super) fn decompose(clauses: &Table, mut parent: Vec<usize>) -> Option<Vec<Vec<usize>>> {
    let k = parent.len() - 1;
    if k == 0 {
        return None;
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
    Some(groups)
}
