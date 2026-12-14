//! `canonicalize` 的测试面：按 `#[test]` 边界拆成三段，避免单文件超预算。
use super::*;
use crate::gauge::normalize_rules;
fn brute_force(net: &Net) -> Result<Net> {
    let pre = normalize_rule(net)?;
    let mut base = net.clone();
    pre.apply(&mut base)?;
    let hidden = net.depth().saturating_sub(1);
    let choices: Vec<Vec<(Vec<usize>, Vec<bool>)>> = (0..hidden)
        .map(|layer| signed_permutations(base.layer(layer).unwrap().rows()))
        .collect();
    let mut best = None;
    brute_search(&base, 0, hidden, &choices, &mut best)?;
    Ok(best.expect("至少有一个候选"))
}

fn brute_search(
    net: &Net,
    layer: usize,
    hidden: usize,
    choices: &[Vec<(Vec<usize>, Vec<bool>)>],
    best: &mut Option<Net>,
) -> Result<()> {
    if layer == hidden {
        if best
            .as_ref()
            .is_none_or(|best| net_key(net) < net_key(best))
        {
            *best = Some(net.clone());
        }
        return Ok(());
    }
    for (perm, signs) in &choices[layer] {
        let rules = signed_permutation_rules(layer, perm, signs);
        let mut transformed = net.clone();
        for rule in &rules {
            rule.apply(&mut transformed)?;
        }
        brute_search(&transformed, layer + 1, hidden, choices, best)?;
    }
    Ok(())
}
/// 字典序置换在 `n!` 个排列里的编号（factoradic 反排名）。
///
/// 只给测试用：把枚举出的置换压成 `0..n!` 的槽位，便于用位图查重。
fn permutation_rank(perm: &[usize]) -> usize {
    let n = perm.len();
    let mut used = vec![false; n];
    let mut rank = 0usize;
    for (position, &value) in perm.iter().enumerate() {
        assert!(value < n, "置换元素应在 0..{n} 内");
        assert!(!used[value], "置换不得重复使用行号");
        let smaller = (0..value).filter(|&candidate| !used[candidate]).count();
        rank += smaller * factorial(n - 1 - position);
        used[value] = true;
    }
    rank
}
mod p1;
mod p2;
mod p3;
mod p4;
mod p5;
mod p6;
