//! `ir` 子命令：生成与复核 IR 证书（节点表 + 真值表指纹）。

use std::path::PathBuf;

use anyhow::{Context, Result};
use clap::{Args, Subcommand};
use trit_ir::Ir;
use trit_ir::cert;

/// `trit ir` 的两个动作。
#[derive(Debug, Subcommand)]
pub(crate) enum IrCommand {
    /// 把表达式编成 IR，写出证书（节点表 + `3^n` 真值串）。
    Cert(CertArgs),
    /// 复核证书：重建 DAG、重算真值表并逐位比对；不符退出码 1。
    Check(CheckArgs),
}

/// `cert` 的参数。
#[derive(Debug, Args)]
pub(crate) struct CertArgs {
    /// 表达式，例如 `(a & b) | c`。
    expression: String,
    /// 输出文件；省略则打印到 stdout。
    #[arg(long, short = 'o', value_name = "FILE")]
    out: Option<PathBuf>,
}

/// `check` 的参数。
#[derive(Debug, Args)]
pub(crate) struct CheckArgs {
    /// 证书文件路径。
    path: PathBuf,
    /// 机器可读输出。
    #[arg(long)]
    json: bool,
}

pub(crate) fn cmd_ir(cmd: &IrCommand, algebra: &str) -> Result<()> {
    match cmd {
        IrCommand::Cert(args) => certify(args, algebra),
        IrCommand::Check(args) => check(args),
    }
}

fn certify(args: &CertArgs, algebra: &str) -> Result<()> {
    let alg = crate::resolve_algebra(algebra)?;
    let expr = crate::parse_expr(&args.expression)?;
    let ir = Ir::from_expr(&expr)?;
    let text = cert::render(&ir, alg)?;
    let digits = text
        .rsplit_once("truth ")
        .map_or(0, |(_, tail)| tail.trim().len());
    match &args.out {
        Some(path) => {
            trit_fsguard::save::write(path, &text, "IR 证书").map_err(anyhow::Error::msg)?;
            println!(
                "写入 {}：{} 节点，{} 位真值串（{}）",
                path.display(),
                ir.node_count(),
                digits,
                algebra
            );
        }
        None => print!("{text}"),
    }
    Ok(())
}

fn check(args: &CheckArgs) -> Result<()> {
    let text = std::fs::read_to_string(&args.path)
        .with_context(|| format!("读不了 {}", args.path.display()))?;
    match cert::check(&text) {
        Ok(report) => {
            if args.json {
                println!(
                    "{}",
                    serde_json::json!({
                        "ok": true,
                        "algebra": format!("{:?}", report.algebra),
                        "vars": report.vars.len(),
                        "nodes": report.nodes,
                        "root": report.root,
                        "assignments": report.assignments,
                    })
                );
            } else {
                println!("OK   {}：{report}", args.path.display());
            }
            Ok(())
        }
        Err(err) => {
            if args.json {
                println!(
                    "{}",
                    serde_json::json!({"ok": false, "error": err.to_string()})
                );
            } else {
                println!("FAIL {}：{err}", args.path.display());
            }
            std::process::exit(1);
        }
    }
}
