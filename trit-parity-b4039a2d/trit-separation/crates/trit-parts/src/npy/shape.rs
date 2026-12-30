//! `.npy` 头里的 `shape` 元组解析：空维度/非法 token 一律返回 Err。

#[path = "shape/tuple.rs"]
mod tuple;

pub(super) fn parse(txt: &str) -> Result<Vec<usize>, String> {
    let rest = txt
        .split("'shape'")
        .nth(1)
        .and_then(|s| s.split_once(':'))
        .map(|(_, r)| r.trim())
        .ok_or("npy 缺 shape")?;
    let rest = rest
        .split('}')
        .next()
        .unwrap_or(rest)
        .trim()
        .trim_end_matches(',')
        .trim();
    let inner = rest
        .strip_prefix('(')
        .and_then(|s| s.strip_suffix(')'))
        .ok_or_else(|| format!("npy shape 不是元组: {rest}"))?;
    let inner = inner.trim();
    tuple::parse(inner)
}
