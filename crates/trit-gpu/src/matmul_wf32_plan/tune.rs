//! 缓存由 Wf32Gpu 持有；不同设备、逻辑队列间不共享测量结果。
use super::{Wf32Kernel, Wf32Plan};
use std::{collections::HashMap, sync::RwLock};

#[derive(Default)]
pub(crate) struct Tuning(RwLock<HashMap<(usize, usize, usize), Wf32Kernel>>);

pub(super) fn median(samples: &mut [f64]) -> f64 {
    samples.sort_unstable_by(f64::total_cmp);
    (samples[(samples.len() - 1) / 2] + samples[samples.len() / 2]) * 0.5
}

pub(super) fn agrees(a: &[f32], b: &[f32]) -> bool {
    a.len() == b.len()
        && a.iter().zip(b).all(|(&x, &y)| {
            x.is_finite() && y.is_finite() && (x - y).abs() <= 1e-4 * (1.0 + x.abs())
        })
}

impl Wf32Plan<'_> {
    fn cached(&self) -> Option<Wf32Kernel> {
        self.gpu
            .tuning
            .0
            .read()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .get(&self.shape())
            .copied()
    }
    /// 显式指定优先，未校准时按形状选择。
    pub fn kernel_for(&self, kernel: Option<Wf32Kernel>) -> Wf32Kernel {
        kernel
            .or_else(|| self.cached())
            .unwrap_or_else(|| Wf32Kernel::pick(self.m, self.n))
    }

    /// 用当前权重和激活预热、校验、轮换测量。按设备实例和形状缓存，
    /// 同形状请选有代表性的稀疏度校准。执行会覆盖 out 和 staging。
    pub fn autotune(&self, reps: usize) -> Wf32Kernel {
        if let Some(k) = self.cached() {
            return k;
        }
        use Wf32Kernel::*;
        let limit = self
            .gpu
            .device
            .limits()
            .max_compute_workgroups_per_dimension;
        let supported = |&k: &Wf32Kernel| {
            let (x, y, z) = self.grid(k);
            x.max(y).max(z) <= limit
        };
        let mut kernels = [Scalar, Reg4, Tiled, Sparse].into_iter().filter(supported);
        let baseline = kernels.next().expect("WF32 shape exceeds dispatch limits");
        let reference = self.run(Some(baseline));
        let mut candidates = vec![(baseline, Vec::new())];
        for k in kernels {
            if agrees(&reference, &self.run(Some(k))) {
                candidates.push((k, Vec::new()));
            }
        }
        let count = candidates.len();
        for round in 0..reps.max(1) {
            for offset in 0..count {
                let (kernel, times) = &mut candidates[(round + offset) % count];
                times.push(self.run_timed(Some(*kernel)).1.compute_ms);
            }
        }
        let (_, best) = candidates
            .into_iter()
            .map(|(k, mut v)| (median(&mut v), k))
            .min_by(|a, b| a.0.total_cmp(&b.0))
            .unwrap();
        *self
            .gpu
            .tuning
            .0
            .write()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .entry(self.shape())
            .or_insert(best)
    }
}
