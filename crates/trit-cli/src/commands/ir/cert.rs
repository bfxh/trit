//! `trit ir cert`：把表达式编成 IR，写出证书（节点表 + `3^n` 真值串）。

use anyhow::Result;
use trit_ir::Ir;
use trit_ir::cert;

use super::CertArgs;

pub(super) fn run(args: &CertArgs, algebra: &str) -> Result<()> {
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
