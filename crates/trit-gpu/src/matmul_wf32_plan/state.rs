//! 把设备状态策略接到真实 `Wf32Plan` 校准：先查 `TuneCache`，未命中再按状态候选序实测。
//!
//! 与旧 `Wf32Plan::autotune` 的区别：缓存键含设备状态指纹（显存压力/队列深度/上传带宽桶/
//! 训练标志），候选顺序由 `decide` 决定，结果带 `reason` 与实测 `median_ms` 写回缓存。

use super::tune::{agrees, median};
use super::{Wf32Kernel, Wf32Plan};
use crate::wf32_tune_state::{
    DeviceState, TuneCache, TuneRecord, candidates, decide_with_cache, pick_measured,
};

impl Wf32Plan<'_> {
    /// 设备状态感知校准：`TuneCache` 命中直接返核；否则按 `candidates` 逐核校验（与基线
    /// `agrees`）并轮换实测 `reps.max(1)` 轮，取 median 最小者写入缓存并返回。
    pub fn autotune_with_state(
        &self,
        st: &DeviceState,
        reps: usize,
        cache: &mut TuneCache,
    ) -> Wf32Kernel {
        let (m, n, k) = self.shape();
        let fp = st.fingerprint();
        if let Some(kernel) = cache.lookup(fp, m, n, k) {
            return kernel;
        }
        let dec = decide_with_cache(m, n, k, st, cache);
        let limit = self
            .gpu
            .device
            .limits()
            .max_compute_workgroups_per_dimension;
        let supported = |k: Wf32Kernel| {
            let (x, y, z) = k.grid(m, n);
            x.max(y).max(z) <= limit
        };
        let mut cands: Vec<Wf32Kernel> = candidates(m, n, st)
            .into_iter()
            .filter(|&k| supported(k))
            .collect();
        if supported(dec.kernel) && !cands.contains(&dec.kernel) {
            cands.insert(0, dec.kernel);
        }
        let baseline = cands.first().copied().unwrap_or(Wf32Kernel::Scalar);
        let reference = self.run(Some(baseline));
        let mut measured: Vec<(Wf32Kernel, Vec<f64>)> = vec![(baseline, Vec::new())];
        for &k in cands.iter().skip(1) {
            if agrees(&reference, &self.run(Some(k))) {
                measured.push((k, Vec::new()));
            }
        }
        let count = measured.len();
        let rounds = reps.max(1);
        for round in 0..rounds {
            for off in 0..count {
                let (k, times) = &mut measured[(round + off) % count];
                times.push(self.run_timed(Some(*k)).1.compute_ms);
            }
        }
        let stats: Vec<(Wf32Kernel, f64)> = measured
            .into_iter()
            .map(|(k, mut v)| (k, median(&mut v)))
            .collect();
        let best = pick_measured(&stats).unwrap_or(baseline);
        let best_ms = stats
            .iter()
            .find(|(k, _)| *k == best)
            .map(|(_, ms)| *ms)
            .unwrap_or(0.0);
        cache.record(TuneRecord {
            fingerprint: fp,
            m: m as u32,
            n: n as u32,
            k: k as u32,
            kernel: best,
            median_ms: best_ms,
            reps: rounds as u32,
            reason: format!("{}:measured", dec.reason),
        });
        best
    }
}
