//! 表示唯一的规范形：在隐藏层的“行置换 + 行取反”轨道上取字典序最小的网络。
//!
//! 这是一个有限、精确的定义：先 [`crate::gauge::normalize`] 把 scale 归一并落
//! 到轨道上的任意一点，再枚举每个隐藏层的全部有符号置换，最后按序列化键取最小。
//! 因此 `canonicalize(g(n)) = canonicalize(n)` 对 `swap-adjacent-row` /
//! `negate-row` / `set-scale` 生成的 gauge 变换成立，包括重复行和全零行。
//!
//! 代价是候选数 = ∏(rows! · 2^rows)；超过 [`MAX_CANDIDATES`] 直接报错，不静默
//! 退化成启发式。输出层没有行置换/取反；残差层不支持。

use crate::error::{Error, Result};
use crate::gauge::{normalize_rule, GaugeRule};
use crate::net::Net;

/// 候选网络上限；超过则拒绝，避免把阶乘枚举伪装成通用算法。
pub const MAX_CANDIDATES: usize = 500_000;

/// `canonicalize` 的结果：规范网络 + 从原网到规范网的一条规则。
#[derive(Clone, Debug, PartialEq)]
pub struct Canonicalization {
    /// 轨道上的字典序最小代表。
    pub net: Net,
    /// 一条 `seq` 规则；`rule.apply(原网)` 应逐位得到 `net`。
    pub rule: GaugeRule,
}

/// 返回隐藏层有符号置换轨道上的字典序最小代表；原网络不被修改。
///
/// 规范键包含每层的 shape、全部三值权重、偏置、scale 位模式、`bias_f32`
/// 位模式和残差标记。`normalize_rule` 已把 scale 统一为 1。
pub fn canonicalize(net: &Net) -> Result<Net> {
    canonicalize_with_rules(net).map(|canonical| canonical.net)
}

/// 与 [`canonicalize`] 相同，但同时返回从原网到规范网的规则。
pub fn canonicalize_with_rules(net: &Net) -> Result<Canonicalization> {
    let pre = normalize_rule(net)?;
    let mut base = net.clone();
    pre.apply(&mut base)?;

    let hidden = net.depth().saturating_sub(1);

    let mut total = 1usize;
    for layer in 0..hidden {
        let rows = base
            .layer(layer)
            .expect("hidden layer index checked")
            .rows();
        let count = signed_permutation_count(rows).ok_or_else(|| {
            Error::Wire(format!(
                "gauge canonicalization 第 {layer} 层 rows={rows} 的候选数溢出"
            ))
        })?;
        total = total.saturating_mul(count);
        if total > MAX_CANDIDATES {
            return Err(Error::Wire(format!(
                "gauge canonicalization 候选数 {total} 超过上限 {MAX_CANDIDATES}"
            )));
        }
    }

    let choices: Vec<Vec<(Vec<usize>, Vec<bool>)>> = (0..hidden)
        .map(|layer| {
            signed_permutations(
                base.layer(layer)
                    .expect("hidden layer index checked")
                    .rows(),
            )
        })
        .collect();

    let mut path = if matches!(&pre, GaugeRule::Nop) {
        Vec::new()
    } else {
        vec![pre]
    };
    let mut best: Option<(Vec<i64>, Net, Vec<GaugeRule>)> = None;
    search(&base, 0, hidden, &choices, &mut path, &mut best)?;

    let (_, net, rules) = best.expect("至少有一个候选");
    Ok(Canonicalization {
        net,
        rule: compose_rules(rules),
    })
}

fn search(
    net: &Net,
    layer: usize,
    hidden: usize,
    choices: &[Vec<(Vec<usize>, Vec<bool>)>],
    path: &mut Vec<GaugeRule>,
    best: &mut Option<(Vec<i64>, Net, Vec<GaugeRule>)>,
) -> Result<()> {
    if layer == hidden {
        let key = net_key(net);
        if best.as_ref().is_none_or(|(best_key, _, _)| key < *best_key) {
            *best = Some((key, net.clone(), path.clone()));
        }
        return Ok(());
    }

    for (perm, signs) in &choices[layer] {
        let rules = signed_permutation_rules(layer, perm, signs);
        let mut transformed = net.clone();
        path.extend(rules.iter().cloned());
        for rule in &rules {
            rule.apply(&mut transformed)?;
        }
        search(&transformed, layer + 1, hidden, choices, path, best)?;
        path.truncate(path.len() - rules.len());
    }
    Ok(())
}

fn signed_permutation_rules(layer: usize, perm: &[usize], signs: &[bool]) -> Vec<GaugeRule> {
    let rows = perm.len();
    let mut order: Vec<usize> = (0..rows).collect();
    let mut rules = Vec::new();

    for (target, &wanted) in perm.iter().enumerate() {
        let mut position = order
            .iter()
            .position(|&row| row == wanted)
            .expect("permutation 包含每个行号");
        while position > target {
            rules.push(GaugeRule::SwapAdjacentRow {
                layer,
                row: position - 1,
            });
            order.swap(position - 1, position);
            position -= 1;
        }
    }
    for (row, &negate) in signs.iter().enumerate() {
        if negate {
            rules.push(GaugeRule::NegateRow { layer, row });
        }
    }
    rules
}

fn compose_rules(mut rules: Vec<GaugeRule>) -> GaugeRule {
    let Some(first) = rules.drain(..1).next() else {
        return GaugeRule::Nop;
    };
    rules
        .into_iter()
        .fold(first, |first, second| GaugeRule::Seq {
            first: Box::new(first),
            second: Box::new(second),
        })
}

fn signed_permutation_count(rows: usize) -> Option<usize> {
    let mut count = 1usize;
    for value in 1..=rows {
        count = count.checked_mul(value)?;
    }
    count.checked_mul(1usize.checked_shl(rows as u32)?)
}

fn signed_permutations(rows: usize) -> Vec<(Vec<usize>, Vec<bool>)> {
    let permutations = permutations(rows);
    let masks = 1usize << rows;
    let mut result = Vec::with_capacity(permutations.len().saturating_mul(masks));
    for perm in permutations {
        for mask in 0..masks {
            let signs = (0..rows).map(|row| mask & (1usize << row) != 0).collect();
            result.push((perm.clone(), signs));
        }
    }
    result
}

fn permutations(rows: usize) -> Vec<Vec<usize>> {
    fn visit(prefix: &mut Vec<usize>, remaining: &mut Vec<usize>, out: &mut Vec<Vec<usize>>) {
        if remaining.is_empty() {
            out.push(prefix.clone());
            return;
        }
        for index in 0..remaining.len() {
            let value = remaining.remove(index);
            prefix.push(value);
            visit(prefix, remaining, out);
            prefix.pop();
            remaining.insert(index, value);
        }
    }

    let mut out = Vec::new();
    let mut prefix = Vec::with_capacity(rows);
    let mut remaining: Vec<usize> = (0..rows).collect();
    visit(&mut prefix, &mut remaining, &mut out);
    out
}

fn net_key(net: &Net) -> Vec<i64> {
    let mut key = Vec::new();
    for layer in net.layers() {
        key.push(layer.rows() as i64);
        key.push(layer.cols() as i64);
        for trit in layer.trits() {
            key.push(trit.to_i8() as i64);
        }
        for trit in layer.bias() {
            key.push(trit.to_i8() as i64);
        }
        for scale in layer.scales() {
            key.push(scale.to_bits() as i64);
        }
        for bias in layer.bias_f32() {
            key.push(bias.to_bits() as i64);
        }
        key.push(layer.is_residual() as i64);
    }
    key
}
