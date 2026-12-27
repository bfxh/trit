//! 三值等价的 dual-rail + SAT 符号化判定，以及可独立复算的 UNSAT 证明证书。
#![forbid(unsafe_code)]

pub mod cert;
mod encoder;
pub mod symbolic;
pub use symbolic::{
    EncodingSize, SymbolicError, encoding_size, equivalent_symbolic, equivalent_symbolic_with,
    minimal_counterexample, premise_counterexample, satisfiable,
};
