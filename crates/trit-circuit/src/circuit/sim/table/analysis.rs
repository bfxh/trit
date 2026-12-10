use std::collections::BTreeSet;

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use crate::circuit::types::{
    Circuit, CircuitError, Fault, FaultReport, GateKind, GateSignalPair, UntestableReason,
};

use super::eval::eval_gates;
use super::ternary::fill_ternary_planes;
use super::{Compiled, Plane, ROWS, compile};

fn used_mask(rows: usize) -> u64 {
    if rows == ROWS {
        u64::MAX
    } else {
        (1u64 << rows) - 1
    }
}

fn fill_binary_planes(compiled: &Compiled, start: usize, rows: usize, planes: &mut [Plane]) {
    for plane in planes.iter_mut() {
        *plane = Plane::default();
    }
    for row in 0..rows {
        let bit = 1u64 << row;
        let mask = start + row;
        for (input, &slot) in compiled.input_slots.iter().enumerate() {
            if (mask >> input) & 1 == 0 {
                planes[slot].neg |= bit;
            } else {
                planes[slot].pos |= bit;
            }
        }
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

/// 逐引脚 stuck-at 故障的位并行判定；witness 仍是按 mask 升序的第一个区分向量。
pub(crate) fn detect_faults_bitplan(
    circuit: &Circuit,
    alg: Algebra,
    reachable: &BTreeSet<String>,
) -> Result<FaultReport, CircuitError> {
    if circuit.input_count() > 16 {
        return Err(CircuitError::TooManyInputs(circuit.input_count()));
    }
    let compiled = compile(circuit, alg)?;
    let total = 1usize << circuit.input_count();
    let chunks = total.div_ceil(ROWS);
    let mut planes = vec![Plane::default(); compiled.signal_count];
    let mut base: Vec<Vec<Plane>> = Vec::with_capacity(chunks);
    for chunk in 0..chunks {
        let start = chunk * ROWS;
        let rows = (total - start).min(ROWS);
        fill_binary_planes(&compiled, start, rows, &mut planes);
        eval_gates(&compiled, &mut planes, None);
        base.push(
            compiled
                .output_slots
                .iter()
                .map(|&slot| planes[slot])
                .collect(),
        );
    }

    let mut redundant: Vec<GateSignalPair> = Vec::new();
    let mut faults: Vec<Fault> = Vec::new();
    for (gate_index, gate) in circuit.gates.iter().enumerate() {
        if gate.kind == GateKind::Const {
            continue;
        }
        let compiled_index = compiled.original_to_compiled[gate_index];
        let compiled_gate = &compiled.gates[compiled_index];
        let signal = compiled_gate.output;
        for (input_index, probe) in gate.inputs.iter().enumerate() {
            let mut witness: [Option<u64>; 2] = [None, None];
            let mut same_gate = true;
            for (chunk, base_chunk) in base.iter().enumerate() {
                let start = chunk * ROWS;
                let rows = (total - start).min(ROWS);
                let used = used_mask(rows);
                let mut first_plane = Plane::default();
                for (polarity, stuck) in [Ternary::False, Ternary::True].into_iter().enumerate() {
                    fill_binary_planes(&compiled, start, rows, &mut planes);
                    eval_gates(
                        &compiled,
                        &mut planes,
                        Some((gate_index, input_index, stuck)),
                    );
                    let plane = planes[signal];
                    if polarity == 0 {
                        first_plane = plane;
                    } else if plane != first_plane {
                        same_gate = false;
                    }
                    if witness[polarity].is_none() {
                        let mut diff = 0u64;
                        for (slot, &output) in compiled.output_slots.iter().enumerate() {
                            let got = planes[output];
                            let want = base_chunk[slot];
                            diff |= (got.pos ^ want.pos) | (got.neg ^ want.neg);
                        }
                        diff &= used;
                        if diff != 0 {
                            witness[polarity] =
                                Some((start + diff.trailing_zeros() as usize) as u64);
                        }
                    }
                }
                if witness[0].is_some() && witness[1].is_some() {
                    // 两极都已有区分向量时，故障必然可观测，不必再扫剩余块。
                    same_gate = false;
                    break;
                }
            }
            if same_gate {
                redundant.push((gate.output.name().to_string(), probe.name().to_string()));
            }
            for (polarity, stuck) in [Ternary::False, Ternary::True].into_iter().enumerate() {
                let observable = witness[polarity].is_some();
                let reason = if observable {
                    None
                } else if same_gate {
                    Some(UntestableReason::Redundant)
                } else if reachable.contains(gate.output.name()) {
                    Some(UntestableReason::Masked)
                } else {
                    Some(UntestableReason::Unobserved)
                };
                faults.push(Fault {
                    gate: gate.output.name().to_string(),
                    input: probe.name().to_string(),
                    input_index,
                    stuck_at: stuck,
                    observable,
                    witness: witness[polarity],
                    reason,
                });
            }
        }
    }
    Ok((redundant, faults))
}
