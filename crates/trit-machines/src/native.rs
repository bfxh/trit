//! NTVM-1: native ternary vector execution model (experimental).
//!
//! The machine exposes ternary primitives directly instead of asking a
//! binary ISA to emulate each trit with two rails and extra instructions:
//! - an 81-lane (`3^4`) balanced-trit word where negation is both K3 NOT and
//!   balanced `-x`;
//! - native lane-wise K3 logic and `F3` arithmetic;
//! - native `DOT3` / `SUM3` reductions over all 81 lanes;
//! - a three-way `BR3` branch on a scalar flag trit;
//! - canonical 5-trit tryte encoding (`1.6 bits/trit`), 9 registers, 243 words
//!   of memory, and programs of at most 243 instructions.
//!   See `docs/research/TRIT-NATIVE-MACHINE.md` for the Lean model, the
//!   binary baseline, and the measured boundary: this is an ISA/execution-model
//!   prototype running on a binary host, not a claim about ternary silicon.

pub mod asm;
pub mod machine;
pub mod text;
pub mod word;

pub use asm::{AsmError, MAX_INSNS, Op, decode, encode};
pub use machine::{Fault, Machine, RunReport};
pub use text::{TextError, assemble, disassemble};
pub use word::{LANES, MEM_WORDS, REGS, Trit, TritWord};

#[cfg(test)]
mod tests;
