//! 逐引脚 stuck-at 故障判定：块外层扫描，只重算故障门自己的扇出锥。
//!
//! 旧实现按"引脚 × 极性 × 每个 64 行块"全量重算整张网表：`2 × 引脚数 × 块数`
//! 次完整仿真，且每个块都要重新铺一遍输入平面。这里改成两块：
//!
//! - **块外层**：一个块只铺一次输入、只算一次基线，基线的整份平面留作回滚底；
//! - **锥重算**：故障只可能经由故障门的扇出锥传到主输出，锥外的门保持基线值。
//!   不通向任何主输出的门（死逻辑）锥就是它自己一个——它的输出仍要算，
//!   因为"引脚是否改变本门输出"决定冗余判定，但它永远不会影响主输出。
//!
//! 判定口径与旧实现逐位一致：`witness` 仍是按 mask 升序的第一个区分向量，
//! `same_gate` 仍是"两极在该块里给本门输出留下同一张平面"。

use std::collections::BTreeSet;
use std::mem::size_of;

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use crate::circuit::types::{
    Circuit, CircuitError, Fault, FaultReport, GateKind, GateSignalPair, UntestableReason,
};

use super::analysis::used_mask;
use super::eval::{eval_gates, gate_plane};
use super::{Compiled, Plane, ROWS, compile};

/// 锥位集的内存上限；超过它就退回"从故障门重算到结尾"的粗档（只慢，不误）。
const CONE_BUDGET_BYTES: usize = 64 << 20;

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

/// 每张锥的位集；`bits` 为 `None` 时退化为尾段重算。
struct Cones {
    words: usize,
    bits: Option<Vec<u64>>,
}

enum Cone<'a> {
    Bits(&'a [u64]),
    Tail(usize),
}

fn cone_of<'a>(cones: &'a Cones, index: usize) -> Cone<'a> {
    match &cones.bits {
        Some(bits) => Cone::Bits(&bits[index * cones.words..(index + 1) * cones.words]),
        None => Cone::Tail(index),
    }
}

fn walk_cone(compiled: &Compiled, cone: &Cone<'_>, mut visit: impl FnMut(usize)) {
    match cone {
        Cone::Bits(words) => {
            for (word_index, word) in words.iter().enumerate() {
                let mut rest = *word;
                while rest != 0 {
                    let bit = rest.trailing_zeros() as usize;
                    rest &= rest - 1;
                    visit(word_index * 64 + bit);
                }
            }
        }
        Cone::Tail(start) => {
            for index in *start..compiled.gates.len() {
                visit(index);
            }
        }
    }
}

/// 建锥：反向拓扑序把每个 live 门的锥并成位集；非 live 门的锥只有它自己。
fn build_cones(compiled: &Compiled, live: &[bool]) -> Cones {
    let gates = compiled.gates.len();
    let words = gates.div_ceil(64).max(1);
    let budget = gates * words * size_of::<u64>();
    if gates == 0 || budget > CONE_BUDGET_BYTES {
        return Cones { words, bits: None };
    }
    let mut producer = vec![usize::MAX; compiled.signal_count];
    for (index, gate) in compiled.gates.iter().enumerate() {
        producer[gate.output] = index;
    }
    let mut children: Vec<Vec<usize>> = vec![Vec::new(); gates];
    for (index, gate) in compiled.gates.iter().enumerate() {
        if !live[index] {
            continue;
        }
        for &slot in gate.inputs.iter().take(gate.arity) {
            let up = producer[slot];
            if up != usize::MAX {
                children[up].push(index);
            }
        }
    }
    let mut bits = vec![0u64; gates * words];
    for index in (0..gates).rev() {
        bits[index * words + index / 64] |= 1u64 << (index % 64);
        if !live[index] {
            continue;
        }
        for &child in &children[index] {
            if !live[child] {
                continue;
            }
            let (head, tail) = bits.split_at_mut(child * words);
            let dst = &mut head[index * words..(index + 1) * words];
            for (slot, source) in dst.iter_mut().zip(&tail[..words]) {
                *slot |= *source;
            }
        }
    }
    Cones {
        words,
        bits: Some(bits),
    }
}

fn eval_cone(
    compiled: &Compiled,
    cone: &Cone<'_>,
    planes: &mut [Plane],
    dirty: &mut Vec<usize>,
    fault_gate: usize,
    forced: Option<(usize, Ternary)>,
) {
    walk_cone(compiled, cone, |index| {
        let gate = &compiled.gates[index];
        let pin = if index == fault_gate { forced } else { None };
        planes[gate.output] = gate_plane(gate, planes, pin);
        dirty.push(gate.output);
    });
}

