//! E5：隐藏状态的商空间审计。
//!
//! 对同一层的隐藏向量分类，再按“未来行为等价类”（bounding DFA 的 Myhill–Nerode
//! 剩余语言，或加法器的进位状态）细分成交叠块，量化隐藏类相对行为状态的冲突与
//! 过细化（装饰状态）。只使用 `pre_activations` 与现有夹具。

use std::collections::{HashMap, HashSet};

use trit_wspace::Trit;
use trit_wspace::net::Net;

use crate::{addition, cases, compile, dfa, word};

struct LayerStats {
    width: usize,
    hidden_classes: usize,
    quotient_classes: usize,
    collision_classes: usize,
    conflict_pairs: usize,
    hidden_pairs: usize,
    split_states: usize,
    max_variants: usize,
}

fn audit_layer(hiddens: &[Vec<i8>], semantic: &[usize], ref_states: usize) -> LayerStats {
    assert_eq!(hiddens.len(), semantic.len());
    let width = hiddens.first().map_or(0, Vec::len);
    let mut by_hidden: HashMap<Vec<i8>, HashMap<usize, usize>> = HashMap::new();
    for (h, &s) in hiddens.iter().zip(semantic) {
        *by_hidden
            .entry(h.clone())
            .or_default()
            .entry(s)
            .or_insert(0) += 1;
    }
    let mut classes_per_state: Vec<HashSet<usize>> = vec![HashSet::new(); ref_states];
    let mut quotient_classes = 0usize;
    let mut collision_classes = 0usize;
    let mut conflict_pairs = 0usize;
    let mut hidden_pairs = 0usize;
    for (class_id, states) in by_hidden.values().enumerate() {
        let total: usize = states.values().sum();
        let pairs = total * total.saturating_sub(1) / 2;
        hidden_pairs += pairs;
        let same: usize = states
            .values()
            .map(|&count| count * count.saturating_sub(1) / 2)
            .sum();
        conflict_pairs += pairs - same;
        quotient_classes += states.len();
        if states.len() > 1 {
            collision_classes += 1;
        }
        for &state in states.keys() {
            if state < classes_per_state.len() {
                classes_per_state[state].insert(class_id);
            }
        }
    }
    let split_states = classes_per_state.iter().filter(|s| s.len() > 1).count();
    let max_variants = classes_per_state
        .iter()
        .map(HashSet::len)
        .max()
        .unwrap_or(0);
    LayerStats {
        width,
        hidden_classes: by_hidden.len(),
        quotient_classes,
        collision_classes,
        conflict_pairs,
        hidden_pairs,
        split_states,
        max_variants,
    }
}

fn audit_net(
    name: &str,
    net: &Net,
    inputs: &[Vec<Trit>],
    semantic: &[usize],
    ref_states: usize,
    hidden_layers: &[usize],
) {
    let pre_all: Vec<Vec<Vec<i32>>> = inputs
        .iter()
        .map(|input| net.pre_activations(input).expect("valid input"))
        .collect();
    for &layer in hidden_layers {
        let hiddens: Vec<Vec<i8>> = pre_all
            .iter()
            .map(|pre| {
                pre[layer]
                    .iter()
                    .map(|v| Trit::sign_of(*v).to_i8())
                    .collect()
            })
            .collect();
        let st = audit_layer(&hiddens, semantic, ref_states);
        println!(
            "  E5 {name} layer={layer} width={} hidden_classes={} ref_states={ref_states} quotient_classes={} collisions={} conflict_pairs={} hidden_pairs={} split_states={} max_variants={}",
            st.width,
            st.hidden_classes,
            st.quotient_classes,
            st.collision_classes,
            st.conflict_pairs,
            st.hidden_pairs,
            st.split_states,
            st.max_variants
        );
    }
}

fn dfa_semantics(program: &dfa::Dfa, max_len: usize) -> (dfa::Dfa, Vec<usize>) {
    let words = word::all_words(max_len);
    let min = program.minimize();
    let states = words
        .iter()
        .map(|w| {
            let bits: Vec<bool> = w.iter().map(|t| *t == Trit::Pos).collect();
            min.state_of(&bits)
        })
        .collect();
    (min, states)
}

