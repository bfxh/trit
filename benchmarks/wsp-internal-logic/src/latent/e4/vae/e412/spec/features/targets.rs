//! 任务目标函数：Affine/Quadratic、四个三次单项式变体（`Cubic`/`Cubic013`/`Cubic023`/`Cubic123`）、
//! 两个多三次项目标（`MultiCubicA`/`MultiCubicB`）与 per-mode 合法输出码集合。多三次项目标
//! 的两个输出位各取一个三次单项式（共享二次因子），线性输出位补回剩余条件位，使映射为双射。
use super::super::super::super::data::{MODES, OUTPUTS, condition, target, target_codes};
use super::{TRIPLE_TERMS, Task};
fn cubic_term(task: Task) -> Option<usize> {
    match task {
        Task::Cubic => Some(0),
        Task::Cubic013 => Some(1),
        Task::Cubic023 => Some(2),
        Task::Cubic123 => Some(3),
        _ => None,
    }
}
/// 二次/三次/多三次非线性目标；后 3 位保持可见 mode 签名。
pub(crate) fn target_for(task: Task, c_index: usize, mode: usize) -> [f32; OUTPUTS] {
    if task == Task::Affine {
        return target(c_index, mode);
    }
    let c = condition(c_index);
    let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
    let base = target(c_index, mode);
    let mut out = [0.0f32; OUTPUTS];
    out[4..].copy_from_slice(&base[4..]);
    match task {
        Task::Affine => unreachable!(),
        Task::Cubic | Task::Cubic013 | Task::Cubic023 | Task::Cubic123 => {
            let term = cubic_term(task).expect("cubic task");
            let (i, j, k) = TRIPLE_TERMS[term];
            let (a, b, d) = if term == 3 { (1, 2, 0) } else { (1, 2, 3) };
            out[0] = flip * c[i] * c[j] * c[k];
            out[1] = flip * c[a];
            out[2] = flip * c[b];
            out[3] = flip * c[d];
        }
        Task::MultiCubicA | Task::MultiCubicB => {
            let (p, q) = if task == Task::MultiCubicA {
                (c[1] * c[3], c[1])
            } else {
                (c[2] * c[3], c[2])
            };
            out[0] = flip * c[0] * c[1] * c[2];
            out[1] = flip * c[0] * p;
            out[2] = flip * c[0];
            out[3] = flip * q;
        }
        Task::Quadratic => {
            let shift = mode & 3;
            let r: [f32; 4] = core::array::from_fn(|i| c[(i + shift) % 4]);
            out[0] = flip * (-r[0] * r[1]);
            out[1] = flip * (-r[1] * r[2]);
            out[2] = flip * (-r[2] * r[3]);
            out[3] = flip * r[3];
        }
    }
    out
}
pub(crate) fn codes_for(task: Task, c_index: usize) -> Vec<usize> {
    match task {
        Task::Affine => target_codes(c_index),
        _ => (0..MODES)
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