/// 一个引脚的判定状态；两个极性各有一个 witness，另有本门输出的"两极同形"标记。
struct PinProbe {
    compiled_gate: usize,
    input_index: usize,
    signal: usize,
    live: bool,
    witness: [Option<u64>; 2],
    same: bool,
}

impl PinProbe {
    fn settled(&self) -> bool {
        if self.same {
            return false;
        }
        // 死逻辑两极都不会有 witness（改不到主输出），同形一旦被打破就没有下文。
        !self.live || (self.witness[0].is_some() && self.witness[1].is_some())
    }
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
    let mut baseline = vec![Plane::default(); compiled.signal_count];
    let mut dirty: Vec<usize> = Vec::new();

    let live: Vec<bool> = compiled
        .gates
        .iter()
        .map(|gate| reachable.contains(circuit.gates[gate.original].output.name()))
        .collect();
    let cones = build_cones(&compiled, &live);

    let mut probes: Vec<PinProbe> = Vec::new();
    for (gate_index, gate) in circuit.gates.iter().enumerate() {
        if gate.kind == GateKind::Const {
            continue;
        }
        let compiled_gate = compiled.original_to_compiled[gate_index];
        for input_index in 0..gate.inputs.len() {
            probes.push(PinProbe {
                compiled_gate,
                input_index,
                signal: compiled.gates[compiled_gate].output,
                live: live[compiled_gate],
                witness: [None, None],
                same: true,
            });
        }
    }

    for chunk in 0..chunks {
        let start = chunk * ROWS;
        let rows = (total - start).min(ROWS);
        let used = used_mask(rows);
        fill_binary_planes(&compiled, start, rows, &mut planes);
        eval_gates(&compiled, &mut planes, None);
        baseline.copy_from_slice(&planes);

        for probe in probes.iter_mut() {
            if probe.settled() {
                continue;
            }
            let cone = cone_of(&cones, probe.compiled_gate);
            let mut first = Plane::default();
            for (polarity, stuck) in [Ternary::False, Ternary::True].into_iter().enumerate() {
                let found = probe.witness[polarity].is_some();
                if !probe.same && found {
                    continue;
                }
                for slot in dirty.drain(..) {
                    planes[slot] = baseline[slot];
                }
                let forced = (probe.input_index < compiled.gates[probe.compiled_gate].arity)
                    .then_some((probe.input_index, stuck));
                eval_cone(
                    &compiled,
                    &cone,
                    &mut planes,
                    &mut dirty,
                    probe.compiled_gate,
                    forced,
                );
                let plane = planes[probe.signal];
                if polarity == 0 {
                    first = plane;
                } else if probe.same && plane != first {
                    probe.same = false;
                }
                if found {
                    continue;
                }
                let mut diff = 0u64;
                for &output in &compiled.output_slots {
                    let got = planes[output];
                    let want = baseline[output];
                    diff |= (got.pos ^ want.pos) | (got.neg ^ want.neg);
                }
                diff &= used;
                if diff != 0 {
                    probe.witness[polarity] = Some((start + diff.trailing_zeros() as usize) as u64);
                }
            }
        }
    }

