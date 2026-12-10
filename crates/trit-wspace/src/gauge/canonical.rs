//! 表示唯一的规范形：在隐藏层的“行置换 + 行取反”轨道上取字典序最小的网络。
//!
//! 这是一个有限、精确的定义：先 [`crate::gauge::normalize`] 把 scale 归一并落
//! 到轨道上的任意一点，再枚举每个隐藏层的全部有符号置换，最后按序列化键取最小。
//! 搜索按层构造规范键：已完成层的前缀已经严格大于当前最优前缀时，整棵子树
//! 都不可能再成为最小元，因此可以直接剪掉；这不改变最小元，只是省掉全笛卡尔
//! 积中的无效分支。`canonicalize(g(n)) = canonicalize(n)` 对
//! `swap-adjacent-row` / `negate-row` / `set-scale` 生成的 gauge 变换成立，
//! 包括重复行和全零行。
//!
//! 代价是单层候选数 = rows! · 2^rows；超过 [`MAX_LAYER_CANDIDATES`] 直接
//! 报错，不静默退化成启发式。全轨道候选总数是各层候选数的乘积，可以超过这个
//! 单层上限；搜索展开节点另有 [`MAX_SEARCH_NODES`] 上限，防止对称性极强、
//! 前缀剪枝失效的网络跑满全轨道。
//!
//! 三个精确过滤器叠在一起，都不改变最小元：
//! - 每层先只保留达到本层最小层键的候选（全局键以逐层键为前缀，层键更大的候选
//!   不可能成为全局最小元）。7 行单隐层的 `645_120` 个根候选因此只剩个位数；
//! - 同层候选数较大时，变换后的网络逐位相同就只保留第一条路径，合并重复子树；
//! - 前缀相等时再算当前层的最小层键下界，下界已高于最优同层键就剪掉。
//!
//! 输出层没有行置换/取反；残差层不支持。

use std::cmp::Ordering;
use std::collections::HashSet;

use crate::error::{Error, Result};
use crate::gauge::{GaugeRule, normalize_rule};
use crate::net::{Layer, Net};

/// 单层候选数上限；覆盖 6 行 + 3 行隐藏层中最大的 `46_080`，也覆盖 7 行
/// 单隐层的 `645_120`。8 行单层的 `10_321_920` 会被拒绝。全轨道总候选数是各层
/// 候选数的乘积，可能远大于这个值；真正限制搜索的是 [`MAX_SEARCH_NODES`]。
pub const MAX_LAYER_CANDIDATES: usize = 2_500_000;

/// 兼容名：等于 [`MAX_LAYER_CANDIDATES`]。
pub const MAX_CANDIDATES: usize = MAX_LAYER_CANDIDATES;

/// 搜索展开节点上限；超过直接报错，避免前缀剪枝失效时跑满整个候选轨道。
pub const MAX_SEARCH_NODES: usize = 500_000;

/// 只有候选数达到这个量级的兄弟分支才启用状态去重，避免小层付出无谓的
/// 全网络键计算开销。判断用的是层内最小键过滤前的候选数：过滤后分支所剩无几，
/// 但剩余分支仍可能有大量重复状态。
const DEDUP_MIN_CHOICES: usize = 1024;

/// 层内下界只在这一量级的剩余排列上计算；大层的前缀剪枝已经足够，逐候选
/// 求下界反而会把根层扫描变成平方级。
const LOOKAHEAD_MAX_CHOICES: usize = 1024;

type SignedPermutation = (Vec<usize>, Vec<bool>);

