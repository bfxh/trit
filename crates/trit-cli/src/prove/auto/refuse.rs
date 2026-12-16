//! 自动流水线的规模闸：展开成本太大就不替用户展开，直接判不了。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;

use super::super::{ProveArgs, base_json, emit};

/// 预筛的配对次数上界：release 实测约 `1e7` 次/秒，`1e8` 约合 10 秒。
/// 项数只是结果表的规模（`(x+y+z)^500` 只有 12.5 万项），中间每次平方要做 `|r|²` 次配对。
pub(crate) const PRE_SCREEN_MAX_PAIRINGS: u128 = 100_000_000;

/// 超过上界就输出「判不了」并退出 1；没超就什么都不做。
pub(super) fn guard(
    pairings: u128,
    terms: usize,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    if pairings <= PRE_SCREEN_MAX_PAIRINGS {
        return Ok(());
    }
    let work = u64::try_from(pairings).unwrap_or(u64::MAX);
    let mut json = base_json("auto", left, right, None);
    json["verdict"] = json!("unknown");
    json["strength"] = json!("none");
    json["reason"] = json!({
        "kind": "pre-screen-too-large",
        "pairings": work,
        "terms": terms,
        "limit": "1e8",
    });
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：自动流水线");
    let _ = writeln!(text, "  原因：{work} 次配对，超过上界 1e8");
    let _ = writeln!(
        text,
        "  提示：1e8 约合 10 秒。最终表 {terms} 项只是结果表，中间每次平方要做 |r|² 次配对；\
不替这么大的式子展开，确定要跑就显式指定 --mod-n N --max-terms {terms}"
    );
    emit(&json, &text, opts)?;
    std::process::exit(1)
}
