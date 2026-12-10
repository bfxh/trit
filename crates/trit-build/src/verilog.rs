//! M1：Verilog 子集前端（复用 `trit-circuit`）+ 双链路真值表对拍。
//!
//! 解析交给 `trit-circuit::parse_verilog`（与 BLIF/AIGER 共用门模型）；
//! 本模块只负责：选主输出、跑 `propagate`（K3/Ł3/B3）、与 `.tri` 链路逐行对拍。

use std::fs;
use std::path::Path;

use anyhow::{Context, Result, bail};
use trit_circuit::{Circuit, parse_verilog};
use trit_core::Algebra;
use trit_core::value::Ternary;

/// 一个 Verilog 设计在 3^n 组输入下的输出序列，外加原网表（`direct` 后端用）。
pub struct Design {
    pub name: String,
    pub inputs: Vec<String>,
    pub output: String,
    pub table: Vec<Ternary>,
    /// 原样保留的组合网表；`--backend direct|both` 从这里降 `direct.c`。
    pub circuit: Circuit,
}

/// 解析 + 穷举仿真。
pub fn load(path: &Path, output: Option<&str>, alg: Algebra, max_vars: u32) -> Result<Design> {
    let text = fs::read_to_string(path).with_context(|| format!("读 {} 失败", path.display()))?;
    let circuit = parse_verilog(&text)
        .map_err(|error| anyhow::anyhow!("Verilog 解析失败（{}）：{error}", path.display()))?;
    let output = match output {
        Some(name) => name.to_string(),
        None => match circuit.outputs.as_slice() {
            [single] => single.name().to_string(),
            many => bail!(
                "设计有 {} 个输出，必须用 --output 指定（可选：{}）",
                many.len(),
                many.iter().map(|s| s.name()).collect::<Vec<_>>().join(", ")
            ),
        },
    };
    if !circuit.outputs.iter().any(|s| s.name() == output) {
        bail!(
            "没有名为 {output:?} 的输出（可选：{}）",
            circuit
                .outputs
                .iter()
                .map(|s| s.name())
                .collect::<Vec<_>>()
                .join(", ")
        );
    }
    let inputs: Vec<String> = circuit
        .inputs
        .iter()
        .map(|s| s.name().to_string())
        .collect();
    if inputs.len() as u32 > max_vars {
        bail!(
            "输入数 {} 超过构建穷举上限 {max_vars}（3^n 会爆）",
            inputs.len()
        );
    }
    let count = 3u64
        .checked_pow(inputs.len() as u32)
        .context("输入太多，3^n 溢出")?;
    // 位并行真值表：一次编译网表，64 行一块；不再对每一行重跑
    // `validate + 拓扑排序 + 字符串 BTreeMap`。行序与 `bitplan::table` 相同。
    let table: Vec<Ternary> = trit_circuit::simulate_output(&circuit, &output, alg)
        .map_err(|error| anyhow::anyhow!("仿真 {output} 失败：{error}"))?
        .with_context(|| format!("输出 {output} 不是网表的主输出"))?;
    if table.len() as u64 != count {
        bail!("仿真行数 {} 与 3^{} 不一致", table.len(), inputs.len());
    }
    Ok(Design {
        name: circuit.name.clone(),
        inputs,
        output,
        table,
        circuit,
    })
}

/// 与 `.tri` 表达式链路逐行对拍。
pub fn cross_check(design: &Design, expression: &trit_core::Expr, alg: Algebra) -> Result<()> {
    let expr_vars = expression.variables();
    if expr_vars.len() != design.inputs.len() {
        bail!(
            "变量数不一致：表达式 {} 个（{}），设计 {} 个（{}）",
            expr_vars.len(),
            expr_vars.join(","),
            design.inputs.len(),
            design.inputs.join(",")
        );
    }
    for var in &expr_vars {
        if !design.inputs.contains(var) {
            bail!(
                "表达式变量 {var:?} 不在设计的输入里（设计输入：{}）",
                design.inputs.join(",")
            );
        }
    }
    // 表达式侧也走位并行真值表，不再逐行建 Assignment 再标量求值。
    let expected = crate::bitplan::table(expression, &design.inputs, alg, 1)?;
    if expected.len() != design.table.len() {
        bail!(
            "两条链路的行数不一致：设计 {} 行，表达式 {} 行",
            design.table.len(),
            expected.len()
        );
    }
    for (code, (actual, wanted)) in design.table.iter().zip(&expected).enumerate() {
        if actual != wanted {
            bail!(
                "两条链路不一致：code={code} 设计({})={actual:?} 表达式={wanted:?}",
                design.output
            );
        }
    }
    Ok(())
}