/// `canonicalize` 的结果：规范网络 + 从原网到规范网的一条规则。
#[derive(Clone, Debug, PartialEq)]
pub struct Canonicalization {
    /// 轨道上的字典序最小代表。
    pub net: Net,
    /// 一条 `seq` 规则；`rule.apply(原网)` 应逐位得到 `net`。
    pub rule: GaugeRule,
    /// 全轨道候选总数（各层候选数的乘积，饱和）；单层候选数超过
    /// [`MAX_LAYER_CANDIDATES`] 时不会开始搜索。
    pub candidates: usize,
    /// 进入搜索递归的节点总数，包括被前缀剪枝的节点。
    pub expanded: usize,
    /// 实际计算了完整规范键的叶节点数。
    pub visited: usize,
    /// 因前缀已大于当前最优前缀而剪掉的搜索节点数。
    pub pruned: usize,
    /// 因与同层前一个候选产生完全相同网络而合并掉的候选数。
    pub deduped: usize,
    /// 因层内下界已高于当前最优层键而剪掉的搜索节点数；是 `pruned` 的子集。
    pub bounded: usize,
    /// 各层中因本层层键不是全轨道最小而被直接过滤掉的候选数。
    /// 这些候选没有进入递归搜索，因此不计入 `expanded`。
    pub filtered: usize,
}

#[derive(Default)]
struct SearchStats {
    leaves: usize,
    pruned: usize,
    nodes: usize,
    deduped: usize,
    bounded: usize,
    filtered: usize,
}

/// 返回隐藏层有符号置换轨道上的字典序最小代表；原网络不被修改。
///
/// 规范键包含每层的 shape、全部三值权重、偏置、scale 位模式、`bias_f32`
/// 位模式和残差标记。`normalize_rule` 已把 scale 统一为 1。
pub fn canonicalize(net: &Net) -> Result<Net> {
    canonicalize_with_rules(net).map(|canonical| canonical.net)
}

/// 与 [`canonicalize`] 相同，但同时返回从原网到规范网的规则，以及搜索计数。
pub fn canonicalize_with_rules(net: &Net) -> Result<Canonicalization> {
    let mut stats = SearchStats::default();
    canonicalize_impl(net, &mut stats, MAX_LAYER_CANDIDATES, MAX_SEARCH_NODES)
}

fn canonicalize_impl(
    net: &Net,
    stats: &mut SearchStats,
    max_layer_candidates: usize,
    max_nodes: usize,
) -> Result<Canonicalization> {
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
        if count > max_layer_candidates {
            return Err(Error::Wire(format!(
                "gauge canonicalization 第 {layer} 层候选数 {count} 超过单层上限 {max_layer_candidates}"
            )));
        }
        total = total.saturating_mul(count);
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
    let context = SearchContext {
        hidden,
        choices: &choices,
        max_nodes,
    };
    search(&base, 0, &mut path, &mut best, stats, &context)?;

    let (_, net, rules) = best.expect("至少有一个候选");
    Ok(Canonicalization {
        net,
        rule: compose_rules(rules),
        candidates: total,
        expanded: stats.nodes,
        visited: stats.leaves,
        pruned: stats.pruned,
        deduped: stats.deduped,
        bounded: stats.bounded,
        filtered: stats.filtered,
    })
}

struct SearchContext<'a> {
    hidden: usize,
    choices: &'a [Vec<(Vec<usize>, Vec<bool>)>],
    max_nodes: usize,
}

