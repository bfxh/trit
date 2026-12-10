//! 分支启发式与缓存键：都是「看一眼整张表」的 O(文字数) 动作，和搜索/传播分开。
//!
//! 从 `dpll.rs` 拆出来只为守住模块预算（那边要放每轮读数的记录）。

use super::Table;

/// Picks the most frequent variable; ties go to the lowest index.
pub(super) fn choose_var(clauses: &Table, k: usize) -> usize {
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
pub(super) fn cache_key(clauses: &Table, k: usize) -> Vec<i32> {
    let mut key = Vec::with_capacity(2 + clauses.literals() + clauses.len());
    key.push(k as i32);
    key.push(clauses.len() as i32);
    for clause in clauses.iter() {
        key.push(clause.len() as i32);
        key.extend_from_slice(clause);
    }
    key
}
