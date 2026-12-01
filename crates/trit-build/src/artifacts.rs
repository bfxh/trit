//! 产物层：`expr.txt` / `truth.csv` / `truth.tritbin` / `lookup.c` / `direct.c` / `design.v`。
//!
//! 从 `main.rs` 拆出来：主流程只负责“算”，这里只负责“写”。大表文本走流式写，
//! 小产物整块写；manifest 元数据与缓存 blob 都由 `ArtifactStore` 统一承接。

mod backend;
mod emit;
mod tables;
mod text;
mod write;

pub(crate) use backend::{Backend, DirectSource};
pub(crate) use emit::{EmitRequest, emit_artifacts};
#[cfg(test)]
pub(crate) use tables::{write_lookup_c, write_truth_csv};
pub(crate) use write::{output_json, write_artifact};
