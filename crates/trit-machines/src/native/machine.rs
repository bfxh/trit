//! Small-step executor for the NTVM-1 native ternary vector machine.
//!
//! The machine owns nine 81-lane ternary registers, 243 words of ternary data
//! memory, a program counter, a scalar flag trit, and a native `BR3` three-way
//! branch. All state is ternary-native; the Rust host never expands a word
//! into `Vec<Trit>`.

use super::asm::Op;
use super::synth::quick::QuickTable;
use super::word::{MEM_WORDS, REGS, Trit, TritWord};

/// Runtime failure. Every failure is fail-closed: no partial result is returned as success.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Fault {
    /// Program counter ran past the instruction list or a branch target was outside it.
    PcOutOfBounds,
    /// A register operand was outside `0..9`.
    RegisterOutOfRange,
    /// A memory operand was outside `0..243`.
    AddressOutOfRange,
    /// Fuel ran out before `HALT`.
    StepLimit,
}

/// Successful execution summary.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RunReport {
    /// Number of fetched instructions, including `HALT`.
    pub steps: u64,
    /// Scalar flag set by the last `DOT3`/`SUM3`.
    pub flag: Trit,
    /// Always `true` on success.
    pub halted: bool,
}

/// NTVM-1 machine state.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Machine {
    regs: [TritWord; REGS],
    mem: [TritWord; MEM_WORDS],
    pub(crate) pc: usize,
    flag: Trit,
    pub(crate) steps: u64,
}

impl Default for Machine {
    fn default() -> Self {
        Self::new()
    }
}

impl Machine {
    /// Create a zeroed machine (`pc = 0`, all words `Z`, flag `Z`).
    pub fn new() -> Self {
        Self {
            regs: [TritWord::ZERO; REGS],
            mem: [TritWord::ZERO; MEM_WORDS],
            pc: 0,
            flag: Trit::Zero,
            steps: 0,
        }
    }

    /// Load one data-memory word. Panics if `addr >= 243`.
    pub fn set_mem(&mut self, addr: usize, value: TritWord) {
        assert!(addr < MEM_WORDS, "memory address {addr} out of range");
        self.mem[addr] = value;
    }

    /// Read one data-memory word. Panics if `addr >= 243`.
    pub fn mem(&self, addr: usize) -> TritWord {
        assert!(addr < MEM_WORDS, "memory address {addr} out of range");
        self.mem[addr]
    }

    /// Read one vector register. Panics if `idx >= 9`.
    pub fn reg(&self, idx: usize) -> TritWord {
        assert!(idx < REGS, "register {idx} out of range");
        self.regs[idx]
    }

    /// Scalar flag trit.
    pub fn flag(&self) -> Trit {
        self.flag
    }

    /// Full data-memory view for inspection or host bridges.
    pub fn memory(&self) -> &[TritWord; MEM_WORDS] {
        &self.mem
    }

    fn get_reg(&self, idx: u8) -> Result<TritWord, Fault> {
        self.regs
            .get(usize::from(idx))
            .copied()
            .ok_or(Fault::RegisterOutOfRange)
    }

    fn set_reg(&mut self, idx: u8, value: TritWord) -> Result<(), Fault> {
        *self
            .regs
            .get_mut(usize::from(idx))
            .ok_or(Fault::RegisterOutOfRange)? = value;
        Ok(())
    }

    fn mem_addr(addr: u8) -> Result<usize, Fault> {
        let addr = usize::from(addr);
        (addr < MEM_WORDS)
            .then_some(addr)
            .ok_or(Fault::AddressOutOfRange)
    }

    fn jump(&mut self, target: u8, program_len: usize) -> Result<(), Fault> {
        let target = usize::from(target);
        (target < program_len)
            .then_some(())
            .ok_or(Fault::PcOutOfBounds)?;
        self.pc = target;
        Ok(())
    }

    /// Execute `program` from the current machine state until `HALT` or
    /// `fuel` instructions have been fetched.
    ///
    /// The machine state (`regs`, `mem`, `flag`) persists for inspection
    /// after a successful run. `pc` is not reset automatically; reuse a fresh
    /// [`Machine::new`] to start another independent run.
    pub fn run(&mut self, program: &[Op], fuel: u64) -> Result<RunReport, Fault> {
        self.run_with_quick(program, fuel, None)
    }

    pub(crate) fn run_with_quick(
        &mut self,
        program: &[Op],
        fuel: u64,
        quick: Option<&QuickTable>,
    ) -> Result<RunReport, Fault> {
        self.steps = 0;
        loop {
            if self.steps >= fuel {
                return Err(Fault::StepLimit);
            }
            if let Some(table) = quick
                && let Some((span, replacement)) = table.lookup(program, self.pc, fuel - self.steps)
            {
                super::synth::quick::apply_replacement(&mut self.regs, replacement);
                self.steps += span as u64;
                self.pc += span;
                continue;
            }
            let Some(&op) = program.get(self.pc) else {
                return Err(Fault::PcOutOfBounds);
            };
            self.steps += 1;
            match op {
                Op::Load { dst, addr } => {
                    let value = self.mem[Self::mem_addr(addr)?];
                    self.set_reg(dst, value)?;
                    self.pc += 1;
                }
                Op::Store { src, addr } => {
                    let value = self.get_reg(src)?;
                    self.mem[Self::mem_addr(addr)?] = value;
                    self.pc += 1;
                }
                Op::Splat { dst, value } => {
                    self.set_reg(dst, TritWord::splat(value))?;
                    self.pc += 1;
                }
                Op::Neg { dst, src } => {
                    let value = self.get_reg(src)?.neg();
                    self.set_reg(dst, value)?;
                    self.pc += 1;
                }
                Op::And { dst, a, b }
                | Op::Or { dst, a, b }
                | Op::Xor { dst, a, b }
                | Op::Add3 { dst, a, b }
                | Op::Mul3 { dst, a, b } => {
                    let (left, right) = (self.get_reg(a)?, self.get_reg(b)?);
                    let value = match op {
                        Op::And { .. } => left.and(right),
                        Op::Or { .. } => left.or(right),
                        Op::Xor { .. } => left.xor(right),
                        Op::Add3 { .. } => left.add3(right),
                        _ => left.mul3(right),
                    };
                    self.set_reg(dst, value)?;
                    self.pc += 1;
                }
                Op::Dot3 { dst, a, b } => {
                    let value = self.get_reg(a)?.dot3(self.get_reg(b)?);
                    self.set_reg(dst, TritWord::splat(value))?;
                    self.flag = value;
                    self.pc += 1;
                }
                Op::Sum3 { dst, src } => {
                    let value = self.get_reg(src)?.sum3();
                    self.set_reg(dst, TritWord::splat(value))?;
                    self.flag = value;
                    self.pc += 1;
                }
                Op::Br3 { neg, zero, pos } => {
                    let target = match self.flag {
                        Trit::Neg => neg,
                        Trit::Zero => zero,
                        Trit::Pos => pos,
                    };
                    self.jump(target, program.len())?;
                }
                Op::Jmp { target } => self.jump(target, program.len())?,
                Op::Halt => {
                    return Ok(RunReport {
                        steps: self.steps,
                        flag: self.flag,
                        halted: true,
                    });
                }
            }
        }
    }
}
