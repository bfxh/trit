//! `--verify-c` 的构建期记录：调用 direct 对拍并把结果写回 verified 段。

use std::path::Path;

use anyhow::Result;
use serde_json::{Value, json};

use crate::direct;

pub(super) fn verify_and_record(
    out_dir: &Path,
    vars: &[String],
    rows: usize,
    verified: &mut Value,
) -> Result<()> {
    let result = direct::verify(out_dir, vars, rows)?;
    verified["c"] = json!({
        "backend": "direct",
        "function": "f",
        "rows": rows,
        "result": result,
    });
    Ok(())
}
