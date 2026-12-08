//! 按系数界挑模数个数，再并行判定；全证成才输出多模结论。

use anyhow::Result;

use super::super::super::ProveArgs;
use super::super::super::modn;
use super::super::super::modn::multi::parallel::judge_all;
use super::super::super::modn::multi::width::{bound, product};
use super::COMPANIONS;

/// 三模起，界装不下就补 `COMPANIONS` 里的下一个；七模乘积 428 位，贴住 `Wide` 的 448 位。
fn pick(left: &str, right: &str) -> Result<Vec<u64>> {
    let mut moduli = vec![super::super::PRE_SCREEN, COMPANIONS[0], COMPANIONS[1]];
    let Some(need) = bound(left, right)? else {
        return Ok(moduli);
    };
    while let Some(space) = product(&moduli) {
        if need < space {
            break;
        }
        match COMPANIONS.get(moduli.len() - 1) {
            Some(&next) => moduli.push(next),
            None => break,
        }
    }
    Ok(moduli)
}

/// 全证成时按多模口径输出并返回 `true`；否则返回 `false`，由调用方退回单模的降级渲染。
pub(crate) fn try_promote(reason: &str, left: &str, right: &str, opts: &ProveArgs) -> Result<bool> {
    let moduli = pick(left, right)?;
    let (proven, first_bad) = judge_all(left, right, &moduli, Some(opts.limits.max_terms))?;
    if first_bad.is_some() {
        return Ok(false);
    }
    modn::multi::render(left, right, &moduli, &proven, Some(reason), opts)?;
    Ok(true)
}
