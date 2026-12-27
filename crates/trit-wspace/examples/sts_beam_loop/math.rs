//! 三值符号与余弦阈值判别的小工具（search / guard 共用）。

pub(crate) fn sign(value: i32) -> i32 {
    if value > 0 {
        1
    } else if value < 0 {
        -1
    } else {
        0
    }
}

/// `cos >= threshold` 的平方判别（threshold > 0），不调用 sqrt。
pub(crate) fn predicted_positive(dot: i64, na2: i64, nb2: i64, threshold_sq: f64) -> bool {
    dot > 0 && (dot as f64) * (dot as f64) >= threshold_sq * (na2 as f64) * (nb2 as f64)
}
