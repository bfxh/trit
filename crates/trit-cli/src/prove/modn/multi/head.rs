//! 多模结论的抬头两行：后端一行，可选的「整数路径」说明一行。
//!
//! 抽出来是为了让 `render` 只留一行调用——`multi.rs` 的行数上限卡得紧。

use std::fmt::Write as _;

use super::super::wide::Wide;

pub(super) fn lines(ring: &str, vars: &str, count: usize, note: Option<&str>) -> String {
    let mut out = String::new();
    let _ = writeln!(out, "  后端：{ring}[{vars}] 模展开（{count} 个模数）");
    if let Some(note) = note {
        let _ = writeln!(out, "  整数路径：{note}");
    }
    out
}

/// 强度那一段：界小于乘积才是整数恒等，否则只能报模下相等。
pub(super) fn verdict(exact: Option<&Wide>, space: Option<&Wide>, ring: &str) -> String {
    match (exact, space) {
        (Some(bound), Some(space)) => {
            format!("  系数界：{bound} < 模数乘积 {space}，所以这就是整数恒等\n")
        }
        _ => format!("  注意：{ring} 下都相等，但不是整数恒等——反例方向才可采信\n"),
    }
}
