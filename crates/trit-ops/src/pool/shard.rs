//! 分片算术集中在这里：`k` 段的区间互不相交、首尾相接、并集正好是 `0..len`。

/// 第 `k` 段（`k < n`）：`chunk = ceil(len / n)`，末尾被 `len` 截断。
///
/// 乘法与加法都用饱和：`len` 取 `usize::MAX` 时 `(k + 1) * chunk` 正好等于 `2^64`，
/// 饱和后落在 `len` 上——既不会在 debug 下 panic，也不会在 release 下回绕成空段。
#[inline]
pub(super) fn of(len: usize, n: usize, k: usize) -> std::ops::Range<usize> {
    let chunk = len.div_ceil(n);
    let start = k.saturating_mul(chunk).min(len);
    let end = start.saturating_add(chunk).min(len);
    debug_assert!(
        start <= end && end <= len,
        "分片越界：len={len} n={n} k={k}"
    );
    start..end
}

#[cfg(test)]
#[path = "shard_tests.rs"]
mod tests;
