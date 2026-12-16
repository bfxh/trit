//! Benchmark schedules for the opt-in mask2 variants.

use super::arith::ARITH_KERNELS;
use super::{Kernel, Plan, SLAB_KERNELS, SLAB_ORDER};

impl Plan<'_> {
    /// 20 warmups per variant, then five interleaved rounds of the original batch timer.
    /// Callback receives (round, position within round, variant, ns/logical MAC).
    pub fn benchmark(
        &self,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_mirrored(false, sample)
    }

    /// The same schedule as `benchmark`, with every round and warmup reversed
    /// when `mirror` is true. A second process runs `mirror=true` so the
    /// unbalanced fifth round is also reversed.
    pub fn benchmark_mirrored(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        let count = self.launches.len();
        self.bench_ordered(
            mirror,
            |round, pos| {
                let base = (round + if round % 2 == 0 { pos } else { count - 1 - pos }) % count;
                if mirror { count - 1 - base } else { base }
            },
            sample,
        )
    }

    /// Five paired rounds in the fixed 2x2 design (KW x split). Use `mirror=true`
    /// in a fresh run for the exactly reversed schedule, including warmup order.
    pub fn benchmark_slabs(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_quad(SLAB_KERNELS, mirror, sample)
    }

    /// Adjacent comparisons Raw4/Union2 and Hot2/Staged2; exactly the same
    /// crossover/host timing protocol as the slab experiment.
    pub fn benchmark_arithmetic(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_quad(ARITH_KERNELS, mirror, sample)
    }

    /// Independent confirmation after screening: two competitors, both orders.
    pub fn benchmark_pair(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        if self.launches.len() != 2 {
            return Err("holdout must contain two kernels".into());
        }
        self.bench_ordered(
            mirror,
            |round, pos| {
                if mirror ^ (round % 2 != 0) {
                    1 - pos
                } else {
                    pos
                }
            },
            sample,
        )
    }

    fn benchmark_quad(
        &self,
        kernels: [Kernel; 4],
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        if !self.launches.iter().map(|p| p.kind).eq(kernels) {
            return Err(
                "paired benchmark requires the four designated kernels in canonical order".into(),
            );
        }
        self.bench_ordered(
            mirror,
            |round, pos| SLAB_ORDER[round % 4][if mirror { 3 - pos } else { pos }],
            sample,
        )
    }
}
