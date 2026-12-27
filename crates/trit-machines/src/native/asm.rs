//! NTVM-1 instruction set and tryte-packed binary encoding.
//!
//! Every instruction starts with a 5-trit tryte (one byte, value `0..=242`,
//! `1.6 bits/trit`). Regular instructions take 2 trytes (`10` trits):
//! `code = opcode + 27 * arg`, split as `low = code % 243`, `high = code / 243`.
//! `BR3` takes 4 trytes: an opcode tryte followed by three 5-trit targets.
//!
//! Programs have at most `3^5 = 243` instructions; branch targets are
//! instruction indices `0..=242`.

use super::word::{REGS, Trit};

/// Maximum number of instructions in one NTVM-1 program.
pub const MAX_INSNS: usize = 243;

const TRYTE: usize = 243;
const OP_LOAD: u8 = 0;
const OP_STORE: u8 = 1;
const OP_SPLAT: u8 = 2;
const OP_NEG: u8 = 3;
const OP_AND: u8 = 4;
const OP_OR: u8 = 5;
const OP_XOR: u8 = 6;
const OP_ADD3: u8 = 7;
const OP_MUL3: u8 = 8;
const OP_DOT3: u8 = 9;
const OP_SUM3: u8 = 10;
const OP_BR3: u8 = 11;
const OP_JMP: u8 = 12;
const OP_HALT: u8 = 13;
const OP_LIMIT: u8 = 14;

/// One NTVM-1 instruction.
///
/// Register operands are `0..=8`; memory addresses and jump targets are
/// `0..=242`. The executor re-checks these ranges so hand-built `Op` values
/// fail closed too.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Op {
    /// `regs[dst] = mem[addr]`.
    Load { dst: u8, addr: u8 },
    /// `mem[addr] = regs[src]`.
    Store { src: u8, addr: u8 },
    /// `regs[dst] = broadcast(value)`.
    Splat { dst: u8, value: Trit },
    /// Native negation: K3 NOT and balanced negation in one instruction.
    Neg { dst: u8, src: u8 },
    /// Lane-wise Kleene AND.
    And { dst: u8, a: u8, b: u8 },
    /// Lane-wise Kleene OR.
    Or { dst: u8, a: u8, b: u8 },
    /// Lane-wise Kleene XOR.
    Xor { dst: u8, a: u8, b: u8 },
    /// Lane-wise F3 addition.
    Add3 { dst: u8, a: u8, b: u8 },
    /// Lane-wise F3 multiplication.
    Mul3 { dst: u8, a: u8, b: u8 },
    /// F3 dot product of two 81-lane registers; broadcasts the scalar to
    /// `dst` and sets the machine flag.
    Dot3 { dst: u8, a: u8, b: u8 },
    /// F3 sum of all lanes of `src`; broadcasts the scalar to `dst` and sets
    /// the machine flag.
    Sum3 { dst: u8, src: u8 },
    /// Three-way branch on the flag: `Neg`, `Zero`, or `Pos` target.
    Br3 { neg: u8, zero: u8, pos: u8 },
    /// Unconditional jump to an instruction index.
    Jmp { target: u8 },
    /// Stop execution successfully.
    Halt,
}

/// Encoding or decoding failure.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AsmError {
    /// More than 243 instructions.
    TooManyInstructions,
    /// Byte stream ended inside an instruction.
    Truncated,
    /// A byte outside the canonical tryte range `0..=242`.
    InvalidTryte(u8),
    /// Opcode outside the defined instruction set.
    InvalidOpcode(u8),
    /// Operand range or unused trit field is not canonical.
    NonCanonical,
    /// Register, address, or branch target out of range.
    OutOfRange,
}

fn check_reg(reg: u8) -> Result<(), AsmError> {
    if usize::from(reg) < REGS {
        Ok(())
    } else {
        Err(AsmError::OutOfRange)
    }
}

fn check_addr(addr: u8) -> Result<(), AsmError> {
    if usize::from(addr) < TRYTE {
        Ok(())
    } else {
        Err(AsmError::OutOfRange)
    }
}

fn check_target(target: u8) -> Result<(), AsmError> {
    if usize::from(target) < MAX_INSNS {
        Ok(())
    } else {
        Err(AsmError::OutOfRange)
    }
}

fn push_regular(out: &mut Vec<u8>, opcode: u8, arg: usize) {
    let code = usize::from(opcode) + 27 * arg;
    out.push((code % TRYTE) as u8);
    out.push((code / TRYTE) as u8);
}

