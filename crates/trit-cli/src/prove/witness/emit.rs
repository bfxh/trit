//! 赋值反例的输出与复核：渲染、写证书、`--check` 重算。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};

use super::super::source::parse_source;
use super::super::{PExpr, ProveArgs, base_json, emit, report};
use super::{POINTS, Witness, eval, render_point, search};
use crate::output::Format;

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
        "point": {"x": found.point[0], "y": found.point[1], "z": found.point[2]},
        "lhs": found.lhs.to_string(),
        "rhs": found.rhs.to_string(),
    });
    json["certificate"] = json!({
        "kind": "witness",
        "point": {"x": found.point[0], "y": found.point[1], "z": found.point[2]},
        "lhs": found.lhs.to_string(),
        "rhs": found.rhs.to_string(),
    });
    let mut text = String::new();
    let _ = writeln!(text, "证伪：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：整数赋值（{point}）");
    let _ = writeln!(text, "  反例：左 = {}，右 = {}", found.lhs, found.rhs);
    let _ = writeln!(text, "  强度：整数上一定不等（代入即可手算复核）");
    emit(&json, &text, opts)?;
    std::process::exit(2)
}

/// 显式 `--witness`：只跑赋值搜索。找到就退出 2，找不到退出 1 并说明「抽样不是证明」。
pub(crate) fn run_witness(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let lhs = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    if let Some(found) = search(&lhs, &rhs) {
        return emit_witness(&found, left, right, &lhs, &rhs, "witness", opts);
    }
    let mut json = base_json("witness", left, right, None);
    json["verdict"] = json!("unknown");
    json["strength"] = json!("none");
    json["route"] = json!("witness");
    json["reason"] = json!({"kind": "no-witness", "points": POINTS.len()});
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：整数赋值（每个变量 {} 个点）", POINTS.len());
    let _ = writeln!(text, "  原因：这些赋值点上两侧都相等");
    let _ = writeln!(text, "  提示：抽样不等于证明；换 --int 或默认流水线继续");
    emit(&json, &text, opts)?;
    std::process::exit(1)
}

/// 复核一份赋值证书：按证书里的点重新代入，两侧都算得出来且不等才算通过。这一层
/// 不需要信任「当初是怎么找到这个点的」——反例的价值就在于代入即可手算。
pub(crate) fn check_witness(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    if verdict != "refuted" {
        bail!("证书结论 {verdict:?} 不是反例；赋值证书只记录证伪");
    }
    let point = &value["counterexample"]["point"];
    let point = [
        point["x"].as_i64().context("反例缺少 point.x")?,
        point["y"].as_i64().context("反例缺少 point.y")?,
        point["z"].as_i64().context("反例缺少 point.z")?,
    ];
    let lhs = parse_source(lhs_src)?;
    let rhs = parse_source(rhs_src)?;
    let left = eval(&lhs, &point).context("代入左侧失败（溢出、除零或除不尽）")?;
    let right = eval(&rhs, &point).context("代入右侧失败（溢出、除零或除不尽）")?;
    if left == right {
        bail!(
            "证书声称反例，但代入 x={}, y={}, z={} 后两侧都等于 {left}",
            point[0],
            point[1],
            point[2]
        );
    }
    let recorded = &value["counterexample"];
    if recorded["lhs"].as_str() != Some(&left.to_string())
        || recorded["rhs"].as_str() != Some(&right.to_string())
    {
        bail!("证书里的数值与复算结果不一致：左 = {left}，右 = {right}");
    }
    report(
        Ok("refuted"),
        &format!("整数赋值（x={}, y={}, z={}）", point[0], point[1], point[2]),
        format,
    )
}