fn search(
    net: &Net,
    layer: usize,
    path: &mut Vec<GaugeRule>,
    best: &mut Option<(Vec<i64>, Net, Vec<GaugeRule>)>,
    stats: &mut SearchStats,
    context: &SearchContext<'_>,
) -> Result<()> {
    stats.nodes += 1;
    if stats.nodes > context.max_nodes {
        return Err(Error::Wire(format!(
            "gauge canonicalization 搜索节点超过上限 {}",
            context.max_nodes
        )));
    }
    if let Some((best_key, best_net, _)) = best.as_ref() {
        let prefix = net_key_layers(net, layer);
        let ordering = prefix.as_slice().cmp(&best_key[..prefix.len()]);
        if ordering == Ordering::Greater {
            stats.pruned += 1;
            return Ok(());
        }
        if ordering == Ordering::Equal
            && layer < context.hidden
            && context.choices[layer].len() <= LOOKAHEAD_MAX_CHOICES
        {
            // 当前层之后的剩余动作都改不到已完成层。若连本层所有有符号置换
            // 的最小键都大于当前最优，整棵子树不可能再追平，直接剪掉。
            let best_layer = layer_key(best_net.layer(layer).expect("层号已检查"));
            let layer_lower_bound = min_layer_key(
                net.layer(layer).expect("层号已检查"),
                &context.choices[layer],
            );
            if layer_lower_bound > best_layer {
                stats.pruned += 1;
                stats.bounded += 1;
                return Ok(());
            }
        }
    }

    if layer == context.hidden {
        stats.leaves += 1;
        let key = net_key(net);
        if best.as_ref().is_none_or(|(best_key, _, _)| key < *best_key) {
            *best = Some((key, net.clone(), path.clone()));
        }
        return Ok(());
    }

    // 全局键是逐层键的拼接：同一节点上层键更大的候选不可能成为全局最小元，
    // 所以每层都只保留达到本层最小层键的候选。这一步是精确的，逐层做下来
    // 7+7 这种深网不必为第二层的每个候选分配一次网络副本。
    let layer_all = context.choices[layer].len();
    let (kept, skipped) = choices_at_min_layer_key(
        net.layer(layer).expect("层号已检查"),
        &context.choices[layer],
    );
    stats.filtered += skipped;

    let mut seen = (layer_all >= DEDUP_MIN_CHOICES).then(HashSet::new);
    for &index in &kept {
        let (perm, signs) = &context.choices[layer][index];
        let rules = signed_permutation_rules(layer, perm, signs);
        let mut transformed = net.clone();
        path.extend(rules.iter().cloned());
        for rule in &rules {
            rule.apply(&mut transformed)?;
        }
        if let Some(seen) = &mut seen {
            // `net_key` 序列化每层的全部字段，键相等即网络逐位相同；
            // 相同网络的剩余子树完全重复，只需保留第一条路径。
            if !seen.insert(net_key(&transformed)) {
                stats.deduped += 1;
                path.truncate(path.len() - rules.len());
                continue;
            }
        }
        search(&transformed, layer + 1, path, best, stats, context)?;
        path.truncate(path.len() - rules.len());
    }
    Ok(())
}

fn signed_permutation_layer(layer: &Layer, perm: &[usize], signs: &[bool]) -> Layer {
    let rows = perm.len();
    let mut candidate = layer.clone();
    let mut order: Vec<usize> = (0..rows).collect();

    for (target, &wanted) in perm.iter().enumerate() {
        let mut position = order
            .iter()
            .position(|&row| row == wanted)
            .expect("permutation 包含每个行号");
        while position > target {
            candidate.swap_rows(position - 1, position);
            order.swap(position - 1, position);
            position -= 1;
        }
    }
    for (row, &negate) in signs.iter().enumerate() {
        if negate {
            candidate.negate_row(row);
        }
    }
    candidate
}

fn min_layer_key(layer: &Layer, choices: &[(Vec<usize>, Vec<bool>)]) -> Vec<i64> {
    let mut best: Option<Vec<i64>> = None;
    for (perm, signs) in choices {
        let key = layer_key(&signed_permutation_layer(layer, perm, signs));
        if best.as_ref().is_none_or(|best| key < *best) {
            best = Some(key);
        }
    }
    best.expect("每层至少有一个有符号置换")
}