fn encode_op(op: Op, out: &mut Vec<u8>) -> Result<(), AsmError> {
    match op {
        Op::Load { dst, addr } => {
            check_reg(dst)?;
            check_addr(addr)?;
            push_regular(out, OP_LOAD, usize::from(dst) + 9 * usize::from(addr));
        }
        Op::Store { src, addr } => {
            check_reg(src)?;
            check_addr(addr)?;
            push_regular(out, OP_STORE, usize::from(src) + 9 * usize::from(addr));
        }
        Op::Splat { dst, value } => {
            check_reg(dst)?;
            push_regular(
                out,
                OP_SPLAT,
                usize::from(dst) + 9 * usize::from(value.code()),
            );
        }
        Op::Neg { dst, src } => {
            check_reg(dst)?;
            check_reg(src)?;
            push_regular(out, OP_NEG, usize::from(dst) + 9 * usize::from(src));
        }
        Op::And { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_AND, arg);
        }
        Op::Or { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_OR, arg);
        }
        Op::Xor { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_XOR, arg);
        }
        Op::Add3 { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_ADD3, arg);
        }
        Op::Mul3 { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_MUL3, arg);
        }
        Op::Dot3 { dst, a, b } => {
            let arg = binary_arg(dst, a, b)?;
            push_regular(out, OP_DOT3, arg);
        }
        Op::Sum3 { dst, src } => {
            check_reg(dst)?;
            check_reg(src)?;
            push_regular(out, OP_SUM3, usize::from(dst) + 9 * usize::from(src));
        }
        Op::Br3 { neg, zero, pos } => {
            check_target(neg)?;
            check_target(zero)?;
            check_target(pos)?;
            out.extend_from_slice(&[OP_BR3, neg, zero, pos]);
        }
        Op::Jmp { target } => {
            check_target(target)?;
            push_regular(out, OP_JMP, usize::from(target));
        }
        Op::Halt => push_regular(out, OP_HALT, 0),
    }
    Ok(())
}

fn binary_arg(dst: u8, a: u8, b: u8) -> Result<usize, AsmError> {
    check_reg(dst)?;
    check_reg(a)?;
    check_reg(b)?;
    Ok(usize::from(dst) + 9 * usize::from(a) + 81 * usize::from(b))
}

/// Encode a program into canonical tryte bytes (2 bytes per regular
/// instruction, 4 bytes per `BR3`).
pub fn encode(ops: &[Op]) -> Result<Vec<u8>, AsmError> {
    if ops.len() > MAX_INSNS {
        return Err(AsmError::TooManyInstructions);
    }
    let mut out = Vec::with_capacity(ops.len() * 2 + 8);
    for &op in ops {
        encode_op(op, &mut out)?;
    }
    Ok(out)
}

fn decode_regular(opcode: u8, arg: usize) -> Result<Op, AsmError> {
    let dst = (arg % 9) as u8;
    let rest = arg / 9;
    match opcode {
        OP_LOAD => Ok(Op::Load {
            dst,
            addr: rest as u8,
        }),
        OP_STORE => Ok(Op::Store {
            src: dst,
            addr: rest as u8,
        }),
        OP_SPLAT => {
            let value = Trit::from_code(rest as u8).ok_or(AsmError::NonCanonical)?;
            Ok(Op::Splat { dst, value })
        }
        OP_NEG => {
            if rest >= REGS {
                return Err(AsmError::NonCanonical);
            }
            Ok(Op::Neg {
                dst,
                src: rest as u8,
            })
        }
        OP_AND | OP_OR | OP_XOR | OP_ADD3 | OP_MUL3 | OP_DOT3 => {
            if rest >= 81 {
                return Err(AsmError::NonCanonical);
            }
            let a = (rest % 9) as u8;
            let b = (rest / 9) as u8;
            Ok(match opcode {
                OP_AND => Op::And { dst, a, b },
                OP_OR => Op::Or { dst, a, b },
                OP_XOR => Op::Xor { dst, a, b },
                OP_ADD3 => Op::Add3 { dst, a, b },
                OP_MUL3 => Op::Mul3 { dst, a, b },
                _ => Op::Dot3 { dst, a, b },
            })
        }
        OP_SUM3 => {
            if rest >= REGS {
                return Err(AsmError::NonCanonical);
            }
            Ok(Op::Sum3 {
                dst,
                src: rest as u8,
            })
        }
        OP_JMP => {
            if arg >= MAX_INSNS {
                return Err(AsmError::NonCanonical);
            }
            Ok(Op::Jmp { target: arg as u8 })
        }
        OP_HALT => {
            if arg != 0 {
                return Err(AsmError::NonCanonical);
            }
            Ok(Op::Halt)
        }
        _ => Err(AsmError::InvalidOpcode(opcode)),
    }
}

/// Decode canonical tryte bytes back into instructions.
pub fn decode(bytes: &[u8]) -> Result<Vec<Op>, AsmError> {
    let mut ops = Vec::new();
    let mut i = 0usize;
    while i < bytes.len() {
        if ops.len() >= MAX_INSNS {
            return Err(AsmError::TooManyInstructions);
        }
        let first = bytes[i];
        if usize::from(first) >= TRYTE {
            return Err(AsmError::InvalidTryte(first));
        }
        let opcode = first % 27;
        let low = usize::from(first / 27);
        if opcode == OP_BR3 {
            if low != 0 || i + 3 >= bytes.len() {
                return Err(if low != 0 {
                    AsmError::NonCanonical
                } else {
                    AsmError::Truncated
                });
            }
            let neg = bytes[i + 1];
            let zero = bytes[i + 2];
            let pos = bytes[i + 3];
            for value in [neg, zero, pos] {
                if usize::from(value) >= TRYTE {
                    return Err(AsmError::InvalidTryte(value));
                }
            }
            ops.push(Op::Br3 { neg, zero, pos });
            i += 4;
        } else {
            if opcode >= OP_LIMIT {
                return Err(AsmError::InvalidOpcode(opcode));
            }
            if i + 1 >= bytes.len() {
                return Err(AsmError::Truncated);
            }
            let second = bytes[i + 1];
            if usize::from(second) >= TRYTE {
                return Err(AsmError::InvalidTryte(second));
            }
            let arg = low + 9 * usize::from(second);
            ops.push(decode_regular(opcode, arg)?);
            i += 2;
        }
    }
    Ok(ops)
}