    let mut redundant: Vec<GateSignalPair> = Vec::new();
    let mut faults: Vec<Fault> = Vec::new();
    let mut cursor = 0usize;
    for gate in &circuit.gates {
        if gate.kind == GateKind::Const {
            continue;
        }
        for (input_index, probe) in gate.inputs.iter().enumerate() {
            let state = &probes[cursor];
            cursor += 1;
            debug_assert_eq!(state.input_index, input_index);
            if state.same {
                redundant.push((gate.output.name().to_string(), probe.name().to_string()));
            }
            for (polarity, stuck) in [Ternary::False, Ternary::True].into_iter().enumerate() {
                let observable = state.witness[polarity].is_some();
                let reason = if observable {
                    None
                } else if state.same {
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
                    witness: state.witness[polarity],
                    reason,
                });
            }
        }
    }
    Ok((redundant, faults))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::circuit::types::Propagation;
    use crate::circuit::{Circuit, Gate, Signal, analyze, sim::propagate};

    fn sig(name: &str) -> Signal {
        Signal::new(name)
    }

    fn random_circuit(inputs: usize, gates: usize, seed: u64) -> Circuit {
        let mut circuit = Circuit::new(format!("random-{seed}"));
        for index in 0..inputs {
            circuit.add_input(sig(&format!("v{index}")));
        }
        let mut state = seed | 1;
        let mut next = || {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            state
        };
        for index in 0..gates {
            let pool = inputs + index;
            let a = next() as usize % pool;
            let b = next() as usize % pool;
            let name_of = |slot: usize| {
                if slot < inputs {
                    format!("v{slot}")
                } else {
                    format!("n{}", slot - inputs)
                }
            };
            let kind = match next() % 6 {
                0 => GateKind::And,
                1 => GateKind::Or,
                2 => GateKind::Xor,
                3 => GateKind::Nand,
                4 => GateKind::Nor,
                _ => GateKind::Buf,
            };
            let ins = if kind == GateKind::Buf {
                vec![sig(&name_of(a))]
            } else {
                vec![sig(&name_of(a)), sig(&name_of(b))]
            };
            circuit.add_gate(Gate::new(kind, ins, sig(&format!("n{index}"))));
        }
        circuit.add_output(sig(&format!("n{}", gates - 1)));
        if gates > 1 {
            circuit.add_output(sig("n0"));
        }
        circuit
    }

    /// 把某门的某个引脚换成常量，其余结构不动（故障的独立口径）。
    fn inject(circuit: &Circuit, gate: usize, pin: usize, value: Ternary) -> Circuit {
        let mut copy = circuit.clone();
        let name = format!("__fault_{gate}_{pin}");
        copy.gates[gate].inputs[pin] = sig(&name);
        copy.gates.insert(0, Gate::constant(value, sig(&name)));
        copy
    }

    fn run(circuit: &Circuit, alg: Algebra, mask: u64) -> Propagation {
        let assignment = circuit.decode_binary(mask).expect("mask");
        propagate(circuit, &assignment, alg).expect("propagate")
    }

    #[test]
    fn fault_report_matches_scalar_simulation() {
        for (inputs, gates, seed) in [(2usize, 3usize, 1u64), (3, 4, 2), (3, 7, 3), (4, 6, 4)] {
            let circuit = random_circuit(inputs, gates, seed);
            let total = 1u64 << inputs;
            for alg in [Algebra::Kleene, Algebra::Lukasiewicz, Algebra::Bochvar] {
                let report = analyze(&circuit, alg).expect("analyze");
                let baseline: Vec<Propagation> =
                    (0..total).map(|mask| run(&circuit, alg, mask)).collect();
                let mut expected: Vec<(String, String, Ternary, bool, Option<u64>)> = Vec::new();
                let mut redundant: Vec<(String, String)> = Vec::new();
                for (gate_index, gate) in circuit.gates.iter().enumerate() {
                    if gate.kind == GateKind::Const {
                        continue;
                    }
                    for (pin, probe) in gate.inputs.iter().enumerate() {
                        let mut own: [Vec<Ternary>; 2] = [Vec::new(), Vec::new()];
                        let mut witness = [None; 2];
                        for (polarity, stuck) in
                            [Ternary::False, Ternary::True].into_iter().enumerate()
                        {
                            let faulted = inject(&circuit, gate_index, pin, stuck);
                            for (mask, base) in baseline.iter().enumerate() {
                                let got = run(&faulted, alg, mask as u64);
                                own[polarity].push(got.signals[gate.output.name()]);
                                let differs = circuit.outputs.iter().any(|output| {
                                    got.outputs[output.name()] != base.outputs[output.name()]
                                });
                                if differs && witness[polarity].is_none() {
                                    witness[polarity] = Some(mask as u64);
                                }
                            }
                        }
                        if own[0] == own[1] {
                            redundant
                                .push((gate.output.name().to_string(), probe.name().to_string()));
                        }
                        for (polarity, stuck) in
                            [Ternary::False, Ternary::True].into_iter().enumerate()
                        {
                            expected.push((
                                gate.output.name().to_string(),
                                probe.name().to_string(),
                                stuck,
                                witness[polarity].is_some(),
                                witness[polarity],
                            ));
                        }
                    }
                }
                let got: Vec<(String, String, Ternary, bool, Option<u64>)> = report
                    .faults
                    .iter()
                    .map(|fault| {
                        (
                            fault.gate.clone(),
                            fault.input.clone(),
                            fault.stuck_at,
                            fault.observable,
                            fault.witness,
                        )
                    })
                    .collect();
                assert_eq!(got, expected, "inputs={inputs} gates={gates} alg={alg:?}");
                assert_eq!(
                    report.redundant_inputs.len(),
                    redundant.len(),
                    "冗余条目数应一致"
                );
                for entry in &redundant {
                    assert!(
                        report.redundant_inputs.contains(entry),
                        "缺少冗余条目 {entry:?}（inputs={inputs} gates={gates}）"
                    );
                }
            }
        }
    }
}
