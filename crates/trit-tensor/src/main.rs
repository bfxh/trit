//! 命令行入口：`verify <方案.json>` 与 `self-check`。

use std::process::ExitCode;

use trit_tensor::{Certificate, Scheme, catalog, certify};

const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.first().map(String::as_str) {
        Some("verify") => verify_command(&args[1..]),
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
    println!("用法：");
    println!("  trit-tensor verify <方案.json> [--json]   精确验证一个方案");
    println!("  trit-tensor self-check [--json]          跑内置样例（Strassen / 朴素 / 张量积）");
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
    report(&cert, json);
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
                    println!("{name}：{}", headline(&cert));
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
                println!("{level} 级张量积：{}", headline(&cert));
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

fn report(cert: &Certificate, json: bool) {
    if json {
        match serde_json::to_string_pretty(&cert.to_json()) {
            Ok(text) => println!("{text}"),
            Err(error) => eprintln!("输出 JSON 失败：{error}"),
        }
    } else {
        println!("{}", headline(cert));
        if let Some(bad) = &cert.first_bad {
            println!(
                "  坏点：(i={}, j={}, l={}) 得 {}，应为 1",
                bad.i, bad.j, bad.l, bad.got
            );
        }
    }
}

fn headline(cert: &Certificate) -> String {
    let state = if cert.ok { "OK" } else { "FAIL" };
    let exponent = match cert.exponent {
        Some(value) => format!("{value:.6}"),
        None => "-".to_owned(),
    };
    format!(
        "{state} {}×{}×{} rank {}（比值 {:.6}，指数 {exponent}）；加 {}（线性 {} + 输出 {}）；系数 ≤{} bit；检查 {}/{} 三元组",
        cert.m,
        cert.n,
        cert.k,
        cert.rank,
        cert.ratio,
        cert.additions,
        cert.linear_adds,
        cert.output_adds,
        cert.max_coeff_bits,
        cert.checked,
        cert.total
    )
}
