//! 自动流水线的规模闸：项数太大就不替用户展开，直接判不了。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;

use super::super::{ProveArgs, base_json, emit};

/// 预筛的项数上界。release 实测：2 万项约 3 秒，12.5 万项超过 2 分钟。
///
/// 项数不是线性成本：快速幂的每次乘法要做两侧项的两两配对，配对次数是项数的平方，而
/// `terms_upper` 只估最终那张表，看不到中间态。五万项落在十几秒的量级上，取它当「能出
/// 结论」与「用户以为卡死」的分界。
const PRE_SCREEN_MAX_TERMS: usize = 50_000;

/// 超过上界就输出「判不了」并退出 1；没超就什么都不做。
pub(super) fn guard(terms: usize, left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    if terms <= PRE_SCREEN_MAX_TERMS {
        return Ok(());
    }
    let mut json = base_json("auto", left, right, None);
    json["verdict"] = json!("unknown");
    json["strength"] = json!("none");
    json["reason"] = json!({
        "kind": "pre-screen-too-large",
        "terms": terms,
        "limit": PRE_SCREEN_MAX_TERMS,
    });
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：自动流水线");
    let _ = writeln!(
        text,
        "  原因：预估 {terms} 项，超过预筛上界 {PRE_SCREEN_MAX_TERMS}"
    );
    let _ = writeln!(
        text,
        "  提示：项数只估最终表，中间乘法的配对次数是它的平方；这一层不替这么大的式子展开"
    );
    let _ = writeln!(
        text,
        "       确定要跑就显式指定后端：--mod-n N --max-terms {terms}"
    );
    emit(&json, &text, opts)?;
    std::process::exit(1)
}
