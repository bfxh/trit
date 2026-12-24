//! E5b：最小三值隐状态宽度与跨实现 gauge 商比较。
//!
//! 在声明的有限搜索类内精确枚举：输入用 `word::encode`，单隐藏层的权重与偏置
//! 取自 `{-1,0,1}`，隐藏向量只需细化行为商（不同行为状态不能同码）。同时构造
//! 存在三值线性读出层的紧凑实现，并与编译/手工实现比较 gauge 规范签名与行为商。

use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};

use trit_wspace::Trit;
use trit_wspace::net::{Layer, Net};

use crate::{cases, compile, dfa, word};

const MAX_LEN_DFA: usize = 4;
const MAX_LEN_ONES: usize = 3;

struct Domain {
    inputs: Vec<Vec<Trit>>,
    states: Vec<usize>,
    accepts: Vec<bool>,
    used_states: usize,
}

struct Feature {
    vals: Vec<i8>,
    weights: Vec<i8>,
    bias: i8,
}

#[derive(Default)]
struct Search {
    k_sep: usize,
    k_net: Option<usize>,
    net_units: Vec<(Vec<i8>, i8)>,
    net_readout: Option<(Vec<i8>, i8)>,
}

#[derive(Default)]
struct ImplStats {
    width: usize,
    hidden_classes: usize,
    behavior_determining: bool,
    quotient_classes: usize,
    exact_quotient: bool,
    constant_dims: usize,
    duplicate_dims: usize,
    essential_nonconst: usize,
}

fn ternary_sign(value: i32) -> i8 {
    if value > 0 {
        1
    } else if value < 0 {
        -1
    } else {
        0
    }
}

fn domain_from_words(
    words: &[Vec<Trit>],
    max_len: usize,
    states: Vec<usize>,
    accepts: Vec<bool>,
) -> Domain {
    let inputs: Vec<Vec<Trit>> = words.iter().map(|w| word::encode(w, max_len)).collect();
    let used_states = states.iter().copied().max().map_or(0, |m| m + 1);
    Domain {
        inputs,
        states,
        accepts,
        used_states,
    }
}

fn dfa_domain(program: &dfa::Dfa, max_len: usize) -> Domain {
    let words = word::all_words(max_len);
    let min = program.minimize();
    let states: Vec<usize> = words
        .iter()
        .map(|w| {
            let bits: Vec<bool> = w.iter().map(|t| *t == Trit::Pos).collect();
            min.state_of(&bits)
        })
        .collect();
    let accepts: Vec<bool> = states.iter().map(|&s| min.accept[s]).collect();
    domain_from_words(&words, max_len, states, accepts)
}

fn at_least_two_ones_domain(max_len: usize) -> Domain {
    let words = word::all_words(max_len);
    let states: Vec<usize> = words
        .iter()
        .map(|w| w.iter().filter(|t| **t == Trit::Pos).count().min(2))
        .collect();
    let accepts: Vec<bool> = states.iter().map(|&s| s == 2).collect();
    domain_from_words(&words, max_len, states, accepts)
}

fn cross_state_pairs(domain: &Domain) -> Vec<(usize, usize)> {
    let mut pairs = Vec::new();
    for i in 0..domain.states.len() {
        for j in (i + 1)..domain.states.len() {
            if domain.states[i] != domain.states[j] {
                pairs.push((i, j));
            }
        }
    }
    pairs
}

fn full_mask(nwords: usize, bits: usize) -> Vec<u64> {
    let mut out = vec![!0u64; nwords];
    if bits % 64 != 0 {
        out[nwords - 1] = (1u64 << (bits % 64)) - 1;
    }
    out
}

fn enumerate_features(domain: &Domain) -> Vec<(Vec<u64>, Vec<Feature>)> {
    let pairs = cross_state_pairs(domain);
    let nwords = pairs.len().div_ceil(64);
    let dim = domain.inputs[0].len();
    let total = 3usize.pow(dim as u32);
    let mut by_mask: BTreeMap<Vec<u64>, BTreeMap<Vec<i8>, Feature>> = BTreeMap::new();
    for code in 0..total {
        let mut value = code;
        let mut weights = vec![0i8; dim];
        for slot in &mut weights {
            *slot = (value % 3) as i8 - 1;
            value /= 3;
        }
        let pre: Vec<i32> = domain
            .inputs
            .iter()
            .map(|input| {
                input
                    .iter()
                    .zip(&weights)
                    .map(|(t, &w)| i32::from(t.to_i8()) * i32::from(w))
                    .sum()
            })
            .collect();
        for bias in -1i8..=1 {
            let vals: Vec<i8> = pre
                .iter()
                .map(|&v| ternary_sign(v + i32::from(bias)))
                .collect();
            let mut mask = vec![0u64; nwords];
            for (bit, &(i, j)) in pairs.iter().enumerate() {
                if vals[i] != vals[j] {
                    mask[bit / 64] |= 1u64 << (bit % 64);
                }
            }
            if mask.iter().all(|&w| w == 0) {
                continue;
            }
            let by_vec = by_mask.entry(mask.clone()).or_default();
            if by_vec.contains_key(&vals) {
                continue;
            }
            by_vec.insert(
                vals.clone(),
                Feature {
                    vals,
                    weights: weights.clone(),
                    bias,
                },
            );
        }
    }
    by_mask
        .into_iter()
        .map(|(mask, inner)| (mask, inner.into_values().collect()))
        .collect()
}

