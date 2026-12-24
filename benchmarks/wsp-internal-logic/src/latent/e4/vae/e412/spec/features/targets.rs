//! 任务目标函数：Affine/Quadratic、四个三次单项式变体（`Cubic`/`Cubic013`/`Cubic023`/`Cubic123`）与
//! per-mode 合法输出码集合。三次变体各自使用对应的 `TRIPLE_TERMS[k]` 作为 `y0`，并选取使映射
//! `c -> y(mode)` 为该 mode 上 16 点双射的线性输出位（`Cubic123` 的 `y3` 取 `c0` 以补回 `c3`）。

use super::super::super::super::data::{MODES, OUTPUTS, condition, target, target_codes};
use super::{TRIPLE_TERMS, Task};

fn cubic_term(task: Task) -> Option<usize> {
    match task {
        Task::Cubic => Some(0),
        Task::Cubic013 => Some(1),
        Task::Cubic023 => Some(2),
        Task::Cubic123 => Some(3),
        Task::Affine | Task::Quadratic => None,
    }
}

/// 二次/三次非线性目标。二次目标按 mode 旋转/翻转条件后经三角 XOR 映射；三次变体将 `y0`
/// 取为 `flip` 乘对应三次单项式，`y1..y3` 给出三个可逆线性位，后 3 位保持可见 mode 签名。
pub(crate) fn target_for(task: Task, c_index: usize, mode: usize) -> [f32; OUTPUTS] {
    match task {
        Task::Affine => target(c_index, mode),
        Task::Cubic | Task::Cubic013 | Task::Cubic023 | Task::Cubic123 => {
            let term = cubic_term(task).expect("cubic task");
            let c = condition(c_index);
            let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
            let base = target(c_index, mode);
            let (i, j, k) = TRIPLE_TERMS[term];
            let (a, b, d) = if term == 3 { (1, 2, 0) } else { (1, 2, 3) };
            let mut out = [0.0f32; OUTPUTS];
            out[0] = flip * c[i] * c[j] * c[k];
            out[1] = flip * c[a];
            out[2] = flip * c[b];
            out[3] = flip * c[d];
            out[4..].copy_from_slice(&base[4..]);
            out
        }
        Task::Quadratic => {
            let c = condition(c_index);
            let shift = mode & 3;
            let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
            let mut r = [0.0f32; 4];
            for (i, value) in r.iter_mut().enumerate() {
                *value = c[(i + shift) % 4];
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
        Task::Quadratic | Task::Cubic | Task::Cubic013 | Task::Cubic023 | Task::Cubic123 => (0
            ..MODES)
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
