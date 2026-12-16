//! 生成并复核 `.tspec` 的 C / Lean 产物。
//!
//! ```text
//! cargo run -p trit-ir --example tspec_emit -- crates/trit-ir/examples/maj3.tspec
//! cargo run -p trit-ir --example tspec_emit -- crates/trit-ir/examples/maj3.tspec --out-dir F:\tmp\tspec --check
//! ```
//!
//! `--check` 会在本机找到 `cc` / `lean` 时真的编译、真的证明：
//! C 自测程序打印的真值表要和 Rust 侧逐位一致，Lean 文件要能过 `decide`。

use std::fs;
use std::path::Path;
use std::process::{Command, ExitCode};

fn main() -> ExitCode {
    let mut args = std::env::args().skip(1);
    let Some(path) = args.next() else {
        eprintln!("用法：tspec_emit <file.tspec> [--out-dir DIR] [--check]");
        return ExitCode::FAILURE;
    };
    let mut out_dir = None;
    let mut check = false;
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--out-dir" => out_dir = args.next(),
            "--check" => check = true,
            other => {
                eprintln!("未知参数 `{other}`");
                return ExitCode::FAILURE;
            }
        }
    }

    let text = match fs::read_to_string(&path) {
        Ok(text) => text,
        Err(err) => {
            eprintln!("读不到 {path}：{err}");
            return ExitCode::FAILURE;
        }
    };
    let report = match trit_ir::spec::check(&text) {
        Ok(report) => report,
        Err(err) => {
            eprintln!("复核失败：{err}");
            return ExitCode::FAILURE;
        }
    };
    let bundle = match trit_ir::emit::build(&text) {
        Ok(bundle) => bundle,
        Err(err) => {
            eprintln!("生成失败：{err}");
            return ExitCode::FAILURE;
        }
    };
    println!("{report}（真值串 {} 位）", bundle.truth.len());
    for artifact in [&bundle.c, &bundle.lean] {
        println!(
            "  {:?}: {} 字节，往返 {} 节点，正文首段 `{}`",
            artifact.target,
            artifact.bytes,
            artifact.nodes,
            first_body_line(&artifact.text)
        );
    }

    let dir = out_dir.unwrap_or_else(|| ".".to_string());
    let stem = Path::new(&path)
        .file_stem()
        .map(|stem| stem.to_string_lossy().to_string())
        .unwrap_or_else(|| "spec".to_string());
    let c_path = Path::new(&dir).join(format!("{stem}.c"));
    let lean_path = Path::new(&dir).join(format!("{stem}.lean"));
    if let Err(err) = fs::write(&c_path, &bundle.c.text) {
        eprintln!("写 {} 失败：{err}", c_path.display());
        return ExitCode::FAILURE;
    }
    if let Err(err) = fs::write(&lean_path, &bundle.lean.text) {
        eprintln!("写 {} 失败：{err}", lean_path.display());
        return ExitCode::FAILURE;
    }
    println!("写出 {} 与 {}", c_path.display(), lean_path.display());

    if check && !run_checks(&c_path, &lean_path, &bundle.truth) {
        return ExitCode::FAILURE;
    }
    ExitCode::SUCCESS
}

fn first_body_line(text: &str) -> String {
    let mut lines = text
        .lines()
        .skip_while(|line| !line.contains("trit-body-begin"));
    lines.next();
    lines
        .next()
        .map(|line| line.trim().trim_end_matches(';').to_string())
        .unwrap_or_default()
}

fn run_checks(c_path: &Path, lean_path: &Path, truth: &str) -> bool {
    let mut ok = true;
    if let Some(cc) = which(&["cc", "gcc", "clang"]) {
        let exe = c_path.with_extension("exe");
        let build = Command::new(&cc)
            .arg("-std=c99")
            .arg("-DTRIT_SELFTEST")
            .arg("-o")
            .arg(&exe)
            .arg(c_path)
            .output();
        match build {
            Ok(out) if out.status.success() => match Command::new(&exe).output() {
                Ok(run) => {
                    let got = String::from_utf8_lossy(&run.stdout).trim().to_string();
                    if got == truth {
                        println!("C 自测：{cc} 编译并跑出 {} 位，与 Rust 逐位一致", got.len());
                    } else {
                        println!("C 自测：真值表不一致\n  期望 {truth}\n  实际 {got}");
                        ok = false;
                    }
                }
                Err(err) => {
                    println!("C 自测：跑不起来 {err}");
                    ok = false;
                }
            },
            Ok(out) => {
                println!("C 自测：编译失败\n{}", String::from_utf8_lossy(&out.stderr));
                ok = false;
            }
            Err(err) => {
                println!("C 自测：调不起 {cc}：{err}");
                ok = false;
            }
        }
    } else {
        println!("C 自测：本机没有 cc/gcc/clang，跳过");
    }

    if let Some(lean) = which(&["lean"]) {
        match Command::new(&lean).arg(lean_path).output() {
            Ok(out) if out.status.success() => println!("Lean：{lean} 编译通过，`decide` 收尾"),
            Ok(out) => {
                println!(
                    "Lean：编译失败\n{}{}",
                    String::from_utf8_lossy(&out.stdout),
                    String::from_utf8_lossy(&out.stderr)
                );
                ok = false;
            }
            Err(err) => {
                println!("Lean：调不起 {lean}：{err}");
                ok = false;
            }
        }
    } else {
        println!("Lean：本机没有 lean，跳过");
    }
    ok
}

fn which(names: &[&str]) -> Option<String> {
    let path = std::env::var_os("PATH")?;
    for dir in std::env::split_paths(&path) {
        for name in names {
            for suffix in ["", ".exe"] {
                let candidate = dir.join(format!("{name}{suffix}"));
                if candidate.is_file() {
                    return Some(candidate.to_string_lossy().to_string());
                }
            }
        }
    }
    None
}