fn readout_records(domain: &Domain, units: &[&Feature]) -> Option<(Vec<i8>, i8)> {
    let k = units.len();
    let total = 3usize.pow(k as u32);
    for code in 0..total {
        let mut value = code;
        let mut weights = vec![0i8; k];
        for slot in &mut weights {
            *slot = (value % 3) as i8 - 1;
            value /= 3;
        }
        for bias in -1i8..=1 {
            let ok = (0..domain.inputs.len()).all(|idx| {
                let sum: i32 = units
                    .iter()
                    .zip(&weights)
                    .map(|(u, &w)| i32::from(u.vals[idx]) * i32::from(w))
                    .sum::<i32>()
                    + i32::from(bias);
                (sum > 0) == domain.accepts[idx]
            });
            if ok {
                return Some((weights, bias));
            }
        }
    }
    None
}

fn search_min_width(domain: &Domain) -> Search {
    let groups = enumerate_features(domain);
    let pairs = cross_state_pairs(domain);
    let full = full_mask(pairs.len().div_ceil(64), pairs.len());
    let mut result = Search::default();
    let full_one = groups.iter().position(|(mask, _)| *mask == full);
    if full_one.is_some() {
        result.k_sep = 1;
    } else if groups.iter().enumerate().any(|(i, (mi, _))| {
        groups[(i + 1)..].iter().any(|(mj, _)| {
            mi.iter()
                .zip(mj)
                .zip(&full)
                .all(|((a, b), f)| (a | b) & *f == *f)
        })
    }) {
        result.k_sep = 2;
    }
    if let Some(idx) = full_one {
        for feat in &groups[idx].1 {
            if let Some((w, b)) = readout_records(domain, &[feat]) {
                result.k_net = Some(1);
                result.net_units = vec![(feat.weights.clone(), feat.bias)];
                result.net_readout = Some((w, b));
                break;
            }
        }
    }
    if result.k_net.is_none() {
        'net: for i in 0..groups.len() {
            for j in (i + 1)..groups.len() {
                let union_ok = groups[i]
                    .0
                    .iter()
                    .zip(&groups[j].0)
                    .zip(&full)
                    .all(|((a, b), f)| (a | b) & *f == *f);
                if !union_ok {
                    continue;
                }
                for fa in &groups[i].1 {
                    for fb in &groups[j].1 {
                        if let Some((w, b)) = readout_records(domain, &[fa, fb]) {
                            result.k_net = Some(2);
                            result.net_units =
                                vec![(fa.weights.clone(), fa.bias), (fb.weights.clone(), fb.bias)];
                            result.net_readout = Some((w, b));
                            break 'net;
                        }
                    }
                }
            }
        }
    }
    result
}

fn compact_net(dim: usize, search: &Search) -> Option<Net> {
    let k = search.net_units.len();
    let (readout_w, readout_b) = search.net_readout.clone()?;
    let mut trits = Vec::with_capacity(k * dim);
    let mut bias = Vec::with_capacity(k);
    for (w, b) in &search.net_units {
        trits.extend_from_slice(w);
        bias.push(*b);
    }
    let first = Layer::new(k, dim, &trits, &bias).ok()?;
    let last = Layer::new(1, k, &readout_w, &[readout_b]).ok()?;
    Net::new(vec![first, last]).ok()
}

fn hidden_vectors(net: &Net, inputs: &[Vec<Trit>], layer: usize) -> Vec<Vec<i8>> {
    inputs
        .iter()
        .map(|input| {
            let pre = net.pre_activations(input).expect("valid input");
            pre[layer]
                .iter()
                .map(|v| Trit::sign_of(*v).to_i8())
                .collect()
        })
        .collect()
}

