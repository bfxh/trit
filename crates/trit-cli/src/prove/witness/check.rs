//! `--check` 的赋值证书复核：反例代入重算，完备网格按记下的次数重跑。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{VAR_COUNT, Var};

use super::super::report;
use super::eval;
use super::point::point_from_json;
use super::scan::{self, Outcome};
use crate::output::Format;
use crate::prove::PExpr;
use crate::prove::source::parse_source;

pub(crate) fn check_witness(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let lhs = parse_source(lhs_src)?;
    let rhs = parse_source(rhs_src)?;
    match verdict {
        "refuted" => check_refuted(value, &lhs, &rhs, format),
        "proven" => check_grid(value, &lhs, &rhs, format),
        other => bail!("赋值证书结论 {other:?} 既不是反例也不是完备网格"),
    }
}

/// 反例只要代入能复算就行——这一层不信任「当初怎么找到这个点」。
fn check_refuted(value: &Value, lhs: &PExpr, rhs: &PExpr, format: Format) -> Result<()> {
    let point = point_from_json(&value["counterexample"]["point"])?;
    let left = eval(lhs, &point).context("代入左侧失败（溢出、除零或除不尽）")?;
    let right = eval(rhs, &point).context("代入右侧失败（溢出、除零或除不尽）")?;
    if left == right {
        let shown: Vec<String> = (0..point.len())
            .filter(|&axis| axis < 3 || point[axis] != 0)
            .map(|axis| format!("{}={}", Var(axis as u8).name(), point[axis]))
            .collect();
        bail!(
            "证书声称反例，但代入 {} 后两侧都等于 {left}",
            shown.join(", ")
        );
    }
    let recorded = &value["counterexample"];
    if recorded["lhs"].as_str() != Some(&left.to_string())
        || recorded["rhs"].as_str() != Some(&right.to_string())
    {
        bail!("证书里的数值与复算结果不一致：左 = {left}，右 = {right}");
    }
    let shown = format!("整数赋值（x={}, y={}, z={}）", point[0], point[1], point[2]);
    report(Ok("refuted"), &shown, format)
}

/// 完备网格的证书不记「谁来算」，只记次数和点数。次数先从源码重算一遍再比对：
/// 否则把次数改小、把网格改短，就能让一个不恒等的式子过审。
fn check_grid(value: &Value, lhs: &PExpr, rhs: &PExpr, format: Format) -> Result<()> {
    let certificate = &value["certificate"];
    let recorded = degs_from_json(&certificate["degs"])?;
    let points = usize::try_from(certificate["points"].as_u64().context("证书缺少 points")?)?;
    let truth = scan::bounds(lhs, rhs).context("这式子含除法，没有次数上界，完备网格不成立")?;
    if truth != recorded {
        bail!("证书里的次数 {recorded:?} 与复算出的上界 {truth:?} 不一致");
    }
    match scan::rerun(lhs, rhs, &truth, points) {
        Some(Outcome::Proved { .. }) => report(Ok("proven"), "witness", format),
        Some(Outcome::Refuted(found)) => {
            bail!("证书声称网格穷举过，但点 {:?} 上两侧不等", found.point)
        }
        Some(Outcome::Incomplete { failed, .. }) => {
            bail!("网格有 {failed} 点求值溢出，穷举不成立")
        }
        _ => bail!("证书里的点数与次数算出来的网格不一致"),
    }
}

fn degs_from_json(value: &Value) -> Result<[u32; VAR_COUNT]> {
    let list = value.as_array().context("证书缺少 certificate.degs")?;
    if list.len() != VAR_COUNT {
        bail!("certificate.degs 应有 {VAR_COUNT} 项，实际 {}", list.len());
    }
    let mut out = [0u32; VAR_COUNT];
    for (slot, item) in out.iter_mut().zip(list) {
        let number = item.as_u64().context("certificate.degs 应为整数")?;
        *slot = u32::try_from(number).context("certificate.degs 超出 u32")?;
    }
    Ok(out)
}
