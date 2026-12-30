//! 产物层：`expr.txt` / `truth.csv` / `truth.tritbin` / `lookup.c` / `direct.c` / `design.v`。
//! 主流程只负责“算”，这里只负责“写”；大表文本走流式写，小产物整块写。

mod backend;
mod emit;
mod lookup;
mod tables;
mod text;
mod write;

pub(crate) use backend::{Backend, DirectSource};
pub(crate) use emit::{EmitRequest, emit_artifacts};
pub(crate) use write::{output_json, write_artifact};
#[cfg(test)]
pub(crate) use {lookup::write_lookup_c, tables::write_truth_csv};