fn canonical_coords(hiddens: &[Vec<i8>]) -> Vec<Vec<i8>> {
    if hiddens.is_empty() {
        return Vec::new();
    }
    let width = hiddens[0].len();
    let mut coords: Vec<Vec<i8>> = (0..width)
        .map(|j| {
            let pos: Vec<i8> = hiddens.iter().map(|h| h[j]).collect();
            let neg: Vec<i8> = pos.iter().map(|v| -*v).collect();
            if neg < pos { neg } else { pos }
        })
        .collect();
    coords.sort();
    coords
}

fn impl_stats(hiddens: &[Vec<i8>], states: &[usize], used_states: usize) -> ImplStats {
    let coords = canonical_coords(hiddens);
    let mut by_hidden: HashMap<Vec<i8>, HashSet<usize>> = HashMap::new();
    for (h, &s) in hiddens.iter().zip(states) {
        by_hidden.entry(h.clone()).or_default().insert(s);
    }
    let behavior_determining = by_hidden.values().all(|s| s.len() == 1);
    let mut quotient_classes = 0usize;
    for states_in_class in by_hidden.values() {
        quotient_classes += states_in_class.len();
    }
    let constant_dims = coords
        .iter()
        .filter(|c| c.iter().all(|v| *v == c[0]))
        .count();
    let unique: BTreeSet<Vec<i8>> = coords.iter().cloned().collect();
    let essential_nonconst = unique
        .iter()
        .filter(|c| !c.iter().all(|v| *v == c[0]))
        .count();
    let width = coords.len();
    ImplStats {
        width,
        hidden_classes: by_hidden.len(),
        behavior_determining,
        quotient_classes,
        exact_quotient: behavior_determining && by_hidden.len() == used_states,
        constant_dims,
        duplicate_dims: width.saturating_sub(unique.len()),
        essential_nonconst,
    }
}

fn print_impl(label: &str, stats: &ImplStats, states: usize) {
    println!(
        "E5b impl {label} width={} hidden_classes={} states={states} behavior_determining={} quotient_classes={} exact_quotient={} constant_dims={} duplicate_dims={} essential_nonconst={}",
        stats.width,
        stats.hidden_classes,
        stats.behavior_determining,
        stats.quotient_classes,
        stats.exact_quotient,
        stats.constant_dims,
        stats.duplicate_dims,
        stats.essential_nonconst
    );
}

fn permute_dfa(program: &dfa::Dfa, perm: &[usize]) -> dfa::Dfa {
    let n = program.states;
    let mut accept = vec![false; n];
    let mut delta = vec![[0usize; 2]; n];
    for old in 0..n {
        accept[perm[old]] = program.accept[old];
        for a in 0..2 {
            delta[perm[old]][a] = perm[program.delta[old][a]];
        }
    }
    dfa::Dfa {
        states: n,
        start: perm[program.start],
        accept,
        delta,
    }
}

fn gauge_isomorphic(net_a: &Net, net_b: &Net, inputs: &[Vec<Trit>]) -> (bool, usize, usize, bool) {
    let layers = net_a.layers().len().saturating_sub(1);
    let same_layers = net_b.layers().len().saturating_sub(1) == layers;
    let mut matched = 0usize;
    for layer in 0..layers {
        let ca = canonical_coords(&hidden_vectors(net_a, inputs, layer));
        let cb = canonical_coords(&hidden_vectors(net_b, inputs, layer));
        if ca == cb {
            matched += 1;
        }
    }
    (
        same_layers && matched == layers,
        matched,
        layers,
        same_layers,
    )
}

fn audit_dfa_min_width(name: &str, program: &dfa::Dfa, perm: &[usize], max_len: usize) {
    let domain = dfa_domain(program, max_len);
    let search = search_min_width(&domain);
    let capacity = (0..8)
        .find(|&k| 3usize.pow(k as u32) >= domain.used_states)
        .expect("small state count");
    let dim = domain.inputs[0].len();
    println!(
        "E5b {name} max_len={max_len} words={} states={} k_capacity={capacity} k_sep={} k_net_le2={}",
        domain.inputs.len(),
        domain.used_states,
        search.k_sep,
        search
            .k_net
            .map_or_else(|| "none".to_string(), |k| k.to_string())
    );
    if let Some(net) = compact_net(dim, &search) {
        let accepts_ok = domain
            .inputs
            .iter()
            .zip(&domain.accepts)
            .all(|(x, &want)| (net.forward(x).expect("forward")[0] == Trit::Pos) == want);
        println!("E5b {name} compact_net_accepts_all={accepts_ok}");
    }
    let compiled = compile::compile(program, max_len).expect("compile dfa");
    let inputs: Vec<Vec<Trit>> = word::all_words(max_len)
        .iter()
        .map(|w| compile::encode3(w, max_len))
        .collect();
    let hiddens = hidden_vectors(&compiled, &inputs, 0);
    let stats = impl_stats(&hiddens, &domain.states, domain.used_states);
    print_impl(
        &format!("{name}-compiled-layer0"),
        &stats,
        domain.used_states,
    );
    let renamed = permute_dfa(program, perm);
    let other = compile::compile(&renamed, max_len).expect("compile renamed dfa");
    let (iso, matched, layers, same_layers) = gauge_isomorphic(&compiled, &other, &inputs);
    println!(
        "E5b gauge {name}_compiled_vs_relabeled layers={layers} same_layers={same_layers} matched={matched}/{layers} gauge_equivalent={iso}"
    );
}