fn audit_dfa(name: &str, program: &dfa::Dfa, max_len: usize) {
    let net = compile::compile(program, max_len).expect("compile dfa");
    let words = word::all_words(max_len);
    let inputs: Vec<Vec<Trit>> = words.iter().map(|w| compile::encode3(w, max_len)).collect();
    let (min, semantic) = dfa_semantics(program, max_len);
    let used: HashSet<usize> = semantic.iter().copied().collect();
    let hidden_layers: Vec<usize> = (0..net.layers().len() - 1).collect();
    println!(
        "E5 {name} max_len={max_len} words={} min_dfa_states={} used_ref_states={} hidden_layers={}",
        words.len(),
        min.states,
        used.len(),
        hidden_layers.len()
    );
    audit_net(name, &net, &inputs, &semantic, min.states, &hidden_layers);
}

fn audit_at_least_two_ones() {
    let case = cases::at_least_two_ones();
    let words = word::all_words(case.max_len);
    let inputs: Vec<Vec<Trit>> = words
        .iter()
        .map(|w| word::encode(w, case.max_len))
        .collect();
    let min = dfa::Dfa {
        states: 3,
        start: 0,
        accept: vec![false, false, true],
        delta: vec![[0, 1], [1, 2], [2, 2]],
    };
    let semantic: Vec<usize> = words
        .iter()
        .map(|w| {
            let bits: Vec<bool> = w.iter().map(|t| *t == Trit::Pos).collect();
            min.state_of(&bits)
        })
        .collect();
    let used: HashSet<usize> = semantic.iter().copied().collect();
    println!(
        "E5 at_least_two_ones max_len={} words={} min_dfa_states={} used_ref_states={} hidden_layers=1",
        case.max_len,
        words.len(),
        min.states,
        used.len()
    );
    audit_net(
        "at_least_two_ones",
        &case.net,
        &inputs,
        &semantic,
        min.states,
        &[0],
    );
}

fn audit_addition() {
    let net = addition::build();
    let domain = addition::carry_domain();
    let inputs: Vec<Vec<Trit>> = domain
        .iter()
        .map(|&(a, b)| addition::encode(a, b).to_vec())
        .collect();
    let semantic: Vec<usize> = domain
        .iter()
        .map(|&(a, b)| {
            let input = addition::encode(a, b);
            let carries = addition::read_carries(&net, &input);
            carries
                .iter()
                .fold(0usize, |acc, t| (acc << 1) | usize::from(*t == Trit::Pos))
        })
        .collect();
    let used: HashSet<usize> = semantic.iter().copied().collect();
    let hidden_layers: Vec<usize> = (0..net.layers().len() - 1).collect();
    println!(
        "E5 addition D_carry pairs={} carry_ref_states={} used_ref_states={} hidden_layers={}",
        domain.len(),
        8,
        used.len(),
        hidden_layers.len()
    );
    audit_net("addition", &net, &inputs, &semantic, 8, &hidden_layers);
}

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
    println!("E5 hidden-state quotient audit");
    audit_dfa("parity", &parity, 4);
    audit_dfa("mod3", &mod3, 4);
    audit_at_least_two_ones();
    audit_addition();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn audit_counts_collisions_and_splits() {
        let hiddens = vec![vec![0, 0], vec![0, 0], vec![1, 0], vec![1, 0], vec![2, 0]];
        let semantic = vec![0, 1, 0, 0, 0];
        let st = audit_layer(&hiddens, &semantic, 2);
        assert_eq!(st.width, 2);
        assert_eq!(st.hidden_classes, 3);
        assert_eq!(st.quotient_classes, 4);
        assert_eq!(st.collision_classes, 1);
        assert_eq!(st.conflict_pairs, 1);
        assert_eq!(st.hidden_pairs, 2);
        assert_eq!(st.split_states, 1);
        assert_eq!(st.max_variants, 3);
    }

    #[test]
    fn two_state_minimal_dfa_is_preserved_on_bounded_language() {
        let parity = dfa::Dfa {
            states: 2,
            start: 0,
            accept: vec![true, false],
            delta: vec![[0, 1], [1, 0]],
        };
        let (min, states) = dfa_semantics(&parity, 3);
        let used: HashSet<usize> = states.into_iter().collect();
        assert!(used.len() <= min.states && min.states >= 2);
    }
}
