use super::{
    Wf32Kernel, Wf32Plan, ms,
    tune::{agrees, median},
};
use crate::matmul_wf32::Wf32Gpu;
use std::{hint::black_box, time::Instant};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Backend {
    Cpu,
    Gpu,
}

enum Route<'g> {
    Cpu(Vec<u32>, Vec<u32>),
    Gpu(Box<Wf32Plan<'g>>),
}

/// 固定权重，主机输入与输出。只保留胜出后端的权重，设备内串联请用 Wf32Plan。
pub struct AdaptivePlan<'g> {
    route: Route<'g>,
    shape: (usize, usize, usize),
    kernel: Wf32Kernel,
    times: (f64, f64),
}
impl AdaptivePlan<'_> {
    pub fn backend(&self) -> Backend {
        match self.route {
            Route::Cpu(..) => Backend::Cpu,
            Route::Gpu(_) => Backend::Gpu,
        }
    }
    /// CPU、GPU（包含上传与回读）的中位毫秒数。
    pub fn medians_ms(&self) -> (f64, f64) {
        self.times
    }
    pub fn gpu_kernel(&self) -> Wf32Kernel {
        self.kernel
    }
    pub fn run(&mut self, b: &[f32]) -> Vec<f32> {
        let (_, n, k) = self.shape;
        assert_eq!(b.len(), n * k.div_ceil(32) * 32);
        match &self.route {
            Route::Gpu(plan) => {
                plan.set_activations(b);
                plan.run(Some(self.kernel))
            }
            Route::Cpu(pos, neg) => cpu(self.shape, pos, neg, b),
        }
    }
}
impl Wf32Gpu {
    /// 准备阶段用代表性样本校准一次；要求合法双轨权重和有限激活。
    /// CPU 按完整矩阵计时，适用于需要重复调用、能摊销校准开销的场景。
    pub fn adaptive_plan(
        &self,
        shape: (usize, usize, usize),
        pos: &[u32],
        neg: &[u32],
        b: &[f32],
        reps: usize,
    ) -> AdaptivePlan<'_> {
        let (m, n, k) = shape;
        let plan = self.plan(m, n, k, pos, neg, b);
        let kernel = plan.autotune(reps);
        let host = || cpu(shape, pos, neg, b);
        let device = || {
            plan.set_activations(b);
            plan.run(Some(kernel))
        };
        let valid = agrees(&host(), &device());
        let mut tc = Vec::new();
        let mut tg = Vec::new();
        let sample = |run: &dyn Fn() -> Vec<f32>| {
            let start = Instant::now();
            let result = black_box(run());
            let elapsed = ms(start.elapsed());
            drop(result);
            elapsed
        };
        for i in 0..reps.max(1) {
            if i % 2 == 0 {
                tc.push(sample(&host));
                tg.push(sample(&device));
            } else {
                tg.push(sample(&device));
                tc.push(sample(&host));
            }
        }
        let times = (median(&mut tc), median(&mut tg));
        let route = if valid && times.1 < times.0 {
            Route::Gpu(Box::new(plan))
        } else {
            Route::Cpu(pos.to_vec(), neg.to_vec())
        };
        AdaptivePlan {
            shape,
            route,
            kernel,
            times,
        }
    }
}
fn cpu((m, n, k): (usize, usize, usize), pos: &[u32], neg: &[u32], b: &[f32]) -> Vec<f32> {
    let words = k.div_ceil(32);
    let mut out = vec![0.0; m * n];
    for r in 0..m {
        for c in 0..n {
            let mut s = 0.0;
            for w in 0..words {
                let mut bits = pos[r * words + w] | neg[r * words + w];
                while bits != 0 {
                    let bit = bits.trailing_zeros() as usize;
                    let j = w * 32 + bit;
                    if j >= k {
                        break;
                    }
                    let x = b[c * words * 32 + j];
                    s += if pos[r * words + w] & (1 << bit) != 0 {
                        x
                    } else {
                        -x
                    };
                    bits &= bits - 1;
                }
            }
            out[r * n + c] = s;
        }
    }
    out
}
