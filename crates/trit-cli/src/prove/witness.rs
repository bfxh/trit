//! 赋值网格：找反例是硬的，判完要网格撑得起。
//!
//! 代进去不等就是整数上的反例，不需要解释；反过来只有**网格穷举完**才能说恒等：每个变量次数
//! 不超过 `d` 时，`d + 1` 个点定住一个 `d` 次单变量，逐变量归纳，覆盖即恒等（`scan/complete.rs`）。
//! 网格撑不起来就只能抽样：碰巧相等推不出恒等。
//!
//! 成本随 `Π(d + 1)` 走，所以流水线第一站只取反例（`search`）；判完那条留给显式 `--witness`
//! （`decide`，`--witness-deep` 把预算放宽一档）。

mod check;
mod emit;
mod missed;
mod point;
mod scan;
mod value;

pub(super) use super::PExpr;
pub(crate) use check::check_witness;
pub(super) use emit::{emit_witness, run_witness};
pub(super) use scan::{Outcome, decide, search};
pub(super) use value::{Witness, eval};

/// 每个变量试这几个值，组合穷举。留负数是为了让 `x^2` vs `x` 这类反例在 `x = -1`
/// 也能现身；`0` 放第一位，常数项会先暴露。
const POINTS: [i64; 6] = [0, 1, -1, 2, -2, 3];
