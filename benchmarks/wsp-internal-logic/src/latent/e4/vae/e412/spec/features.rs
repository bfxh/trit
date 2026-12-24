//! E4.12–E4.18 共用任务与特征规格：Affine/Quadratic/Cubic/多三次项目标、Raw/Cycle/Triple、候选单项式与两单项式特征。
use super::super::super::data::BITS;
mod targets;
pub(crate) use targets::*;
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Task {
    Affine,
    Quadratic,
    Cubic,
    Cubic013,
    Cubic023,
    Cubic123,
    MultiCubicA,
    MultiCubicB,
}
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Features {
    Raw,
    Cycle,
    Triple,
    Pair(usize),
    TripleTerm(usize),
    TermPair(usize, usize),
    AllTriple,
}
pub(crate) fn task_tag(task: Task) -> &'static str {
    match task {
        Task::Affine => "affine",
        Task::Quadratic => "quad",
        Task::Cubic => "cubic",
        Task::Cubic013 => "cubic013",
        Task::Cubic023 => "cubic023",
        Task::Cubic123 => "cubic123",
        Task::MultiCubicA => "cubic2a",
        Task::MultiCubicB => "cubic2b",
    }
}
pub(crate) fn feature_tag(features: Features) -> &'static str {
    match features {
        Features::Raw => "raw",
        Features::Cycle => "cycle",
        Features::Triple => "tri",
        Features::Pair(i) => PAIR_TAGS[i],
        Features::TripleTerm(i) => TRIPLE_TAGS[i],
        Features::TermPair(..) => "two",
        Features::AllTriple => "alltri",
    }
}
pub(crate) fn task_features(task: Task) -> Features {
    match task {
        Task::Quadratic => Features::Cycle,
        _ => Features::Raw,
    }
}
const CYCLE_PAIRS: [(usize, usize); 4] = [(0, 1), (1, 2), (2, 3), (3, 0)];
/// 6 个二次单项式 `c_i c_j`（i<j）。
pub(crate) const PAIR_TERMS: [(usize, usize); 6] = [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)];
/// 4 个三次单项式 `c_i c_j c_k`（i<j<k）；索引 0 即 E4.13 的 `c0c1c2`。
pub(crate) const TRIPLE_TERMS: [(usize, usize, usize); 4] =
    [(0, 1, 2), (0, 1, 3), (0, 2, 3), (1, 2, 3)];
const PAIR_TAGS: [&str; 6] = ["p01", "p02", "p03", "p12", "p13", "p23"];
const TRIPLE_TAGS: [&str; 4] = ["tri012", "tri013", "tri023", "tri123"];
pub(crate) fn feature_dim(features: Features) -> usize {
    match features {
        Features::Raw => BITS,
        Features::Cycle => BITS + CYCLE_PAIRS.len(),
        Features::Triple | Features::Pair(_) | Features::TripleTerm(_) => BITS + 1,
        Features::TermPair(..) => BITS + 2,
        Features::AllTriple => BITS + TRIPLE_TERMS.len(),
    }
}
fn term_value(c: &[f32], term: usize) -> f32 {
    if term < PAIR_TERMS.len() {
        let (i, j) = PAIR_TERMS[term];
        c[i] * c[j]
    } else {
        let (i, j, k) = TRIPLE_TERMS[term - PAIR_TERMS.len()];
        c[i] * c[j] * c[k]
    }
}
pub(crate) fn feature_vec(c: &[f32], features: Features) -> Vec<f32> {
    let mut out = c.to_vec();
    match features {
        Features::Raw => {}
        Features::Cycle => {
            for (i, j) in CYCLE_PAIRS {
                out.push(c[i] * c[j]);
            }
        }
        Features::Triple => out.push(term_value(c, PAIR_TERMS.len())),
        Features::Pair(t) => out.push(term_value(c, t)),
        Features::TripleTerm(t) => out.push(term_value(c, PAIR_TERMS.len() + t)),
        Features::TermPair(a, b) => {
            out.push(term_value(c, a));
            out.push(term_value(c, b));
        }
        Features::AllTriple => {
            for (i, j, k) in TRIPLE_TERMS {
                out.push(c[i] * c[j] * c[k]);
            }
        }
    }
    out
}
