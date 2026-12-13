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
//! 单层候选数是 rows! · 2^rows，但候选从不整层物化：置换按字典序滚动、取反
//! 掩码按二进制递增，用游标枚举（见 [`for_each_signed_permutation`]）；过滤阶段
//! 只记候选编号，展开阶段再用 factoradic 反排名按编号取回第 k 个
//! （见 [`signed_permutation_at`]）。7 行层的 `645_120` 个候选因此不再需要约
//! 92 MB 的临时内存。超过 [`MAX_LAYER_CANDIDATES`] 直接报错，不静默退化成启发式。
//! 全轨道候选总数是各层候选数的乘积，可以超过这个单层上限；搜索展开节点另有
//! [`MAX_SEARCH_NODES`] 上限，各层过滤累计扫描另有 [`MAX_SCAN_WORK`] 上限，防止
//! 对称性极强、前缀剪枝失效的网络把时间耗在重复扫描上。
//!
//! 三个精确过滤器叠在一起，都不改变最小元：
//! - 每层先只保留达到本层最小层键的候选（全局键以逐层键为前缀，层键更大的候选
//!   不可能成为全局最小元）。7 行单隐层的 `645_120` 个根候选因此只剩个位数；
//! - 同层候选数较大时，变换后的网络逐位相同就只保留第一条路径，合并重复子树；
//! - 前缀相等时再算当前层的最小层键下界，下界已高于最优同层键就剪掉。
//!
//! 输出层没有行置换/取反；残差层不支持。
//!
//! 产品口径（2026-12-10 定）：
//! - [`canonicalize`] 保持**显式**精确 API，不替换 [`crate::gauge::normalize`]：
//!   `normalize` 是永远成功且快的启发式，`canonicalize` 有秒级代价、还可能因预算
//!   报错，把它设成默认会让普通调用方承担不必要的失败面；
//! - 单层 9 行（`185_794_560` 个候选）是明确边界：报错并给出层号、候选数与上限，
//!   不静默退回启发式；8 行（`10_321_920`）在界内，实测 release 下随机网
//!   `167..=328 ms`、退化网（隐藏行全同）约 `1.37 s`，接受这个秒级代价；
//! - 只枚举隐藏层：输出层的行是带标签的输出单元，置换会改变语义；
//! - 残差层直接拒绝：`y = sign(act(x) + x)` 把输入直接加进输出，行置换/取反不再
//!   构成 gauge；
//! - `bias_f32` 只进规范键、不参与 gauge 语义：它是导出用的读数，键里带位模式是
//!   为了不把“同权重不同读数”误判为等价。

use std::cmp::Ordering;
use std::collections::HashSet;

use crate::error::{Error, Result};
use crate::gauge::{GaugeRule, normalize_rule};
use crate::net::{Layer, Net};

/// 单层候选数上限；覆盖 6 行 + 3 行隐藏层中最大的 `46_080`、7 行单隐层的
/// `645_120`，以及 8 行单层的 `10_321_920`。9 行单层的 `185_794_560` 会被拒绝。
/// 全轨道总候选数是各层候选数的乘积，可能远大于这个值；真正限制搜索的是
/// [`MAX_SEARCH_NODES`] 与 [`MAX_SCAN_WORK`]。
pub const MAX_LAYER_CANDIDATES: usize = 12_000_000;

/// 兼容名：等于 [`MAX_LAYER_CANDIDATES`]。
pub const MAX_CANDIDATES: usize = MAX_LAYER_CANDIDATES;

/// 搜索展开节点上限；超过直接报错，避免前缀剪枝失效时跑满整个候选轨道。
pub const MAX_SEARCH_NODES: usize = 500_000;

/// 各层最小键过滤的累计扫描上限（按候选计，见 [`Canonicalization::scanned`]）。
/// 候选不再物化，所以单层上限只管“一层有多大”，耗时取决于各节点各扫一层之和；
/// 8 行单层约 `10_321_920`，8+8 约 `3 × 10_321_920`，这里留了约两倍余量。
pub const MAX_SCAN_WORK: usize = 64_000_000;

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
    /// 各层最小键过滤实际比较过的候选数之和（按节点×候选计）。这是过滤的
    /// 线性工作量：候选按编号惰性生成，扫一遍只有两次整数除法。
    pub scanned: usize,
}

