//! `--mod-n` 的多模数：同一对式子在每个模数下各判一次，全相等才算证成。
//!
//! 差 `c_i` 在每个模数下都 ≡ 0，所以它是这些模数**最小公倍数**的倍数；系数界小于
//! 那个最小公倍数时，差只能是零。三个 `2^61` 附近的素数相乘约 `2^183`，把证成推到
//! 约 115 次——这是单模数到不了的地方，也是 `--int` 的 84 次之上唯一的路。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::json;

use super::{ModJudged, ModVerdict, describe, terms_json};
use crate::prove::{ProveArgs, base_json, emit};
use width::{bound, coprime, product};

mod width;

pub(crate) fn run(left: &str, right: &str, moduli: &[u64], opts: &ProveArgs) -> Result<()> {
    let mut proven: Vec<ModJudged> = Vec::new();
    let mut bad: Option<u64> = None;
    for &modulus in moduli {
        let judged = super::judge(left, right, modulus, Some(opts.limits.max_terms))?;
        if matches!(&judged.verdict, ModVerdict::Proven) {
            proven.push(judged);
        } else {
            bad = Some(modulus);
            break;
        }
    }
    // 一个模数就定了结论：反证照样可采信，判不了就如实报，都交给单模那条渲染。
    if let Some(modulus) = bad {
        return super::run::run_mod(left, right, &[modulus], opts);
    }
    render(left, right, moduli, &proven, opts)
}

fn render(
    left: &str,
    right: &str,
    moduli: &[u64],
    proven: &[ModJudged],
    opts: &ProveArgs,
) -> Result<()> {
    let first = proven.first().context("多模证成至少要有一张表")?;
    // 每个模数下都相等只说明差是「每个模数的倍数」；要把它读成乘积的倍数，得先互素。
    if !coprime(moduli) {
        bail!("多模数必须两两互素，否则最小公倍数不是乘积，结论推不过去");
    }
    let ring = moduli
        .iter()
        .map(|m| format!("Z/{m}Z"))
        .collect::<Vec<_>>()
        .join("×");
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("{ring}[{}]", first.vars.join(",")),
        "moduli": moduli,
        "vars": &first.vars,
    });
    json["degree_bound"] = json!(first.need);
    json["verdict"] = json!("proven");
    let total = bound(left, right)?;
    let space = product(moduli);
    let exact = match (total, space) {
        (Some(total), Some(space)) if total < space => Some(total),
        _ => None,
    };
    json["strength"] = json!(if exact.is_some() { "integer" } else { "modn" });
    let lhs: Vec<_> = proven
        .iter()
        .map(|j| terms_json(j.lhs.as_ref().expect("证成有左表")))
        .collect();
    let rhs: Vec<_> = proven
        .iter()
        .map(|j| terms_json(j.rhs.as_ref().expect("证成有右表")))
        .collect();
    json["certificate"] = json!({
        "kind": "modn-multi",
        "moduli": moduli,
        "form": if first.rational { "cross" } else { "direct" },
        "coeff_order": "low-to-high",
        "integer_bound": exact.map(|value| value.to_string()),
        "lhs": lhs,
        "rhs": rhs,
    });
    let mut text = String::new();
    let _ = writeln!(text, "证成：{left} ≡ {right}");
    let _ = writeln!(
        text,
        "  后端：{ring}[{}] 模展开（{} 个模数）",
        first.vars.join(","),
        moduli.len()
    );
    for (modulus, judged) in moduli.iter().zip(proven) {
        let _ = writeln!(
            text,
            "  模 {modulus}：{}",
            describe(judged.lhs.as_ref().expect("左表"))
        );
    }
    match (exact, space) {
        (Some(bound), Some(space)) => {
            let _ = writeln!(
                text,
                "  系数界：{bound} < 模数乘积 {space}，所以这就是整数恒等"
            );
        }
        _ => {
            let _ = writeln!(
                text,
                "  注意：{ring} 下都相等，但不是整数恒等——反例方向才可采信"
            );
        }
    }
    let _ = writeln!(text, "  证书：可复核（kind=modn-multi）");
    emit(&json, &text, opts)
}
