//! 物理轨迹发生器：SIR 离散保守系统、有理旋转振子、Lorenz-63 混沌 ODE。
//!
//! 所有数据都由固定种子 / 固定初值生成，按**轨迹**切分 train/val/test；
//! 归一化统计只拟合 train，避免把 test 信息带进模型。

use crate::dynamics::{simulate_duffing, simulate_lorenz, simulate_oscillator, simulate_sir};

/// 轨迹系统。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum System {
    /// 归一化 SIR 离散传播（`S+I+R=1` 精确守恒）。
    Sir,
    /// 有理旋转振子：`x'=3/5·x-4/5·y, y'=4/5·x+3/5·y`（`x²+y²=1` 精确守恒）。
    Oscillator,
    /// Lorenz-63，RK4，混沌无非平凡多项式守恒量。
    Lorenz,
    /// 无强迫阻尼 Duffing 振子：x'' + 0.2 x' + x + x³ = 0，非线性耗散系统。
    Duffing,
}

impl System {
    /// 状态维数。
    #[must_use]
    pub fn dim(self) -> usize {
        match self {
            Self::Sir | Self::Lorenz => 3,
            Self::Oscillator | Self::Duffing => 2,
        }
    }

    /// 名称（CLI 输出用）。
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Sir => "sir",
            Self::Oscillator => "oscillator",
            Self::Lorenz => "lorenz",
            Self::Duffing => "duffing",
        }
    }

    /// 解析 CLI 名称。
    #[must_use]
    pub fn parse(name: &str) -> Option<Self> {
        match name {
            "sir" => Some(Self::Sir),
            "oscillator" | "osc" => Some(Self::Oscillator),
            "lorenz" => Some(Self::Lorenz),
            "duffing" | "duff" => Some(Self::Duffing),
            _ => None,
        }
    }
}

/// 单条状态转移样本；同时保留原始物理量与 train 归一化后的值。
#[derive(Clone, Debug)]
pub struct Sample {
    /// `t` 时刻原始状态。
    pub x: Vec<f64>,
    /// `t-1` 时刻原始状态（线性外推基线用）。
    pub prev: Vec<f64>,
    /// `t+1` 时刻原始状态（预测目标）。
    pub y: Vec<f64>,
    /// 归一化后的 `x`。
    pub x_norm: Vec<f64>,
    /// 归一化后的 `prev`。
    pub prev_norm: Vec<f64>,
    /// 归一化后的 `y`。
    pub y_norm: Vec<f64>,
    /// 所属轨迹编号（对应 unified-world-audit 里的“视频”分组）。
    pub group: usize,
}

/// 按轨迹切分的数据集。
#[derive(Clone, Debug)]
pub struct Dataset {
    /// 系统类型。
    pub system: System,
    /// 维度。
    pub dim: usize,
    /// train 状态均值（归一化用）。
    pub mean: Vec<f64>,
    /// train 状态标准差（归一化用）。
    pub std: Vec<f64>,
    /// 训练集。
    pub train: Vec<Sample>,
    /// 验证集。
    pub val: Vec<Sample>,
    /// 测试集。
    pub test: Vec<Sample>,
}

/// 每个系统的轨迹数：12 train / 4 val / 4 test。
pub const TRAIN_TRAJ: usize = 12;
/// 验证轨迹数。
pub const VAL_TRAJ: usize = 4;
/// 测试轨迹数。
pub const TEST_TRAJ: usize = 4;
/// 每条轨迹状态数（含初态）。
pub const STEPS: usize = 64;

/// SIR 初值（整数千分比 `(S,I,R)`）；f64 数据与精确有理数验算共用同一组初值。
#[must_use]
pub fn sir_initial(k: usize) -> (i64, i64, i64) {
    let s = 600 + ((k * 37) % 250) as i64;
    let i = 50 + ((k * 23) % 90) as i64;
    (s, i, 1000 - s - i)
}

/// 有理旋转振子初值 `(p, q)`，对应 `t=p/q` 的单位圆参数点
/// `x=(1-t²)/(1+t²), y=2t/(1+t²)`。
#[must_use]
pub fn oscillator_param(k: usize) -> (i64, i64) {
    let p = (k as i64) - 9; // -9..10
    let q = 12i64;
    (p, q)
}

