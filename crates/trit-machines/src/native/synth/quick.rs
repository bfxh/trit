//! Strict-mode quick fragments: validated straight-line replacement blocks.
//!
//! A fragment records the exact original program it was built for, the
//! original PC it starts at and how many original instructions it covers. It
//! applies only when the program matches, control arrives at that original PC,
//! and the remaining fuel covers the whole span; the replacement's instructions
//! are counted as the original logical steps and execution resumes at the next
//! original PC. Anything else runs the original interpreter unchanged.

use crate::native::machine::{Fault, Machine, RunReport};
use crate::native::word::{REGS, TritWord};

use super::{K3_ROUNDS, k3_candidate_13, k3_chain_program};

use crate::native::asm::Op;

#[derive(Debug, Clone, PartialEq, Eq)]
struct QuickFragment {
    program: Vec<Op>,
    start: usize,
    span: usize,
    replacement: Vec<Op>,
}

/// Validated table of straight-line quick fragments.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct QuickTable {
    fragments: Vec<QuickFragment>,
}

fn valid_reg(reg: u8) -> bool {
    usize::from(reg) < REGS
}

fn pure_alu(op: Op) -> bool {
    match op {
        Op::Splat { dst, .. } => valid_reg(dst),
        Op::Neg { dst, src } => valid_reg(dst) && valid_reg(src),
        Op::And { dst, a, b }
        | Op::Or { dst, a, b }
        | Op::Xor { dst, a, b }
        | Op::Add3 { dst, a, b }
        | Op::Mul3 { dst, a, b } => valid_reg(dst) && valid_reg(a) && valid_reg(b),
        _ => false,
    }
}

fn has_internal_entry(program: &[Op], start: usize, end: usize) -> bool {
    program.iter().any(|op| {
        let targets: [Option<usize>; 3] = match *op {
            Op::Jmp { target } => [Some(usize::from(target)), None, None],
            Op::Br3 { neg, zero, pos } => [
                Some(usize::from(neg)),
                Some(usize::from(zero)),
                Some(usize::from(pos)),
            ],
            _ => [None; 3],
        };
        targets
            .into_iter()
            .flatten()
            .any(|target| target > start && target < end)
    })
}

impl QuickTable {
    /// Build a table with the single `k3_chain` fragment when `program` is
    /// exactly that 24-round benchmark program; otherwise return `None`.
    pub fn for_k3_chain(program: &[Op]) -> Option<Self> {
        let expected = k3_chain_program(K3_ROUNDS);
        if program != expected.as_slice() {
            return None;
        }
        let candidate = k3_candidate_13();
        let replacement = candidate.get(3..11)?;
        let mut table = Self::default();
        table
            .insert(&expected, 3, 4 * K3_ROUNDS as usize, replacement)
            .then_some(table)
    }

    /// Insert a fragment replacing `program[start..start + span]` with
    /// `replacement`. Rejects empty spans, impure or out-of-range operations,
    /// overlapping entries, and any program branch into the span's interior.
    pub fn insert(
        &mut self,
        program: &[Op],
        start: usize,
        span: usize,
        replacement: &[Op],
    ) -> bool {
        let Some(end) = start.checked_add(span) else {
            return false;
        };
        if span == 0 || end > program.len() || replacement.is_empty() {
            return false;
        }
        if !program[start..end].iter().all(|&op| pure_alu(op))
            || !replacement.iter().all(|&op| pure_alu(op))
        {
            return false;
        }
        if has_internal_entry(program, start, end) {
            return false;
        }
        if self
            .fragments
            .iter()
            .any(|entry| start < entry.start + entry.span && entry.start < end)
        {
            return false;
        }
        self.fragments.push(QuickFragment {
            program: program.to_vec(),
            start,
            span,
            replacement: replacement.to_vec(),
        });
        true
    }

    /// Run `program` from `machine`'s current state with this table. Fuel,
    /// faults, logical steps and the original PC all follow `Machine::run`.
    pub fn run(
        &self,
        machine: &mut Machine,
        program: &[Op],
        fuel: u64,
    ) -> Result<RunReport, Fault> {
        machine.run_with_quick(program, fuel, Some(self))
    }

