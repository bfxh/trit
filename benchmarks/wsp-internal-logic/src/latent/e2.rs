//! E2：激活隐空间 census 与最小状态子集的单坐标干预。
//!
//! 夹具与 `docs/research/WSP-LATENT-SPACE.md` E2 一致：`at_least_two_ones`、
//! 2-bit XOR、加法器 `D_carry`。干预定义为单坐标取反（`Pos ↔ Neg`，`Zero` 不变），
//! 把第一层输出喂给原网络的后续层。

use std::collections::{HashMap, HashSet};

use trit_wspace::net::{Layer, Net};
use trit_wspace::trit::Trit;

use crate::{addition, cases, word};

/// 行矩阵的参与率 `(Σσ²)² / Σσ⁴ = trace(C)² / trace(C²)`（C=AᵀA）。
fn participation_ratio(rows: &[Vec<f64>]) -> f64 {
    if rows.is_empty() {
        return 0.0;
    }
    let w = rows[0].len();
    let mut gram = vec![vec![0.0f64; w]; w];
    for row in rows {
        for i in 0..w {
            for j in 0..w {
                gram[i][j] += row[i] * row[j];
            }
        }
    }
    let trace: f64 = (0..w).map(|i| gram[i][i]).sum();
    let trace_sq: f64 = gram.iter().flatten().map(|v| v * v).sum();
    if trace_sq == 0.0 {
        0.0
    } else {
        trace * trace / trace_sq
    }
}

fn majority_determinism(map: &HashMap<Vec<i8>, HashMap<usize, usize>>) -> (f64, usize) {
    let total: usize = map.values().map(|m| m.values().sum::<usize>()).sum();
    let agree: usize = map
        .values()
        .map(|m| m.values().copied().max().unwrap_or(0))
        .sum();
    let conflicts = map.values().filter(|m| m.len() > 1).count();
    (agree as f64 / total.max(1) as f64, conflicts)
}

fn flip_trit(t: Trit) -> Trit {
    match t {
        Trit::Pos => Trit::Neg,
        Trit::Neg => Trit::Pos,
        Trit::Zero => Trit::Zero,
    }
}

