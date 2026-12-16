//! 两档调度：次数撑得起就按完备网格判完，撑不起才退回老两轮采样。

use crate::prove::PExpr;

use super::complete;
use super::outcome::Outcome;

#[path = "sweep.rs"]
mod sweep;
pub(in crate::prove) use sweep::search;

/// 完备网格的点数预算：默认 `2^16`（实测约 7 ms），`--witness-deep` 放到 `6^8`（约 0.2 s）。
const DEFAULT_POINTS: usize = 65_536;
const DEEP_POINTS: usize = 1_679_616;

/// 显式 `--witness` 走这里：能判完就判完，判不完退回抽样。`points` 是命令行给的点数预算。
pub(in crate::prove) fn decide(
    left: &PExpr,
    right: &PExpr,
    deep: bool,
    points: Option<usize>,
) -> Outcome {
    let budget = points.unwrap_or(if deep { DEEP_POINTS } else { DEFAULT_POINTS });
    complete::run(left, right, budget).unwrap_or_else(|| match search(left, right, deep) {
        Some(found) => Outcome::Refuted(found),
        None => Outcome::Sampled,
    })
}
