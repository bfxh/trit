//! `shape` 元组内部的维度 token：空 token / 非整数一律 Err。

pub(super) fn parse(inner: &str) -> Result<Vec<usize>, String> {
    if inner.is_empty() {
        return Ok(Vec::new());
    }
    inner
        .trim_end_matches(',')
        .split(',')
        .map(|s| {
            let s = s.trim();
            if s.is_empty() {
                return Err("npy shape 有空维度".to_string());
            }
            s.parse::<usize>()
                .map_err(|_| format!("npy shape 维度不是非负整数: {s}"))
        })
        .collect()
}