/// E2：激活隐空间 census。夹具：`at_least_two_ones`、2-bit XOR、加法器 `D_carry`。
pub fn census() {
    println!("E2 激活隐空间 census");

    // 2.1 at_least_two_ones：15 串、9 个隐藏单元，状态 = min(#1, 2)。
    let case = cases::at_least_two_ones();
    let words = word::all_words(case.max_len);
    let mut hidden_classes: HashSet<Vec<i8>> = HashSet::new();
    let mut pre_rows = Vec::new();
    let mut hidden_for_word = Vec::new();
    let mut hidden_trit_for_word = Vec::new();
    let mut state_for_word = Vec::new();
    for w in &words {
        let input = word::encode(w, case.max_len);
        let pre = case.net.pre_activations(&input).expect("enc");
        let hidden: Vec<i8> = pre[0].iter().map(|v| Trit::sign_of(*v).to_i8()).collect();
        let hidden_trits = hidden
            .iter()
            .map(|v| Trit::from_i8(*v).expect("隐藏激活是三值"))
            .collect::<Vec<_>>();
        hidden_classes.insert(hidden.clone());
        hidden_for_word.push(hidden);
        hidden_trit_for_word.push(hidden_trits);
        state_for_word.push(w.iter().filter(|t| **t == Trit::Pos).count().min(2));
        pre_rows.push(pre[0].iter().map(|v| f64::from(*v)).collect::<Vec<_>>());
    }
    let width = pre_rows[0].len();
    let mut by_hidden: HashMap<Vec<i8>, HashMap<usize, usize>> = HashMap::new();
    for (h, s) in hidden_for_word.iter().zip(&state_for_word) {
        *by_hidden
            .entry(h.clone())
            .or_default()
            .entry(*s)
            .or_default() += 1;
    }
    let (det, conflicts) = majority_determinism(&by_hidden);
    let pr = participation_ratio(&pre_rows);

    // 最小隐藏坐标子集：2^width 穷举，找能唯一决定状态的最小子集。
    let mut best = width + 1;
    let mut best_count = 0usize;
    let mut best_mask = 0usize;
    for mask in 0..(1usize << width) {
        let bits = mask.count_ones() as usize;
        if bits > best {
            continue;
        }
        let mut seen: HashMap<Vec<i8>, HashSet<usize>> = HashMap::new();
        for (h, s) in hidden_for_word.iter().zip(&state_for_word) {
            let key: Vec<i8> = (0..width)
                .filter(|i| (mask >> i) & 1 == 1)
                .map(|i| h[i])
                .collect();
            seen.entry(key).or_default().insert(*s);
        }
        if seen.values().all(|v| v.len() == 1) {
            if bits < best {
                best = bits;
                best_count = 1;
                best_mask = mask;
            } else if bits == best {
                best_count += 1;
            }
        }
    }
    let subset: Vec<usize> = (0..width).filter(|i| (best_mask >> i) & 1 == 1).collect();
    println!(
        "  at_least_two_ones: words={} width={} hidden_classes={} state_det={det:.3} conflicts={conflicts} pre_pr={pr:.3} min_state_subset={best} subset_count={best_count} canonical_subset={subset:?}",
        words.len(),
        width,
        hidden_classes.len()
    );

    // 单坐标干预：每个词、每个隐藏坐标做 Pos↔Neg 取反，再走原后续层。
    // 同时对照：翻转一对重复单元（0/1, 2/3, 4/5）。
    let tail = Net::new(case.net.layers()[1..].to_vec()).expect("tail");
    let baseline: Vec<Trit> = words
        .iter()
        .map(|w| {
            let input = word::encode(w, case.max_len);
            case.net.forward(&input).expect("base forward")[0]
        })
        .collect();
    let mut per_coord = vec![0usize; width];
    let mut single_changed = 0usize;
    for j in 0..width {
        for (h, base) in hidden_trit_for_word.iter().zip(&baseline) {
            let mut h2 = h.clone();
            h2[j] = flip_trit(h2[j]);
            let out = tail.forward(&h2).expect("tail forward")[0];
            if out != *base {
                per_coord[j] += 1;
                single_changed += 1;
            }
        }
    }
    let subset_changed: usize = subset.iter().map(|j| per_coord[*j]).sum();
    let subset_total = subset.len() * words.len();
    let non_subset_changed: usize = (0..width)
        .filter(|j| !subset.contains(j))
        .map(|j| per_coord[j])
        .sum();
    let non_subset_total = (width - subset.len()) * words.len();
    let mut pair_changed = 0usize;
    for pair in 0..3 {
        let (a, b) = (2 * pair, 2 * pair + 1);
        for (h, base) in hidden_trit_for_word.iter().zip(&baseline) {
            let mut h2 = h.clone();
            h2[a] = flip_trit(h2[a]);
            h2[b] = flip_trit(h2[b]);
            let out = tail.forward(&h2).expect("tail forward")[0];
            if out != *base {
                pair_changed += 1;
            }
        }
    }
    println!(
        "  intervention: single_flip_changed={single_changed}/{} subset_flip_changed={subset_changed}/{subset_total} non_subset_flip_changed={non_subset_changed}/{non_subset_total} pair_flip_changed={pair_changed}/{} per_coord={per_coord:?}",
        width * words.len(),
        3 * words.len()
    );

    // 2.2 2-bit XOR：2 个隐藏单元、4 输入。
    let xor = Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).unwrap(),
        Layer::new(1, 2, &[-1, 1], &[-1]).unwrap(),
    ])
    .unwrap();
    let mut xor_hidden = Vec::new();
    let mut xor_state = Vec::new();
    let mut xor_pre = Vec::new();
    for bits in 0..4u8 {
        let b0 = if bits & 1 == 1 { Trit::Pos } else { Trit::Neg };
        let b1 = if bits & 2 == 2 { Trit::Pos } else { Trit::Neg };
        let out = xor.forward(&[b0, b1]).unwrap();
        let pre = xor.pre_activations(&[b0, b1]).unwrap();
        xor_hidden.push(
            pre[0]
                .iter()
                .map(|v| Trit::sign_of(*v).to_i8())
                .collect::<Vec<_>>(),
        );
        xor_state.push(usize::from(out[0] == Trit::Pos));
        xor_pre.push(pre[0].iter().map(|v| f64::from(*v)).collect::<Vec<_>>());
    }
    let mut xor_map: HashMap<Vec<i8>, HashMap<usize, usize>> = HashMap::new();
    for (h, s) in xor_hidden.iter().zip(&xor_state) {
        *xor_map.entry(h.clone()).or_default().entry(*s).or_default() += 1;
    }
    let (xdet, xconf) = majority_determinism(&xor_map);
    println!(
        "  xor2: words=4 width=2 hidden_classes={} state_det={xdet:.3} conflicts={xconf} pre_pr={:.3}",
        xor_map.len(),
        participation_ratio(&xor_pre)
    );

    // 2.3 加法器 D_carry（4096 对）：逐层隐藏类、前激活参与率、进位状态冲突。
    let add = addition::build();
    let domain = addition::carry_domain();
    let mut per_layer_pre: Vec<Vec<Vec<f64>>> = Vec::new();
    let mut per_layer_hidden: Vec<HashSet<Vec<i8>>> = Vec::new();
    let mut per_layer_carry: Vec<HashMap<Vec<i8>, HashSet<usize>>> = Vec::new();
    let widths = add.layers().iter().map(|l| l.rows()).collect::<Vec<_>>();
    for _ in 0..widths.len() {
        per_layer_pre.push(Vec::new());
        per_layer_hidden.push(HashSet::new());
        per_layer_carry.push(HashMap::new());
    }
    for &(a, b) in &domain {
        let input = addition::encode(a, b);
        let pre = add.pre_activations(&input).expect("addition pre");
        let carries = addition::read_carries(&add, &input);
        let carry_idx = carries
            .iter()
            .fold(0usize, |acc, t| (acc << 1) | usize::from(*t == Trit::Pos));
        for l in 0..widths.len() {
            let h: Vec<i8> = pre[l].iter().map(|v| Trit::sign_of(*v).to_i8()).collect();
            per_layer_hidden[l].insert(h.clone());
            per_layer_carry[l].entry(h).or_default().insert(carry_idx);
            per_layer_pre[l].push(pre[l].iter().map(|v| f64::from(*v)).collect());
        }
    }
    println!(
        "  addition D_carry: pairs={} layers={:?}",
        domain.len(),
        widths
    );
    for l in 0..widths.len() {
        let conflicts = per_layer_carry[l]
            .values()
            .filter(|set| set.len() > 1)
            .count();
        let carry_states: HashSet<usize> = per_layer_carry[l]
            .values()
            .flat_map(|s| s.iter().copied())
            .collect();
        println!(
            "    layer{l} width={} hidden_classes={} pre_pr={:.3} carry_conflicts={conflicts} carry_states={}",
            widths[l],
            per_layer_hidden[l].len(),
            participation_ratio(&per_layer_pre[l]),
            carry_states.len()
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn participation_ratio_rank_one_is_one() {
        let rows = vec![vec![1.0, 2.0], vec![2.0, 4.0], vec![3.0, 6.0]];
        assert!((participation_ratio(&rows) - 1.0).abs() < 1e-9);
    }

    #[test]
    fn flip_is_involution() {
        assert_eq!(flip_trit(flip_trit(Trit::Pos)), Trit::Pos);
        assert_eq!(flip_trit(flip_trit(Trit::Neg)), Trit::Neg);
        assert_eq!(flip_trit(Trit::Zero), Trit::Zero);
    }
}
