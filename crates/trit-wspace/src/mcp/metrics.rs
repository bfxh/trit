//! MCP 运行时指标：调用数、错误、延迟分桶、输出字节/token、并发峰值。
//!
//! 指标只占每次调用一把短锁 + 几个原子；`wsp_stats` 随取随读，不写盘。
//! 延迟分桶而非全量样本：常驻进程不能为“精确 p99”无限攒内存。

use std::collections::BTreeMap;
use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{Duration, Instant};

use serde_json::{Value, json};

const BUCKETS_US: [u64; 8] = [
    100,
    1_000,
    5_000,
    20_000,
    100_000,
    500_000,
    2_000_000,
    u64::MAX,
];

#[derive(Clone, Debug, Default)]
struct ToolStat {
    calls: u64,
    errors: u64,
    total_ns: u64,
    max_ns: u64,
    buckets: [u64; 8],
    out_bytes: u64,
    out_tokens: u64,
}

impl ToolStat {
    fn record(&mut self, ok: bool, elapsed: Duration, bytes: u64, tokens: u64) {
        self.calls += 1;
        if !ok {
            self.errors += 1;
        }
        let ns = elapsed.as_nanos().min(u128::from(u64::MAX)) as u64;
        self.total_ns = self.total_ns.saturating_add(ns);
        self.max_ns = self.max_ns.max(ns);
        let us = ns / 1_000;
        let index = BUCKETS_US
            .iter()
            .position(|upper| us < *upper)
            .unwrap_or(BUCKETS_US.len() - 1);
        self.buckets[index] += 1;
        self.out_bytes = self.out_bytes.saturating_add(bytes);
        self.out_tokens = self.out_tokens.saturating_add(tokens);
    }

    fn to_value(&self) -> Value {
        let p50_ms = percentile_ms(&self.buckets, self.calls, 0.50);
        let p95_ms = percentile_ms(&self.buckets, self.calls, 0.95);
        json!({
            "calls": self.calls,
            "errors": self.errors,
            "error_rate": if self.calls == 0 { 0.0 } else { self.errors as f64 / self.calls as f64 },
            "mean_ms": if self.calls == 0 { 0.0 } else { (self.total_ns as f64 / self.calls as f64) / 1_000_000.0 },
            "max_ms": self.max_ns as f64 / 1_000_000.0,
            "p50_ms": p50_ms,
            "p95_ms": p95_ms,
            "out_bytes": self.out_bytes,
            "out_tokens_est": self.out_tokens,
            "buckets_ms": BUCKETS_US.iter().map(|upper| {
                if *upper == u64::MAX { "inf".to_string() } else { format!("{}", *upper as f64 / 1000.0) }
            }).collect::<Vec<_>>(),
            "bucket_counts": self.buckets,
        })
    }
}

/// 常驻指标。
pub(crate) struct Metrics {
    started: Instant,
    requests: AtomicU64,
    notifications: AtomicU64,
    parse_errors: AtomicU64,
    in_flight: AtomicU64,
    max_in_flight: AtomicU64,
    tools: Mutex<BTreeMap<String, ToolStat>>,
}

impl Metrics {
    pub(crate) fn new() -> Self {
        Self {
            started: Instant::now(),
            requests: AtomicU64::new(0),
            notifications: AtomicU64::new(0),
            parse_errors: AtomicU64::new(0),
            in_flight: AtomicU64::new(0),
            max_in_flight: AtomicU64::new(0),
            tools: Mutex::new(BTreeMap::new()),
        }
    }

    pub(crate) fn note_request(&self) {
        self.requests.fetch_add(1, Ordering::Relaxed);
    }

    pub(crate) fn note_notification(&self) {
        self.notifications.fetch_add(1, Ordering::Relaxed);
    }

    pub(crate) fn note_parse_error(&self) {
        self.parse_errors.fetch_add(1, Ordering::Relaxed);
    }

    pub(crate) fn enter(&self) {
        let current = self.in_flight.fetch_add(1, Ordering::Relaxed) + 1;
        self.max_in_flight.fetch_max(current, Ordering::Relaxed);
    }

    pub(crate) fn leave(&self) {
        self.in_flight.fetch_sub(1, Ordering::Relaxed);
    }

    /// 在飞计数守卫：离开作用域自动减一。
    pub(crate) fn guard(&self) -> InFlight<'_> {
        self.enter();
        InFlight { metrics: self }
    }

    pub(crate) fn record(&self, tool: &str, ok: bool, elapsed: Duration, bytes: u64, tokens: u64) {
        if let Ok(mut tools) = self.tools.lock() {
            tools
                .entry(tool.to_string())
                .or_default()
                .record(ok, elapsed, bytes, tokens);
        }
    }

    pub(crate) fn snapshot(&self) -> Value {
        let uptime = self.started.elapsed().as_secs_f64();
        let mut tools = serde_json::Map::new();
        if let Ok(stats) = self.tools.lock() {
            for (name, stat) in stats.iter() {
                tools.insert(name.clone(), stat.to_value());
            }
        }
        json!({
            "uptime_s": uptime,
            "requests": self.requests.load(Ordering::Relaxed),
            "notifications": self.notifications.load(Ordering::Relaxed),
            "parse_errors": self.parse_errors.load(Ordering::Relaxed),
            "in_flight": self.in_flight.load(Ordering::Relaxed),
            "max_in_flight": self.max_in_flight.load(Ordering::Relaxed),
            "tools": tools,
        })
    }
}

/// 在飞计数守卫。
pub(crate) struct InFlight<'a> {
    metrics: &'a Metrics,
}

impl Drop for InFlight<'_> {
    fn drop(&mut self) {
        self.metrics.leave();
    }
}

/// 从分桶估计 p95 上界（毫秒）。
fn percentile_ms(buckets: &[u64; 8], total: u64, quantile: f64) -> f64 {
    if total == 0 {
        return 0.0;
    }
    let target = (total as f64 * quantile).ceil() as u64;
    let mut cumulative = 0u64;
    for (index, count) in buckets.iter().enumerate() {
        cumulative += count;
        if cumulative >= target {
            return if BUCKETS_US[index] == u64::MAX {
                -1.0
            } else {
                BUCKETS_US[index] as f64 / 1000.0
            };
        }
    }
    -1.0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn records_calls_and_buckets() {
        let metrics = Metrics::new();
        metrics.record("wsp_read", true, Duration::from_millis(3), 100, 25);
        metrics.record("wsp_read", false, Duration::from_millis(30), 10, 5);
        let snapshot = metrics.snapshot();
        let stat = &snapshot["tools"]["wsp_read"];
        assert_eq!(stat["calls"], json!(2));
        assert_eq!(stat["errors"], json!(1));
        assert_eq!(stat["out_bytes"], json!(110));
        assert_eq!(stat["p50_ms"], json!(5.0));
        assert_eq!(stat["p95_ms"], json!(100.0));
    }
}
