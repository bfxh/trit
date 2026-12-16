//! 显式后端的规模提醒：不挡，只说清这一跑大概要多久。

use super::auto::refuse::PRE_SCREEN_MAX_PAIRINGS;
use super::source::parse_source;

/// 显式后端不做硬挡，只在超界时提醒一句。
///
/// `--mod-n 5 "(x+y+z)^500"` 是用户点名的路径：挡住它等于拿走能力，所以这里只把
/// 「大概要跑多久」说清楚，退出码和结论都不变。
pub(crate) fn oversized(left: &str, right: &str) {
    let (Ok(lhs), Ok(rhs)) = (parse_source(left), parse_source(right)) else {
        return;
    };
    let work = lhs.pairings_upper().max(rhs.pairings_upper());
    if work <= PRE_SCREEN_MAX_PAIRINGS {
        return;
    }
    let seconds = work / 10_000_000;
    eprintln!(
        "注意：这次展开约 {work} 次项配对（release 下约 {seconds} 秒）；显式后端不设上界，继续。"
    );
}
