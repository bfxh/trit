//! 双导轨赋值 → `trit_eval::Assignment` 的译码（计价器与反例共用）。

use trit_core::value::Ternary;
use trit_eval::Assignment;

use crate::encode::Encoder;

pub(crate) fn assignment_from_valuation(
    enc: &Encoder,
    vars: &[String],
    bits: &[bool],
) -> Assignment {
    let mut assignment = Assignment::new();
    for name in vars {
        let (t_var, x_var) = enc.varids[name];
        let t = bits[t_var.to_index()];
        let x = x_var.is_some_and(|v| bits[v.to_index()]);
        let value = if t {
            Ternary::True
        } else if x {
            Ternary::Unknown
        } else {
            Ternary::False
        };
        assignment.set(name.clone(), value);
    }
    assignment
}