    /// `(start, span, replacement_len)` for each entry, in insertion order.
    pub fn entries(&self) -> Vec<(usize, usize, usize)> {
        self.fragments
            .iter()
            .map(|entry| (entry.start, entry.span, entry.replacement.len()))
            .collect()
    }

    pub(crate) fn lookup(
        &self,
        program: &[Op],
        pc: usize,
        remaining_fuel: u64,
    ) -> Option<(usize, &[Op])> {
        self.fragments
            .iter()
            .find(|entry| {
                entry.start == pc
                    && remaining_fuel >= entry.span as u64
                    && entry.program.as_slice() == program
            })
            .map(|entry| (entry.span, entry.replacement.as_slice()))
    }
}

/// Apply a validated pure-ALU replacement block to the register file.
pub(crate) fn apply_replacement(regs: &mut [TritWord; REGS], ops: &[Op]) {
    for &op in ops {
        match op {
            Op::Splat { dst, value } => regs[usize::from(dst)] = TritWord::splat(value),
            Op::Neg { dst, src } => {
                regs[usize::from(dst)] = regs[usize::from(src)].neg();
            }
            Op::And { dst, a, b } => {
                let value = regs[usize::from(a)].and(regs[usize::from(b)]);
                regs[usize::from(dst)] = value;
            }
            Op::Or { dst, a, b } => {
                let value = regs[usize::from(a)].or(regs[usize::from(b)]);
                regs[usize::from(dst)] = value;
            }
            Op::Xor { dst, a, b } => {
                let value = regs[usize::from(a)].xor(regs[usize::from(b)]);
                regs[usize::from(dst)] = value;
            }
            Op::Add3 { dst, a, b } => {
                let value = regs[usize::from(a)].add3(regs[usize::from(b)]);
                regs[usize::from(dst)] = value;
            }
            Op::Mul3 { dst, a, b } => {
                let value = regs[usize::from(a)].mul3(regs[usize::from(b)]);
                regs[usize::from(dst)] = value;
            }
            _ => unreachable!("validated quick fragment contains only pure ALU ops"),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::native::word::{MEM_WORDS, Trit};

    fn machine(x: Trit, y: Trit, z: Trit) -> Machine {
        let mut machine = Machine::new();
        machine.set_mem(0, TritWord::splat(x));
        machine.set_mem(1, TritWord::splat(y));
        machine.set_mem(2, TritWord::splat(z));
        machine
    }

    #[test]
    fn quick_table_preserves_semantics_for_every_input_and_fuel() {
        let program = k3_chain_program(K3_ROUNDS);
        let table = QuickTable::for_k3_chain(&program).expect("k3 quick table");
        assert_eq!(table.entries(), vec![(3, 96, 8)]);
        assert!(QuickTable::for_k3_chain(&[]).is_none());
        let mut checked = 0usize;
        for x in Trit::ALL {
            for y in Trit::ALL {
                for z in Trit::ALL {
                    for fuel in 0..=102u64 {
                        let mut original = machine(x, y, z);
                        let mut fast = machine(x, y, z);
                        let expected = original.run(&program, fuel);
                        let got = table.run(&mut fast, &program, fuel);
                        assert_eq!(got, expected, "fuel={fuel} input=({x:?},{y:?},{z:?})");
                        assert_eq!(fast.pc, original.pc, "pc fuel={fuel}");
                        assert_eq!(fast.steps, original.steps, "steps fuel={fuel}");
                        assert_eq!(fast.flag(), original.flag(), "flag fuel={fuel}");
                        for reg in 0..REGS {
                            assert_eq!(fast.reg(reg), original.reg(reg), "r{reg} fuel={fuel}");
                        }
                        for addr in 0..MEM_WORDS {
                            assert_eq!(
                                fast.mem(addr),
                                original.mem(addr),
                                "mem[{addr}] fuel={fuel}"
                            );
                        }
                        checked += 1;
                    }
                }
            }
        }
        assert_eq!(checked, 27 * 103);
    }

    #[test]
    fn quick_table_fuel_boundaries_stop_at_the_original_pc() {
        let program = k3_chain_program(K3_ROUNDS);
        let table = QuickTable::for_k3_chain(&program).expect("k3 quick table");
        for (fuel, stop_at, ok) in [
            (0u64, 0usize, false),
            (98, 98, false),
            (99, 99, false),
            (100, 100, false),
            (101, 100, true),
        ] {
            let mut fast = machine(Trit::Pos, Trit::Pos, Trit::Zero);
            let got = table.run(&mut fast, &program, fuel);
            assert_eq!(got.is_ok(), ok, "fuel={fuel}");
            assert_eq!(fast.pc, stop_at, "fuel={fuel}");
            assert_eq!(fast.steps, if ok { 101 } else { fuel }, "fuel={fuel}");
        }
    }

    #[test]
    fn quick_fragment_applies_replacement_and_counts_span_steps() {
        let program = [
            Op::Splat {
                dst: 0,
                value: Trit::Pos,
            },
            Op::Splat {
                dst: 1,
                value: Trit::Pos,
            },
            Op::Halt,
        ];
        let mut table = QuickTable::default();
        assert!(table.insert(
            &program,
            0,
            2,
            &[Op::Splat {
                dst: 0,
                value: Trit::Neg
            }]
        ));
        let mut fast = Machine::new();
        let got = table.run(&mut fast, &program, 3).expect("halt");
        assert_eq!(got.steps, 3);
        assert_eq!(fast.steps, 3);
        assert_eq!(fast.pc, 2);
        assert_eq!(fast.reg(0), TritWord::splat(Trit::Neg));
        assert_eq!(fast.reg(1), TritWord::ZERO);

        let mut short = Machine::new();
        assert_eq!(table.run(&mut short, &program, 1), Err(Fault::StepLimit));
        assert_eq!(short.reg(0), TritWord::splat(Trit::Pos));
        assert_eq!(short.pc, 1);
    }

    #[test]
    fn quick_table_rejects_impure_unsafe_or_internally_entered_entries() {
        let program = [
            Op::Splat {
                dst: 0,
                value: Trit::Pos,
            },
            Op::Splat {
                dst: 1,
                value: Trit::Pos,
            },
            Op::Halt,
        ];
        let mut table = QuickTable::default();
        assert!(!table.insert(&program, 0, 2, &[]));
        assert!(!table.insert(&program, 0, 2, &[Op::Load { dst: 0, addr: 0 }]));
        assert!(!table.insert(&program, 0, 2, &[Op::And { dst: 9, a: 0, b: 1 }]));
        assert!(!table.insert(
            &program,
            0,
            3,
            &[Op::Splat {
                dst: 0,
                value: Trit::Pos
            }]
        ));
        assert!(table.insert(&program, 0, 2, &[Op::Neg { dst: 0, src: 0 }]));
        assert!(!table.insert(&program, 1, 2, &[Op::Neg { dst: 1, src: 1 }]));
        let branchy = [
            Op::Jmp { target: 2 },
            Op::Splat {
                dst: 0,
                value: Trit::Pos,
            },
            Op::Splat {
                dst: 1,
                value: Trit::Pos,
            },
            Op::Halt,
        ];
        let mut other = QuickTable::default();
        assert!(!other.insert(
            &branchy,
            1,
            2,
            &[Op::Splat {
                dst: 0,
                value: Trit::Pos
            }]
        ));
    }

    #[test]
    fn quick_table_falls_back_when_the_program_version_changes() {
        let program = k3_chain_program(K3_ROUNDS);
        let table = QuickTable::for_k3_chain(&program).expect("k3 quick table");
        let mut altered = program.clone();
        altered[10] = Op::Splat {
            dst: 3,
            value: Trit::Zero,
        };
        let mut fast = machine(Trit::Pos, Trit::Neg, Trit::Zero);
        let mut original = machine(Trit::Pos, Trit::Neg, Trit::Zero);
        let got = table.run(&mut fast, &altered, 101);
        let expected = original.run(&altered, 101);
        assert_eq!(got, expected);
        assert_eq!(fast.pc, original.pc);
        assert_eq!(fast.reg(0), original.reg(0));
    }
}