/// 生成指定系统的完整数据集（归一化只拟合 train）。
#[must_use]
pub fn build_dataset(system: System) -> Dataset {
    let total = TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ;
    let trajectories = generate_trajectories(system, total);
    let dim = system.dim();
    let mut sum = vec![0.0; dim];
    let mut sq = vec![0.0; dim];
    let mut count = 0usize;
    // 只统计训练样本实际用到的 x（t = 1..len-1），保证 train x_norm 均值严格为 0。
    for traj in trajectories.iter().take(TRAIN_TRAJ) {
        for state in &traj[1..traj.len() - 1] {
            count += 1;
            for d in 0..dim {
                sum[d] += state[d];
                sq[d] += state[d] * state[d];
            }
        }
    }
    let mean: Vec<f64> = sum.iter().map(|&v| v / count as f64).collect();
    let std: Vec<f64> = sq
        .iter()
        .enumerate()
        .map(|(d, &v)| {
            let var = (v / count as f64 - mean[d] * mean[d]).max(0.0);
            var.sqrt().max(1e-6)
        })
        .collect();
    let mut train = Vec::new();
    let mut val = Vec::new();
    let mut test = Vec::new();
    for (group, traj) in trajectories.iter().enumerate() {
        let split = if group < TRAIN_TRAJ {
            &mut train
        } else if group < TRAIN_TRAJ + VAL_TRAJ {
            &mut val
        } else {
            &mut test
        };
        for t in 1..traj.len() - 1 {
            let x = traj[t].clone();
            let prev = traj[t - 1].clone();
            let y = traj[t + 1].clone();
            let x_norm = normalize(&x, &mean, &std);
            let prev_norm = normalize(&prev, &mean, &std);
            let y_norm = normalize(&y, &mean, &std);
            split.push(Sample {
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
    Dataset {
        system,
        dim,
        mean,
        std,
        train,
        val,
        test,
    }
}

pub(crate) fn normalize(x: &[f64], mean: &[f64], std: &[f64]) -> Vec<f64> {
    x.iter()
        .enumerate()
        .map(|(d, &v)| (v - mean[d]) / std[d])
        .collect()
}

fn generate_trajectories(system: System, total: usize) -> Vec<Vec<Vec<f64>>> {
    (0..total)
        .map(|k| match system {
            System::Sir => simulate_sir(k),
            System::Oscillator => simulate_oscillator(k),
            System::Lorenz => simulate_lorenz(k),
            System::Duffing => simulate_duffing(k),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sir_trajectory_conserves_sum_and_is_positive() {
        for k in 0..(TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ) {
            for state in simulate_sir(k) {
                assert!((state[0] + state[1] + state[2] - 1.0).abs() < 1e-12);
                assert!(state.iter().all(|&v| (-1e-15..=1.0 + 1e-12).contains(&v)));
            }
        }
    }

    #[test]
    fn oscillator_stays_on_unit_circle() {
        for k in 0..(TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ) {
            for state in simulate_oscillator(k) {
                let q = state[0] * state[0] + state[1] * state[1];
                assert!((q - 1.0).abs() < 1e-12, "q={q}");
            }
        }
    }

    #[test]
    fn split_is_by_trajectory_and_normalization_fits_train_only() {
        let sir = build_dataset(System::Sir);
        let train_groups: std::collections::BTreeSet<_> =
            sir.train.iter().map(|s| s.group).collect();
        let val_groups: std::collections::BTreeSet<_> = sir.val.iter().map(|s| s.group).collect();
        let test_groups: std::collections::BTreeSet<_> = sir.test.iter().map(|s| s.group).collect();
        assert!(train_groups.is_disjoint(&val_groups));
        assert!(train_groups.is_disjoint(&test_groups));
        assert!(val_groups.is_disjoint(&test_groups));
        assert_eq!(train_groups.len(), TRAIN_TRAJ);
        assert_eq!(val_groups.len(), VAL_TRAJ);
        assert_eq!(test_groups.len(), TEST_TRAJ);
        // train 归一化后均值应接近 0。
        for d in 0..sir.dim {
            let m: f64 =
                sir.train.iter().map(|s| s.x_norm[d]).sum::<f64>() / sir.train.len() as f64;
            assert!(m.abs() < 1e-6, "dim {d} mean {m}");
        }
    }

    #[test]
    fn lorenz_is_deterministic_for_same_seed() {
        let a = simulate_lorenz(3);
        let b = simulate_lorenz(3);
        assert_eq!(a, b);
        assert!(a.iter().flatten().all(|v| v.is_finite()));
    }
}
