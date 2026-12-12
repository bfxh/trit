//! 命令行入口：`verify <方案.json>`、`scan <目录>` 与 `self-check`。

mod report;
mod scan;

use std::process::ExitCode;

use trit_tensor::{Scheme, catalog, certify};

const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

fn main() -> ExitCode {
    dispatch(std::env::args().skip(1).collect())
}

fn dispatch(args: Vec<String>) -> ExitCode {
    match args.first().map(String::as_str) {
        Some("verify") => verify_command(&args[1..]),
        Some("scan") => scan::run(&args[1..]),
        Some("self-check") | None => self_check(),
        Some("-h" | "--help") => {
            usage();
            ExitCode::SUCCESS
        }
        Some(other) => {
            eprintln!("未知子命令：{other}");
            usage();
            ExitCode::from(2)
        }
    }
}

fn usage() {
    println!(
        "用法：\n  trit-tensor verify <方案.json> [--json]   精确验证一个方案\n  trit-tensor scan <目录>                  验证目录树里的每个方案，按比值从省到贵排表\n  trit-tensor self-check [--json]          跑内置样例（Strassen / 朴素 / 张量积）"
    );
}

fn verify_command(args: &[String]) -> ExitCode {
    let mut path = None;
    let mut json = false;
    for arg in args {
        match arg.as_str() {
            "--json" => json = true,
            other if other.starts_with("--") => {
                eprintln!("未知选项：{other}");
                return ExitCode::from(2);
            }
            other => path = Some(other.to_owned()),
        }
    }
    let Some(path) = path else {
        eprintln!("缺少方案文件路径");
        return ExitCode::from(2);
    };
    let text = match std::fs::read_to_string(&path) {
        Ok(text) => text,
        Err(error) => {
            eprintln!("读取失败：{error}");
            return ExitCode::from(2);
        }
    };
    let scheme = match catalog::parse(&text) {
        Ok(scheme) => scheme,
        Err(error) => {
            eprintln!("方案非法：{error}");
            return ExitCode::from(2);
        }
    };
    let cert = match certify(&scheme) {
        Ok(cert) => cert,
        Err(error) => {
            eprintln!("验证失败：{error}");
            return ExitCode::from(2);
        }
    };
    report::print(&cert, json);
    if cert.ok {
        ExitCode::SUCCESS
    } else {
        ExitCode::from(1)
    }
}

fn self_check() -> ExitCode {
    let mut failed = false;
    for (name, text) in [("Strassen 2×2×2", STRASSEN), ("朴素 2×2×2", NAIVE)] {
        match Scheme::from_json(text) {
            Ok(scheme) => match certify(&scheme) {
                Ok(cert) => {
                    println!("{name}：{}", report::headline(&cert));
                    failed |= !cert.ok;
                }
                Err(error) => {
                    println!("{name}：错误 {error}");
                    failed = true;
                }
            },
            Err(error) => {
                println!("{name}：错误 {error}");
                failed = true;
            }
        }
    }
    let base = match Scheme::from_json(STRASSEN) {
        Ok(scheme) => scheme,
        Err(error) => {
            println!("Strassen 载入失败：{error}");
            return ExitCode::from(2);
        }
    };
    for level in 2..=3 {
        let mut composed = base.clone();
        for _ in 1..level {
            match composed.kron(&base) {
                Ok(next) => composed = next,
                Err(error) => {
                    println!("{level} 级张量积失败：{error}");
                    return ExitCode::from(2);
                }
            }
        }
        match certify(&composed) {
            Ok(cert) => {
                println!("{level} 级张量积：{}", report::headline(&cert));
                failed |= !cert.ok;
            }
            Err(error) => {
                println!("{level} 级张量积：错误 {error}");
                failed = true;
            }
        }
    }
    if failed {
        ExitCode::from(1)
    } else {
        ExitCode::SUCCESS
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unknown_subcommand_is_a_usage_error() {
        assert_eq!(dispatch(vec!["oops".to_owned()]), ExitCode::from(2));
        assert_eq!(dispatch(vec!["scan".to_owned()]), ExitCode::from(2));
        assert_eq!(dispatch(vec![]), ExitCode::SUCCESS);
    }
}
