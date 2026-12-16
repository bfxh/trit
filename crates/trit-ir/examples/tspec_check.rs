//! 跑一份 `.tspec`：解析、构 IR、全枚举复核。
//!
//! ```text
//! cargo run -p trit-ir --example tspec_check -- crates/trit-ir/examples/maj3.tspec
//! ```

use std::process::ExitCode;

fn main() -> ExitCode {
    let Some(path) = std::env::args().nth(1) else {
        eprintln!("用法：tspec_check <file.tspec>");
        return ExitCode::FAILURE;
    };
    let text = match std::fs::read_to_string(&path) {
        Ok(text) => text,
        Err(err) => {
            eprintln!("读不到 {path}：{err}");
            return ExitCode::FAILURE;
        }
    };
    match trit_ir::spec::check(&text) {
        Ok(report) => {
            println!("{report}");
            ExitCode::SUCCESS
        }
        Err(err) => {
            eprintln!("{err}");
            ExitCode::FAILURE
        }
    }
}
