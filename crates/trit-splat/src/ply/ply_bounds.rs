//! PLY 顶点预算：头字段不可信，先卡上限再用 checked 乘法算数据段长度。

use crate::SplatError;

const MAX_VERTICES: usize = 5_000_000;

pub(super) fn check_count(count: usize) -> Result<(), SplatError> {
    if count > MAX_VERTICES {
        return Err(SplatError::TooManyVertices(count));
    }
    Ok(())
}

pub(super) fn checked_need(
    data_start: usize,
    count: usize,
    stride: usize,
    got: usize,
) -> Result<usize, SplatError> {
    count
        .checked_mul(stride)
        .and_then(|n| data_start.checked_add(n))
        .ok_or(SplatError::TruncatedData {
            need: usize::MAX,
            got,
        })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_counts_over_budget() {
        assert!(check_count(MAX_VERTICES + 1).is_err());
        assert!(check_count(MAX_VERTICES).is_ok());
    }

    #[test]
    fn checked_need_rejects_overflow() {
        assert!(checked_need(0, usize::MAX, 56, 0).is_err());
        assert!(checked_need(usize::MAX, 1, 4, 0).is_err());
        assert_eq!(checked_need(100, 2, 56, 212).unwrap(), 212);
    }
}