/// 该层达到最小层键的全部有符号置换下标，以及被过滤掉的候选数。
///
/// 全局键是逐层键的拼接，而层键在 `rows`/`cols` 之后紧接着就是第 0 行的三值
/// 权重：首行严格更大的候选不可能达到本层最小键。先用 `rows × 2` 个首行组合
/// 做廉价预筛，再只对预筛存活者计算完整层键，避免为每个候选都克隆整层。
fn choices_at_min_layer_key(layer: &Layer, choices: &[SignedPermutation]) -> (Vec<usize>, usize) {
    let rows = layer.rows();
    if rows == 0 || choices.is_empty() {
        return ((0..choices.len()).collect(), 0);
    }

    let mut first_rows: Vec<Vec<i8>> = Vec::with_capacity(rows * 2);
    let mut best_row: Option<Vec<i8>> = None;
    for row in 0..rows {
        let weights = layer.row(row).expect("行号已检查");
        for sign in 0..2usize {
            let key: Vec<i8> = weights
                .iter()
                .map(|trit| {
                    let signed = if sign == 1 { trit.neg() } else { *trit };
                    signed.to_i8()
                })
                .collect();
            if best_row.as_ref().is_none_or(|best| key < *best) {
                best_row = Some(key.clone());
            }
            first_rows.push(key);
        }
    }
    let best_row = best_row.expect("rows > 0 时至少有 rows × 2 个首行组合");
    let allowed: Vec<bool> = first_rows.iter().map(|key| key == &best_row).collect();

    let mut best_key: Option<Vec<i64>> = None;
    let mut kept: Vec<usize> = Vec::new();
    for (index, (perm, signs)) in choices.iter().enumerate() {
        if !allowed[perm[0] * 2 + usize::from(signs[0])] {
            continue;
        }
        let key = layer_key(&signed_permutation_layer(layer, perm, signs));
        match best_key.as_ref().map(|best| key.cmp(best)) {
            None | Some(Ordering::Less) => {
                best_key = Some(key);
                kept.clear();
                kept.push(index);
            }
            Some(Ordering::Equal) => kept.push(index),
            Some(Ordering::Greater) => {}
        }
    }
    let skipped = choices.len() - kept.len();
    (kept, skipped)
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
    if rules.is_empty() {
        return GaugeRule::Nop;
    }
    let first = rules.remove(0);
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
    net_key_layers(net, net.depth())
}

fn net_key_layers(net: &Net, layers: usize) -> Vec<i64> {
    let mut key = Vec::new();
    for layer in net.layers().iter().take(layers) {
        key.extend(layer_key(layer));
    }
    key
}

fn layer_key(layer: &Layer) -> Vec<i64> {
    let mut key = Vec::with_capacity(
        2 + layer.rows() * layer.cols() + 2 * layer.rows() + layer.bias_f32().len(),
    );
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
    key
}

#[cfg(test)]
mod tests {
    use super::*;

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

