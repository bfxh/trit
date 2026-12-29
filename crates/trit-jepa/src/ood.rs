//! 分布外（OOD）测试集：train/val 与归一化统计保持分布内，只替换 test。

use crate::dynamics::{
    simulate_duffing_from, simulate_lorenz_from, simulate_oscillator_from, simulate_sir_from,
};
use crate::model::SplitMix;
use crate::sim::{Dataset, Sample, System, TEST_TRAJ, build_dataset, normalize};

/// 构造某个系统的分布外（OOD）测试集：
/// train/val 与 mean/std 沿用分布内数据，`test` 换成 OOD 初值的 4 条轨迹。
///
/// OOD 初值定义：
/// - SIR：初始感染比例 25%–40%（训练分布约 5%–14%），仍满足 `S+I+R=1`；
/// - 振子：初始相位参数 `t=p/q` 取分布外值（p=-36/-30/24/36，q=12）；
/// - Lorenz：x,y∈[-25,25]、z∈[10,55]（训练 x,y∈[-8,8]、z∈[8,32]）。
#[must_use]
pub fn build_ood_dataset(system: System) -> Dataset {
    let mut base = build_dataset(system);
    let mean = base.mean.clone();
    let std = base.std.clone();
    let trajectories = generate_ood_trajectories(system);
    let mut test = Vec::new();
    for (gi, traj) in trajectories.iter().enumerate() {
        let group = 10_000 + gi;
        for t in 1..traj.len() - 1 {
            let x = traj[t].clone();
            let prev = traj[t - 1].clone();
            let y = traj[t + 1].clone();
            let x_norm = normalize(&x, &mean, &std);
            let prev_norm = normalize(&prev, &mean, &std);
            let y_norm = normalize(&y, &mean, &std);
            test.push(Sample {
                x,
                prev,
                y,
                x_norm,
                prev_norm,
                y_norm,
                group,
            });
        }
    }
    base.test = test;
    base
}

fn generate_ood_trajectories(system: System) -> Vec<Vec<Vec<f64>>> {
    (0..TEST_TRAJ)
        .map(|k| match system {
            System::Sir => {
                let (sn, inn) = [(350, 300), (300, 400), (450, 250), (250, 350)][k];
                simulate_sir_from(sn, inn, 1000 - sn - inn)
            }
            System::Oscillator => {
                let p = [-36, -30, 24, 36][k];
                simulate_oscillator_from(p, 12)
            }
            System::Lorenz => simulate_lorenz_ood(k),
            System::Duffing => {
                let state = [[-3.2, 2.4], [2.8, -2.6], [-2.4, -3.0], [3.1, 1.8]][k];
                simulate_duffing_from(state)
            }
        })
        .collect()
}

fn simulate_lorenz_ood(k: usize) -> Vec<Vec<f64>> {
    let mut rng =
        SplitMix::new(0xD1B5_4A32_D192_ED03 ^ (k as u64 + 1).wrapping_mul(0x94D0_49BB_1331_11EB));
    let state = [
        -25.0 + 50.0 * f64::from(rng.unit_f32()),
        -25.0 + 50.0 * f64::from(rng.unit_f32()),
        10.0 + 45.0 * f64::from(rng.unit_f32()),
    ];
    simulate_lorenz_from(state)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::sim::{STEPS, build_dataset};

    #[test]
    fn ood_dataset_keeps_train_stats_and_has_four_new_groups() {
        for system in [
            System::Sir,
            System::Oscillator,
            System::Lorenz,
            System::Duffing,
        ] {
            let id = build_dataset(system);
            let ood = build_ood_dataset(system);
            assert_eq!(ood.train.len(), id.train.len());
            assert_eq!(ood.val.len(), id.val.len());
            assert_eq!(ood.test.len(), TEST_TRAJ * (STEPS - 2));
            assert_eq!(ood.mean, id.mean);
            assert_eq!(ood.std, id.std);
            let groups: std::collections::BTreeSet<_> = ood.test.iter().map(|s| s.group).collect();
            assert_eq!(groups.len(), TEST_TRAJ);
            assert!(groups.iter().all(|&g| g >= 10_000));
            assert!(
                ood.test
                    .iter()
                    .all(|s| s.x_norm.iter().all(|v| v.is_finite()))
            );
        }
        let ood_sir = build_ood_dataset(System::Sir);
        assert!(ood_sir.test.iter().take(5).all(|s| s.x[1] > 0.2));
    }
}
