//! crate 根的公开重导出；分类只为让 `lib.rs` 保持可读，公开路径不变。

#[cfg(feature = "std")]
pub use crate::algebra::Algebra;
#[cfg(feature = "std")]
pub use crate::ast::{Expr, VarNameError};
#[cfg(feature = "std")]
pub use crate::bits::{BitPlane, TriBit, TruthTable};
#[cfg(feature = "std")]
pub use crate::bulk::{TriVec, TriVecError};
#[cfg(feature = "std")]
pub use crate::limits::{LimitError, Limits, check_expr, check_vars, checked_pow3};
#[cfg(feature = "std")]
pub use crate::parser::Parser;
#[cfg(feature = "std")]
pub use crate::topology::{TernaryEdge, TernaryTopology, TopologyError};
#[cfg(feature = "std")]
pub use crate::tristate::{
    BusError, LaneConflict, TriState, TriStateBus, TriStateConflict, TriStateDriver,
    resolve_drivers,
};
pub use crate::value::Ternary;
