//! E4.12/E4.13/E4.14 共用任务与特征规格：Affine/Quadratic/Cubic 目标、Raw/Cycle/Triple 与候选单项式特征。

use super::super::super::data::{BITS, MODES, OUTPUTS, condition, target, target_codes};

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Task {
    Affine,
    Quadratic,
    Cubic,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Features {
    Raw,
    Cycle,
    Triple,
    Pair(usize),
    TripleTerm(usize),
    AllTriple,
}

pub(crate) fn task_tag(task: Task) -> &'static str {
    match task {
        Task::Affine => "affine",
        Task::Quadratic => "quad",
        Task::Cubic => "cubic",
    }
}

pub(crate) fn feature_tag(features: Features) -> &'static str {
    match features {
        Features::Raw => "raw",
        Features::Cycle => "cycle",
        Features::Triple => "tri",
        Features::Pair(i) => PAIR_TAGS[i],
        Features::TripleTerm(i) => TRIPLE_TAGS[i],
        Features::AllTriple => "alltri",
    }
}

pub(crate) fn task_features(task: Task) -> Features {
    match task {
        Task::Affine => Features::Raw,
        Task::Quadratic => Features::Cycle,
        Task::Cubic => Features::Raw,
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
        Features::Triple => {
            let (i, j, k) = TRIPLE_TERMS[0];
            out.push(c[i] * c[j] * c[k]);
        }
        Features::Pair(t) => {
            let (i, j) = PAIR_TERMS[t];
            out.push(c[i] * c[j]);
        }
        Features::TripleTerm(t) => {
            let (i, j, k) = TRIPLE_TERMS[t];
            out.push(c[i] * c[j] * c[k]);
        }
        Features::AllTriple => {
            for (i, j, k) in TRIPLE_TERMS {
                out.push(c[i] * c[j] * c[k]);
            }
        }
    }
    out
}

/// 二次/三次非线性目标：二次目标按 mode 旋转/翻转条件后经三角 XOR 映射；三次目标仅按
/// `mode & 4` 翻转符号，以 `c0c1c2` 为唯一立方项（`flip*c0c1c2, flip*c1, flip*c2, flip*c3`）。
/// 每 mode 上都是双射，非线性项不在 raw 仿射张成内，最后 3 位仍为可见 mode 签名。
pub(crate) fn target_for(task: Task, c_index: usize, mode: usize) -> [f32; OUTPUTS] {
    match task {
        Task::Affine => target(c_index, mode),
        Task::Cubic => {
            let c = condition(c_index);
            let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
            let base = target(c_index, mode);
            let mut out = [0.0f32; OUTPUTS];
            out[0] = flip * c[0] * c[1] * c[2];
            out[1] = flip * c[1];
            out[2] = flip * c[2];
            out[3] = flip * c[3];
            out[4..].copy_from_slice(&base[4..]);
            out
        }
        Task::Quadratic => {
            let c = condition(c_index);
            let shift = mode & 3;
            let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
            let mut r = [0.0f32; BITS];
            for (i, value) in r.iter_mut().enumerate() {
                *value = c[(i + shift) % BITS];
            }
            let base = target(c_index, mode);
            let mut out = [0.0f32; OUTPUTS];
            out[0] = flip * (-r[0] * r[1]);
            out[1] = flip * (-r[1] * r[2]);
            out[2] = flip * (-r[2] * r[3]);
            out[3] = flip * r[3];
            out[4..].copy_from_slice(&base[4..]);
            out
        }
    }
}

pub(crate) fn codes_for(task: Task, c_index: usize) -> Vec<usize> {
    match task {
        Task::Affine => target_codes(c_index),
        Task::Quadratic | Task::Cubic => (0..MODES)
            .map(|m| {
                let y = target_for(task, c_index, m);
                let mut code = 0usize;
                for (k, value) in y.iter().enumerate() {
                    if *value > 0.0 {
                        code |= 1 << k;
                    }
                }
                code
            })
            .collect(),
    }
}
