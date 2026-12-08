//! 降级前的最后一搏：三个互素模数的乘积约 1.2e55，界够小就还能说成整数恒等。
//!
//! 单模 `2^61-1` 只撑到 37 次，`--int` 又在 84 次以上溢出——中间这段原本只能报弱结
//! 论。三个模数一起用，乘积把界推到 114 次，`auto` 就不必指望用户手写 `--mod-n`。

use anyhow::Result;

use super::super::ProveArgs;
use super::super::modn::{self, ModVerdict};

/// 预筛模数之外的两个同伴：`2^61+1`、`2^61+3`，与 `2^61-1` 两两互素。
const COMPANIONS: [u64; 2] = [2305843009213693953, 2305843009213693955];

/// 试三个模数。全证成时按多模口径输出并返回 `true`；否则返回 `false`，由调用方退回
/// 单模的降级渲染。
pub(super) fn try_promote(reason: &str, left: &str, right: &str, opts: &ProveArgs) -> Result<bool> {
    let moduli = [super::PRE_SCREEN, COMPANIONS[0], COMPANIONS[1]];
    let mut proven = Vec::with_capacity(moduli.len());
    for &modulus in &moduli {
        let judged = modn::judge(left, right, modulus, Some(opts.limits.max_terms))?;
        if !matches!(judged.verdict, ModVerdict::Proven) {
            return Ok(false);
        }
        proven.push(judged);
    }
    modn::multi::render(left, right, &moduli, &proven, Some(reason), opts)?;
    Ok(true)
}