#[derive(Default)]
struct SearchStats {
    leaves: usize,
    pruned: usize,
    nodes: usize,
    deduped: usize,
    bounded: usize,
    filtered: usize,
    scanned: usize,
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
    canonicalize_impl(
        net,
        &mut stats,
        MAX_LAYER_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
}

fn canonicalize_impl(
    net: &Net,
    stats: &mut SearchStats,
    max_layer_candidates: usize,
    max_nodes: usize,
    max_scan_work: usize,
) -> Result<Canonicalization> {
    // Lean 锚点：`normalize_rules` 的 scale 部分逐行对应
    // `StateSearch.scaleRulesUpTo`；`scaleRulesUpTo_eq_unitScale` 证该规则
    // 序列执行完恰好得到 `unitScaleLayer`，`layerFullPaths_lt_iff_unitScale`
    // 因而无需再假设均匀 scale。结构规则部分：`StateSearch.gaugeRule_apply_uniform`
    // 证 `NegateRow` / `SwapAdjacentRow` 在均匀 scale 下保持均匀，
    // `applyRules_uniform` 沿规则表归纳；本文件的
    // `normalize_rules_only_use_uniform_preserving_edits` 检查生成表只含这些规则。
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

    // 只记录各层行数：候选按编号惰性生成，不整层物化。
    let rows: Vec<usize> = (0..hidden)
        .map(|layer| {
            base.layer(layer)
                .expect("hidden layer index checked")
                .rows()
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
        rows: &rows,
        max_nodes,
        max_scan_work,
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
        scanned: stats.scanned,
    })
}

struct SearchContext<'a> {
    hidden: usize,
    /// 各隐藏层的行数；该层候选数为 `signed_permutation_count(rows)`。
    rows: &'a [usize],
    max_nodes: usize,
    max_scan_work: usize,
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
        // Lean `WSPCanonicalPrefix.PruneAt.all_above` 覆盖下面两条早退：
        // `byPrefix` 对应前缀更大，`byLower` 对应层下界仍大于 `best_layer`。
        let prefix = net_key_layers(net, layer);
        let ordering = prefix.as_slice().cmp(&best_key[..prefix.len()]);
        if ordering == Ordering::Greater {
            stats.pruned += 1;
            return Ok(());
        }
        if ordering == Ordering::Equal
            && layer < context.hidden
            && layer_choices(context, layer) <= LOOKAHEAD_MAX_CHOICES
        {
            // 当前层之后的剩余动作都改不到已完成层。若连本层所有有符号置换
            // 的最小键都大于当前最优，整棵子树不可能再追平，直接剪掉。
            let best_layer = layer_key(best_net.layer(layer).expect("层号已检查"));
            let layer_lower_bound = min_layer_key(
                net.layer(layer).expect("层号已检查"),
                context.rows[layer],
                layer_choices(context, layer),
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
    // Lean `WSPCanonicalLayerSearch.layerPaths_mem_global_min` /
    // `exists_layerPaths_global_min` 覆盖“只递归 kept 候选”的精确性；
    // `WSPCanonicalStateSearch.layerBranches` 把 `candidateNextLayer` 接回
    // `candidateKeys`，`layerBranches_exists_global_min` 在 `LayerShaped` /
    // `StateShaped` 下证保留子树中存在全局最小路径，`layerBranches_min_eq` 证
    // 过滤搜索的 `keyMin?` 等于全路径的 `keyMin?`。
    let rows = context.rows[layer];
    let layer_all = layer_choices(context, layer);
    let (kept, skipped) = choices_at_min_layer_key(net.layer(layer).expect("层号已检查"), rows);
    // `WSPCanonicalStateSearch.filteredAt` / `dedupedAt` / `keptAt` 是这三个累加量
    // 的单节点对应，`scannedTotal_eq_sum` 证整棵过滤搜索树满足
    // `scanned = filtered + deduped + expanded`。
    stats.filtered += skipped;
    stats.scanned += layer_all;
    // `WSPCanonicalStateSearch.keyCostTree` 把去重过滤搜索树铺成
    // `BudgetPair.CostTree`；`scanWork_keyCostTree` / `walk_keyCostTree_contract`
    // 证累计扫描量恰是 `scannedTotal`，且 `BudgetPair.walk` 成功当且仅当扫描预算
    // 覆盖它（另需节点预算）。`walk_keyCostTree_none_iff` 是失败侧契约：预算不足
    // 恰好返回 `none`，不会静默回退。`keys_keyCostTree` 证树叶键表恰是去重路径的
    // 拼接键，`walk_keyCostTree_min` / `layerBranches_walk_min_all` 证预算足够时
    // 返回的 `keyMin?` 仍是过滤搜索、乃至全候选路径的最小键。
    if stats.scanned > context.max_scan_work {
        return Err(Error::Wire(format!(
            "gauge canonicalization 最小键过滤累计扫描 {} 超过上限 {}",
            stats.scanned, context.max_scan_work
        )));
    }

    let mut seen = (layer_all >= DEDUP_MIN_CHOICES).then(HashSet::new);
    for &index in &kept {
        let (perm, signs) = signed_permutation_at(rows, index);
        let rules = signed_permutation_rules(layer, &perm, &signs);
        let mut transformed = net.clone();
        path.extend(rules.iter().cloned());
        for rule in &rules {
            rule.apply(&mut transformed)?;
        }
        if let Some(seen) = &mut seen {
            // `net_key` 序列化每层的全部字段，键相等即网络逐位相同；
            // 相同网络的剩余子树完全重复，只需保留第一条路径。
            // `WSPCanonicalStateSearch.removePair` / `dedupBranches` 把这段抽成按
            // `(分支键, 子状态键)` 保留第一次出现的兄弟去重；
            // `exists_mem_dedupBranches` 证被去掉的分支都有同键保留分支，
            // `keyMin?_dedupPaths_eq_layerPaths` 在“键相等 ⇒ 子树相同”的 `hcong`
            // 下证去重不改变最小键。`WSPCanonicalNetKey.netKey_inj_of_state_shaped`
            // 证形状合法的层栈上 `net_key` 相等即层栈相等，
            // `layerBranches_dedup_min_eq` 据此把 `hcong` 彻底消掉：Rust `net_key`
            // 去重不改变过滤搜索的最小键。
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

fn layer_choices(context: &SearchContext<'_>, layer: usize) -> usize {
    signed_permutation_count(context.rows[layer]).expect("构造 context 前已检查候选数不溢出")
}

fn min_layer_key(layer: &Layer, rows: usize, count: usize) -> Vec<i64> {
    let mut best: Option<Vec<i64>> = None;
    for index in 0..count {
        let (perm, signs) = signed_permutation_at(rows, index);
        let key = layer_key(&signed_permutation_layer(layer, &perm, &signs));
        if best.as_ref().is_none_or(|best| key < *best) {
            best = Some(key);
        }
    }
    best.expect("每层至少有一个有符号置换")
}

/// 按编号顺序枚举该层的全部有符号置换，不物化：置换按字典序滚动，掩码按二进制
/// 递增。编号与 [`signed_permutation_at`] 完全一致，所以过滤阶段记下的编号可以
/// 在展开阶段随机访问复原。
fn for_each_signed_permutation(
    rows: usize,
    mut visit: impl FnMut(usize, &[usize], &[bool]) -> Result<()>,
) -> Result<()> {
    let masks = 1usize << rows;
    let sign_sets: Vec<Vec<bool>> = (0..masks)
        .map(|mask| (0..rows).map(|row| mask & (1usize << row) != 0).collect())
        .collect();
    let mut perm: Vec<usize> = (0..rows).collect();
    let mut index = 0usize;
    loop {
        for signs in &sign_sets {
            visit(index, &perm, signs)?;
            index += 1;
        }
        if !next_permutation(&mut perm) {
            break;
        }
    }
    Ok(())
}

fn next_permutation(perm: &mut [usize]) -> bool {
    if perm.len() < 2 {
        return false;
    }
    let mut pivot = perm.len() - 1;
    while pivot > 0 && perm[pivot - 1] >= perm[pivot] {
        pivot -= 1;
    }
    if pivot == 0 {
        return false;
    }
    let mut swap = perm.len() - 1;
    while perm[swap] <= perm[pivot - 1] {
        swap -= 1;
    }
    perm.swap(pivot - 1, swap);
    perm[pivot..].reverse();
    true
}

/// 该层达到最小层键的全部候选编号，以及被过滤掉的候选数。
///
/// 全局键是逐层键的拼接，而层键在 `rows`/`cols` 之后紧接着就是第 0 行的三值
/// 权重：首行严格更大的候选不可能达到本层最小键。枚举时首行行号与首行取反位
/// 都是当前游标的一部分，所以预筛只是一次数组查表，既不用构造置换副本，也不用
/// 克隆层。
fn choices_at_min_layer_key(layer: &Layer, rows: usize) -> (Vec<usize>, usize) {
    let count = signed_permutation_count(rows).expect("调用方已检查候选数不溢出");
    if rows == 0 || count == 0 {
        return ((0..count).collect(), 0);
    }

    let mut best_row: Option<Vec<i8>> = None;
    let mut row_keys: Vec<Vec<i8>> = Vec::with_capacity(rows * 2);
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
            row_keys.push(key);
        }
    }
    let best_row = best_row.expect("rows > 0 时至少有 rows × 2 个首行组合");
    let allowed: Vec<bool> = row_keys.iter().map(|key| key == &best_row).collect();

    let mut best_key: Option<Vec<i64>> = None;
    let mut kept: Vec<usize> = Vec::new();
    for_each_signed_permutation(rows, |index, perm, signs| {
        if !allowed[perm[0] * 2 + usize::from(signs[0])] {
            return Ok(());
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
        Ok(())
    })
    .expect("枚举不会失败");

    let skipped = count - kept.len();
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

/// 第 `index` 个有符号置换：置换按字典序，掩码低 `rows` 位是各行是否取反。
/// 编号顺序与 [`signed_permutations`] 完全一致，因此过滤阶段记下的编号可以
/// 在展开阶段直接复原。
fn signed_permutation_at(rows: usize, index: usize) -> SignedPermutation {
    let masks = 1usize << rows;
    let rank = index / masks;
    let mask = index % masks;
    let perm = permutation_at(rows, rank);
    let signs = (0..rows).map(|row| mask & (1usize << row) != 0).collect();
    (perm, signs)
}

/// 字典序第 `rank` 个置换（factoradic 反排名）。`rows` 很小时逐项取模即可，
/// 不需要阶乘表。
fn permutation_at(rows: usize, rank: usize) -> Vec<usize> {
    let mut remaining: Vec<usize> = (0..rows).collect();
    let mut perm = Vec::with_capacity(rows);
    let mut rank = rank;
    for position in 0..rows {
        let block = factorial(rows - position - 1);
        let pick = rank / block;
        rank %= block;
        perm.push(remaining.remove(pick));
    }
    perm
}

fn factorial(value: usize) -> usize {
    (1..=value).product()
}

/// 整层物化，仅供测试里的全枚举 oracle 使用；生产路径走
/// [`signed_permutation_at`]。
#[cfg(test)]
fn signed_permutations(rows: usize) -> Vec<SignedPermutation> {
    let count = signed_permutation_count(rows).expect("测试网的行数不会溢出");
    (0..count)
        .map(|index| signed_permutation_at(rows, index))
        .collect()
}

/// 整网键：逐层完整层键拼接。Lean 侧 `netKey` 的整网序已在
/// `WSPCanonicalNetKey.netKey_lt_iff_skeleton_lt_of_uniform` 中与骨架键对齐
/// （所有层同 scale 尾 + 逐位层键等长）。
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
mod tests;