    #[test]
    fn prefix_pruning_matches_exhaustive_search_and_actually_prunes() {
        let mut total_pruned = 0;
        for seed in 0u64..16 {
            let net = Net::random(&[3, 3, 3, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let pruned = canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX).unwrap();
            let exhaustive = brute_force(&net).unwrap();
            assert_eq!(pruned.net, exhaustive, "seed {seed} 的剪枝结果应等于全枚举");
            assert_eq!(pruned.candidates, 2304, "seed {seed} 轨道大小");
            total_pruned += pruned.pruned;
        }
        assert!(total_pruned > 0, "前缀剪枝应实际发生");
    }

    #[test]
    #[ignore = "manual four-row two-hidden-layer oracle; 147_456 leaf candidates"]
    fn four_row_deep_filter_matches_exhaustive() {
        // 逐层最小键过滤在第二层也生效，这里用 4 行双隐层网（384² = 147_456 个
        // 叶候选）与全枚举逐位对拍，覆盖“首层键相同但列序不同”的分支。
        for seed in 0u64..4 {
            let net = Net::random(&[3, 4, 4, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let canonical =
                canonicalize_impl(&net, &mut stats, MAX_LAYER_CANDIDATES, MAX_SEARCH_NODES)
                    .unwrap();
            let exhaustive = brute_force(&net).unwrap();
            assert_eq!(
                canonical.net, exhaustive,
                "seed {seed} 的逐层过滤结果应等于全枚举"
            );
            assert_eq!(canonical.candidates, 147_456, "seed {seed} 轨道大小");
        }
    }

    #[test]
    #[ignore = "manual deep seven-row gauge invariance; ~1s per canonical net"]
    fn deep_seven_row_filter_is_gauge_invariant() {
        // 7+6 和 7+7 没有可枚举的 oracle，用 gauge 不变性替代：若逐层最小键过滤
        // 丢掉过最小元，任意 gauge 变换后的规范形就会分叉。
        for arch in [[3, 7, 6, 2], [3, 7, 7, 2]] {
            let net = Net::random(&arch, 0).unwrap();
            let base = canonicalize(&net).unwrap();
            assert_eq!(canonicalize(&base).unwrap(), base, "{arch:?} 应幂等");
            for text in [
                "swap-adjacent 0",
                "swap-adjacent-row 1 3",
                "negate-row 1 5",
                "negate-row 0 2",
                "set-scale 0 4 2.5",
            ] {
                let mut moved = net.clone();
                GaugeRule::parse(text).unwrap().apply(&mut moved).unwrap();
                assert_eq!(
                    canonicalize(&moved).unwrap(),
                    base,
                    "{arch:?} 规则 `{text}`"
                );
            }
        }
    }

    #[test]
    fn node_budget_rejects_instead_of_falling_back() {
        let net = Net::random(&[3, 3, 3, 2], 1).unwrap();
        let mut stats = SearchStats::default();
        let err = canonicalize_impl(&net, &mut stats, usize::MAX, 1).unwrap_err();
        assert!(matches!(err, Error::Wire(_)), "节点预算应报 Wire 错误");
        assert!(stats.nodes > 1, "预算检查应发生在递归搜索中");
    }

    #[test]
    fn sibling_state_dedup_matches_exhaustive_search() {
        let row = [1, 0, -1];
        let mut weights = Vec::new();
        for _ in 0..5 {
            weights.extend_from_slice(&row);
        }
        let net = Net::new(vec![
            crate::net::Layer::new(5, 3, &weights, &[0; 5]).unwrap(),
            crate::net::Layer::new(2, 5, &[0; 10], &[0; 2]).unwrap(),
        ])
        .unwrap();

        let mut stats = SearchStats::default();
        let canonical =
            canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES).unwrap();
        let exhaustive = brute_force(&net).unwrap();
        assert_eq!(canonical.net, exhaustive, "去重结果应等于全枚举");
        assert_eq!(canonical.candidates, 3840, "5 行单隐藏层轨道大小");
        assert!(canonical.deduped > 0, "重复行应触发兄弟状态去重");
    }

    #[test]
    fn repeated_six_row_net_is_exact_under_node_budget() {
        let row = [1, 0, -1];
        let mut weights = Vec::new();
        for _ in 0..6 {
            weights.extend_from_slice(&row);
        }
        let mut outgoing = Vec::new();
        for _ in 0..3 {
            outgoing.extend_from_slice(&[1, -1, 0, 1, -1, 0]);
        }
        let net = Net::new(vec![
            crate::net::Layer::new(6, 3, &weights, &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap();

        let mut stats = SearchStats::default();
        let canonical =
            canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES).unwrap();
        assert_eq!(canonical.candidates, 2_211_840);
        assert!(canonical.expanded <= MAX_SEARCH_NODES);
        assert!(
            canonical.visited < canonical.candidates,
            "重复行也要靠前缀剪枝收窄"
        );

        let mut replayed = net.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net);
    }

    #[test]
    fn symmetric_six_row_net_is_collapsed_by_state_dedup() {
        let net = Net::new(vec![
            crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &[0; 18], &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap();
        let mut stats = SearchStats::default();
        let canonical =
            canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES).unwrap();
        assert_eq!(canonical.candidates, 2_211_840);
        assert!(canonical.deduped > 0, "全零网的兄弟分支应在进入搜索前合并");
        assert!(
            canonical.expanded < MAX_SEARCH_NODES,
            "去重后不应再撞节点预算"
        );

        let mut replayed = net.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net);
    }

    #[test]
    fn zero_first_layer_is_exact_under_node_budget() {
        let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
        let net = Net::new(vec![
            crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap();
        let mut stats = SearchStats::default();
        let canonical =
            canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES).unwrap();
        assert_eq!(canonical.candidates, 2_211_840);
        assert!(canonical.bounded > 0, "零首层应触发层内下界剪枝");
        assert!(
            canonical.expanded < MAX_SEARCH_NODES,
            "层内下界应把搜索压回节点预算内"
        );

        let mut replayed = net.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net);
    }

    #[test]
    #[ignore = "manual six-row degenerate measurement"]
    fn measure_six_row_degenerate() {
        let repeated = {
            let row = [1, 0, -1];
            let mut weights = Vec::new();
            for _ in 0..6 {
                weights.extend_from_slice(&row);
            }
            let mut outgoing = Vec::new();
            for _ in 0..3 {
                outgoing.extend_from_slice(&[1, -1, 0, 1, -1, 0]);
            }
            Net::new(vec![
                crate::net::Layer::new(6, 3, &weights, &[0; 6]).unwrap(),
                crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
                crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
            ])
            .unwrap()
        };
        let zero = Net::new(vec![
            crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &[0; 18], &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap();
        let zero_first = {
            let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
            Net::new(vec![
                crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
                crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
                crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
            ])
            .unwrap()
        };

        for (name, net) in [
            ("repeated", repeated),
            ("zero", zero),
            ("zero-first", zero_first),
        ] {
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES);
            eprintln!(
                "six-row {name}: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                result.as_ref().map_or(0, |canonical| canonical.candidates),
                stats.filtered,
                stats.nodes,
                stats.leaves,
                stats.pruned,
                stats.deduped,
                stats.bounded,
                started.elapsed(),
                result.as_ref().map(|canonical| canonical.candidates)
            );
        }
    }

    #[test]
    #[ignore = "manual seven-plus-tail measurement; bypasses per-layer candidate cap"]
    fn measure_seven_plus_tail_hidden_rows() {
        for (name, arch, tail_rows) in [
            ("seven-plus-three", [3, 7, 3, 2], 3usize),
            ("seven-plus-six", [3, 7, 6, 2], 6usize),
            ("seven-plus-seven", [3, 7, 7, 2], 7usize),
        ] {
            let net = Net::random(&arch, 0).unwrap();
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(&net, &mut stats, usize::MAX, MAX_SEARCH_NODES);
            let elapsed = started.elapsed();
            eprintln!(
                "{name} seed=0: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                signed_permutation_count(7).unwrap() * signed_permutation_count(tail_rows).unwrap(),
                stats.filtered,
                stats.nodes,
                stats.leaves,
                stats.pruned,
                stats.deduped,
                stats.bounded,
                elapsed,
                result.as_ref().map(|canonical| canonical.candidates)
            );
        }
    }

    #[test]
    #[ignore = "manual seven-row exhaustive oracle; 645_120 leaf candidates"]
    fn seven_row_root_filter_matches_exhaustive() {
        let net = Net::random(&[3, 7, 2], 0).unwrap();
        let mut stats = SearchStats::default();
        let canonical =
            canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES).unwrap();
        let exhaustive = brute_force(&net).unwrap();
        assert_eq!(canonical.net, exhaustive, "逐层最小键过滤必须与全枚举一致");
    }

    #[test]
    #[ignore = "manual seven-row measurement; current node budget may reject"]
    fn measure_seven_hidden_rows() {
        for seed in 0u64..8 {
            let net = Net::random(&[3, 7, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(&net, &mut stats, MAX_CANDIDATES, MAX_SEARCH_NODES);
            let elapsed = started.elapsed();

            eprintln!(
                "seven-row seed={seed}: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                signed_permutation_count(7).unwrap(),
                stats.filtered,
                stats.nodes,
                stats.leaves,
                stats.pruned,
                stats.deduped,
                stats.bounded,
                elapsed,
                result.as_ref().map(|canonical| canonical.candidates)
            );
        }
    }

    #[test]
    #[ignore = "manual six-row measurement; bypasses MAX_CANDIDATES"]
    fn measure_six_hidden_rows() {
        // 仅用于测量：故意绕开生产候选上限，不代表 canonicalize 已接受这一规模。
        for seed in 0u64..8 {
            let net = Net::random(&[3, 6, 3, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX).unwrap();
            let elapsed = started.elapsed();

            eprintln!(
                "six-row seed={seed}: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?}",
                result.candidates,
                result.filtered,
                result.expanded,
                result.visited,
                result.pruned,
                result.deduped,
                result.bounded,
                elapsed
            );

            let mut replayed = net.clone();
            result.rule.apply(&mut replayed).unwrap();
            assert_eq!(replayed, result.net);
        }
    }
}
