//! 毫秒预算调度：把总估计毫秒**均分**给每个会跑的目标，再按各目标单次估计耗时换算成尝试配额。
//!
//! 单位是「估计毫秒」：慢哈希用 `kdf_calib` 的 `est_ms`；快哈希用实测单次哈希核耗时
//! （`fast_try_ns`，只含 `Scheme::matches`，不含候选生成）。设 N 个会跑的目标、
//! 总预算 B 毫秒，则每目标份额 `share = B / N`，配额 `floor(share / c_t)`，再以
//! `--budget-tries` 封顶。解析失败 / 被 `--max-cost-ms` 闸掉的目标不计入 N，也不分预算。
//!
//! 为什么均分：按先验 `p(第 k 次命中) ∝ 1/k`，总估计毫秒约束下的贪心最优是把下一份预算
//! 投给 `p(k)/c_t` 最大的目标；若各目标命中位次同分布，`p(k)` 相同，最优即每目标分相等的
//! **估计毫秒**——不是相等的尝试次数（那会让贵目标把便宜目标的预算挤没）。

use std::hint::black_box;
use std::time::Instant;

use crate::kdf::Calib;
use crate::targets::Target;

const FAST_BATCH: u32 = 4096;

/// 实测快哈希单次 `matches` 的耗时（纳秒）；没有快哈希目标时返回 0。
pub fn measure_fast_ns(items: &[Target]) -> f64 {
    let fast = items
        .iter()
        .filter_map(|t| t.scheme.as_ref().ok())
        .find(|s| !s.is_slow());
    let Some(s) = fast else {
        return 0.0;
    };
    for _ in 0..256 {
        black_box(s.matches("calib"));
    }
    let mut best = u128::MAX;
    for _ in 0..3 {
        let t0 = Instant::now();
        for _ in 0..FAST_BATCH {
            black_box(s.matches("calib"));
        }
        best = best.min(t0.elapsed().as_nanos());
    }
    best as f64 / FAST_BATCH as f64
}

/// 每个目标的尝试配额（与 `items` 同序）与本次实测的 `fast_try_ns`。
pub fn plan(
    items: &[Target],
    calib: &Calib,
    budget_ms: u64,
    cap_tries: u64,
    cost_cap_ms: u64,
) -> (Vec<u64>, f64) {
    let fast_ns = measure_fast_ns(items);
    let cost = |t: &Target| -> Option<f64> {
        let s = t.scheme.as_ref().ok()?;
        if cost_cap_ms > 0 && t.est_ms > cost_cap_ms as f64 {
            return None;
        }
        Some(if s.is_slow() {
            calib.est_ms(s)
        } else {
            fast_ns / 1e6
        })
    };
    let n = items.iter().filter(|t| cost(t).is_some()).count();
    let share = if n == 0 {
        0.0
    } else {
        budget_ms as f64 / n as f64
    };
    let quotas = items
        .iter()
        .map(|t| match cost(t) {
            None => 0,
            Some(ms) if ms > 0.0 => ((share / ms) as u64).min(cap_tries),
            Some(_) => cap_tries,
        })
        .collect();
    (quotas, fast_ns)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::kdf::Scheme;

    fn mk(id: &str, scheme: Result<Scheme, &'static str>) -> Target {
        Target {
            id: id.to_string(),
            algo_raw: "test".to_string(),
            scheme,
            est_ms: 0.0,
        }
    }

    fn fast(id: &str) -> Target {
        mk(id, Scheme::parse("md5", &"0".repeat(32)))
    }

    fn slow(id: &str) -> Target {
        mk(
            id,
            Scheme::parse(
                "pbkdf2-sha256",
                "$pbkdf2-sha256$1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY",
            ),
        )
    }

    #[test]
    fn sched_equal_ms_quotas() {
        let items = vec![slow("a"), slow("b"), fast("c")];
        let calib = Calib::for_schemes(items.iter().filter_map(|t| t.scheme.as_ref().ok()));
        let (q, fast_ns) = plan(&items, &calib, 600, 1_000_000, 0);
        assert!(fast_ns > 0.0, "快哈希单次耗时应量出正值");
        let share = 600.0 / 3.0;
        let slow_ms = calib.est_ms(items[0].scheme.as_ref().unwrap());
        assert!(slow_ms > 0.0);
        assert_eq!(q[0], ((share / slow_ms) as u64).min(1_000_000));
        assert_eq!(q[0], q[1], "同族同参数的两个目标配额必须相等");
        let fast_ms = fast_ns / 1e6;
        assert_eq!(q[2], ((share / fast_ms) as u64).min(1_000_000));
        assert!(q[2] > q[0], "快哈希配额应多于慢哈希");
        // --budget-tries 仍是每目标上限：cap 低于毫秒配额时取 cap。
        let (capq, _) = plan(&items, &calib, 600, 5, 0);
        assert!(capq.iter().all(|&x| x <= 5));
        assert_eq!(capq[0], ((share / slow_ms) as u64).min(5));
        // 总预算放大 10 倍，未触顶的慢目标配额也涨。
        let (q10, _) = plan(&items, &calib, 6000, 1_000_000, 0);
        assert!(q10[0] > q[0]);
        // 超成本闸门的目标不计入 N、不分预算：只剩一个目标时份额是全额。
        let mut gated = vec![slow("a"), slow("b")];
        gated[1].est_ms = 1e9;
        let calib2 = Calib::for_schemes(gated.iter().filter_map(|t| t.scheme.as_ref().ok()));
        let (qg, _) = plan(&gated, &calib2, 100, 1_000_000, 50);
        let only = calib2.est_ms(gated[0].scheme.as_ref().unwrap());
        assert_eq!(qg[0], ((100.0 / only) as u64).min(1_000_000));
        assert_eq!(qg[1], 0, "被闸掉的目标配额为 0");
    }

    #[test]
    fn sched_no_runnable_targets() {
        let items = vec![mk("bad", Err("unsupported_kdf"))];
        let calib = Calib::default();
        let (q, ns) = plan(&items, &calib, 100, 1_000_000, 0);
        assert_eq!(q, vec![0]);
        assert_eq!(ns, 0.0);
    }
}
