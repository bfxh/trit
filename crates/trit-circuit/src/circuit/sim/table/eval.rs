use trit_core::value::Ternary;

use super::{Compiled, CompiledGate, Plane};

pub(super) fn gate_plane(
    gate: &CompiledGate,
    planes: &[Plane],
    forced: Option<(usize, Ternary)>,
) -> Plane {
    match gate.arity {
        0 => Plane::constant(gate.const_value),
        1 => {
            let a = match forced {
                Some((0, value)) => Plane::constant(value),
                _ => planes[gate.inputs[0]],
            };
            let mut out = Plane::default();
            for (state, value) in gate.lut.iter().take(3).enumerate() {
                let bits = a.select(state);
                match value {
                    Ternary::True => out.pos |= bits,
                    Ternary::False => out.neg |= bits,
                    Ternary::Unknown => {}
                }
            }
            out
        }
        _ => {
            let a = match forced {
                Some((0, value)) => Plane::constant(value),
                _ => planes[gate.inputs[0]],
            };
            let b = match forced {
                Some((1, value)) => Plane::constant(value),
                _ => planes[gate.inputs[1]],
            };
            let left = [a.select(0), a.select(1), a.select(2)];
            let right = [b.select(0), b.select(1), b.select(2)];
            let mut out = Plane::default();
            for (row, left_bits) in left.iter().enumerate() {
                for (column, right_bits) in right.iter().enumerate() {
                    let bits = left_bits & right_bits;
                    match gate.lut[row * 3 + column] {
                        Ternary::True => out.pos |= bits,
                        Ternary::False => out.neg |= bits,
                        Ternary::Unknown => {}
                    }
                }
            }
            out
        }
    }
}

pub(super) fn eval_gates(
    compiled: &Compiled,
    planes: &mut [Plane],
    fault: Option<(usize, usize, Ternary)>,
) {
    for gate in &compiled.gates {
        let forced = match fault {
            Some((original, pin, value)) if original == gate.original && pin < gate.arity => {
                Some((pin, value))
            }
            _ => None,
        };
        let value = gate_plane(gate, planes, forced);
        planes[gate.output] = value;
    }
}
