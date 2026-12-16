//! 赋值网格的输出：反例、完备证成，以及分派这几种结论。

use std::fmt::Write as _;

use anyhow::{Context, Result};
use serde_json::json;

use super::super::source::parse_source;
use super::super::{PExpr, ProveArgs, base_json, emit};
use super::missed::{Missed, emit_missed};
use super::point::{point_json, render_point};
use super::{Outcome, Witness, decide};

/// 输出反例并退出 2。`route` 区分「流水线里顺手找到」与「用户点名 `--witness`」。
pub(crate) fn emit_witness(
    found: &Witness,
    left: &str,
    right: &str,
    lhs: &PExpr,
    rhs: &PExpr,
    route: &str,
    opts: &ProveArgs,
) -> Result<()> {
    let point = render_point(found, lhs, rhs);
    let mut json = base_json("witness", left, right, None);
    json["verdict"] = json!("refuted");
    json["strength"] = json!("integer");
    json["route"] = json!(route);
    json["counterexample"] = json!({
        "kind": "integer-witness",
        "point": point_json(&found.point),
        "lhs": found.lhs.to_string(),
        "rhs": found.rhs.to_string(),
    });
    json["certificate"] = json["counterexample"].clone();
    json["certificate"]["kind"] = json!("witness");
    let mut text = String::new();
    let _ = writeln!(text, "证伪：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：整数赋值（{point}）");
    let _ = writeln!(text, "  反例：左 = {}，右 = {}", found.lhs, found.rhs);
    let _ = writeln!(text, "  强度：整数上一定不等（代入即可手算复核）");
    emit(&json, &text, opts)?;
    std::process::exit(2)
}

/// 完备网格证成：`d + 1` 个点定住一个 `d` 次单变量，逐变量归纳，覆盖即恒等。
fn emit_proved(
    points: usize,
    degs: &[u32],
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    let mut json = base_json("witness", left, right, None);
    json["verdict"] = json!("proven");
    json["strength"] = json!("integer");
    json["route"] = json!("witness");
    json["certificate"] = json!({"kind": "grid", "degs": degs, "points": points});
    let mut text = String::new();
    let _ = writeln!(text, "证成：{left} ≡ {right}");
    let _ = writeln!(text, "  后端：整数赋值网格（{points} 点，每点都算得出来）");
    let _ = writeln!(text, "  强度：有理函数恒等（完备网格，不是抽样）");
    let _ = writeln!(
        text,
        "  依据：各变量取到 次数+1 个点，d+1 点定住 d 次单变量，逐变量归纳"
    );
    let _ = writeln!(text, "  证书：grid（可复核：按同一网格重算）");
    emit(&json, &text, opts)?;
    Ok(())
}

/// 显式 `--witness`：网格撑得起就判完（0 证成 / 2 证伪），撑不起只报抽样（1 判不了）。
pub(crate) fn run_witness(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let lhs = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    match decide(&lhs, &rhs, opts.witness_deep, opts.limits.witness_points) {
        Outcome::Refuted(found) => emit_witness(&found, left, right, &lhs, &rhs, "witness", opts),
        Outcome::Proved { points, degs } => emit_proved(points, &degs, left, right, opts),
        Outcome::Incomplete { points, failed } => {
            emit_missed(&Missed::overflow(points, failed), left, right, opts)
        }
        Outcome::Sampled => {
            let deep = if opts.witness_deep {
                "深扫6点/全变量"
            } else {
                "宽扫3点，深扫6点/前四个"
            };
            emit_missed(&Missed::sampled(deep), left, right, opts)
        }
    }
}
