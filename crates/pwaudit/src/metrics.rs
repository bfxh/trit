//! 读数：吞吐、耗时、规则贡献度。

use std::collections::BTreeMap;

#[derive(Default)]
pub struct Metrics {
    pub tries: u64,
    pub hits: u64,
    pub by_rule: BTreeMap<&'static str, u64>,
}

impl Metrics {
    pub fn record(&mut self, via: &'static str) {
        self.tries += 1;
        *self.by_rule.entry(via).or_insert(0) += 1;
    }

    pub fn hit(&mut self) {
        self.hits += 1;
    }

    /// 规则贡献度：命中数降序。
    pub fn top_rules(&self, limit: usize) -> Vec<(&'static str, u64)> {
        let mut v: Vec<(&'static str, u64)> = self.by_rule.iter().map(|(k, n)| (*k, *n)).collect();
        v.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
        v.truncate(limit);
        v
    }
}

/// 分位数（p50 / p90），输入单位毫秒。
pub fn percentile(values: &[u64], p: f64) -> u64 {
    if values.is_empty() {
        return 0;
    }
    let mut v = values.to_vec();
    v.sort_unstable();
    let idx = ((v.len() - 1) as f64 * p).round() as usize;
    v[idx.min(v.len() - 1)]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn percentile_works() {
        let v = [1u64, 2, 3, 4, 5, 6, 7, 8, 9, 10];
        assert_eq!(percentile(&v, 0.5), 6);
        assert_eq!(percentile(&v, 0.9), 9);
    }

    #[test]
    fn counting() {
        let mut m = Metrics::default();
        m.record("dict");
        m.record("dict");
        m.record("rule:digits");
        assert_eq!(m.tries, 3);
        assert_eq!(m.by_rule["dict"], 2);
    }
}
