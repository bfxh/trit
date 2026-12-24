//! 多三次/四非线性输出目标的前四位填充（E4.18/E4.19）。
//! MultiNonlinA：`[c0c1, c1c2, c0c1c2, c0c2c3]`；
//! MultiNonlinB：`[c0c2, c1c3, c0c1c3, c0c2c3]`；均在前加 `flip=±1`，对 16 条件为双射。
use super::super::Task;

pub(super) fn fill(task: Task, c: &[f32], flip: f32, out: &mut [f32]) {
    match task {
        Task::MultiCubicA => {
            out[0] = flip * c[0] * c[1] * c[2];
            out[1] = flip * c[0] * c[1] * c[3];
            out[2] = flip * c[0];
            out[3] = flip * c[1];
        }
        Task::MultiCubicB => {
            out[0] = flip * c[0] * c[1] * c[2];
            out[1] = flip * c[0] * c[2] * c[3];
            out[2] = flip * c[0];
            out[3] = flip * c[2];
        }
        Task::MultiNonlinA => {
            out[0] = flip * c[0] * c[1];
            out[1] = flip * c[1] * c[2];
            out[2] = flip * c[0] * c[1] * c[2];
            out[3] = flip * c[0] * c[2] * c[3];
        }
        Task::MultiNonlinB => {
            out[0] = flip * c[0] * c[2];
            out[1] = flip * c[1] * c[3];
            out[2] = flip * c[0] * c[1] * c[3];
            out[3] = flip * c[0] * c[2] * c[3];
        }
        _ => panic!("not a multi-output nonlinear task"),
    }
}
