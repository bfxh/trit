//! `ir` 子命令：生成与复核 IR 证书（节点表 + 真值表指纹）。

use std::path::PathBuf;

use anyhow::Result;
use clap::{Args, Subcommand};
use trit_ir::Ir;
use trit_ir::cert;

mod check;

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
    /// 证书路径，可给多份；写 `-` 从标准输入读。
    #[arg(value_name = "FILE", num_args = 1..)]
    paths: Vec<PathBuf>,
    /// 机器可读输出。
    #[arg(long)]
    json: bool,
}

pub(crate) fn cmd_ir(cmd: &IrCommand, algebra: &str) -> Result<()> {
    match cmd {
        IrCommand::Cert(args) => certify(args, algebra),
        IrCommand::Check(args) => check::run(args),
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
