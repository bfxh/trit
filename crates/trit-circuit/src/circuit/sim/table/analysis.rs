//! 3^n 输出域枚举：64 行一块的位并行扫描。

use std::collections::BTreeSet;

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use crate::circuit::types::{Circuit, CircuitError};

use super::eval::eval_gates;
use super::ternary::fill_ternary_planes;
use super::{Plane, ROWS, compile};

pub(super) fn used_mask(rows: usize) -> u64 {
    if rows == ROWS {
        u64::MAX
    } else {
        (1u64 << rows) - 1
    }
}

/// 3 值行序的 64 行位并行扫描：返回（任一主输出为 X 的行数，逐主输出取值域）。
pub(crate) fn output_domains(
    circuit: &Circuit,
    alg: Algebra,
) -> Result<(u64, Vec<BTreeSet<Ternary>>), CircuitError> {
    let compiled = compile(circuit, alg)?;
    let mut planes = vec![Plane::default(); compiled.signal_count];
    let mut digits = vec![0u8; compiled.input_slots.len()];
    let mut domains = vec![BTreeSet::new(); compiled.output_slots.len()];
    let mut unknown_outputs = 0u64;
    let mut start = 0usize;
    while start < compiled.count {
        let rows = (compiled.count - start).min(ROWS);
        let used = used_mask(rows);
        fill_ternary_planes(&compiled, start, rows, &mut planes, &mut digits);
        eval_gates(&compiled, &mut planes, None);
        let mut any_unknown = 0u64;
        for (slot, &signal) in compiled.output_slots.iter().enumerate() {
            let plane = planes[signal];
            if plane.pos & used != 0 {
                domains[slot].insert(Ternary::True);
            }
            if plane.neg & used != 0 {
                domains[slot].insert(Ternary::False);
            }
            if (!(plane.pos | plane.neg) & used) != 0 {
                domains[slot].insert(Ternary::Unknown);
                any_unknown |= !(plane.pos | plane.neg) & used;
            }
        }
        unknown_outputs += u64::from(any_unknown.count_ones());
        start += rows;
    }
    Ok((unknown_outputs, domains))
}
