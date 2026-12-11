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
use crate::gauge::{GaugeRule, normalize_rule, normalize_rules};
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
    fn signed_permutation_enumeration_matches_index_order() {
        // 过滤阶段用游标枚举记编号，展开阶段用编号随机访问；两者顺序必须逐位一致，
        // 否则 kept 里的编号会指向别的候选。
        for rows in 0..=4usize {
            let materialized = signed_permutations(rows);
            let mut seen = Vec::new();
            for_each_signed_permutation(rows, |index, perm, signs| {
                assert_eq!(index, seen.len(), "rows={rows} 的编号应连续");
                seen.push((perm.to_vec(), signs.to_vec()));
                Ok(())
            })
            .unwrap();
            assert_eq!(seen, materialized, "rows={rows} 枚举顺序应与编号一致");
        }
    }

    #[test]
    fn signed_permutation_cursor_matches_index_at_seven_rows() {
        // `for_each_signed_permutation` 是生产过滤用的游标，`signed_permutation_at`
        // 是展开阶段按 kept 编号复原的随机访问。7 行有 645_120 个候选，不整层
        // 物化：边枚举边逐位比对，避免测试自己占几十 MB。
        for rows in 0..=7usize {
            let count = signed_permutation_count(rows).unwrap();
            let mut visited = 0usize;
            for_each_signed_permutation(rows, |index, perm, signs| {
                assert_eq!(index, visited, "rows={rows} 的编号应连续");
                let (expected_perm, expected_signs) = signed_permutation_at(rows, index);
                assert_eq!(perm, expected_perm.as_slice(), "rows={rows} index={index}");
                assert_eq!(
                    signs,
                    expected_signs.as_slice(),
                    "rows={rows} index={index}"
                );
                visited += 1;
                Ok(())
            })
            .unwrap();
            assert_eq!(visited, count, "rows={rows} 应枚举完整轨道");
        }
    }

    #[test]
    fn prefix_pruning_matches_exhaustive_search_and_actually_prunes() {
        // Lean `WSPCanonicalSearch.visit_sound` 的锚点：下界剪枝与 incumbent 更新
        // 不丢更优叶；这里用全枚举对拍实际 `search` 的剪枝结果。
        let mut total_pruned = 0;
        for seed in 0u64..16 {
            let net = Net::random(&[3, 3, 3, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let pruned =
                canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, usize::MAX).unwrap();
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
            let canonical = canonicalize_impl(
                &net,
                &mut stats,
                MAX_LAYER_CANDIDATES,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            )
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
        let err = canonicalize_impl(&net, &mut stats, usize::MAX, 1, usize::MAX).unwrap_err();
        assert!(matches!(err, Error::Wire(_)), "节点预算应报 Wire 错误");
        assert!(stats.nodes > 1, "预算检查应发生在递归搜索中");
    }

    #[test]
    fn scan_budget_rejects_instead_of_falling_back() {
        // Lean `WSPGaugeInlineScan.scanChoicesAllowedBounded_eq_none_iff` 的锚点：
        // 预算不足时返回拒绝，不返回部分扫描结果。
        let net = Net::random(&[3, 7, 2], 0).unwrap();
        let mut stats = SearchStats::default();
        let err = canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, 1000).unwrap_err();
        match err {
            Error::Wire(message) => {
                assert!(
                    message.contains("扫描"),
                    "错误信息应说明扫描预算：{message}"
                )
            }
            other => panic!("扫描预算应报 Wire 错误，实际 {other:?}"),
        }
        assert!(stats.scanned > 1000, "扫描计数应已超过预算");
    }

    #[test]
    fn bounded_success_returns_the_unbounded_result() {
        // 预算契约的 Rust 锚点：把无界搜索实测出的节点数/扫描量当预算，恰好够
        // 就必须成功、且与无界搜索逐位相同；少一格就必须报错，不能返回另一个网。
        // Lean `WSPCanonicalSearch.visit_some` 对应“已有 incumbent 时不会静默返回
        // `none`”，所以唯一的失败源应是预算，而不是搜索本身；
        // `visitBounded_result_eq_visit` 进一步保证成功返回的结果与无界 `visit` 相同；
        // `visitBounded_exists_of_nodes_le` 给出“预算够必成功”的 Lean 对应。
        for shape in [
            &[3usize, 3, 3, 2][..],
            &[3, 4, 3, 2],
            &[3, 4, 2],
            &[3, 5, 2],
        ] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                let mut wide = SearchStats::default();
                let unbounded =
                    canonicalize_impl(&net, &mut wide, usize::MAX, usize::MAX, usize::MAX).unwrap();

                let mut tight = SearchStats::default();
                let bounded =
                    canonicalize_impl(&net, &mut tight, usize::MAX, wide.nodes, wide.scanned)
                        .unwrap();
                assert_eq!(
                    bounded.net, unbounded.net,
                    "{shape:?} seed {seed}: 预算够时的结果必须与无界搜索一致"
                );
                assert_eq!(
                    tight.nodes, wide.nodes,
                    "{shape:?} seed {seed}: 节点数应相同"
                );
                assert_eq!(
                    tight.scanned, wide.scanned,
                    "{shape:?} seed {seed}: 扫描量应相同"
                );

                let mut replayed = net.clone();
                bounded.rule.apply(&mut replayed).unwrap();
                assert_eq!(replayed, bounded.net, "{shape:?} seed {seed}: 规则重放");

                let mut short = SearchStats::default();
                assert!(
                    canonicalize_impl(&net, &mut short, usize::MAX, wide.nodes - 1, usize::MAX)
                        .is_err(),
                    "{shape:?} seed {seed}: 节点预算少一格应报错"
                );
                let mut short = SearchStats::default();
                assert!(
                    canonicalize_impl(&net, &mut short, usize::MAX, usize::MAX, wide.scanned - 1)
                        .is_err(),
                    "{shape:?} seed {seed}: 扫描预算少一格应报错"
                );
            }
        }
    }

    #[test]
    fn single_layer_budget_rejects_nine_rows_before_searching() {
        // 产品边界：9 行单层的候选数是 185_794_560，超过 `MAX_LAYER_CANDIDATES`
        // （12_000_000），`canonicalize` 明确拒绝，错误信息带层号、候选数与上限。
        // 8 行单层的 10_321_920 仍在界内，由
        // `canonicalize_accepts_eight_hidden_rows_under_budgets` 覆盖。
        let net = Net::random(&[3, 9, 2], 0).unwrap();
        let mut stats = SearchStats::default();
        let err = canonicalize_impl(
            &net,
            &mut stats,
            MAX_LAYER_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap_err();
        match err {
            Error::Wire(message) => {
                assert!(
                    message.contains("185794560"),
                    "错误信息应带候选数：{message}"
                );
                assert!(message.contains("12000000"), "错误信息应带上限：{message}");
                assert!(message.contains("第 0 层"), "错误信息应带层号：{message}");
                assert!(
                    message.contains("单层上限"),
                    "错误信息应说明边界：{message}"
                );
            }
            other => panic!("单层候选超限应报 Wire 错误，实际 {other:?}"),
        }
        assert_eq!(stats.nodes, 0, "超限应在开始搜索之前拒绝");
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
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
        let exhaustive = brute_force(&net).unwrap();
        assert_eq!(canonical.net, exhaustive, "去重结果应等于全枚举");
        assert_eq!(canonical.candidates, 3840, "5 行单隐藏层轨道大小");
        assert!(canonical.deduped > 0, "重复行应触发兄弟状态去重");
    }

    #[test]
    fn identical_hidden_rows_still_need_their_own_subtree() {
        // 负结果登记：不能用“同内容行互换得到同一层”在枚举阶段做去重。
        // `swap-adjacent-row k r` 换第 k 层第 r/r+1 行的同时，会把第 k+1 层的
        // 第 r/r+1 列一起换（`gauge.rs` 的 `SwapAdjacentRow` 分支）；同内容行让第
        // k 层逐位不变，但下一层这两列通常不同，所以两个候选得到的网络并不相同、
        // 子树不能合并。试过在 `choices_at_min_layer_key` 里按“同类行号递增”只留
        // 代表，`prefix_pruning_matches_exhaustive_search_and_actually_prunes`
        // 在 seed 15 上立刻给出不同的最小元——这里把机制钉成一个常驻测试。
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

        let mut swapped = net.clone();
        GaugeRule::SwapAdjacentRow { layer: 0, row: 0 }
            .apply(&mut swapped)
            .unwrap();
        assert_eq!(
            net.layer(0).unwrap(),
            swapped.layer(0).unwrap(),
            "同内容行换位后本层应逐位不变"
        );
        assert_ne!(
            net.layer(1).unwrap(),
            swapped.layer(1).unwrap(),
            "下一层对应两列被一起换掉"
        );
        assert_ne!(
            net_key(&net),
            net_key(&swapped),
            "整网键因此不同，不能把这类候选当作重复而跳过"
        );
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
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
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
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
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
    fn five_row_state_dedup_matches_exhaustive_search() {
        // 5 行层有 3840 个候选，超过 `DEDUP_MIN_CHOICES`，兄弟去重会启用；
        // 全零权重让同层候选落到同一个 `net_key`，因此 `deduped > 0`。
        // 3 层共 3840 * 4 * 4 = 61440 条完整路径，`brute_force` 可穷举。
        let net = Net::new(vec![
            crate::net::Layer::new(5, 2, &[0; 10], &[0; 5]).unwrap(),
            crate::net::Layer::new(2, 5, &[0; 10], &[0; 2]).unwrap(),
            crate::net::Layer::new(2, 2, &[0; 4], &[0; 2]).unwrap(),
        ])
        .unwrap();
        let mut stats = SearchStats::default();
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
        assert!(canonical.deduped > 0, "5 行全零层应触发兄弟去重");
        let brute = brute_force(&net).unwrap();
        assert_eq!(
            net_key(&canonical.net),
            net_key(&brute),
            "兄弟去重后的 best 必须等于全枚举最小键"
        );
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
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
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
            let result = canonicalize_impl(
                &net,
                &mut stats,
                MAX_CANDIDATES,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            );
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
            let result = canonicalize_impl(
                &net,
                &mut stats,
                usize::MAX,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            );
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
    fn layer_key_lengths_match_and_prefix_order_extends() {
        // Lean `CanonicalKey` 的可复算锚点：
        // - `layerKey_length`：层键长度只由 `rows`、`cols`、行长之和、偏置长度与定长
        //   尾部（scales / bias_f32 / resid）决定，与本层取哪个轨道候选无关；
        // - `Layer.swapRowsAtAdj_keyShape` / `Layer.negateRowAt_keyShape`：换位与取反
        //   保住这两个不变量，所以“同层候选层键彼此等长”不是假设；
        // - `KeyLt.append_of_length_eq`：层键严格更大时，拼上任意后缀后的整键仍更大。
        // 这不是证明，只是把 Lean 的抽象命题在 Rust 真正用的 `layer_key` /
        // `Vec<i64>` 比较上跑一遍。
        for seed in 0u64..4 {
            let net = Net::random(&[3, 4, 3, 2], seed).unwrap();
            let layer = net.layer(1).unwrap();
            let rows = layer.rows();
            let count = signed_permutation_count(rows).unwrap();
            let expected = 2
                + layer.rows() * layer.cols()
                + layer.rows()
                + layer.scales().len()
                + layer.bias_f32().len()
                + 1;
            let keys: Vec<Vec<i64>> = (0..count)
                .step_by(7.max(count / 64))
                .map(|index| {
                    let (perm, signs) = signed_permutation_at(rows, index);
                    layer_key(&signed_permutation_layer(layer, &perm, &signs))
                })
                .collect();
            let key_len = keys[0].len();
            assert_eq!(
                key_len, expected,
                "seed {seed}: 层键长度应等于 2 + rows*cols + |b| + 定长尾部"
            );
            assert!(
                keys.iter().all(|key| key.len() == key_len),
                "seed {seed}: 同层候选层键应等长"
            );
            let identity: Vec<usize> = (0..rows).collect();
            let all_negated = vec![true; rows];
            assert_eq!(
                layer_key(&signed_permutation_layer(layer, &identity, &all_negated)).len(),
                key_len,
                "seed {seed}: 全行取反应保层键长度"
            );
            for left_key in &keys {
                for right_key in &keys {
                    if left_key >= right_key {
                        continue;
                    }
                    let mut left = left_key.clone();
                    left.extend_from_slice(&[0, -1, 1]);
                    let mut right = right_key.clone();
                    right.extend_from_slice(&[-1]);
                    assert!(
                        left < right,
                        "seed {seed}: 等长层键更小，拼上任意后缀后应仍更小"
                    );
                }
            }
        }
    }

    #[test]
    fn layer_key_splits_into_trit_prefix_and_f32_tail() {
        // Lean `WSPGaugeFullKey.fullLayerKey_prefix` / `fullLayerKey_lt_iff` 的锚点：
        // 独立重算 `rows` / `cols` / 三值权重 / 三值偏置前缀，以及
        // `scales` / `bias_f32` / `resid` 尾部，断言 `layer_key` 恰为二者拼接。
        // 这样 Lean 把 f32 尾部抽成 `LayerKeyTail` 时，尾部顺序与长度有可复算依据。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2][..]] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                for (layer_index, layer) in net.layers().iter().enumerate() {
                    let mut prefix = vec![layer.rows() as i64, layer.cols() as i64];
                    prefix.extend(layer.trits().iter().map(|&t| t.to_i8() as i64));
                    prefix.extend(layer.bias().iter().map(|&t| t.to_i8() as i64));
                    let mut tail: Vec<i64> = layer
                        .scales()
                        .iter()
                        .map(|&scale| scale.to_bits() as i64)
                        .collect();
                    tail.extend(layer.bias_f32().iter().map(|&bias| bias.to_bits() as i64));
                    tail.push(layer.is_residual() as i64);
                    let mut joined = prefix;
                    joined.extend(tail);
                    assert_eq!(
                        layer_key(layer),
                        joined,
                        "{shape:?} seed {seed} 层 {layer_index}: 层键应等于三值前缀 ++ f32 尾部"
                    );
                }
            }
        }
    }

    #[test]
    fn layer_key_tail_is_constant_for_normalized_networks() {
        // Lean `WSPGaugeFullKeyScan.choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail`
        // 的锚点：`normalize` 后尾部逐位恒定，完整键的 argmin 与前缀 argmin 相同，
        // 所以 `choices_at_min_layer_key` 的前缀 `kept` 可以直接用于完整键语义。
        // Lean `KeyLt.append_same_right` 的 Rust 前提：`normalize` 后 scale 全为
        // 1.0、`bias_f32` 为空、残差为假，所以同层每个候选的层键定长尾部逐位
        // 相同；于是层键的先后完全由“三值权重 + 三值偏置”前缀决定，Lean 模型
        // 忽略尾部不丢判别力。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
            for seed in 0u64..3 {
                let base = crate::gauge::normalize(&Net::random(shape, seed).unwrap()).unwrap();
                for layer_index in 0..base.depth() - 1 {
                    let layer = base.layer(layer_index).unwrap();
                    assert!(
                        layer.scales().iter().all(|&scale| scale == 1.0),
                        "{shape:?} seed {seed} 层 {layer_index}: normalize 后 scale 应全为 1"
                    );
                    assert!(
                        layer.bias_f32().is_empty(),
                        "{shape:?} seed {seed} 层 {layer_index}: 随机网不应带 bias_f32"
                    );
                    assert!(!layer.is_residual(), "隐藏层不应是残差层");
                    let rows = layer.rows();
                    let count = signed_permutation_count(rows).unwrap();
                    let prefix_len = 2 + rows * layer.cols() + rows;
                    let keys: Vec<Vec<i64>> = (0..count)
                        .step_by(7.max(count / 32))
                        .map(|index| {
                            let (perm, signs) = signed_permutation_at(rows, index);
                            layer_key(&signed_permutation_layer(layer, &perm, &signs))
                        })
                        .collect();
                    let tail = keys[0][prefix_len..].to_vec();
                    for key in &keys {
                        assert_eq!(
                            &key[prefix_len..],
                            tail.as_slice(),
                            "{shape:?} seed {seed} 层 {layer_index}: 尾部应逐位相同"
                        );
                    }
                    for (index, left) in keys.iter().enumerate() {
                        for right in &keys[index + 1..] {
                            assert_eq!(
                                left.cmp(right),
                                left[..prefix_len].cmp(&right[..prefix_len]),
                                "{shape:?} seed {seed} 层 {layer_index}: 尾部相同时比较应只由前缀决定"
                            );
                        }
                    }
                }
            }
        }
    }

    #[test]
    fn normalize_rules_only_use_uniform_preserving_edits() {
        // Lean `StateSearch.RulePreservesUniform` / `applyRules_uniform` 的锚点：
        // normalize 生成的规则表只含 `SetScale { value: 1.0 }`、`NegateRow`
        // 与 `SwapAdjacentRow`。因此只要 Lean 侧证这三类规则在均匀 scale 下
        // 保持均匀，整张规则表就不会引入非 1 的 scale 读数。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                for rule in normalize_rules(&net).unwrap() {
                    match rule {
                        GaugeRule::SetScale { value, .. } => assert_eq!(
                            value, 1.0,
                            "{shape:?} seed {seed}: normalize 只应把 scale 设成 1"
                        ),
                        GaugeRule::Nop => {}
                        GaugeRule::NegateRow { layer, .. }
                        | GaugeRule::SwapAdjacentRow { layer, .. } => assert!(
                            layer + 1 < net.depth(),
                            "{shape:?} seed {seed}: 结构规则只应作用于隐藏层，实际层 {layer}"
                        ),
                        other => panic!("{shape:?} seed {seed}: normalize 不应生成规则 {other:?}"),
                    }
                }
            }
        }
    }

    #[test]
    fn normalize_rules_are_blocked_by_layer_and_phase() {
        // Lean `StateSearch.normalizeRuleListRows` 的锚点：整张表按层分块，
        // 每层先 `SetScale 1`（行号递增），再 `NegateRow`，最后
        // `SwapAdjacentRow`；输出层只有 scale，没有结构规则。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                let rules = normalize_rules(&net).unwrap();
                let mut current_layer = 0usize;
                let mut phase = 0u8;
                let mut last_scale_row: Option<usize> = None;
                for rule in rules {
                    match rule {
                        GaugeRule::SetScale { layer, row, value } => {
                            assert_eq!(value, 1.0);
                            assert!(layer >= current_layer);
                            if layer > current_layer {
                                current_layer = layer;
                                phase = 0;
                                last_scale_row = None;
                            }
                            assert_eq!(phase, 0, "scale 规则应排在本层结构规则之前");
                            if let Some(prev) = last_scale_row {
                                assert!(row > prev, "同层 scale 规则应按行号递增");
                            }
                            last_scale_row = Some(row);
                        }
                        GaugeRule::NegateRow { layer, .. } => {
                            assert!(layer >= current_layer);
                            if layer > current_layer {
                                current_layer = layer;
                                phase = 0;
                                last_scale_row = None;
                            }
                            assert!(phase <= 1, "取反规则应排在换位规则之前");
                            phase = 1;
                        }
                        GaugeRule::SwapAdjacentRow { layer, .. } => {
                            assert!(layer >= current_layer);
                            if layer > current_layer {
                                current_layer = layer;
                                last_scale_row = None;
                            }
                            phase = 2;
                        }
                        GaugeRule::Nop => {}
                        other => panic!("{shape:?} seed {seed}: normalize 不应生成规则 {other:?}"),
                    }
                }
            }
        }
    }

    #[test]
    fn normalize_rules_check_before_apply_on_evolving_net() {
        // Lean `GaugeRuleSafe.RulesSafeL` 的运行锚点：normalize 生成的每条规则
        // 都必须在当前 scratch 上通过 `check`，再事务式应用；整串执行后前向不变。
        use crate::trit::Trit;

        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                let input = vec![Trit::Zero; net.layer(0).unwrap().cols()];
                let expected = net.forward(&input);
                let mut scratch = net.clone();
                for (index, rule) in normalize_rules(&net).unwrap().into_iter().enumerate() {
                    rule.check(&scratch).unwrap_or_else(|err| {
                        panic!(
                            "{shape:?} seed {seed}: 第 {index} 条规则 {rule:?} 未通过 check: {err}"
                        )
                    });
                    rule.apply(&mut scratch).unwrap();
                }
                assert_eq!(
                    scratch.forward(&input),
                    expected,
                    "{shape:?} seed {seed}: normalize 后前向应逐位不变"
                );
            }
        }
    }

    #[test]
    fn levelwise_argmin_leaf_is_global_min() {
        // Lean `CanonicalKey.levelwise_argmin_not_beaten` 的锚点：把两层真实候选
        // 层键当独立维度（48 × 48 = 2304 个组合），拼出“逐层取最小层键”的叶子，
        // 断言它不被任何组合严格击败。这是抽象乘积上的锚点，不是整网
        // `canonicalize` 的穷举 oracle。
        for seed in 0u64..3 {
            let net = Net::random(&[3, 3, 3, 2], seed).unwrap();
            let keys_at = |index: usize| -> Vec<Vec<i64>> {
                let layer = net.layer(index).unwrap();
                let count = signed_permutation_count(layer.rows()).unwrap();
                (0..count)
                    .map(|i| {
                        let (perm, signs) = signed_permutation_at(layer.rows(), i);
                        layer_key(&signed_permutation_layer(layer, &perm, &signs))
                    })
                    .collect()
            };
            let level0 = keys_at(1);
            let level1 = keys_at(2);
            let min0 = level0.iter().min().expect("层 1 至少一个候选");
            let best_suffix = level1.iter().min().expect("层 2 至少一个候选");
            let mut leaf = min0.clone();
            leaf.extend(best_suffix.iter().copied());
            for left in &level0 {
                for right in &level1 {
                    let mut key = left.clone();
                    key.extend(right.iter().copied());
                    assert!(leaf <= key, "seed {seed}: 逐层 argmin 叶子不应被严格击败");
                }
            }
        }
    }

    #[test]
    fn layer_filter_keeps_exactly_the_minimal_candidates() {
        // Lean `CanonicalKey.exists_argmin` / `searchOk_singleton`、
        // `WSPGaugeChoice.keptByMinKey_iff_fullKeyMin`、
        // `WSPGaugeScan.scanChoices_kept_iff_fullKeyMin` 与
        // `WSPGaugeInlineScan.scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin`
        // 的可复算锚点：非空、等长的候选层里 argmin 一定存在，所以逐层最小键过滤
        // 不会把一层剪空。这里对生产用的 `choices_at_min_layer_key` 断言 kept 恰是
        // 达到最小层键的全部候选编号（非空且不多不少），并核对 skipped 与 kept
        // 的长度互补；生产循环本身是“allowed=false 就 continue”的内联版本。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                for index in 1..shape.len() - 1 {
                    let layer = net.layer(index).unwrap();
                    let rows = layer.rows();
                    let count = signed_permutation_count(rows).unwrap();
                    let keys: Vec<Vec<i64>> = (0..count)
                        .map(|i| {
                            let (perm, signs) = signed_permutation_at(rows, i);
                            layer_key(&signed_permutation_layer(layer, &perm, &signs))
                        })
                        .collect();
                    let best = keys.iter().min().expect("候选数非零").clone();
                    let expected: Vec<usize> = (0..count).filter(|&i| keys[i] == best).collect();
                    let (kept, skipped) = choices_at_min_layer_key(layer, rows);
                    assert!(
                        !kept.is_empty(),
                        "shape {shape:?} seed {seed} layer {index}: 剪空"
                    );
                    assert_eq!(
                        kept, expected,
                        "shape {shape:?} seed {seed} layer {index}: kept 应恰为最小键集合"
                    );
                    // Lean `WSPGaugeInlineScan.choicesAtMinLayerKey_skipped` 的锚点：
                    // `skipped` 精确补足候选总数，包含通过预筛但键非最小的候选。
                    assert_eq!(
                        skipped,
                        count - kept.len(),
                        "shape {shape:?} seed {seed} layer {index}: skipped 应补足候选总数"
                    );
                }
            }
        }
    }

    #[test]
    fn first_row_prefilter_never_drops_the_minimum() {
        // Lean `WSPCanonicalKey.first_row_filter_excludes_candidate` /
        // `WSPGaugeFilterScan.firstRowMin_strict_of_not` /
        // `scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` 的可复算锚点：
        // 预筛用“首行行号 × 符号位”的行键（`rows × 2` 个组合）取最小，只放行达到
        // 这个最小行键的候选。这里独立重算行键（不复用生产预筛代码），断言凡是被
        // 预筛丢掉的候选，其层键都严格大于全局最小层键，因而丢掉它们不改变最小元。
        let mut disallowed_total = 0usize;
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                for layer_index in 1..shape.len() - 1 {
                    let layer = net.layer(layer_index).unwrap();
                    let rows = layer.rows();
                    let count = signed_permutation_count(rows).unwrap();
                    let row_keys: Vec<Vec<i8>> = (0..rows)
                        .flat_map(|row| {
                            let weights = layer.row(row).expect("行号已检查");
                            (0..2usize).map(move |sign| {
                                weights
                                    .iter()
                                    .map(|trit| {
                                        let signed = if sign == 1 { trit.neg() } else { *trit };
                                        signed.to_i8()
                                    })
                                    .collect::<Vec<i8>>()
                            })
                        })
                        .collect();
                    let best_row = row_keys.iter().min().expect("至少一行").clone();
                    let keys: Vec<Vec<i64>> = (0..count)
                        .map(|i| {
                            let (perm, signs) = signed_permutation_at(rows, i);
                            layer_key(&signed_permutation_layer(layer, &perm, &signs))
                        })
                        .collect();
                    let best = keys.iter().min().expect("候选数非零").clone();
                    let (kept, _) = choices_at_min_layer_key(layer, rows);
                    assert!(
                        !kept.is_empty(),
                        "shape {shape:?} seed {seed} layer {layer_index}: 最小元集合不应为空"
                    );
                    assert_eq!(
                        best_row.iter().map(|&v| i64::from(v)).collect::<Vec<_>>(),
                        keys[kept[0]][2..2 + layer.cols()].to_vec(),
                        "shape {shape:?} seed {seed} layer {layer_index}: 行键表最小值应与候选首行键表最小值一致"
                    );
                    let is_allowed = |index: usize| {
                        let (perm, signs) = signed_permutation_at(rows, index);
                        row_keys[perm[0] * 2 + usize::from(signs[0])] == best_row
                    };
                    for index in 0..count {
                        if !is_allowed(index) {
                            disallowed_total += 1;
                            assert!(
                                keys[index] > best,
                                "shape {shape:?} seed {seed} layer {layer_index}: 被预筛丢掉的候选不应达到最小层键"
                            );
                            assert!(
                                !kept.contains(&index),
                                "shape {shape:?} seed {seed} layer {layer_index}: kept 不应含被预筛丢掉的编号"
                            );
                        }
                    }
                    assert!(
                        kept.iter().all(|&index| is_allowed(index)),
                        "shape {shape:?} seed {seed} layer {layer_index}: kept 必须全部通过预筛"
                    );
                }
            }
        }
        assert!(
            disallowed_total > 0,
            "预筛夹具必须真的丢掉过候选，否则锚点是空的"
        );
    }

    #[test]
    fn layer_lower_bound_is_the_true_minimum_and_prunes_nothing_smaller() {
        // Lean `WSPCanonicalKey.layer_lower_bound_excludes_candidate` /
        // `layer_lower_bound_excludes_full_key` 与
        // `WSPGaugeChoice.candidateMinKey_isLayerLowerBound` /
        // `candidateMinKey_prunes` 的可复算锚点：`min_layer_key` 必须
        // 等于本层全部候选层键的最小值（下界确为下界）；再取一个等长、末位减一的
        // `best`（严格更小），断言每个候选层键都严格大于 `best`——所以
        // `layer_lower_bound > best_layer` 时剪掉整棵子树不可能丢掉更小的整键。
        // `WSPCanonicalSearch.sound_ofKeys` 把这个下界直接构造成搜索树的 `Sound`。
        let mut checked = 0usize;
        for shape in [&[3usize, 4, 2][..], &[3, 5, 2][..]] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                for layer_index in 0..shape.len() - 1 {
                    let layer = net.layer(layer_index).unwrap();
                    let rows = layer.rows();
                    let count = signed_permutation_count(rows).unwrap();
                    let keys: Vec<Vec<i64>> = (0..count)
                        .map(|index| {
                            let (perm, signs) = signed_permutation_at(rows, index);
                            layer_key(&signed_permutation_layer(layer, &perm, &signs))
                        })
                        .collect();
                    let bound = min_layer_key(layer, rows, count);
                    assert_eq!(
                        &bound,
                        keys.iter().min().expect("候选数非零"),
                        "shape {shape:?} seed {seed} layer {layer_index}: 下界应是真实最小值"
                    );
                    let mut best = bound.clone();
                    *best.last_mut().expect("层键非空") -= 1;
                    assert!(best < bound, "末位减一应严格更小");
                    for (index, key) in keys.iter().enumerate() {
                        assert!(
                            best < *key,
                            "shape {shape:?} seed {seed} layer {layer_index}: \
                             更小的 best 应严格小于候选 {index}"
                        );
                        checked += 1;
                    }
                }
            }
        }
        assert!(checked > 0, "锚点必须真的比过候选，否则是空的");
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

    #[test]
    fn factoradic_unrank_matches_lean_model_at_small_sizes() {
        // 期望值由 Lean `WSPGaugeIndex.permAt` 直接 `#eval` 得到，不是本函数算的：
        // 这条锚点把 Rust `permutation_at` 的 factoradic 路径与 Lean 模型逐位对上。
        let cases: &[(usize, usize, &[usize])] = &[
            (3, 0, &[0, 1, 2]),
            (3, 1, &[0, 2, 1]),
            (3, 2, &[1, 0, 2]),
            (3, 3, &[1, 2, 0]),
            (3, 4, &[2, 0, 1]),
            (3, 5, &[2, 1, 0]),
            (4, 0, &[0, 1, 2, 3]),
            (4, 1, &[0, 1, 3, 2]),
            (4, 2, &[0, 2, 1, 3]),
            (4, 3, &[0, 2, 3, 1]),
            (4, 4, &[0, 3, 1, 2]),
            (4, 5, &[0, 3, 2, 1]),
            (4, 6, &[1, 0, 2, 3]),
            (4, 7, &[1, 0, 3, 2]),
            (4, 8, &[1, 2, 0, 3]),
            (4, 9, &[1, 2, 3, 0]),
            (4, 10, &[1, 3, 0, 2]),
            (4, 11, &[1, 3, 2, 0]),
            (4, 12, &[2, 0, 1, 3]),
            (4, 13, &[2, 0, 3, 1]),
            (4, 14, &[2, 1, 0, 3]),
            (4, 15, &[2, 1, 3, 0]),
            (4, 16, &[2, 3, 0, 1]),
            (4, 17, &[2, 3, 1, 0]),
            (4, 18, &[3, 0, 1, 2]),
            (4, 19, &[3, 0, 2, 1]),
            (4, 20, &[3, 1, 0, 2]),
            (4, 21, &[3, 1, 2, 0]),
            (4, 22, &[3, 2, 0, 1]),
            (4, 23, &[3, 2, 1, 0]),
            (5, 0, &[0, 1, 2, 3, 4]),
            (5, 1, &[0, 1, 2, 4, 3]),
            (5, 2, &[0, 1, 3, 2, 4]),
            (5, 23, &[0, 4, 3, 2, 1]),
            (5, 59, &[2, 1, 4, 3, 0]),
            (5, 60, &[2, 3, 0, 1, 4]),
            (5, 119, &[4, 3, 2, 1, 0]),
        ];
        for &(rows, rank, expected) in cases {
            assert_eq!(
                permutation_at(rows, rank).as_slice(),
                expected,
                "rows={rows} rank={rank}"
            );
        }
    }

    #[test]
    fn factoradic_unrank_is_strictly_lexicographic() {
        // 对应 Lean `WSPGaugeIndex.permAt_lex_strict`：编号越大，置换在字典序中
        // 越靠后；并且 `next_permutation` 正好从第 r 个走到第 r+1 个。0..=8 行
        // 全编号穷举，8 行也只有 40320 个，不是抽样。
        for rows in 0..=8usize {
            let count = factorial(rows);
            let mut previous: Option<Vec<usize>> = None;
            for rank in 0..count {
                let current = permutation_at(rows, rank);
                if let Some(prev) = previous {
                    assert!(
                        prev < current,
                        "rows={rows} rank={rank}: {prev:?} 不小于 {current:?}"
                    );
                    let mut successor = prev;
                    assert!(next_permutation(&mut successor), "rows={rows} rank={rank}");
                    assert_eq!(successor, current, "rows={rows} rank={rank}");
                }
                previous = Some(current);
            }
        }
    }

    #[test]
    fn factoradic_rank_round_trips_at_small_sizes() {
        // 对应 Lean `permAt_surjective` / `permAt_inj` 的逆：编号 -> 置换 ->
        // `permutation_rank` 必须回到原编号。0..=8 行全编号穷举。
        for rows in 0..=8usize {
            for rank in 0..factorial(rows) {
                let perm = permutation_at(rows, rank);
                assert_eq!(
                    permutation_rank(&perm),
                    rank,
                    "rows={rows} rank={rank} perm={perm:?}"
                );
            }
        }
    }

    #[test]
    fn mask_bits_enumerates_all_masks_recursively() {
        // 对应 Lean `WSPGaugeIndex.allMasks_eq_map_maskBits`：`allMasks` 是
        // “低位在表头、false 在 true 前”的递归枚举，数值掩码 0..2^n 的顺序
        // 必须逐位相同。这里用独立的递归构造，不复用 canonical.rs 的位运算。
        fn reference_all_masks(n: usize) -> Vec<Vec<bool>> {
            let mut out = vec![Vec::new()];
            for _ in 0..n {
                let mut next = Vec::with_capacity(out.len() * 2);
                for bits in &out {
                    let mut low = vec![false];
                    low.extend_from_slice(bits);
                    next.push(low);
                    let mut high = vec![true];
                    high.extend_from_slice(bits);
                    next.push(high);
                }
                out = next;
            }
            out
        }

        for n in 0..=12usize {
            let expected = reference_all_masks(n);
            assert_eq!(expected.len(), 1usize << n);
            for (mask, bits) in expected.iter().enumerate() {
                let (_, signs) = signed_permutation_at(n, mask);
                assert_eq!(&signs, bits, "rows={n} mask={mask}");
            }
        }
    }

    #[test]
    fn signed_candidate_index_round_trips_at_small_sizes() {
        // 对应 Lean `signedCandidate_bijective`：index 的高位是置换编号、
        // 低位是掩码。用 `permutation_rank` 和掩码重建 index，0..=6 行全编号。
        for rows in 0..=6usize {
            let masks = 1usize << rows;
            let count = factorial(rows) * masks;
            for index in 0..count {
                let (perm, signs) = signed_permutation_at(rows, index);
                let mask = signs.iter().enumerate().fold(0usize, |acc, (bit, &on)| {
                    if on { acc | (1usize << bit) } else { acc }
                });
                assert_eq!(
                    permutation_rank(&perm) * masks + mask,
                    index,
                    "rows={rows} index={index}"
                );
            }
        }
    }

    #[test]
    fn signed_permutation_enumeration_is_a_bijection_at_production_sizes() {
        // 生产边界放到 8 行后，枚举双射必须在 7、8 行上也成立：`n!·2^n` 个候选
        // 两两不同。10M 量级不再物化集合：利用枚举结构（置换字典序外层、符号
        // 掩码 `0..2^n` 内层），给每个 (置换编号, 掩码) 分配唯一槽位，用位图查重。
        for rows in [7usize, 8] {
            let fact = factorial(rows);
            let masks = 1usize << rows;
            let expected = fact * masks;
            assert_eq!(expected, signed_permutation_count(rows).unwrap());
            let mut slots = vec![false; expected];
            let mut ranks = vec![false; fact];
            let mut block_ranks: Vec<usize> = Vec::with_capacity(fact);
            let mut current_perm: Vec<usize> = Vec::new();
            let mut current_rank = 0usize;
            let mut visited = 0usize;
            for_each_signed_permutation(rows, |index, perm, signs| {
                assert_eq!(index, visited, "rows={rows} 的编号应连续");
                let mask = signs.iter().enumerate().fold(0usize, |acc, (bit, &on)| {
                    if on { acc | (1usize << bit) } else { acc }
                });
                assert_eq!(
                    mask,
                    index % masks,
                    "rows={rows} 同一置换块内掩码应按 0..2^n 递增"
                );
                if mask == 0 {
                    current_rank = permutation_rank(perm);
                    assert!(current_rank < fact, "rows={rows} 置换编号应在 n! 内");
                    assert!(!ranks[current_rank], "rows={rows} 置换不得重复");
                    ranks[current_rank] = true;
                    block_ranks.push(current_rank);
                    current_perm.clear();
                    current_perm.extend_from_slice(perm);
                } else {
                    assert_eq!(
                        perm,
                        current_perm.as_slice(),
                        "rows={rows} 同一置换块内置换应不变"
                    );
                }
                let slot = current_rank * masks + mask;
                assert!(!slots[slot], "rows={rows} 候选 (置换, 符号位) 不得重复");
                slots[slot] = true;
                visited += 1;
                Ok(())
            })
            .unwrap();
            assert_eq!(visited, expected, "rows={rows} 的候选总数应为 n!·2^n");
            assert!(
                slots.iter().all(|&seen| seen),
                "rows={rows} 的槽位应被候选填满（不遗漏）"
            );
            assert!(
                ranks.iter().all(|&seen| seen),
                "rows={rows} 的置换应覆盖全部 n! 个"
            );
            assert_eq!(block_ranks.len(), fact);

            // 抽样核对随机访问：`signed_permutation_at(index)` 必须落在编号 index
            // 对应的槽位上，而不是仅仅回到某个合法候选。
            let step = (expected / 2048).max(1);
            for index in (0..expected)
                .step_by(step)
                .chain(std::iter::once(expected - 1))
            {
                let (perm, signs) = signed_permutation_at(rows, index);
                let mask = signs.iter().enumerate().fold(0usize, |acc, (bit, &on)| {
                    if on { acc | (1usize << bit) } else { acc }
                });
                assert_eq!(mask, index % masks, "rows={rows} index={index} 掩码错位");
                assert_eq!(
                    permutation_rank(&perm),
                    block_ranks[index / masks],
                    "rows={rows} index={index} 置换编号错位"
                );
            }
        }
    }

    #[test]
    fn signed_permutation_enumeration_is_a_bijection() {
        // Lean `WSPGaugePerm.signedOrbit_len` 的可复算锚点：候选表大小 = n! · 2^n，
        // 且 (置换, 符号位) 整体两两不同——枚举与 `Perm × Bool^n` 等势，不重不漏。
        // 这也保证 `kept` 里的编号不会指向重复候选。
        use std::collections::BTreeSet;
        for rows in 0..=6usize {
            let mut seen: BTreeSet<(Vec<usize>, Vec<bool>)> = BTreeSet::new();
            let mut perms: BTreeSet<Vec<usize>> = BTreeSet::new();
            let mut masks: BTreeSet<Vec<bool>> = BTreeSet::new();
            let mut visited = 0usize;
            for_each_signed_permutation(rows, |_, perm, signs| {
                assert_eq!(perm.len(), rows, "rows={rows} 置换长度");
                assert_eq!(signs.len(), rows, "rows={rows} 符号位长度");
                let mut sorted = perm.to_vec();
                sorted.sort_unstable();
                assert_eq!(
                    sorted,
                    (0..rows).collect::<Vec<_>>(),
                    "rows={rows} 置换必须覆盖每个行号"
                );
                assert!(
                    seen.insert((perm.to_vec(), signs.to_vec())),
                    "rows={rows} 候选 (置换, 符号位) 不得重复"
                );
                perms.insert(perm.to_vec());
                masks.insert(signs.to_vec());
                visited += 1;
                Ok(())
            })
            .unwrap();
            let expected = factorial(rows) * (1usize << rows);
            assert_eq!(visited, expected, "rows={rows} 的候选总数应为 n!·2^n");
            assert_eq!(visited, signed_permutation_count(rows).unwrap());
            assert_eq!(perms.len(), factorial(rows), "rows={rows} 置换数应为 n!");
            assert_eq!(
                masks.len(),
                1usize << rows,
                "rows={rows} 符号模式数应为 2^n"
            );
            assert_eq!(seen.len(), expected, "rows={rows} 去重后不应变少");
        }
    }

    #[test]
    fn adjacent_swap_rules_realize_signed_permutation() {
        // Lean `WSPGaugeRuleAlg.candidateSwaps_applyNegs_eq_candidateLayer` 的可复算
        // 锚点：`signed_permutation_rules` 用相邻换位与整行取反拼出变换，应用这条
        // 规则序列得到的层必须与 `signed_permutation_layer` 直接构造的层逐位相同。
        // `WSPGaugeRuleNet.candidateRules_apply_next` 进一步给出同一序列对下一层的
        // 精确列变换（`candidateNextLayer`）。
        // 五行的形状覆盖 5!·2^5 = 3840 个候选。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                let layer = net.layer(1).unwrap();
                let rows = layer.rows();
                let count = signed_permutation_count(rows).unwrap();
                for index in 0..count {
                    let (perm, signs) = signed_permutation_at(rows, index);
                    let direct = signed_permutation_layer(layer, &perm, &signs);
                    let mut via_rules = net.clone();
                    for rule in signed_permutation_rules(1, &perm, &signs) {
                        rule.apply(&mut via_rules).unwrap();
                    }
                    assert_eq!(
                        via_rules.layer(1).unwrap(),
                        &direct,
                        "shape {shape:?} seed {seed} index {index}: 规则序列应复现同一层"
                    );
                }
            }
        }
    }

    #[test]
    fn signed_permutation_rules_stay_in_bounds() {
        // Lean `WSPGaugeRuleAlg.candidateSwaps_lt` / `candidateNegs_lt` 的可复算锚点：
        // 枚举 0..=6 行的全部候选，生成的 swap / negate 下标必须落在本层行数内。
        for rows in 0usize..=6 {
            let count = signed_permutation_count(rows).unwrap();
            for index in 0..count {
                let (perm, signs) = signed_permutation_at(rows, index);
                for rule in signed_permutation_rules(0, &perm, &signs) {
                    match rule {
                        GaugeRule::SwapAdjacentRow { row: at, .. } => {
                            assert!(at + 1 < rows, "rows {rows} index {index}: swap {at} 越界");
                        }
                        GaugeRule::NegateRow { row: at, .. } => {
                            assert!(at < rows, "rows {rows} index {index}: negate {at} 越界");
                        }
                        other => panic!("rows {rows} index {index}: 意外规则 {other:?}"),
                    }
                }
            }
        }
    }

    #[test]
    fn candidate_rules_parse_and_check_before_apply() {
        // Lean `WSPGaugeRuleSafe.candidateRules_safeL` 的可执行锚点：候选规则列表
        // 里的每条原子规则都要能被 Rust 解析器读回，并在推进中的事务网通过
        // `GaugeRule::check`；随后 `apply` 必须成功。五行的形状覆盖
        // 5!·2^5 = 3840 个候选。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            let net = Net::random(shape, 0).unwrap();
            let layer = 1usize;
            let rows = net.layer(layer).unwrap().rows();
            for index in 0..signed_permutation_count(rows).unwrap() {
                let (perm, signs) = signed_permutation_at(rows, index);
                let mut scratch = net.clone();
                for rule in signed_permutation_rules(layer, &perm, &signs) {
                    let text = rule.to_string();
                    let parsed: GaugeRule = text.parse().expect("候选规则应可解析");
                    assert_eq!(
                        parsed, rule,
                        "shape {shape:?} index {index}: 规则文本往返应保持相同规则"
                    );
                    parsed
                        .check(&scratch)
                        .expect("候选规则应在当前事务网上通过校验");
                    parsed.apply(&mut scratch).expect("候选规则应可执行");
                }
            }
        }
    }

    #[test]
    fn candidate_layer_gather_matches_production_transform() {
        // Lean `WSPGaugeCandidate.signedLayer` / `candidateLayer` 的可复算锚点：
        // 按“输出第 r 行取源层第 perm[r] 行、signs[r] 决定整行取反”独立物化
        // 候选层，和生产 `signed_permutation_layer`（逐步 swap + negate）逐位对拍。
        // 这里不调用 `signed_permutation_layer` 的内部逻辑，只共享编号复原。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                for layer_index in 0..shape.len() - 1 {
                    let layer = net.layer(layer_index).unwrap();
                    let rows = layer.rows();
                    let cols = layer.cols();
                    let count = signed_permutation_count(rows).unwrap();
                    for index in 0..count {
                        let (perm, signs) = signed_permutation_at(rows, index);
                        let mut weights = Vec::with_capacity(rows * cols);
                        let mut bias = Vec::with_capacity(rows);
                        let mut scales = Vec::with_capacity(rows);
                        for target in 0..rows {
                            let source = perm[target];
                            let row = layer.row(source).expect("perm 应覆盖每个行号");
                            for &trit in row {
                                let signed = if signs[target] { trit.neg() } else { trit };
                                weights.push(signed.to_i8());
                            }
                            let b = layer.bias()[source];
                            bias.push(if signs[target] { b.neg() } else { b }.to_i8());
                            scales.push(layer.scales()[source]);
                        }
                        let gathered =
                            Layer::with_scales(rows, cols, &weights, &bias, scales).unwrap();
                        let production = signed_permutation_layer(layer, &perm, &signs);
                        assert_eq!(
                            gathered, production,
                            "shape {shape:?} seed {seed} layer {layer_index} index {index}: \
                             直接按 perm/signs 物化应与生产变换逐位相同"
                        );
                    }
                }
            }
        }
    }

    #[test]
    fn signed_candidate_zero_is_the_identity_transform() {
        // Lean `WSPGaugeCandidate.candidateLayer_zero` 的可复算锚点：编号 0 是
        // 恒等置换 + 全 false 掩码，作用到任意层应逐位回到原层（含 scale）。
        for rows in 0..=8usize {
            let (perm, signs) = signed_permutation_at(rows, 0);
            assert_eq!(perm, (0..rows).collect::<Vec<_>>(), "rows={rows}");
            assert!(signs.iter().all(|&sign| !sign), "rows={rows}");
        }
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
            for seed in 0u64..3 {
                let net = Net::random(shape, seed).unwrap();
                for layer_index in 0..shape.len() - 1 {
                    let layer = net.layer(layer_index).unwrap();
                    let identity: Vec<usize> = (0..layer.rows()).collect();
                    let no_signs = vec![false; layer.rows()];
                    assert_eq!(
                        signed_permutation_layer(layer, &identity, &no_signs),
                        *layer,
                        "shape {shape:?} seed {seed} layer {layer_index}: 编号 0 应不动层"
                    );
                }
            }
        }
    }

    #[test]
    fn column_permutation_changes_kept_set() {
        // 负结果登记：不能按“层号 + 行数”跨父节点缓存 kept 编号表。
        // 父节点的行置换会在子层上诱导列置换（`swap-adjacent-row k r` 同时换
        // 第 k+1 层的第 r/r+1 列），而 kept 是全轨道层键取最小后的编号集合；
        // 层键是行主序的位置序列，列序一变比较顺序就变，集合随之改变。这里对
        // 4×3 双隐层网把第 1 层整体左右翻转，逐种子检验集合确实变了。
        // 正确的缓存键只能是层内容的纯函数（内容相同才可复用），而不同父节点
        // 的层内容通常不同，命中率对非退化网接近零。
        let mut changed = 0;
        for seed in 0u64..6 {
            let net = Net::random(&[3, 4, 3, 2], seed).unwrap();
            let layer = net.layer(1).unwrap();
            let rows = layer.rows();
            let cols = layer.cols();
            let (kept, _) = choices_at_min_layer_key(layer, rows);

            let mut weights = Vec::with_capacity(rows * cols);
            for row in 0..rows {
                let source = layer.row(row).unwrap();
                for col in 0..cols {
                    weights.push(source[cols - 1 - col].to_i8());
                }
            }
            let bias: Vec<i8> = layer.bias().iter().map(|trit| trit.to_i8()).collect();
            let flipped = Layer::new(rows, cols, &weights, &bias).unwrap();
            let (kept_flipped, _) = choices_at_min_layer_key(&flipped, rows);
            if kept != kept_flipped {
                changed += 1;
            }
        }
        assert_eq!(
            changed, 6,
            "6 个种子的 kept 集合都应在列置换后改变；若这里失败，说明“按层号缓存”\
             的前提可能成立，需要重新评估"
        );
    }

    #[test]
    #[ignore = "manual seven-row exhaustive oracle; 645_120 leaf candidates"]
    fn seven_row_root_filter_matches_exhaustive() {
        let net = Net::random(&[3, 7, 2], 0).unwrap();
        let mut stats = SearchStats::default();
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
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
            let result = canonicalize_impl(
                &net,
                &mut stats,
                MAX_CANDIDATES,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            );
            let elapsed = started.elapsed();

            eprintln!(
                "seven-row seed={seed}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                signed_permutation_count(7).unwrap(),
                stats.scanned,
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
    #[ignore = "manual degenerate eight-row measurement; bypasses per-layer candidate cap"]
    fn measure_degenerate_eight_hidden_rows() {
        // 退化网：8 条隐藏行完全相同。行置换不改变隐藏层本身，但会把下一层的
        // 列一起换——输出层若列对称（全零）就整网相同，兄弟去重能合并；若输出层
        // 列不对称，候选网两两不同，去重帮不上忙。两种都测，用来决定 8 行退化网
        // 是接受秒级还是收紧边界。
        let row = [1i8, 0, -1];
        for (name, out_weights) in [
            ("symmetric", vec![0i8; 16]),
            (
                "asymmetric",
                (0..16)
                    .map(|i| [1i8, 0, -1][(i * 7 + 1) % 3])
                    .collect::<Vec<i8>>(),
            ),
        ] {
            let weights: Vec<i8> = (0..8).flat_map(|_| row).collect();
            let net = Net::new(vec![
                crate::net::Layer::new(8, 3, &weights, &[0; 8]).unwrap(),
                crate::net::Layer::new(2, 8, &out_weights, &[0; 2]).unwrap(),
            ])
            .unwrap();
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(
                &net,
                &mut stats,
                usize::MAX,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            );
            let elapsed = started.elapsed();
            eprintln!(
                "degenerate-eight {name}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                signed_permutation_count(8).unwrap(),
                stats.scanned,
                stats.filtered,
                stats.nodes,
                stats.leaves,
                stats.pruned,
                stats.deduped,
                stats.bounded,
                elapsed,
                result.as_ref().map(|canonical| canonical.candidates)
            );
            let canonical = result.unwrap();
            let mut replayed = net.clone();
            canonical.rule.apply(&mut replayed).unwrap();
            assert_eq!(replayed, canonical.net, "{name}: 规则重放应逐位一致");
        }
    }

    #[test]
    #[ignore = "manual eight-row orbit check; about 4 s in release"]
    fn canonical_form_is_orbit_invariant_at_eight_rows() {
        // 生产刚放开的 8 行网：同一 gauge 轨道必须落到逐位相同的最小代表，
        // 且规范形幂等。小网的同类断言在 `canonicalize_is_invariant_*` 里，
        // 这里只把它抬到 10_321_920 个候选的规模上跑一遍。
        let base = Net::random(&[3, 8, 2], 0).unwrap();
        let canonical = canonicalize(&base).unwrap();

        let again = canonicalize(&canonical).unwrap();
        assert_eq!(again, canonical, "8 行规范网应幂等");

        let mut moved = base.clone();
        for rule in [
            GaugeRule::SwapAdjacentRow { layer: 0, row: 2 },
            GaugeRule::NegateRow { layer: 0, row: 5 },
            GaugeRule::SetScale {
                layer: 0,
                row: 1,
                value: 2.5,
            },
            GaugeRule::SwapAdjacentRow { layer: 0, row: 6 },
        ] {
            rule.apply(&mut moved).unwrap();
        }
        assert_ne!(moved, base, "变换应实际改变表示");
        let other = canonicalize(&moved).unwrap();
        assert_eq!(other, canonical, "同一 gauge 轨道应落到逐位相同的最小代表");
    }

    #[test]
    #[ignore = "manual eight-row single-layer measurement; bypasses per-layer candidate cap"]
    fn measure_eight_hidden_rows() {
        // 惰性编号让 8 行层（10_321_920 个候选）不再需要物化，这里测它是否
        // 在扫描预算内真的可算：4 个随机网 + 规则重放。
        for seed in 0u64..4 {
            let net = Net::random(&[3, 8, 2], seed).unwrap();
            let mut stats = SearchStats::default();
            let started = std::time::Instant::now();
            let result = canonicalize_impl(
                &net,
                &mut stats,
                usize::MAX,
                MAX_SEARCH_NODES,
                MAX_SCAN_WORK,
            );
            let elapsed = started.elapsed();
            eprintln!(
                "eight-row seed={seed}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
                signed_permutation_count(8).unwrap(),
                stats.scanned,
                stats.filtered,
                stats.nodes,
                stats.leaves,
                stats.pruned,
                stats.deduped,
                stats.bounded,
                elapsed,
                result.as_ref().map(|canonical| canonical.candidates)
            );
            let canonical = result.unwrap();
            let mut replayed = net.clone();
            canonical.rule.apply(&mut replayed).unwrap();
            assert_eq!(replayed, canonical.net, "seed {seed} 规则重放应逐位一致");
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
            let result =
                canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, usize::MAX).unwrap();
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