fn audit_ones() {
    let domain = at_least_two_ones_domain(MAX_LEN_ONES);
    let search = search_min_width(&domain);
    let dim = domain.inputs[0].len();
    println!(
        "E5b at_least_two_ones max_len={MAX_LEN_ONES} words={} states={} k_capacity=1 k_sep={} k_net_le2={}",
        domain.inputs.len(),
        domain.used_states,
        search.k_sep,
        search
            .k_net
            .map_or_else(|| "none".to_string(), |k| k.to_string())
    );
    let Some(compact) = compact_net(dim, &search) else {
        return;
    };
    let accepts_ok = domain
        .inputs
        .iter()
        .zip(&domain.accepts)
        .all(|(x, &want)| (compact.forward(x).expect("forward")[0] == Trit::Pos) == want);
    println!("E5b at_least_two_ones compact_net_accepts_all={accepts_ok}");
    let existing = cases::at_least_two_ones().net;
    let inputs = domain.inputs.clone();
    let hs_existing = hidden_vectors(&existing, &inputs, 0);
    let hs_compact = hidden_vectors(&compact, &inputs, 0);
    let st_existing = impl_stats(&hs_existing, &domain.states, domain.used_states);
    let st_compact = impl_stats(&hs_compact, &domain.states, domain.used_states);
    print_impl(
        "at_least_two_ones-existing",
        &st_existing,
        domain.used_states,
    );
    print_impl("at_least_two_ones-compact", &st_compact, domain.used_states);
    let sig_existing = canonical_coords(&hs_existing);
    let sig_compact = canonical_coords(&hs_compact);
    let gauge = st_existing.width == st_compact.width && sig_existing == sig_compact;
    let quotient_iso = st_existing.behavior_determining
        && st_compact.behavior_determining
        && domain.used_states == 3;
    println!(
        "E5b gauge at_least_two_ones_existing_vs_compact width_equal={} gauge_equivalent={gauge} behavior_quotient_isomorphic={quotient_iso}",
        st_existing.width == st_compact.width
    );
}

/// 运行 E5b：三个小函数的精确最小宽度搜索与跨实现 gauge 比较。
pub fn run() {
    let parity = dfa::Dfa {
        states: 2,
        start: 0,
        accept: vec![true, false],
        delta: vec![[0, 1], [1, 0]],
    };
    let mod3 = dfa::Dfa {
        states: 3,
        start: 0,
        accept: vec![true, false, false],
        delta: vec![[0, 1], [1, 2], [2, 0]],
    };
    println!("E5b minimal ternary hidden width and gauge quotient");
    audit_dfa_min_width("parity", &parity, &[1, 0], MAX_LEN_DFA);
    audit_dfa_min_width("mod3", &mod3, &[1, 2, 0], MAX_LEN_DFA);
    audit_ones();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn canonical_signature_ignores_coordinate_permutation_and_sign() {
        let a = vec![vec![1, 0, -1], vec![-1, 1, 0]];
        let b = vec![vec![1, -1, 0], vec![-1, 0, 1]];
        assert_eq!(canonical_coords(&a), canonical_coords(&b));
    }

    #[test]
    fn impl_stats_distinguishes_collision_from_split() {
        let hiddens = vec![vec![0, 0], vec![1, 0], vec![1, 0], vec![-1, 0]];
        let states = vec![0, 1, 1, 0];
        let st = impl_stats(&hiddens, &states, 2);
        assert!(st.behavior_determining);
        assert!(!st.exact_quotient);
        assert_eq!(st.hidden_classes, 3);
        assert_eq!(st.quotient_classes, 3);
    }

    #[test]
    fn at_least_two_ones_has_width_one_threshold_implementation() {
        let domain = at_least_two_ones_domain(MAX_LEN_ONES);
        let search = search_min_width(&domain);
        assert_eq!(search.k_sep, 1);
        assert_eq!(search.k_net, Some(1));
        let net = compact_net(domain.inputs[0].len(), &search).expect("compact net");
        for (input, &want) in domain.inputs.iter().zip(&domain.accepts) {
            assert_eq!((net.forward(input).expect("forward")[0] == Trit::Pos), want);
        }
    }
}
