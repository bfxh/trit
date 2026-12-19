//! 有限 f32 中点：避免 `(a + b) * 0.5` 在大同号值上溢出，也保留次正规数。

pub(crate) fn midpoint(left: f32, right: f32) -> f32 {
    if left.is_sign_negative() != right.is_sign_negative() {
        left * 0.5 + right * 0.5
    } else if left <= right {
        left + (right - left) * 0.5
    } else {
        right + (left - right) * 0.5
    }
}
