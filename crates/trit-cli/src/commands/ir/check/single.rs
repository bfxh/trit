//! 单份复核：输出与批量之前逐字一致（`OK` / `FAIL` 一行，失败退出 1）。

use std::path::Path;

use anyhow::Result;
use serde_json::json;

use super::{body, inspect};

pub(super) fn run(path: &Path, json_out: bool) -> Result<()> {
    match inspect(path) {
        Ok((name, report)) => {
            if json_out {
                println!("{}", body(None, &report));
            } else {
                println!("OK   {name}：{report}");
            }
            Ok(())
        }
        Err((name, error)) => {
            if json_out {
                println!("{}", json!({"ok": false, "error": error}));
            } else {
                println!("FAIL {name}：{error}");
            }
            std::process::exit(1)
        }
    }
}
