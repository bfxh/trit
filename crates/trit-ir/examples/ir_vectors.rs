//! 输出 IR 证书向量：`<路径>\t<代数>\t<真值串>\t<节点表>`。
//!
//! 供 `scripts/ir_align.py` 与 Lean 侧（`lean/scripts/ir_vectors.lean`）逐字比对：同一份证书文本，
//! Rust 检查器先复核，Lean 从文本独立解析、独立重算；四列必须完全一致，Lean 不读这里的解析结果。

use std::fs;
use std::process::ExitCode;

fn field<'a>(text: &'a str, name: &str) -> &'a str {
    text.lines()
        .find_map(|line| line.strip_prefix(name))
        .unwrap_or_default()
        .trim()
}

fn main() -> ExitCode {
    let paths: Vec<String> = std::env::args().skip(1).collect();
    if paths.is_empty() {
        eprintln!("用法：ir_vectors <cert>...");
        return ExitCode::FAILURE;
    }
    for path in &paths {
        let text = match fs::read_to_string(path) {
            Ok(text) => text,
            Err(err) => {
                eprintln!("读不到 {path}：{err}");
                return ExitCode::FAILURE;
            }
        };
        if let Err(err) = trit_ir::cert::check(&text) {
            eprintln!("{path}: {err}");
            return ExitCode::FAILURE;
        }
        let skeleton = trit_ir::skeleton::skeleton(&text).expect("节点表读不出来");
        println!(
            "{path}\t{}\t{}\t{skeleton}",
            field(&text, "algebra "),
            field(&text, "truth ")
        );
    }
    ExitCode::SUCCESS
}
