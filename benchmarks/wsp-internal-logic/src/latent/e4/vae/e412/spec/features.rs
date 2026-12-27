//! E4.12–E4.19 共用任务与特征规格：Affine/Quadratic/Cubic/多三次/四非线性输出目标、Raw/Cycle/Triple、候选单项式与多单项式特征。
use super::super::super::data::BITS;
mod targets;
mod terms;
pub(crate) use targets::*;
pub(crate) use terms::*;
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
    MultiNonlinA,
    MultiNonlinB,
}
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Features {
    Raw,
    Cycle,
    Triple,
    Pair(usize),
    TripleTerm(usize),
    TermPair(usize, usize),
    TermFour(usize, usize, usize, usize),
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
        Task::MultiNonlinA => "nonlin4a",
        Task::MultiNonlinB => "nonlin4b",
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
        Features::TermFour(..) => "four",
        Features::AllTriple => "alltri",
    }
}
pub(crate) fn task_features(task: Task) -> Features {
    match task {
        Task::Quadratic => Features::Cycle,
        _ => Features::Raw,
    }
}
pub(crate) fn feature_dim(features: Features) -> usize {
    match features {
        Features::Raw => BITS,
        Features::Cycle => BITS + CYCLE_PAIRS.len(),
        Features::Triple | Features::Pair(_) | Features::TripleTerm(_) => BITS + 1,
        Features::TermPair(..) => BITS + 2,
        Features::TermFour(..) => BITS + 4,
        Features::AllTriple => BITS + TRIPLE_TERMS.len(),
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
        Features::TermFour(a, b, c2, d) => {
            for t in [a, b, c2, d] {
                out.push(term_value(c, t));
            }
        }
        Features::AllTriple => {
            for (i, j, k) in TRIPLE_TERMS {
                out.push(c[i] * c[j] * c[k]);
            }
        }
    }
    out
}
